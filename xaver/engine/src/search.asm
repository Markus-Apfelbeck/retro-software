;==============================================================================
; search.asm - the search: iterative deepening, alpha-beta, quiescence
;
; Purpose. THINK chooses a move: the opening book if it has one, otherwise
; iterative deepening over the legal root moves until the move's time runs
; out. SEARCH is the recursive negamax alpha-beta (fail-hard) node, QS its
; quiescence.
;
; Lineage. The skeleton is CalcSim Chess Poly-88's: negamax alpha-beta with
; iterative deepening, quiescence of captures and queening, a check
; extension, futility pruning of quiet moves one ply from the leaves (margin
; 150), and move ordering by selection (the last iteration's best root move
; first, MVV-LVA captures, two killers per ply). On 10 Dec 2026 this file
; searched CalcSim Chess Poly-88's trees exactly: the same move, score and node count
; on 36 of 36 test positions at depth 3 (102,608 nodes), on the Z80 and the
; R800. CalcSim Chess C64's features then came in one at a time, each with the same
; test against the 6510 engine with the same feature set:
;   10 Dec  repetition draws in the search (+28.2 Elo in CalcSim Chess C64's self-play)
;   10 Dec  quiescence pruning, delta and defended victims (FQS): per search
;           -37 % machine time on the depth-3 bench (712.7 against 1,127
;           million T-states)
;   10 Dec  staged generation (FSTG): -10.5 % T-states per node
;   10 Dec  reverse futility (FRFP), late-move reductions (FLMR), the
;           transposition table (FTT)
;   11 Dec  the root aspiration window (FASP): -8.6 % nodes at depth 3,
;           -13.2 % at depth 4
;   11 Dec  evasions at the first quiescence ply (FQSC), the history
;           heuristic (FHIST), no half-time stop (TUSE): LEO III complete
;   11 Dec  LEO IV's table rules and SEE (+35.6 Elo in CalcSim Chess C64's self-play)
;
; Frames. The node's state lives in fixed cells (ALPHA .. MVHI) and is pushed
; on the Z80 stack around each child, as in CalcSim Chess Poly-88: six PUSH/POP
; pairs are cheaper on the Z80 than an indexed frame, and IX/IY stay free for
; the generator and SEE. Scores are 16-bit, biased by 8000h, so an unsigned
; compare orders them and negation is 0 - x (NEGM).
;
; Measured cost (12 Dec 2026, depth 4, 37 positions, 111,630 nodes, per
; search node): SRCALL 555 T-states on the Z80 / 229 cycles on the R800, PICK
; 639 / 213, SEARCH 267 / 100, QSPRN 254 / 93, SRCRET 229 / 95, SRLOOP 189 /
; 72, QSN 160 / 61. The whole engine: 15,759 T / 5,752 cycles per node.
;==============================================================================

;------------------------------------------------------------------------------
; SEARCH - one full-width node (DEPTH > 0), or the quiescence (DEPTH = 0)
;
;   In:       ALPHA, BETA, DEPTH, PLY (the cells); the position.
;   Out:      HL = the score, biased, fail-hard within ALPHA .. BETA.
;   Keeps:    the position (every MAKE is unmade), the cells of the caller
;             (pushed around each child).
;   Clobbers: AF, BC, DE, HL, IX, IY, AF', BC', DE', HL'.
;   Stack:    about 14 bytes a ply; 222 bytes at ply 16 measured on 11 Dec
;             2026, so MAXPLY 40 bounds it near 580 of the engine's 1 KB.
;------------------------------------------------------------------------------
        IF FNDI
SEARCH: ld      hl,NODES
        inc     (hl)
        ld      a,(hl)
SRMSK   EQU     $ + 1
        and     NDMASK
        jr      z,.nd
.nd0:
        ELSE
SEARCH: call    NODEC
        ld      a,(ABORT)
        or      a
        jp      nz,SRRET
        ENDIF
        ld      a,(HMC)                 ; a repetition is a draw (HMC >= 4)
        cp      4
        JRF      c,.sr0
        IF FF50
;  FF50: from the hundredth half-move without a capture or a pawn move the game is drawn, unless that move mated. Not
;  in check: a draw. In check: the node is searched; no legal move is a mate and scores as one, and every evasion but
;  a capture or a pawn move meets this test again one ply down. The order is the arbiter's (mate first, then the
;  clock); tested the other way round, a mate on the hundredth half-move would be taken for a draw (calcsim #4522).
        cp      100
        jr      c,.rep
        call    CHKQ
        or      a
        jr      z,.drw
.rep:
        ENDIF
        call    REPS
        jr      nz,.sr0
.drw:
        IF FZKP
        call    ZKPUT                   ; (FZKP: every return of a node with DEPTH leaves its key in ZKH)
        ENDIF
        ld      hl,8000h
        ret
        IF FZKP
.evk:   call    ZKPUT
        jp      EVAL
        ENDIF
        IF FNDI
.nd:    call    NODEC.nc                ; the clock point (or the search is aborted)
        ld      a,(ABORT)
        or      a
        jr      z,.nd0
        jp      SRRET
        ENDIF
.sr0:
        ld      a,(PLY)
        cp      SPLIM
        IF FZKP
        jr      nc,.evk
        ELSE
        jp      nc,EVAL
        ENDIF
        IF FMVG
        ld      a,(MVPUT+1)             ; FMVG: below MVSAFE the longest list fits (one page compare a node)
        cp      HIGH MVSAFE
        JOFT    c,.mvok
        call    MVROOM
        IF FZKP
        jr      c,.evk
        ENDIF
        jp      c,EVAL                  ; this node's list could pass MVLIM: the static score
.mvok:
        ELSE
        ld      hl,(MVPUT)
        ld      de,-MVLIM
        add     hl,de
        jp      c,EVAL                  ; the move stack is full
        ENDIF
        ld      a,(DEPTH)
        or      a
        jp      z,QS
        call    CHKQ
        ld      (INCHK),a
        or      a
        JRF      z,.sr1
        IF FCXS
        call    CXSAFE                  ; FCXS: a check that loses the checker by exchange earns no ply
        jr      z,.sr1
        ENDIF
        IF FCKR
        call    CKST
        ENDIF
        ld      hl,DEPTH                ; check extension
        inc     (hl)
.sr1:
        IF FZKP
        call    ZKPUT                   ; FZKP: the node's key, for its moves, TTSTO and REPS
        ENDIF
        IF FTT
        call    TTPRB                   ; FTT: a table cut-off (null windows only),
        ret     c                       ; HL = the value; TTMF = the stored move
        ENDIF
        IF FRFP
;  FRFP: reverse futility at 1 <= DEPTH <= 3, not in check, BETA inside
;  between the mates' values: static eval - 100 x DEPTH >= BETA returns BETA. Before the
;  futility set-up (FUTON is left alone on a cut, as in CalcSim Chess C64).
        ld      a,(DEPTH)
        cp      4
        jr      nc,.rf9
        ld      a,(INCHK)
        or      a
        jr      nz,.rf9
        IF FEV1
        call    EVALD                    ; FEV1: once for the three tests that ask (null move and futility below)
        ld      (.evc),hl
        ENDIF
        IF FEV1
        ld      hl,(BETA)               ; BETA below MATED or from MATING up: no
        ld      de,10000h - MATED
        add     hl,de
        jr      nc,.rf9
        ld      de,10000h - (MATING - MATED)
        add     hl,de
        jr      c,.rf9
        ELSE
        ld      hl,(BETA)               ; BETA >= MATING: no
        ld      de,10000h - MATING
        add     hl,de
        jr      c,.rf9
        ld      hl,(BETA)               ; BETA < MATED: no
        ld      de,10000h - MATED
        add     hl,de
        jr      nc,.rf9
        ENDIF
        IF FEV1
        IF FTUN
.evc    EQU     $ + 1
        ld      hl,0                    ; HL = static eval (the operand is the cell)
        ld      a,MARGR
        call    MARGIN
        ld      de,(BETA)
        or      a
        sbc     hl,de
        ex      de,hl
        ret     nc                      ; >= BETA: cut off
        call    RAZOR                   ; (BETA between the mates' values stands for ALPHA's test: the two differ by one there)
        ret     c
        ELSE
        ld      a,(DEPTH)
        ld      b,a
        ld      de,-RFPM                ; the margin a ply (the biased score cannot come near 0)
.evc    EQU     $ + 1
        ld      hl,0                    ; HL = static eval (the operand is the cell)
.rf1:   add     hl,de
        djnz    .rf1
        ENDIF
        ELSE
        call    EVALD                    ; HL = static eval
        ld      a,(DEPTH)
        add     a,a
        add     a,RFPMT & 0FFh
        ld      e,a
        ld      a,0
        adc     a,RFPMT >> 8
        ld      d,a
        ex      de,hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a                     ; HL = the margin, DE = static eval
        ex      de,hl                   ; HL = static eval, DE = the margin
        or      a
        sbc     hl,de                   ; static - margin (below 0 biased: no)
        jr      c,.rf9
        ENDIF
        IF !FTUN
        ld      de,(BETA)
        or      a
        sbc     hl,de
        jr      c,.rf9
        ld      hl,(BETA)               ; >= BETA: cut off
        ret
        ENDIF
.rf9:
        ENDIF
        IF FNULL
;  FNULL: null-move pruning, CalcSim Chess C64 LEO V's "null2" (on the 6510 +12.9 Elo
;  [+4.7, +21.2] in 4,944 games; adopted), ported in 2026.2: 126 bytes in SEARCH and 24 in
;  NULLK; time to depth 5 12.1 % less on the Z80, 11.4 % less on the R800.
;
;  The idea is old and simple: let the side to move pass. If a reduced search
;  of the position with the opponent to move still fails high, a real move
;  would almost surely do at least as well, and the node can be cut without
;  looking at its moves. D. F. Beal, "Experiments with the null move", in
;  Advances in Computer Chess 5 (1989); C. Donninger, "Null move and deep
;  search", ICCA Journal 16/3 (1993), 137-143, for the R = 2 form used here.
;  CalcSim Chess C64 tried it twice on the 6510 and dropped it (B6, LEO II's verified
;  form); LEO V brought it back at NULLD 2 with R = 2 and kept it.
;
;  Measured on the 6510 reference (b0core-l5m-null2 against b0core-l5-mop,
;  same positions): go d3 41,219 -> 32,641 nodes (-21 %), d4 111,630 ->
;  88,541, d5 272,502 -> 232,906; mates d5 153,845 -> 139,369. The Z80 build
;  matches every one of those trees node for node.
;
;  Guards, in the 6510's order:
;   - DEPTH >= 2;
;   - not in check, where a pass would be illegal;
;   - not directly below another pass (two in a row prove nothing). The 6510
;     keeps a NULLPLY cell; this port marks the pass with MFLAG = 0C0h,
;     castling and e.p. at once, a flag no real move can carry. The null child
;     reads it before its own first MAKE, and CHKQ, seeing a non-zero flag,
;     falls back to the full CHKME, just as the 6510's MFLAG $40 does;
;   - the side to move still has a knight, bishop, rook or queen, the usual
;     hedge against zugzwang. EPCN's per-code piece counts answer in five
;     reads instead of the 6510's walk over sixteen PLIST slots;
;   - static eval >= BETA (unsigned on the biased scores).
;
;  The pass: NULLK (keys and side), EPSQ = 0CCh, HMC = 0 (REPS then never
;  looks back across it), MFLAG = 0C0h, and CHILD with LMRP[PLY] =
;  min(DEPTH - 1, 2), which hands the child max(DEPTH - 3, 0). MVHI = MVPUT
;  lets CHILD's restore put MVPUT back. The table move and the EPSQ/HMC word
;  ride on the stack. v >= BETA returns BETA, fail-hard and without a table
;  store, as on the 6510; on ABORT the node simply carries on.
;
;  Two places where the trees could have parted, and why they do not:
;  the 6510's FNSTK guard (no null move with S below $60) has no counterpart
;  on a 1 KB Z80 stack and never fires in the gates; and a quiescence null
;  child counts as QSPL 0 here, from a stale FR_DEP on the 6510, which is
;  harmless because the side to move after a pass is never in check.
;
;  126 bytes here plus NULLK's 24 in ZB2's page 0. When a guard fails early
;  the node pays 30-60 T.
        ld      a,(DEPTH)
        cp      2
        IF FEV1
        jp      c,.nm9
        ELSE
        jr      c,.nm9
        ENDIF
        ld      a,(INCHK)
        or      a
        IF FTUN
        jp      nz,.nm9
        ELSE
        jr      nz,.nm9
        ENDIF
        ld      a,(MFLAG)
        cp      0C0h
        jr      z,.nm9
        ld      a,(STM)                 ; EPCN: N, (K, -), B, R, Q of the side
        or      EPCNL + 2
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        inc     l
        inc     l
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        jr      z,.nm9
        IF FEV1
        ld      a,(DEPTH)
        cp      4
        ld      hl,(.evc)              ; (not in check here: DEPTH 2 and 3 have it)
        call    nc,EVALN
        ELSE
        call    EVALN
        ENDIF
        IF NULE
.swu2:  ld      de,-NULE
        add     hl,de
        ENDIF
        ld      de,(BETA)
        or      a
        sbc     hl,de
        jr      c,.nm9                  ; eval < BETA
        ld      hl,(MVPUT)
        ld      (MVHI),hl
        ld      a,(PLY)
        add     a,LMRP & 0FFh
        ld      l,a
        ld      h,LMRP >> 8
        ld      a,(DEPTH)
        cp      3
        ld      a,2
        jr      nc,.nm1
        dec     a
.nm1:   ld      (hl),a
        ld      hl,(TTMF)               ; TTMF, TTMT
        push    hl
        ld      hl,(EPSQ)               ; EPSQ, HMC
        push    hl
        call    NULLK
        ld      hl,0CCh                 ; e.p. none, HMC 0
        ld      (EPSQ),hl
        ld      a,0C0h
        ld      (MFLAG),a
        IF FCH0
        xor     a
        ld      (CH0F),a                ; (FCH0) nothing is known about the child
        ENDIF
        call    CHILD                   ; DE = v
        pop     hl
        ld      (EPSQ),hl
        IF FZKP
        call    MAKE.mk9                ; FZKP: the key is not needed again, only the side
        ELSE
        call    NULLK
        ENDIF
        pop     hl
        ld      (TTMF),hl
        ld      a,(ABORT)
        or      a
        jr      nz,.nm9
        ld      hl,(BETA)
        ex      de,hl
        or      a
        sbc     hl,de
        ex      de,hl                   ; HL = BETA
        ret     nc                      ; v >= BETA: cut off
.nm9:
        ENDIF
        IF FTUN
        ld      a,(DEPTH)               ; futility at DEPTH 1 and 2, as below
        cp      3
        jr      nc,.sr1b
        ld      a,(INCHK)
        or      a
        jr      nz,.sr1b
        ld      hl,(.evc)               ; (at DEPTH 2 a null move's child was a quiescence node)
        ld      a,MARGF
        call    MARGIN
        ld      a,(DEPTH)
        rra
        jr      c,.fv1
        ld      (FUTXV2),hl
        jr      .sr1b
.fv1:   ld      (FUTXV1),hl
        ELSE
        xor     a                       ; futility: one ply from the leaves,
        ld      (FUTON),a               ; quiet moves cannot lift a score
        ld      a,(DEPTH)               ; far below alpha
        IF FTUN
        dec     a
        ELSE
        cp      1
        ENDIF
        jr      nz,.sr1b
        ld      a,(INCHK)
        or      a
        jr      nz,.sr1b
        IF FEV1
        ld      hl,(.evc)              ; (DEPTH 1: no null move came between)
        ELSE
        call    EVALD
        ENDIF
.swf2:  ld      de,FUTM                 ; margin: 1.5 pawns
        add     hl,de
        ld      (FUTV),hl
        ld      a,1
        ld      (FUTON),a
        ENDIF
.sr1b:  call    SETKIL
        IF FSEEO
        ld      a,(PLY)                 ; FSEEO: no capture deferred yet
        add     a,LOW DEFC
        ld      l,a
        ld      h,HIGH DEFC
        ld      (hl),0
        ENDIF
        IF FSTG
        IF FTT
        call    TTSTAGE                 ; FTT: the table move alone first
        jp      nz,SRLOOP
        ENDIF
        ld      hl,INCHK                ; FSTG: the captures and queening moves first
        set     6,(hl)                  ; (GENC), the quiet stage owed (INCHK bit 6)
        ld      hl,(MVPUT)
        ld      (MVCUR),hl
        call    GENC
        JRF      SRGEN2
        ELSE
        jr      SRGEN
        ENDIF
QS:
        IF FQTT
;  FQTT: the quiescence probes the transposition table first. An entry of
;  this position was stored by a full-width search (TTSTO stores nothing at
;  DEPTH 0), so its depth is at least the quiescence's 0, and its bound ends
;  the node by TTPRB's rules (a bound at any window, an exact score at a null
;  window, never the draw score). The quiescence stores nothing, so its nodes
;  never replace an entry. TTPRB's side effects (TTBF[PLY], TTMF, TTMT, TTD)
;  are cells no ancestor reads after its own children start (the null move
;  keeps TTMF around its child). Cost: one TTFIND per quiescence node.
        call    TTPRB
        ret     c                       ; HL = the value, to the caller
        ENDIF
        IF FQSC
;  FQSC (CalcSim Chess C64's QSCMODE 2, as LEO III): CalcSim Chess C64 counts the quiescence ply
;  QSPL from the full-width frontier, per ply from the parent's FR_DEP. Mode 2
;  asks one thing of it: is this node right below a full-width node (QSPL 0)?
;  Here the return address answers: SRCRET is the only call of SEARCH from a
;  node with DEPTH >= 1 (SRQMK's children have a quiescence parent; the root's
;  children at iteration depth 1 count as ply 1, as in CalcSim Chess C64, whose root
;  never writes FR_DEP[0] and QSPL[0]: both stay 0, so QSPL = 1 there). A
;  QSPL 0 node in check (the reply to a check made at the frontier) searches
;  every evasion with no stand pat: the full generator, killers cleared, INCHK
;  bit 4 marks the evasion node for SREND (no legal move: mated). Not in check:
;  the stand pat as before, and the second in-check test at .qs2 is skipped
;  (CalcSim Chess C64 skips it too; the answer is 0). Ported on 11 Dec 2026: with it the
;  mate set at depth 5 finds 27 of 30 mates instead of 23, in 212,289 nodes
;  instead of 374,814.
        pop     hl                      ; (the return address, kept on the stack)
        push    hl
        ld      a,l
        cp      LOW SRCRET              ; (ASSERTed: the three return points differ
        jr      nz,QSN                  ; in the low byte)
        IF FCH0
        ld      a,(CH0F)                ; FCH0: the parent found no check and a stand pat below beta
        or      a
        jr      z,.ch0
        ld      de,(CH0E)
        jr      QSN.qs1
.ch0:
        ENDIF
        call    CHKQ
        or      a
        jr      z,QSN
        IF FCKR
        call    CKST
        ENDIF
        ld      a,11h                   ; in check (bit 0) | the evasion node (bit 4)
        ld      (INCHK),a
        IF FZKP
        call    ZKPUT
        ENDIF
        call    NOKILL
        JFIT    SRGEN                   ; (QSTG is 0: every move)
QSN:
        ENDIF
        call    EVALQ                    ; stand pat
        ex      de,hl
        ld      hl,(BETA)
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        jr      c,.qs1
        ret                             ; eval >= beta: HL = beta
.qs1:
        IF FQS
        ld      a,(PLY)                 ; FQS: kept per ply for QSPRN's delta test
        add     a,a                     ; (only for a node that goes on, as the 6510's
        add     a,QSEV & 0FFh           ; s3-9; no one reads it after a cut)
        ld      l,a
        ld      h,QSEV >> 8
        ld      (hl),e
        inc     l
        ld      (hl),d
        ENDIF
        ld      hl,(ALPHA)
        ld      a,l
        sub     e
        ld      a,h
        sbc     a,d
        JRF      nc,.qs2
        ex      de,hl
        ld      (ALPHA),hl              ; alpha = eval
.qs2:
        IF FQSC
        pop     hl                      ; FQSC: QSPL 0 knows already (not in check)
        push    hl
        ld      a,l
        cp      LOW SRCRET
        ld      a,0
        jr      z,.qs3
        ENDIF
        call    CHKQ
.qs3:   ld      (INCHK),a
        IF FCKR
        call    nz,CKST                 ; (CHKQ's flags; Z from .qs2)
        ENDIF
        call    NOKILL
        ld      hl,(MVPUT)
        ld      (MVCUR),hl
        call    GENC                    ; GEN's captures-only list, faster
        JRF      SRGEN2
SRGEN:  ld      hl,(MVPUT)
        ld      (MVCUR),hl
        call    GEN
SRGEN2: ld      hl,(MVPUT)
        ld      (MVHI),hl
        xor     a
        ld      (LEGAL),a
SRLOOP:
        IF FPKX
        ld      hl,(MVCUR)
        IF FNXF
        JOFT    SRLP1
        IF FCEL2
SRNEXT: ld      hl,0                    ; (MVCUR stands here) NEXTMV inline
        ELSE
SRNEXT: ld      hl,(MVCUR)              ; NEXTMV inline
        ENDIF
        inc     l                       ; (an entry lies within a page)
        inc     l
        inc     l
        inc     hl
        ld      (MVCUR),hl
        ENDIF
SRLP1:  PICKB   SREND                   ; (HL = MVCUR)
        ELSE
        call    PICK
        jp      z,SREND
        ENDIF
        ld      a,(DEPTH)
        IF FQS
        or      a
        jp      z,QSPRN                 ; FQS: a quiescence move: prune or make
        ENDIF
        IF FSEEO
        IF FSOD
        ASSERT  FTT && !FLMP
        ld      a,(INCHK)
        bit     6,a                     ; (FSOD)
        JOFT    z,.sod
        and     21h
        call    z,SEEOD                 ; FSEEO: a losing capture of the capture stage waits
        jp      z,SRNEXT
        JRF      SRMK
.sod:
        ELSE
        call    SEEOD                   ; FSEEO: a losing capture of the capture stage waits
        jp      z,SRNEXT
        ENDIF
        ld      a,(DEPTH)
        ENDIF
        IF FLMP
;  FLMP: late-move pruning, before MAKE. At DEPTH 1 .. LMPD, not in check, a
;  quiet move (no capture, e.p., castling or promotion in its flag, an order
;  score below the killers' 37h) that is the n-th move tried, n >= 3 +
;  DEPTH^2 + LMPA (LEGAL + 1: the legal moves made so far and this one), is
;  skipped unmade unless it gives a direct check (QCKT) or the side to move
;  has no knight, bishop, rook or queen (in pawn endings every king move may
;  decide). The idea is move-count pruning: near the horizon, ordering put
;  these moves last (history below the killers), and they rarely lift a
;  score above alpha. LEGAL is never 0 when it prunes, so SREND never reads
;  a pruned node as mate. Measured on the 37 go positions at depth 4 and in
;  trial games at 10 s a move: with LMPD 3 the program reached depth 4 in
;  half the time and lost heavily, because at about four plies a move DEPTH
;  1-3 is nearly the whole tree (the replies at ply 1 have DEPTH 3) and the
;  count cut drops the opponent's best quiet replies; LMPD 1 is the default.
;  In trial games at 10 s (100 pairs each, small samples) LMPD 1 lost about
;  90 Elo when it pruned from the 4th move (LMPA 0) and played about even
;  from the 6th (LMPA 2, the default).
;  Without the pawn-ending guard the KPK bitbase gate found 751 disagreements
;  in 20,000 positions; with it, none.
        cp      LMPD + 1
        jr      nc,.lp9
        add     a,LOW (LMPN - 1)
        ld      l,a
        ld      a,HIGH (LMPN - 1)
        adc     a,0
        ld      h,a
        ld      a,(LEGAL)
        cp      (hl)
        jr      c,.lp9                  ; not yet 3 + d^2 moves tried: searched
        ld      a,(INCHK)
        rra
        jr      c,.lp9                  ; in check: every evasion
        ld      hl,(MVCUR)
        inc     l
        inc     l
        ld      a,(hl)
        and     0C7h
        jr      nz,.lp9                 ; e.p., castling, a promotion: searched
        inc     l
        ld      a,(hl)
        cp      37h
        jr      nc,.lp9                 ; a capture or a killer: searched
        ld      a,(STM)                 ; no knight, bishop, rook or queen of the
        or      EPCNL + 2               ; side to move: searched
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        inc     l
        inc     l
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        jr      z,.lp9
        ld      a,(STM)
        xor     8
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      c,(hl)                  ; C = the enemy king's square
        ld      hl,(MVCUR)
        call    QCKT
        jp      z,SRNEXT                ; no direct check: pruned
.lp9:   ld      a,(DEPTH)
        ENDIF
        IF FTUN
        cp      3
        jr      nc,SRMK
        ld      a,(INCHK)
        rra
        jr      c,SRMK
        ELSE
        cp      1
        jr      nz,SRMK
        ld      a,(FUTON)
        or      a
        jr      z,SRMK
        ENDIF
        ld      a,(LEGAL)
        or      a
        jr      z,SRMK
        ld      hl,(MVCUR)              ; a quiet move (no capture, promotion,
        inc     hl                      ; e.p.; order score below 40h) ...
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      b,(hl)
        and     87h
        jr      nz,SRMK
        ld      a,b
        cp      40h
        jr      nc,SRMK
        IF FTUN
        call    FUTX                    ; ... is pruned when ALPHA is not below the bound
        ELSE
        ld      hl,(ALPHA)              ; ... is pruned when alpha >= FUTV
        ex      de,hl
        ld      hl,(FUTV)
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        ENDIF
        IF FQCK && !FFUT
        jr      c,.fq9
        call    PMCHK                   ; FQCK: a futile quiet move that gives a direct check is made all the same
        jp      nc,SRNEXT
        jr      SRMK
.fq9:
        ELSEIF FFUT
        jp      nc,FUTR                 ; ... and the plain moves behind it with it
        ELSE
        IF FFSK
        jp      nc,FUTSK                ; the moves behind it are plain too, as a rule: all at once
        ELSE
        jp      nc,SRNEXT
        ENDIF
        ENDIF
        IF FPMK
        inc     a                       ; FPMK: alpha at most 256 below the bound: the move may well not raise it
        call    z,PMK                   ; (else CY is still set)
        jp      nc,PMHIT
        ENDIF
SRMK:
        IF FEVF
        IF FKPM
        ld      hl,(MVCUR)              ; FKPM: a king move, whether in check or not
        ld      l,(hl)
        ld      h,BRDH
        ld      a,(hl)
        and     7
        cp      3
        jr      z,.ev
        ENDIF
        ld      a,(INCHK)               ; FEVF: in check, a move that cannot be legal is skipped unmade
        rra
        JRF      nc,.ev9
.ev:
        ld      hl,(MVCUR)
        call    EVF
        jp      z,SRNEXT
.ev9:
        IF FASK
        call    ASKB                    ; a quiet move whose child ends at once is not made
        ENDIF
        ENDIF
        IF FUST
        UPUSH
        ENDIF
        ld      hl,(MVCUR)
        IF FMK1
        ld      a,(DEPTH)               ; FMK1: DEPTH 1, the children are quiescence nodes
        dec     a
        jr      nz,.mk0
        call    MAKE1
        JRF      .mk1
.mk0:   call    MAKE
.mk1:
        ELSE
        call    MAKE
        ENDIF
        IF FUST
        ld      hl,(MCAP)               ; the record's last word: the victim
        push    hl
        ENDIF
        IF FKPM
        call    ILLEGS
        ELSE
        call    ILLEG
        ENDIF
        jp      nz,SRSKIP
        ld      hl,LEGAL
        inc     (hl)
SRCALL:
        IF FLMR
;  FLMR: a late quiet move is searched DEPTH - 1 - R deep: the 4th legal
;  move or later, DEPTH >= 2, not in check, no capture, e.p., promotion or
;  castling, an order score below the killers, and not giving check; R =
;  LMRT[min(DEPTH, 7)][min(LEGAL, 31)], at most DEPTH - 1. LMRNO (the re-search)
;  takes R = 0. R is kept by PLY in LMRP for the re-search test. A reduced
;  move that scores above ALPHA is searched again at full depth (MVREST).
        IF FDP1
        ASSERT  FLMR && FQS && FCH0
        ld      a,(DEPTH)               ; (1 or more: QSPRN has the moves of DEPTH 0)
        dec     a
        jp      z,.d1
        ENDIF
        ld      a,(PLY)
        add     a,LMRP & 0FFh
        ld      l,a
        ld      h,LMRP >> 8
        ld      (hl),0
        ld      a,(LMRNO)
        or      a
        jr      nz,.lm0
        IF !FDP1
        ld      a,(DEPTH)
        cp      2
        jr      c,.lm9
        ENDIF
        ld      a,(LEGAL)
.swl2:  cp      LMIN
        jr      c,.lm9
        ld      a,(INCHK)
        rra
        jr      c,.lm9
        ld      a,(MCAP)
        or      a
        jr      nz,.lm9
        ld      a,(MFLAG)
        and     87h
        jr      nz,.lm9
        ld      hl,(MVCUR)
        inc     l
        inc     l
        inc     l
        ld      a,(hl)
        cp      37h + 2 * FKLR          ; (FKLR: the killers, 37h and 38h, too)
        jr      nc,.lm9
        IF FTUN
        ld      a,(DEPTH)               ; R from the table
        IF N48Z
        cp      7                       ; (row 0: DEPTH 7 up)
        JRF      c,.lm1
        xor     a
        ELSE
        cp      8
        jr      c,.lm1
        ld      a,7
        ENDIF
.lm1:   rrca
        rrca
        rrca                            ; (d x 32: the row, mod 256)
        ld      c,a
        ld      a,(LEGAL)
        cp      32
        JRF      c,.lm2
        ld      a,31
.lm2:   or      c
        ld      l,a
        ld      h,LMRT >> 8
        ld      a,(hl)
        or      a
        jr      z,.lm9
        push    af
        call    CHKQ                    ; the move gives check: no reduction
        or      a
        jr      nz,.lmn
        call    THRT                    ; a threat of a winning capture: no reduction
.lmn:   pop     hl                      ; H = R
        jr      nz,.lm9
        ld      a,h
        ELSE
        call    CHKQ                    ; the move gives check: no reduction
        or      a
        jr      nz,.lm9
        IF FTHR
        call    THRT                    ; FTHR: a threat of a winning capture: no reduction
        jr      nz,.lm9
        ENDIF
        ld      a,(DEPTH)               ; R from the table
        IF N48Z
        cp      7                       ; (row 0: DEPTH 7 up)
        jr      c,.lm1
        xor     a
        ELSE
        cp      8
        jr      c,.lm1
        ld      a,7
        ENDIF
.lm1:   rrca
        rrca
        rrca                            ; (d x 32: the row, mod 256)
        ld      c,a
        ld      a,(LEGAL)
        cp      32
        jr      c,.lm2
        ld      a,31
.lm2:   or      c
        ld      l,a
        ld      h,LMRT >> 8
        ld      a,(hl)
        or      a
        jr      z,.lm9
        ENDIF
        ld      c,a                     ; at most DEPTH - 1
        ld      a,(DEPTH)
        dec     a
        cp      c
        jr      c,.lm3
        ld      a,c
.lm3:   ld      c,a
        ld      a,(PLY)
        add     a,LMRP & 0FFh
        ld      l,a
        ld      h,LMRP >> 8
        ld      (hl),c
        JRF      .lm9
.lm0:   xor     a
        ld      (LMRNO),a
.lm9:
        ENDIF
        IF FCH0
        call    CHILD0                  ; DE = the move's score
        ELSE
        call    CHILD                   ; DE = the move's score
        ENDIF
        IF FLMR
        ld      a,(PLY)                 ; FLMR: a reduced move above ALPHA is
        add     a,LMRP & 0FFh           ; searched again at full depth, same window
        ld      l,a
        ld      h,LMRP >> 8
        ld      a,(hl)
        or      a
        jr      z,SRAFT
        IF !FABR
        ld      a,(ABORT)
        or      a
        jr      nz,SRAFT
        ENDIF
        ld      hl,(ALPHA)
        or      a
        sbc     hl,de
        JRF      nc,SRAFT                ; ALPHA >= the score: kept
        IF FABR
        ld      a,(ABORT)
        or      a
        jr      nz,SRAFT
        ENDIF
        IF FZKP
        ld      a,(PLY)                 ; FZKP: the child's key again. A child reduced to DEPTH 0 left ZK alone (a move
        add     a,LMRP & 0FFh           ; that gives check is not reduced, so it has no evasions) and stored none
        ld      l,a
        ld      h,LMRP >> 8
        ld      a,(DEPTH)
        dec     a
        cp      (hl)
        call    nz,ZKGET1
        ENDIF
        call    MVREST
        ld      a,1
        ld      (LMRNO),a
        jp      SRCALL
        ENDIF
        IF FDP1
.d1:    call    CHILD1
        ENDIF
        IF FUST
SRAFT:  exx                             ; (SRQMK's children join here) the score waits in DE': the record is on the stack
        ld      hl,(MVCUR)
        call    UNMAKE
        exx
        ELSE
SRAFT:  push    de                      ; (SRQMK's children join here)
        ld      hl,(MVCUR)
        call    UNMAKE
        pop     de
        ENDIF
        IF !FABR
        ld      a,(ABORT)
        or      a
        jp      nz,SRRET
        ENDIF
        ld      hl,(ALPHA)
SRABT:  ld      a,l                     ; (FABR: RET after an abort)
        sub     e
        ld      a,h
        sbc     a,d
        jp      nc,SRNEXT               ; score <= alpha
        ld      hl,(BETA)
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        jp      nc,SRCUT                ; score >= beta
        ex      de,hl
        ld      (ALPHA),hl
        IF FTT
        ld      a,(PLY)                 ; FTT: the move that raised alpha (TTBF/TTBT)
        ld      e,a
        ld      d,TTPLYH
        ld      hl,(MVCUR)
        ld      a,(hl)
        ld      (de),a
        inc     l
        ld      a,e
        add     a,40h
        ld      e,a
        ld      a,(hl)
        ld      (de),a
        ENDIF
        jp      SRNEXT
        IF FCH0
;------------------------------------------------------------------------------
; CHILD0 - CHILD, with a quiescence child's stand pat looked at first (FCH0)
;
; A child of DEPTH 0 tests for check, evaluates and, four times in ten, returns at once: its evaluation is beta or
; more. Those three steps need neither the child's window nor the parent's frame, so they come first here, and only
; a child that goes on gets its frame, with the answer (CH0F, CH0E) so that QS does not ask again. The result is
; the same: the child would have returned its beta, which is ALPHA here, and the node is counted. A repetition or
; the clock could have made it a draw instead; with ALPHA at the draw's value or above that fails low as well, else
; the child is searched as before. The limits on ply and list return the evaluation itself: the same cut.
;   In, out, clobbers: CHILD's.
;------------------------------------------------------------------------------
CHILD0: ld      a,(PLY)
        add     a,LMRP & 0FFh
        ld      l,a
        ld      h,LMRP >> 8
        ld      a,(DEPTH)
        dec     a
        cp      (hl)
        jr      nz,CHILD                ; not DEPTH 0
        IF !FDP1
        ld      c,(hl)                  ; C = R
        ENDIF
        ld      a,(HMC)
        cp      4
        IF FDP1
        jr      c,CHILD1.c2
        ELSE
        jr      c,.c1
        ENDIF
        ld      a,(ALPHA+1)
        add     a,a
        jr      nc,CH0NO
        IF FDP1
        jr      CHILD1.c2               ; DEPTH 0 below DEPTH 2 or more: reduced, so the move gives no check
CHILD1: ld      a,(HMC)                 ; the same for a move of DEPTH 1, never reduced
        cp      4
        jr      c,.c1
        ld      a,(ALPHA+1)
        add     a,a
        jr      nc,CH0NO
.c1:
        ELSE
.c1:    inc     c
        dec     c
        jr      nz,.c2                  ; reduced: the move gives no check
        ENDIF
        call    CHKQ
        or      a
        jr      nz,CH0NO
.c2:    call    EVALC
        ld      (CH0E),hl
        ld      de,(ALPHA)
        add     hl,de                   ; CY: eval >= -ALPHA
        ld      a,1
        jr      nc,CH0GO
PMHT2:  call    NODEC
        ld      de,(ALPHA)
        ret
CH0NO:  xor     a
CH0GO:    ld      (CH0F),a
        JRF      CHILD
CH0F:   DB      0                       ; the next DEPTH 0 child: not in check, its evaluation in CH0E, below its beta
CH0E:   DW      0
        ENDIF
;------------------------------------------------------------------------------
; CHILD: search one child of a full-width node.
;
; Lineage: the save-negate-recurse-restore pattern is CalcSim Chess Poly-88's (itself
; a negamax recasting of MicroChess's 1976 move loop), carried into this port
; inline in SRCALL. With the null move's port it became a subroutine, because
; LEO V's null move needs exactly the same child call and the 0100h-2FFFh
; code window had 0 bytes left: sharing it cost 4 bytes instead of ~95.
;
; Why the stack: on the Z80, PUSH/POP of a 16-bit cell is the cheapest way to
; park six words (11 T per push), cheaper than per-ply arrays indexed by PLY,
; which the 6510 needs because its stack is one 256-byte page.
;
; Price: CALL + RET = 27 T per full-width child (MSX M1 wait not counted).
; Measured on go d3: 16,266 -> 16,286 T/node, +0.1 %.
;
; Xaver: the child's window is negated from the words
; just pushed, and DEPTH - 1 - R and PLY + 1 are formed in registers from the
; DEPTH and PLY words being saved, so CHILD reads each cell once and writes
; DEPTH, PLY, ALPHA and BETA once (7 memory accesses fewer per child; on the
; R800 each costs its own data wait).
;
; In:       ALPHA, BETA, DEPTH, LEGAL, INCHK, PLY, MVCUR, MVHI of the node, the
;           move (or the pass) already made; LMRP[PLY] = R, the reduction.
; Out:      DE = the child's score from this node's side (biased by 8000h);
;           ALPHA .. MVHI as on entry; MVPUT = MVHI.
; Child:    window (-BETA, -ALPHA), DEPTH' = DEPTH - 1 (not below 0) - R,
;           PLY + 1. SEARCH returns to SRCRET, which FQSC's QS reads as "my
;           parent is a full-width node".
; Clobbers: A, BC, HL, flags, and whatever SEARCH clobbers.
; Stack:    14 bytes per ply (six saved words and the return address).
;------------------------------------------------------------------------------
CHILD:
        ld      hl,(ALPHA)              ; save the node, and form the child's
        push    hl                      ; window (-beta, -alpha) from the words
        NEGM                            ; just saved (no second load)
        ex      de,hl                   ; DE = -alpha
        ld      hl,(BETA)
        push    hl
        NEGM
        ld      (ALPHA),hl
        ld      (BETA),de
        ld      hl,(DEPTH)              ; DEPTH, LEGAL
        push    hl
        IF FDP1
        ld      c,l                     ; C = DEPTH (1 or more)
        ELSE
        ld      a,l                     ; C = DEPTH - 1, not below 0
        or      a
        jr      z,.sr2
        dec     a
.sr2:   ld      c,a
        ENDIF
        ld      hl,(INCHK)              ; INCHK, PLY
        push    hl
        ld      a,h
        inc     a
        ld      (PLY),a                 ; the child's PLY
        IF FDP1
        dec     c
        ld      a,c
        jr      z,.sr2                  ; (a move of DEPTH 1 has no reduction, nor a cell for it)
        ENDIF
        IF FLMR
        ld      a,h                     ; FLMR: DEPTH -= R = LMRP[PLY]
        add     a,LMRP & 0FFh
        ld      l,a
        ld      h,LMRP >> 8
        ld      a,c
        sub     (hl)
        IF !FDP1
        ld      c,a
        ENDIF
        ENDIF
        IF FDP1
.sr2:
        ELSE
        ld      a,c
        ENDIF
        ld      (DEPTH),a
        ld      hl,(MVCUR)
        push    hl
        ld      hl,(MVHI)
        push    hl
        call    SEARCH
SRCRET:                                 ; (FQSC: a full-width parent, see QS)
        NEGM                            ; HL = -HL (inline NEGHL)
        ex      de,hl                   ; DE = the move's score
        pop     hl
        ld      (MVHI),hl
        ld      (MVPUT),hl
        pop     hl
        ld      (MVCUR),hl
        pop     hl
        ld      (INCHK),hl
        pop     hl
        ld      (DEPTH),hl
        pop     hl
        ld      (BETA),hl
        pop     hl
        ld      (ALPHA),hl
        ret
        IF FNULL && !FSEE
        INCLUDE "nullk.asm"
        ENDIF
        IF FLMP
LMPN:   DB      3 + LMPA, 6 + LMPA, 11 + LMPA   ; FLMP: LEGAL from which DEPTH 1, 2, 3 prune (3 + d^2 - 1)
        ENDIF
        IF FMVG && MACH != 2
MVROOM: MVROOMB
        ENDIF
        IF FSEEO
;------------------------------------------------------------------------------
; SEEOD - defer a losing capture to after the quiet moves (FSEEO)
;
;   At a full-width node, not in check, in the capture stage (INCHK bit 6:
;   the quiet stage still owed; bit 5 clear: not the table move), a capture
;   (order score 40h or more, no flag: not e.p., not a promotion) whose
;   capturing piece ranks above its victim (QRK), whose victim is defended
;   (ATTOPP) and whose exchange loses (SEE < 0) waits: its order score
;   becomes 0 (no capture-stage entry has one) and DEFC[PLY] counts it.
;   DEFAPP appends the waiting entries behind the quiet stage's list, where
;   PICK takes 0-scored entries last, in list order. MVV-LVA orders captures
;   by the victim first, so a queen that takes a defended pawn came before
;   every quiet move and every killer. A futile DEPTH 1 node that generates
;   no quiet stage drops its waiting captures (SEE < 0 at a node already 1.5
;   pawns below alpha). The tests are QSPRN's, in its order: the rank test
;   spares SEE most calls. Measured on the 37 go positions at depth 4:
;   79,717 nodes instead of 88,541 at 2.9 % more T-states a node, 7.4 % less
;   machine time; the mate set found the same mates.
;
;   In:       MVCUR, INCHK, PLY, BRD.
;   Out:      Z: deferred; NZ: search it.
;   Clobbers: everything, IX, IY.
;------------------------------------------------------------------------------
SEEOD:
        IF !FSOD                        ; (FSOD: asked by the search loop)
        ld      a,(INCHK)
        and     61h
        cp      40h
        ret     nz                      ; in check, the table move, or no quiet stage owed
        ENDIF
        ld      hl,(MVCUR)
        inc     l
        inc     l
        ld      a,(hl)
        or      a
        ret     nz                      ; e.p., a promotion
        inc     l
        ld      a,(hl)
        cp      40h
        jr      c,.no                   ; not a capture's order score (40h + 8 x victim - attacker)
        ld      hl,(MVCUR)
        ld      b,(hl)                  ; B = from
        inc     l
        ld      c,(hl)                  ; C = to
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
        and     7
        add     a,QRK & 0FFh
        ld      e,a
        ld      d,QRK >> 8
        ld      a,(de)
        ld      b,a                     ; B = the attacker's rank
        ld      l,c
        ld      a,(hl)
        and     7
        add     a,QRK & 0FFh
        ld      e,a
        ld      a,(de)                  ; the victim's rank
        cp      b
        jr      nc,.no                  ; worth as much or more: a good capture
        ld      a,c
        call    ATTOPP
        jr      z,.no                   ; undefended
        call    SEEX
        jp      p,.no                   ; the exchange does not lose
        ld      hl,(MVCUR)
        inc     l
        inc     l
        inc     l
        ld      (hl),0                  ; the mark
        ld      a,(PLY)
        add     a,LOW DEFC
        ld      l,a
        ld      h,HIGH DEFC
        inc     (hl)
        xor     a                       ; Z: deferred
        ret
.no:    or      1                       ; NZ
        ret
;------------------------------------------------------------------------------
; DEFAPP - the deferred captures behind the quiet stage (FSEEO)
;
;   After the quiet stage's generation (MVCUR = its first entry, MVPUT past
;   its last), the node's DEFC[PLY] waiting captures are copied to MVPUT:
;   they are the 0-scored entries below MVCUR, found from MVCUR down (the
;   node's capture-stage entries are the only ones there before its
;   parent's).
;
;   Clobbers: A, BC, DE, HL.
;------------------------------------------------------------------------------
DEFAPP: ld      a,(PLY)
        add     a,LOW DEFC
        ld      l,a
        ld      h,HIGH DEFC
        ld      a,(hl)
        or      a
        ret     z
        ld      c,a                     ; C = how many
        ld      hl,(MVCUR)
        ld      de,(MVPUT)
.a1:    dec     hl
        ld      a,(hl)                  ; an entry's order score (HL = its last byte)
        dec     hl
        dec     hl
        dec     hl                      ; HL = the entry
        or      a
        jr      nz,.a1
        push    hl
        push    bc
        ldi
        ldi
        ldi
        ldi
        pop     bc                      ; (LDI counts BC down)
        pop     hl
        dec     c
        jr      nz,.a1
        ld      (MVPUT),de
        ret
        ENDIF
        IF FQS
;------------------------------------------------------------------------------
; QSPRN - prune a quiescence capture before it is made
;
; A capture is not searched (SRNEXT) when
;  (1) delta: ALPHA >= the node's stand pat + the victim's value + 200, or
;  (2) the capturing piece is worth more than the victim, the victim's square
;      is defended, and (FSEE) the static exchange is negative (see.asm).
; Never in check, never a promotion; e.p. takes a pawn. The 16-bit sum wraps
; and the compare is unsigned on the biased scores, as in CalcSim Chess C64. CalcSim Chess C64
; kept rule (1) and (2) after its self-play tests; without FSEE rule (2) prunes
; on the defence alone.
;
;   In:       MVCUR, PLY, QSEV, ALPHA, INCHK.
;   Out:      continues at SRQMK (search it) or SRNEXT (pruned).
;   Clobbers: AF, BC, DE, HL, IX, IY.
;   Cycles:   254 T-states per search node on the Z80, 93 cycles on the R800
;             (SEE's own cost is in see.asm).
;------------------------------------------------------------------------------
QSPRN:  ld      a,(INCHK)
        rra
        IF FEVF
        jp      c,QSEVF                 ; in check: every move (FEVF: but one that cannot be legal)
        ELSE
        jp      c,SRQMK                  ; in check: every move
        ENDIF
        ld      hl,(MVCUR)
        inc     l                       ; (4-byte aligned entry: one page)
        ld      b,(hl)                  ; B = to
        inc     l
        ld      a,(hl)                  ; the flag
        or      a
        ld      d,1                     ; e.p.: the victim is a pawn
        jp      m,.qp1
        and     7
        IF FTUN
        jr      nz,SRQMK                 ; a promotion: searched
        ELSE
        jp      nz,SRQMK                 ; a promotion: searched
        ENDIF
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
        and     7
        ld      d,a                     ; D = the victim's type
.qp1:   ld      a,(PLY)                 ; (1) delta
        add     a,a
        add     a,QSEV & 0FFh
        ld      l,a
        ld      h,QSEV >> 8
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a                     ; HL = the stand pat
        ld      a,d
        add     a,a
        add     a,VQT & 0FFh
        ld      c,a
        ld      b,VQT >> 8
        ld      a,(bc)
        add     a,l
        ld      l,a
        inc     c
        ld      a,(bc)
        adc     a,h
        ld      h,a                     ; HL = stand pat + value + 200 (mod 2^16)
        ld      bc,(ALPHA)
        ld      a,c
        sub     l
        ld      a,b
        sbc     a,h
        IF FQDC
        JRF      c,.qp2
        ld      a,d                     ; FQDC: pruned, and so is the rest of the list when the victim is a pawn or a
        cp      3                       ; knight: the list is picked by falling victims, ALPHA only rises, and
        jp      c,SREND                 ; every promotion (60h and more) came before (a knight's captures: 4Fh at most)
        jp      SRNEXT
.qp2:
        ELSE
        jp      nc,SRNEXT               ; ALPHA >= the sum: pruned
        ENDIF
        ld      hl,(MVCUR)              ; (2) the attacker's and the victim's rank
        ld      l,(hl)
        ld      h,BRDH
        ld      a,(hl)
        and     7
        add     a,QRK & 0FFh
        ld      l,a
        ld      h,QRK >> 8
        ld      e,(hl)                  ; E = the attacker's rank
        ld      a,d
        add     a,QRK & 0FFh
        ld      l,a
        ld      a,(hl)
        cp      e
        IF FKPM
        jp      nc,QSKG                 ; the victim is worth as much or more: searched (a king: if he may)
        ELSE
        jp      nc,SRQMK                 ; the victim is worth as much or more: searched
        ENDIF
        ld      hl,(MVCUR)
        inc     l
        ld      a,(hl)                  ; A = to
        call    ATTOPP
        IF FSEE
        IF FTUN
        jr      z,SRQMK                 ; (FSEE) not defended: searched
        ELSE
        jp      z,SRQMK                 ; (FSEE) not defended: searched
        ENDIF
        call    SEEX                    ; the exchange loses material: pruned
        jp      m,SRNEXT
        ELSE
        jp      nz,SRNEXT               ; defended: pruned
        ENDIF
        IF !FTUN                        ; (it follows at once)
        jp      SRQMK
        ENDIF
        ENDIF
        IF FQS
        IF FLMR
;------------------------------------------------------------------------------
; SRQMK - a quiescence move (DEPTH 0) made and searched
;
; SRMK and SRCALL less what cannot apply at DEPTH 0: LMR needs DEPTH >= 2 (and
; LMRNO is 0 in a quiescence node: a re-search starts and ends in its own
; node), DEPTH stays 0 for the child, and the re-search test after the child
; reads LMRP, which nothing here sets (a node writes LMRP[PLY] before each
; child it may reduce and reads it only after that child). The tree is the
; same move for move. Added on 11 Dec 2026 with the stand pat stored only
; after the beta test: the depth-3 bench went from 11,293 to 11,207 T-states
; per node (-0.8 %).
;------------------------------------------------------------------------------
SRQMK:
        IF FUST
        UPUSH
        ENDIF
        ld      a,(INCHK)               ; an evasion node (bit 4) needs the
        bit     4,a                     ; key: its moves need not reset HMC
        ld      hl,(MVCUR)
        jr      nz,.qm1
        call    MAKEQ
        JRF      .qm2
        IF FEVK
.qm1:   call    MAKE1
        ELSE
.qm1:   call    MAKE
        ENDIF
.qm2:
        IF FUST
        ld      hl,(MCAP)
        push    hl
        ENDIF
        IF FKPM
        call    ILLEGS
        ELSE
        call    ILLEG
        ENDIF
        jp      nz,SRSKIP
        ld      hl,LEGAL
        inc     (hl)
        ld      hl,(ALPHA)              ; save the node; the child's window
        push    hl                      ; (-beta, -alpha) from the words just
        NEGM                            ; saved, PLY + 1 from the saved word
        ex      de,hl                   ; (as CHILD's)
        ld      hl,(BETA)
        push    hl
        NEGM
        ld      (ALPHA),hl
        ld      (BETA),de
        ld      hl,(DEPTH)              ; DEPTH (0), LEGAL
        push    hl
        ld      hl,(INCHK)              ; INCHK, PLY
        push    hl
        inc     h
        ld      a,h
        ld      (PLY),a
        ld      hl,(MVCUR)
        push    hl
        ld      hl,(MVHI)
        push    hl
        call    SEARCH
SRQRET:                                 ; (FQSC: a quiescence parent, see QS)
        NEGM
        ex      de,hl                   ; DE = the move's score
        pop     hl
        ld      (MVHI),hl
        ld      (MVPUT),hl
        pop     hl
        ld      (MVCUR),hl
        pop     hl
        ld      (INCHK),hl
        pop     hl
        ld      (DEPTH),hl
        pop     hl
        ld      (BETA),hl
        pop     hl
        ld      (ALPHA),hl
        jp      SRAFT
        ENDIF
        ENDIF
        IF !(FQS && FLMR)
SRQMK   EQU SRMK
        ENDIF
        IF FLMR
;------------------------------------------------------------------------------
; MVREST (FLMR) - MAKE's cells of the quiet move at MVCUR, again
;
; The child's tree overwrote them, and the re-searched child's CHKQ reads
; them: no capture, no flag, the mover on 'to'. MCAP and MCSL came back with
; the child's last UNMAKE record and are set too (the move is quiet: MCAP 0).
; Clobbers AF, BC, HL.
;------------------------------------------------------------------------------
        IF !FGAP || (FRIN && MACH != 2)
MVREST: MVRESTB
        ENDIF
        ENDIF
        IF FPMK
        PMKLB
        ENDIF
        IF FSEEF && MACH != 2
        SEEXB
        ENDIF
        IF FKPM
; ILLEGS: ILLEG for the search, where EVF has tested the king's moves but for castling.
        IF FEVL
        IF FCKR && MACH = 2
        CKSTB                           ; (EVFT in ovl.asm, ELAPS from genc.asm's gap)
ELAPS:  ELAPSB
        ELSE
        EVFTB
        ENDIF
        ELSE
ILLEGS:
        ld      a,ixh
        and     7
        cp      3
        jp      nz,ILNK
        ld      a,ixl
        or      a
        ret     z                       ; (A = 0)
ILKG:   ld      a,(STM)
        ld      (ATBY),a
        xor     8
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      a,(hl)
        jp      ATTKD
        ENDIF
        ENDIF
SRCUT:  call    KILUPD                  ; beta cut-off
        IF FTT
        ld      hl,(MVCUR)              ; FTT: a lower bound with the cut move
        ld      a,(hl)
        ld      (TTMF),a
        inc     l
        ld      a,(hl)
        ld      (TTMT),a
        ld      hl,(BETA)
        ld      a,2
        call    TTSTO
        ENDIF
        ld      hl,(BETA)
        ret
SRSKIP: ld      hl,(MVCUR)
        call    UNMAKE
        IF FNXF
        jp      SRNEXT
        ELSE
        IF FCEL2
SRNEXT: ld      hl,0                    ; (MVCUR stands here) NEXTMV inline
        ELSE
SRNEXT: ld      hl,(MVCUR)              ; NEXTMV inline
        ENDIF
        IF FPKX
        inc     l                       ; (an entry lies within a page)
        inc     l
        inc     l
        inc     hl
        ld      (MVCUR),hl
        jp      SRLP1
        ELSE
        ld      de,4
        add     hl,de
        ld      (MVCUR),hl
        jp      SRLOOP
        ENDIF
        ENDIF
        IF FFUT
; FUTR: MVCUR is a plain move that the futility prunes. PICK took the best score, so all behind it score below a capture, and the test asks the node, not the
; move: nothing but a promotion is searched any more (an en passant capture never stands here). Without one the list has ended; else on as before, move by move.
FUTR:   ld      hl,(MVCUR)
        ld      de,(MVHI)
        IF FQCK
        ld      a,(DEPTH)
        dec     a
        jp      z,FCHK                  ; the last ply: is one of them a check?
        ENDIF
.next:  inc     l                       ; (an entry lies within a page)
        inc     l
        ld      a,(hl)
        and     87h
        jp      nz,SRNEXT
        inc     l
        inc     hl
        ld      a,l
        cp      e
        JRF      nz,.next
        ld      a,h
        cp      d
        jr      nz,.next                ; (on into SREND)
        ENDIF
SREND:
        IF FSTG
;  FSTG: the capture stage is used up. The quiet stage, if owed, unless
;  depth-1 futility would prune every quiet move (a legal move searched, ALPHA
;  >= FUTV, and no own pawn on the 7th rank: under-promotions are never
;  pruned). The quiet moves are generated above the tried ones: GENQ,
;  which stores what the full generator stores with ADDMV dropping the
;  capture stage's moves (QSTG: still set, for GEN's routines GENQ calls).
        IF FTT
        ld      a,(INCHK)               ; FTT: after the TT stage, the capture stage
        bit     5,a                     ; (without the table move)
        JRF      z,.c5
        and     41h
        ld      (INCHK),a
        ld      hl,(MVPUT)
        ld      (MVCUR),hl
        call    GENC
        ld      hl,(MVPUT)
        ld      (MVHI),hl
        call    TTDROP
        jp      SRLOOP
.c5:
        ENDIF
        ld      a,(INCHK)
        bit     6,a
        JRF      z,.se0
        and     1
        ld      (INCHK),a               ; (PICK's bit 7 cleared: a fresh list)
        IF FQCK < 2 || FFUT
        IF FTUN
        rra
        jr      c,.sq                   ; in check
        ld      a,(DEPTH)
        IF FQCK = 2
        cp      2                       ; (FQCK: at DEPTH 1 they are generated, to be asked for a check)
        jr      nz,.sq
        ELSE
        cp      3
        jr      nc,.sq
        ENDIF
        ELSE
        ld      a,(DEPTH)
        IF FTUN
        dec     a
        ELSE
        cp      1
        ENDIF
        jr      nz,.sq
        ld      a,(FUTON)
        or      a
        jr      z,.sq
        ENDIF
        ld      a,(LEGAL)
        or      a
        jr      z,.sq
        IF FTUN
        call    FUTX
        ELSE
        ld      hl,(ALPHA)
        ld      de,(FUTV)
        or      a
        sbc     hl,de
        ENDIF
        jr      c,.sq                   ; ALPHA < FUTV: the quiet moves can matter
        ld      a,(STM)                 ; an own pawn on the 7th rank?
        ld      l,60h
        or      a
        jr      z,.p7
        ld      l,10h
.p7:    or      1
        ld      h,BRDH
        ld      b,8
.p7l:   cp      (hl)
        jr      z,.sq
        inc     l
        djnz    .p7l
;  FQSC: here CalcSim Chess C64 (QSCMODE 2, QSCFUT 1) generates the quiet stage
;  anyway, keeping only the double steps that give check plus its quiet moves
;  unfiltered, then prunes every one of them at once (DEPTH 1, FUTON, ALPHA >=
;  FUTV, order scores below 40h, no flag in 87h): no node and no cell of the
;  search changes. It is not generated here; that it changes nothing was
;  checked on the 6510 engine itself (its diagnostic QSCFUT 0 against 1: move,
;  score and nodes of every position at depths 3 and 4 and of the mate set).
;  With FHIST one trace is left: GEN's last piece leaves its history row in
;  CalcSim Chess C64's operand (HCUR), which a later GENC queening push reads (PQSC):
;  HLAST sets it.
        IF FQSC && FHIST
        call    HLAST
        ENDIF
        jr      .se0                    ; every quiet move futile: none generated
        ENDIF
.sq:    call    SETKIL                  ; (children overwrote KIL1/KIL2)
        ld      a,1
        ld      (QSTG),a
        ld      hl,(MVPUT)
        ld      (MVCUR),hl
        IF FGENQ
        call    GENQ
        ELSE
        call    GEN
        ENDIF
        IF FSEEO
        call    DEFAPP                  ; FSEEO: the deferred captures after the quiet moves
        ENDIF
        ld      hl,(MVPUT)
        ld      (MVHI),hl
        xor     a
        ld      (QSTG),a
        IF FTT
        call    TTDROP
        ENDIF
        jp      SRLOOP
.se0:
        ENDIF
        ld      a,(DEPTH)
        or      a
        IF FQSC
        jr      nz,.se4                 ; FQSC: a quiescence node returns ALPHA, but
        ld      a,(INCHK)               ; the evasion node (bit 4) without a legal
        and     10h                     ; move is mated (the 6510's SREND: QSPL =
        JRF      z,SRRET                 ; QSEVP, in check, LEGAL 0)
        ld      a,(LEGAL)
        or      a
        jr      nz,SRRET
        jr      SRMT
.se4:
        ELSE
        jr      z,SRRET
        ENDIF
        ld      a,(LEGAL)
        or      a
        IF FTT
        jr      z,.se1
        ld      a,(PLY)                 ; FTT: exact with the move that raised
        ld      l,a                     ; alpha, else an upper bound
        ld      h,TTPLYH
        ld      a,(hl)
        ld      (TTMF),a
        ld      b,a
        ld      a,l
        add     a,40h
        ld      l,a
        ld      a,(hl)
        ld      (TTMT),a
        ld      a,b
        inc     a
        ld      a,3
        jr      nz,.se2
        ld      a,1
.se2:   ld      hl,(ALPHA)
        IF TTBNDFIX = 0
        ld      a,h                     ; (LEO I-III's defect, for the reference builds: CalcSim Chess C64's "+mvw RV, ALPHA"
        ENDIF                           ; leaves ALPHA's high byte in A as TTSTO's bound; see tt.asm)
        call    TTSTO
        jr      SRRET
.se1:
        ELSE
        jr      nz,SRRET
        ENDIF
SRMT:   ld      a,(INCHK)
        and     1
        ld      hl,8000h                ; stalemate: draw
        ret     z
        ld      a,(PLY)                 ; mated: a shorter mate scores lower
        ld      e,a
        ld      d,0
        ld      hl,MATEL
        add     hl,de
        ret
SRRET:  ld      hl,(ALPHA)
        ret

        IF FQSC && FHIST
;------------------------------------------------------------------------------
; HLAST (FQSC + FHIST) - HCUR = the history row of the side to move's last
; live slot, the row CalcSim Chess C64's full GEN leaves in its operand (see SREND).
; Slot 0/16 is the king: the scan stops there at the latest. Clobbers AF, E, HL.
;------------------------------------------------------------------------------
        IF !FGAP
HLAST:  HLASTB
        ENDIF
        ENDIF

        IF FPKU
        MACRO   PKENT                   ; (FPKU) PICK's test of the next entry (HL + DE: its score byte)
        add     hl,de
        ld      a,(hl)
        cp      c
        jr      c,1F                    ; not strictly better: the first maximum wins
        inc     a
        ld      c,a
        ld      (PKBEST),hl
1:
        ENDM
        ENDIF
;------------------------------------------------------------------------------
; PICK - selection: the best-scored move left is swapped to MVCUR
;
; Once only 0-scored moves are left, INCHK bit 7 ends the scanning: the rest
; are taken in generation order. C holds best + 1, so one compare and one
; branch decide "strictly better" (order scores are at most D7h, so best + 1
; does not wrap); the scan steps by ADD HL,DE and keeps the best entry in
; PKBEST, written only on an improvement; the swap is unrolled. Move entries
; are 4-byte aligned, so the bytes of one entry share a page (INC L, INC E).
; This form (10 Dec 2026) took the depth-3 bench from 11,165 to 10,988
; T-states per node. Selection, not sorting: most nodes cut off after the
; first or second move, so a full sort would be wasted work.
;
;   In:       MVCUR, MVHI, INCHK bit 7.
;   Out:      Z if no move is left; else the best entry at MVCUR.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   639 T-states per search node on the Z80, 213 cycles on the R800.
;------------------------------------------------------------------------------
        IF FPKX
        IF MACH != 2                    ; (the 128K: in OVLU, ovl.asm)
        PICKR
        ENDIF
        ELSE
PICK:   ld      de,(MVHI)               ; (ATEND inline) HL = MVCUR, DE = MVHI
        ld      hl,(MVCUR)
        ld      a,l
        cp      e
        jr      nz,.pk0
        ld      a,h
        cp      d
        ret     z
.pk0:
        ld      a,(INCHK)
        or      a
        jp      m,PKNZ
        ld      a,e                     ; B = entries left = (MVHI - MVCUR) / 4
        sub     l                       ; (a node has fewer than 256)
        ld      b,a
        ld      a,d
        sbc     a,h
        rra
        rr      b
        rra
        rr      b
        inc     l
        inc     l
        inc     l                       ; HL: the score byte of the first entry
        ld      (PKBEST),hl
        ld      a,(hl)
        inc     a
        ld      c,a                     ; C = best score so far + 1
        dec     b
        jr      z,.done
        ld      de,4
        IF FPKU
; (FPKU) The scan two entries a round: the count halved, an odd entry first; one DJNZ for two entries.
        srl     b
        jr      nc,.scan
        PKENT
        inc     b
        dec     b
        jr      z,.done
.scan:  PKENT
        PKENT
        djnz    .scan
        ELSE
.scan:  add     hl,de
        ld      a,(hl)
        cp      c
        jr      c,.next                 ; not strictly better: the first maximum wins
        inc     a
        ld      c,a
        ld      (PKBEST),hl
.next:  djnz    .scan
        ENDIF
.done:  dec     c
        jr      nz,.swap
        ld      a,(INCHK)               ; only 0-scored moves left: stop scanning
        or      80h
        ld      (INCHK),a
.swap:  ld      de,(PKBEST)
        dec     e
        dec     e
        dec     e                       ; DE = the best entry
        ld      hl,(MVCUR)
        ld      a,l
        cp      e
        jr      nz,.sw1
        ld      a,h
        cp      d
        jr      z,PKNZ
.sw1:   REPT    3                       ; swap the two 4-byte entries
        ld      a,(de)
        ld      b,(hl)
        ld      (hl),a
        ld      a,b
        ld      (de),a
        inc     l
        inc     e
        ENDR
        ld      a,(de)
        ld      b,(hl)
        ld      (hl),a
        ld      a,b
        ld      (de),a
PKNZ:   ld      a,1
        or      a
        ret
        ENDIF

;------------------------------------------------------------------------------
; SETKIL / KILPTR / KILUPD - the killer moves
;
; Two quiet moves per ply that caused a cut-off [1], read into KIL1/KIL2 at
; the node's start (ADDMV and ADDQ score them 38h and 37h). KILUPD stores the
; cut move (from its entry: UNMAKE does not restore MAKE's cells) and, with
; FHIST, raises its history counter.
;
; [1] S. G. Akl and M. M. Newborn, "The Principal Continuation and the Killer
;     Heuristic", Proceedings of the ACM Annual Conference, 1977, 466-473.
;------------------------------------------------------------------------------
SETKIL: call    KILPTR
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (KIL1),de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (KIL2),de
        ret
; KILPTR: HL = this ply's killer slots, KILLS + 4 x PLY (two moves of two
; bytes).
KILPTR: ld      a,(PLY)
        add     a,a
        add     a,a
        ld      l,a
        ld      h,KILLS >> 8            ; one page: PLY x 4 < 256
        ret
KILUPD: ld      a,(MCAP)                ; (restored by UNMAKE's record)
        or      a
        ret     nz
        ld      hl,(MVCUR)              ; the move: from its entry
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        ld      a,(hl)
        and     87h
        ret     nz
        IF FHIST
;  FHIST: HIST[the mover][to] += SQT[min(DEPTH, 8)], at most 36h (below the
;  killers' 37h/38h); the mover is back on 'from' (UNMAKE). The history
;  heuristic is J. Schaeffer's, "The History Heuristic", ICCA Journal 6(3),
;  1983.
        ld      h,BRDH
        ld      l,c
        ld      a,(hl)                  ; the mover's code
        add     a,a
        add     a,LOW HCT
        ld      l,a
        ld      h,HIGH HCT
        ld      a,(hl)
        or      b
        ld      e,a
        inc     l
        ld      d,(hl)                  ; DE = its HIST byte
        ld      a,(DEPTH)
        cp      8
        jr      c,.kh1
        ld      a,8
.kh1:   add     a,LOW SQT
        ld      l,a
        ld      h,HIGH SQT
        ld      a,(de)
        add     a,(hl)
        cp      37h
        jr      c,.kh2
        ld      a,36h
.kh2:   ld      (de),a
        ENDIF
        call    KILPTR
        ld      a,c
        cp      (hl)
        jr      nz,.ku1
        inc     hl
        ld      a,b
        cp      (hl)
        ret     z                       ; already killer 1
        dec     hl
.ku1:   ld      e,(hl)                  ; killer 1 becomes killer 2
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        dec     hl
        dec     hl
        dec     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        ret

;------------------------------------------------------------------------------
; NODEC - count a node; every 64 nodes (FPOLL: every 32) compare the clock with
; the limit and the node budget. ELAPS - HL = ticks since TSTART (read with interrupts off:
; the program's interrupt writes TIMER).
;   Clobbers: AF, DE, HL.
;------------------------------------------------------------------------------
        IF FNDI
NODEC:  ld      hl,NODES
        inc     (hl)
        ld      a,(hl)
        and     NDMASK
        ret     nz
.nc:    ld      a,(hl)                  ; (from SEARCH too)
        or      a
        jr      nz,.nc1
        inc     hl
        inc     (hl)
        jr      nz,.nc1
        inc     hl
        inc     (hl)
        jr      nz,.nc1
        inc     hl
        inc     (hl)
.nc1:   ld      hl,(NBUDG)              ; the API's node budget (0: none)
        ld      a,h
        or      l
        call    nz,NBCHK
        call    ELAPS
        ex      de,hl
        ld      hl,(TLIMIT)
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        ret     c
        jp      ENG_ABORT
        ELSE
NODEC:  ld      hl,NODES
        inc     (hl)
        ld      a,(hl)
        jr      nz,.nc0
        inc     hl
        inc     (hl)
        jr      nz,.nc1
        inc     hl
        inc     (hl)
        jr      nz,.nc1
        inc     hl
        inc     (hl)
        jr      .nc1
        IF FPOLL
.nc0:   and     1Fh
        ELSE
.nc0:   and     3Fh
        ENDIF
        ret     nz
.nc1:   ld      hl,(NBUDG)              ; the API's node budget (0: none)
        ld      a,h
        or      l
        call    nz,NBCHK
        call    ELAPS
        ex      de,hl
        ld      hl,(TLIMIT)
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        ret     c
        ld      a,1
        ld      (ABORT),a
        ret
        ENDIF
; ELAPS: HL = the frames since TSTART (TIMER read with interrupts off, so both
; bytes belong together).
        IF !FNDI                        ; (FNDI: in genc.asm's gap)
ELAPS:  di
        ld      hl,(TIMER)
        ei
        ld      de,(TSTART)
        or      a
        sbc     hl,de
        ret
        ENDIF

;------------------------------------------------------------------------------
; THINK - choose a move
;
; The legal root moves; an only move is played at once; the book; then
; iterative deepening 1, 2, 3 ... until the move's time (MODE ticks) runs out
; or a mate is proven. Each iteration starts with the best move of the one
; before (RFRONT). An iteration cut short keeps the best move found in it so
; far (IDAB).
;
;   In:       the position, MODE, NBUDG.
;   Out:      RBEST (from, to, flag), RSC, RDEP, RKIND (0 search, 1 book,
;             2 only move, 3 (FNLM) no legal move).
;   Clobbers: AF, BC, DE, HL, IX, IY, AF', BC', DE', HL'.
;------------------------------------------------------------------------------
; THKSETB: THINK's set-up up to the one-move test, as a macro, so that FCOLD
; can assemble it in cold.asm (THKS) instead of here.
        MACRO   THKSETB
        IF FNUM = 1
        call    NUMTM
        ENDIF
        IF FTT
        ld      hl,TTGEN                ; FTT: a new search generation (the age)
        inc     (hl)
        ENDIF
        IF FHIST
        call    HHALF                   ; FHIST: old cut-offs fade (as CalcSim Chess C64's THINK)
        ENDIF
        ld      hl,0
        ld      (NODES),hl
        ld      (NODES+2),hl
        xor     a
        IF !(FNDI && (MACH = 1 || MACH = 2))
        ld      (ABORT),a
        ENDIF
        ld      (RKIND),a
        ld      (RDEP),a
        ld      (RLAST),a
        di
        IF FNDI && (MACH = 1 || MACH = 2)
        ld      (ABORT),a               ; ABORT, SRMSK and SRABT together: a stop before is lost whole, one after is kept whole
        ld      a,NDMASK
        ld      (SRMSK),a
        IF FABR
        ld      a,7Dh                   ; LD A,L
        ld      (SRABT),a
        ENDIF
        ENDIF
        ld      hl,(TIMER)
        ei
        ld      (TSTART),hl
        ld      hl,(MODE)
        IF FPLY1
        inc     h                       ; 256 ticks more until the first iteration has ended: a search cut shorter gives stalemates away.
        ENDIF                           ; (Not without end: with many queens the first iteration alone can take minutes.)
        ld      (TLIMIT),hl
        IF FRTF
        call    RTSET                   ; FRTF: SETEND, then the tables for the root's pawn files
        ELSE
        IF FRTB
        call    RTBSET                  ; FRTB: SETEND, then the tables for the root's pawns and kings
        ELSE
        call    SETEND
        ENDIF
        ENDIF
        IF FPP
        xor     a
        IF FPST
        ld      (PPLV),a                ; (FPST) the path's stack of kept terms: its first level, stale
        ld      hl,PPS
        ld      (PPSP),hl
        ld      (hl),a
        ELSE
        ld      (PPOK),a                ; FPP: no term kept from before this search
        ENDIF
        ENDIF
        IF FPBB
        call    PBSET                   ; (FPBB) in the end game the pawns' placement, built from the board
        ENDIF
        IF FKPK
        call    KPKSET                  ; FKPK: KPKON for a K+P v K root
        ENDIF
        ld      hl,KILLS                ; no killers yet
        ld      de,KILLS+1
        ld      bc,255
        ld      (hl),0FFh
        ldir
        call    GENLEG
        IF FAVD
        call    AVOID                   ; FAVD: the listed moves of this position out
        ENDIF
        ld      hl,(MVHI)
        ld      (RMHI),hl
        ld      hl,MVSTK
        ld      (RMLO),hl
        call    RSORT
        ld      hl,MVSTK
        call    SETBST
        ld      hl,MVSTK+4
        ex      de,hl
        ld      hl,(RMHI)
        or      a
        sbc     hl,de
        ENDM
THINK:
        IF FCOLD
        IF FNDI && !(MACH = 1 || MACH = 2)
;  A stop from the frame interrupt must not come between these stores and THKS's 'ld (ABORT),a': it would leave its RET at
;  SRABT with ABORT clear again, and the search would drop every child's score. HHALF lies between them, half a frame on an
;  MSX2. Interrupts stay off until THKS reads TIMER and enables them; a stop held back there counts as one after the start.
;  (The ZX Spectrum's interrupt is a pulse, lost and not held back when it falls into a DI: there THKS does it, THKSETB.)
        di
        ld      a,NDMASK                ; (before THKS clears ABORT)
        ld      (SRMSK),a
        IF FABR
        ld      a,7Dh                   ; LD A,L
        ld      (SRABT),a
        ENDIF
        ENDIF
        call    THKS                    ; NZ: THINK ends (one legal move, or a book move)
        ret     nz
        ELSE
        THKSETB
        jr      nz,.tk1
        ld      a,2                     ; only one move
        ld      (RKIND),a
        ret
.tk1:   call    BOOK
        ret     nz
        ENDIF
        IF FNET = 2
        call    NSTART
        ENDIF
        ld      a,1
        ld      (CDEP),a
ID1:
        IF FPVS = 3
        IF !FTUN || MACH != 2           ; (A = CDEP on both ways here; the 48K's tested files load it again)
        ld      a,(CDEP)
        ENDIF
ID1F:   ld      b,a                     ; FPVS: entered with A = 0 after a fail low: this iteration without the aspiration window
        ENDIF
        ld      hl,LOWB
        ld      (RALPHA),hl
        IF FASP
;  FASP: from depth ASPD the iteration starts in the window RSC -+ ASPW (RSC:
;  the last complete iteration). A root move at or above RBETA (a fail high)
;  is searched again at once with the bound open; when no root move passes the
;  lower edge (a fail low) the iteration runs again with the full window.
;  16-bit wrap-around arithmetic on the biased scores, as CalcSim Chess C64.
        ld      hl,HIGHB                ; RBETA open
        ld      (RBETA),hl
        xor     a
        ld      (RASPF),a
        IF FPVS = 3
        ld      a,b
        ELSE
        ld      (RASPR),a
        ld      a,(CDEP)
        ENDIF
        cp      ASPD
        jr      c,ID1A
        ld      hl,(RSC)
.swa1:  ld      de,-ASPW
        add     hl,de
        ld      (RALPHA),hl             ; RSC - ASPW
.swa2:  ld      de,2 * ASPW
        add     hl,de
        ld      (RBETA),hl              ; RSC + ASPW
        ld      a,1
        ld      (RASPF),a
ID1A:
        ENDIF
        ld      hl,(RMLO)
        IF FPVS = 3
        ld      a,1                     ; FPVS: the first move with the whole window, the others ask first whether they beat it
        ld      (RWIDE),a
        ENDIF
        ld      (RIDX),hl
        ld      (RBI),hl
ID2:
        IF FUST
        xor     a                       ; FUST: MAKE stores the root's key at ply 0
        ld      (PLY),a
        IF FZKP
        call    ZKPUT
        ENDIF
        UPUSH                           ; (the root's make and unmake are balanced too)
        ENDIF
        ld      hl,(RIDX)
        call    MAKE
        IF FUST
        ld      hl,(MCAP)
        push    hl
        ENDIF
        IF FASP
        ld      hl,(RBETA)              ; FASP: ALPHA = -RBETA
        IF FPVS = 3
        ld      a,(RWIDE)
        or      a
        jr      nz,.rn
        ld      hl,(RALPHA)             ; FPVS: not yet known to beat RALPHA: -(RALPHA + 1)
        inc     hl
.rn:
        ENDIF
        call    NEGHL
        ELSE
        ld      hl,LOWB
        ENDIF
        ld      (ALPHA),hl
        ld      hl,(RALPHA)
        call    NEGHL
        ld      (BETA),hl
        ld      a,(CDEP)
        dec     a
        ld      (DEPTH),a
        ld      a,1
        ld      (PLY),a
        ld      hl,(RMHI)
        ld      (MVPUT),hl
        IF FPVS = 3 && (MACH = 1 || MACH = 2)      ; (the MSX's and the T100's tested files have the two apart without it)
        nop                             ; (keeps IDRET's low byte apart from SRCRET's and SRQRET's: QS tells the callers by it)
        ENDIF
        call    SEARCH
IDRET:                                  ; (FQSC: the root, see QS)
        call    NEGHL
        IF FUST
        ex      de,hl
        exx                             ; (the score in DE', as at SRAFT)
        ld      hl,(RIDX)
        call    UNMAKE
        IF FZKP
        xor     a                       ; (PLY is still the child's here)
        call    ZKGET + 3               ; FZKP: the root's key
        ENDIF
        exx
        ELSE
        push    hl
        ld      hl,(RIDX)
        call    UNMAKE
        pop     de
        ENDIF
        ld      a,(ABORT)
        or      a
        jp      nz,IDAB
        ld      hl,(RALPHA)
        ld      a,l
        sub     e
        ld      a,h
        sbc     a,d
        jr      nc,.id3
        IF FPVS = 3
        ld      hl,RWIDE
        ld      a,(hl)
        ld      (hl),1
        or      a
        IF FTUN
        jr      z,ID2                   ; above RALPHA in the window of 1: again with the whole one
        ELSE
        jp      z,ID2                   ; above RALPHA in the window of 1: again with the whole one
        ENDIF
        ld      hl,(RIDX)               ; a new best root move
        ld      (RBI),hl
        xor     a                       ; FASP: the lower edge passed: no fail low any more
        ld      (RASPF),a
        ex      de,hl
        ld      (RALPHA),hl
        ELSE
        ex      de,hl                   ; a new best root move
        ld      (RALPHA),hl
        ld      hl,(RIDX)
        ld      (RBI),hl
        IF FASP
        ld      a,1                     ; FASP: the lower edge passed
        ld      (RASPR),a
        ld      hl,(RALPHA)
        ENDIF
        ENDIF
        IF FASP
        ld      de,(RBETA)              ; v >= RBETA: a fail high, the same move again with the bound open
        or      a
        sbc     hl,de
        jr      c,.id3
        ld      hl,HIGHB
        ld      (RBETA),hl
        IF FTUN
        jr      ID2
        ELSE
        jp      ID2
        ENDIF
        ENDIF
.id3:
        IF FPVS = 3
        xor     a
        ld      (RWIDE),a
        ENDIF
        ld      hl,(RIDX)
        ld      de,4
        add     hl,de
        ld      (RIDX),hl
        ex      de,hl
        ld      hl,(RMHI)
        or      a
        sbc     hl,de
        IF FUST || FPVS
        jp      nz,ID2
        ELSE
        jr      nz,ID2
        ENDIF
        IF FASP
        ld      a,(RASPF)               ; FASP: a fail low (no move above the lower
        or      a                       ; edge): the iteration again, full window
        jr      z,.id4
        IF FPVS = 3
        xor     a
        jp      ID1F
        ELSE
        ld      a,(RASPR)
        or      a
        jr      nz,.id4
        ld      hl,LOWB
        ld      (RALPHA),hl
        ld      hl,HIGHB
        ld      (RBETA),hl
        xor     a
        ld      (RASPF),a
        jp      ID1A
        ENDIF
.id4:
        ENDIF
        call    RFRONT                  ; the best first next time
        ld      hl,(RMLO)
        call    SETBST
        IF FPLY1
        ld      hl,(MODE)               ; from here on the move's own limit
        ld      (TLIMIT),hl
        ENDIF
        ld      hl,(RALPHA)
        ld      (RSC),hl
        ld      a,(CDEP)
        ld      (RDEP),a
        call    APIIT                   ; (the API: result block, PV, callback)
        ld      de,MATING               ; a mate found: stop
        or      a
        sbc     hl,de
        ret     nc
        ld      hl,(RSC)
        ld      de,MATED
        or      a
        sbc     hl,de
        ret     c
        IF FSOFT
;  FSOFT: the soft stop between iterations, the engine's half of CalcSim Chess C64 LEO V's
;  average-time manager (FAVG's THAVG: +36.0 Elo [+21.2, +51.0] in 1,606 games; adopted;
;  kept in V.1 with FAVGCAP's bounded debt: +12.2 [+4.3, +20.2] in 3,780 games; adopted). The UI keeps the bank of
;  saved time and passes two limits: the hard one in MODE (the clock's
;  TLIMIT, which aborts an iteration) and the soft one in ASOFT. A finished
;  iteration whose best move is the previous one's and whose score fell by no
;  more than 30 centipawns is "stable": the search stops once half the soft
;  limit is gone, otherwise once all of it is. The reasoning is the usual one
;  for iterative deepening on a slow machine: a deeper iteration costs about
;  three times the last, so when the answer has settled, starting another
;  that cannot finish only burns the bank.
;  Only with ENG_THINK flag bit 2 (ATHFL); the harness's THINK never sets it,
;  so the fixed-depth gates do not see this code.
        ld      a,(ATHFL)
        and     4
        jr      z,.sf9
        IF FSHR
        ld      hl,(APREV)              ; FSHR: the share goes by how long the best move has stood: once SHB, longer SHC 64ths of the limit
        ld      de,(RBEST)
        or      a
        sbc     hl,de
        jr      nz,.new
.shn:   ld      a,SHB
        ld      hl,.shn + 1
        ld      (hl),SHC                ; for the next depth
        ld      hl,(RSC)
        ld      de,30
        add     hl,de
        ld      de,(APSC)
        or      a
        sbc     hl,de                   ; CY: the value fell by more than 30: the whole limit
        ld      de,(ASOFT)
        jr      c,.new                  ; ... and the count starts again
        ld      hl,0                    ; HL = DE x A / 64, bit by bit from the lowest
        ld      b,6
.sh1:   rra
        jr      nc,.sh2
        add     hl,de
.sh2:   srl     h
        rr      l
        djnz    .sh1
        jr      .shr
.new:   ld      a,SHB
        ld      (.shn + 1),a
        ld      hl,(ASOFT)
.shr:
        ELSE
        ld      hl,(RSC)                ; stable score: RSC + 30 >= APSC
        ld      de,30                   ; (unsigned on the biased scores,
        add     hl,de                   ; the carry dropped, as the 6510)
        ld      de,(APSC)
        or      a
        sbc     hl,de
        ld      hl,(ASOFT)
        jr      c,.sf1                  ; fell further: the whole soft limit
        ld      de,(APREV)
        ld      a,(RBEST)
        cp      e
        jr      nz,.sf1
        ld      a,(RBEST+1)
        cp      d
        jr      nz,.sf1
        IF FSFD
        ld      a,(ENDG)                ; FSFD: outside the end game a stable move found at depth 4 or less gets the
        add     a,a                     ; whole of it
        ld      a,(CDEP)
        jr      c,.sfh
        cp      5
        jr      c,.sf1
.sfh:
        IF FSFD = 2
        cp      6                       ; and one that holds at depth 6 or more only a quarter
        jr      c,.sfq
        srl     h
        rr      l
.sfq:
        ENDIF
        ENDIF
        srl     h                       ; stable: half of it
        rr      l
.sf1:
        ENDIF
        push    hl                      ; HL = this iteration's limit
        ld      hl,(RBEST)
        ld      (APREV),hl
        ld      hl,(RSC)
        ld      (APSC),hl
        call    ELAPS                   ; HL = ticks used
        pop     de
        or      a
        sbc     hl,de
        ret     nc                      ; used >= limit: stop
.sf9:
        ENDIF
        IF TUSE = 0
        call    ELAPS                   ; half the time used: stop
        add     hl,hl
        ex      de,hl
        ld      hl,(TLIMIT)
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        ret     nc
        ENDIF                           ; (TUSE: the time goes to the next iteration; one cut short
                                        ; keeps the best move found in it so far: IDAB)
        ld      a,(CDEP)
        cp      30
        ret     nc
        inc     a
        ld      (CDEP),a
        jp      ID1
IDAB:   ld      hl,(RBI)                ; time out inside an iteration
        IF FRSTP
        ld      a,(RWIDE)               ; in the window of 1 no move is known to be better, with the whole one the move at RIDX is
        or      a
        jr      z,.old
        ld      hl,(RIDX)
.old:
        ENDIF
        ex      de,hl
        ld      hl,(RMLO)
        or      a
        sbc     hl,de
        ret     z                       ; the first move is the iteration's best
        ex      de,hl
        call    SETBST
        ld      hl,(RALPHA)
        ld      (RSC),hl
        ld      a,1
        ld      (RLAST),a
        ret
; SETBST: the root move at HL (three bytes) to RBEST, the move the program will
; play.
SETBST: ld      de,RBEST
        ldi
        ldi
        ldi
        ret
; RSORT: sort the root moves by their order score once, before the first
; iteration: the root list becomes the current list and the search's own
; selection (PICK, the best remaining entry to the front; NEXTMV) runs through
; it to the end.
        IF !FGAP && !FFUT
RSORT:  RSORTB
        ENDIF
; RFRONT - the move entry at RBI to RMLO, the ones before it one place down (the best move first)
RFRONT: ld      hl,(RBI)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        push    bc
        push    de
        ld      hl,(RBI)
        ld      de,(RMLO)
        or      a
        sbc     hl,de                   ; HL = bytes to move
        jr      z,.rf2
        ld      b,h
        ld      c,l
        ld      hl,(RBI)
        dec     hl
        ld      d,h
        ld      e,l
        inc     de
        inc     de
        inc     de
        inc     de
        lddr
.rf2:   ld      hl,(RMLO)
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        pop     bc
        ld      (hl),c
        inc     hl
        ld      (hl),b
        ret

;------------------------------------------------------------------------------
; BOOK - the opening book (FBOOK: book.asm). Without FBOOK: never (Z).
;------------------------------------------------------------------------------
        IF !FBOOK
BOOK:   xor     a
        ret
        ENDIF

;------------------------------------------------------------------------------
; PERFT - count the leaves of the legal move tree to DEPTH into PCNT (4 bytes)
;
; The standard test of a move generator [1]; the harness checks 24 positions
; (551,654 leaves) on the Z80 and the R800 after every change.
;   In:       MVPUT (the move stack), killers cleared (NOKILL), DEPTH.
;
; [1] Chess Programming Wiki, "Perft Results",
;     https://www.chessprogramming.org/Perft_Results
;------------------------------------------------------------------------------
        MACRO   PERFTB                 ; (PERFT's body: assembled here, or with FCOLD in cold.asm)
        call    CHKME
        ld      (INCHK),a
        ld      hl,(MVPUT)
        ld      (MVCUR),hl
        call    GEN
        ld      hl,(MVPUT)
        ld      (MVHI),hl
.pf1:   call    ATEND
        ret     z
        call    MAKEC
        call    ILLEG
        jr      nz,.pf3
        ld      a,(DEPTH)
        cp      1
        jr      nz,.pf2
        ld      hl,PCNT
        inc     (hl)
        jr      nz,.pf3
        inc     hl
        inc     (hl)
        jr      nz,.pf3
        inc     hl
        inc     (hl)
        jr      nz,.pf3
        inc     hl
        inc     (hl)
        jr      .pf3
.pf2:   ld      hl,(DEPTH)
        push    hl
        ld      hl,(INCHK)
        push    hl
        ld      hl,(MVCUR)
        push    hl
        ld      hl,(MVHI)
        push    hl
        ld      hl,DEPTH
        dec     (hl)
        call    PERFT
        pop     hl
        ld      (MVHI),hl
        ld      (MVPUT),hl
        pop     hl
        ld      (MVCUR),hl
        pop     hl
        ld      (INCHK),hl
        pop     hl
        ld      (DEPTH),hl
.pf3:   ld      hl,(MVCUR)
        call    UNMAKEC
        call    NEXTMV
        jr      .pf1
        ENDM
        IF !FCOLD
PERFT: PERFTB
        ENDIF

        IF FQSC
        ASSERT  (LOW SRCRET) != (LOW SRQRET) && (LOW SRCRET) != (LOW IDRET)
        ENDIF

;------------------------------------------------------------------------------
; THRT (FTHG) - does the move just made threaten a winning capture? (movegen.asm
; has the slot-walk form and the rule; this form sits here so that movegen.asm
; and with it GCT's page stay where they were)
;------------------------------------------------------------------------------
        IF FTHR && FTHG
;   (FTHG) For a pawn, knight or king the same answer found from the mover's
;   side: the squares it attacks (a pawn's two captures, the eight steps) are
;   looked at and the piece on each is judged by the same value rule (THV),
;   instead of testing the geometry of every enemy piece (the slot walk, about
;   1,770 T a call on the Z80). A bishop, rook or queen keeps the slot walk
;   (THRTW): generating its lines measured dearer on the mate set (+1.8 %
;   a node) for little on the game positions. Whether any victim qualifies
;   does not depend on the order in which the victims are met, so LMR decides
;   as before: the same trees.
THRT:   ld      a,(MTO)
        ld      e,a                     ; E = the mover's square
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        ld      b,a                     ; B = the mover's code
        and     7
        ld      d,a                     ; D = its type
        add     a,SEEVS & 0FFh
        ld      l,a
        ld      h,SEEVS >> 8
        ld      c,(hl)                  ; C = its exchange value
        ld      a,d
        dec     a
        jr      z,.pawn
        ld      hl,KNOFF
        dec     a
        jr      z,.step                 ; a knight: its eight steps
        ld      hl,DIRS
        dec     a
        jp      nz,THRTW                ; a bishop, rook or queen: the slot walk (its lines reach far; on the
                                        ; mate set the rays cost more than the walk)
.step:  ld      a,(hl)                  ; the next step (0: none left)
        or      a
        ret     z
        inc     hl
        push    hl
        add     a,e
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        or      a
        call    nz,THV
        pop     hl
        jr      z,.step
        ret
.pawn:  ld      a,b                     ; a white pawn takes on MTO + 0Fh and + 11h, a black one on - 0Fh and - 11h
        and     8
        ld      a,e
        jr      nz,.pb
        add     a,0Fh
        call    THSQ
        ret     nz
        ld      a,e
        add     a,11h
        jr      THSQ
.pb:    sub     11h
        call    THSQ
        ret     nz
        ld      a,e
        sub     0Fh
THSQ:   ld      l,a                     ; the piece on square A, if any, judged by THV
        ld      h,BRDH
        ld      a,(hl)
        or      a
        ret     z
; THV: is the piece A on square L a victim that makes the move a threat? Of the side to move, not the king; not
; a pawn (the edge's 80h has type 0, value 0: no); worth more than the mover (C), or worth no more and without
; a defender of its colour (ATTKD). Out: A = 1 NZ yes, A = 0 Z no. Keeps C, D, E. Clobbers B, H, L, ATBY.
THV:    ld      b,a
        and     8
        ld      h,a
        ld      a,(STM)
        cp      h
        jr      nz,.no                  ; the mover's own piece
        ld      a,b
        and     7
        cp      3
        jr      z,.no                   ; the king: an attack on it is a check (exempt already)
        add     a,SEEVS & 0FFh
        ld      b,l                     ; B = the victim's square
        ld      l,a
        ld      h,SEEVS >> 8
        ld      a,(hl)                  ; its exchange value
        cp      2
        jr      c,.no                   ; a pawn (or the edge)
        cp      c
        jr      z,.df
        jr      nc,.yes                 ; worth more than the mover
.df:    push    bc                      ; worth no more: a threat only when undefended
        push    de
        ld      a,(STM)
        ld      (ATBY),a
        ld      a,b
        call    ATTKD
        pop     de
        pop     bc
        jr      nz,.no                  ; defended
.yes:   ld      a,1
        or      a
        ret
.no:    xor     a
        ret
        ENDIF

        IF FTUN && MACH = 2
        NCALLM                          ; (netev.asm)
        ENDIF

        MACRO   RAZORB
; RAZOR: in a null window at DEPTH 2 and 3, the value with its margin still below BETA: the node's quiescence. CY: its value, HL = ALPHA, lies below BETA and
; is the node's. The stand pat is the value EVALD gave; the quiescence counts as a node of its own. An abort inside comes back as ALPHA (SRABT).
RAZOR:  ld      a,(DEPTH)
        cp      2
        ccf
        ret     nc                      ; DEPTH 1
        push    af
        call    NULLW
        jr      nz,.not
        ld      hl,(SRMSK.evc)
        ld      a,MARGZ
        call    MARGIN                  ; (NC: a margin above 0)
        ld      bc,(BETA)
        sbc     hl,bc
        jr      nc,.not
        ld      hl,(MVPUT)
        push    hl
        xor     a
        ld      (DEPTH),a
RAZORN: call    NODEC                   ; (the proof's harness sees the node here)
        ld      de,(SRMSK.evc)
        call    QSN.qs1
        pop     de
        ld      (MVPUT),de
        xor     a
        ld      (INCHK),a               ; (PICK's bit)
        pop     af
        ld      (DEPTH),a
        ld      de,(BETA)
        or      a
        sbc     hl,de
        add     hl,de                   ; (CY as before: the value is ALPHA or BETA)
        ret     c
        jp      TTPRB                   ; the node goes on: its table move again, and no move that raised ALPHA (the quiescence left its own there)
.not:   pop     af
        or      a
        ret
        ENDM
        MACRO   FUTXB
; FUTX: CY: ALPHA lies below the futility's bound of the node's DEPTH, 1 or 2: a quiet move can matter. The bounds are the operands: below a node of DEPTH 2
; that is not in check no other one of DEPTH 2 sets one, for only a check makes a child as deep. Clobbers A, DE, HL.
FUTX:   ld      a,(DEPTH)
        rra
FUTXV1  EQU     $ + 1
        ld      de,0
        jr      c,.at1
FUTXV2  EQU     $ + 1
        ld      de,0
.at1:   ld      hl,(ALPHA)
        or      a
        sbc     hl,de
        ret
        ENDM
