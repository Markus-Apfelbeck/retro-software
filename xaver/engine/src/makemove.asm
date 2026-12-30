;==============================================================================
; makemove.asm - making and unmaking moves, and the static evaluation
;
; Purpose. MAKE plays a move entry on the board and keeps every incremental
; quantity up to date: the score (and the end-game score and phase of the
; tapered evaluation), the piece counts, the Zobrist key, the half-move clock,
; the e.p. square, the castling rights and the side to move. UNMAKE takes it
; back. EVAL turns the kept quantities into a score for the side to move,
; with the end-game terms (passed pawns, mop-up, 50-move pressure).
;
; The undo record (16 bytes apart, 16-byte aligned; UNDOP points past the
; last one) is one block copy (LDI) of CASTL EPSQ HMC SCORE(2) ZK(4) MCAP
; MCSL, and with FTP SCORE2(2) PHASE: UNDLEN = 11 or 14 bytes. It holds the
; state before the move and the victim; UNMAKE takes from, to and flag from
; the move entry and re-derives the mover, the e.p. square and the rook.
;
; MAKE works in three phases (10 Dec 2026): (A) the board, the slots and the
; cells in registers, with no re-reads; (B) the record as one block copy;
; (C) the state: the score summed inline in DE (no subroutine calls; the
; arriving piece is read back from BRD[to], so a promotion needs no branch),
; the clock, e.p., castling by a per-square AND mask (CRM), the side to move.
; The rewrite took the depth-3 bench from 13,837 to 13,352 T-states per node
; (-3.5 %). Measured on the same day per node with the key in place: phase A
; 399 T, the record 297, the score 406, the key 828, e.p./castling/side 126.
;
; Measured cost in 2026.1 (12 Dec 2026, depth 4, 37 positions, 111,630 nodes,
; per search node): MAKE 2,467 T-states on the Z80 (15.7 % of the time) and
; 922 cycles on the R800; UNMAKE 806 and 339; EVAL 459 and 175. MAKE is the
; single most expensive routine of the engine on both processors.
;==============================================================================

;------------------------------------------------------------------------------
; MAKE: play the move entry at HL.
;
; In:       HL = the move entry (from, to, flag); the position.
; Out:      the position after the move; the record pushed (UNDOP + 16); the
;           cells MFROM MTO MFLAG MPC MCAP MCSL MCSQ describe the move.
;           IXL = the flag, IXH = the mover, IYH = the victim (0: none), IYL =
;           the victim's square (callers may not rely on them).
; Clobbers: A, BC, DE, HL, IX, IY, AF', BC', DE', HL', flags.
; Cycles:   go d4 average (1.1 calls per node): 2,230 Z80 T, 790 R800 c.
;
; Registers (Xaver: 0.2 % less time a node on the Z80, 1.0 % on the R800; adopted). Phases B and C used to read the
; move back from its cells: up to 20 LD A,(nn) per move (MPC four times, MCAP
; four, MCSQ three, MFLAG three...). On the R800 each costs 4 cycles plus a
; data wait against 2 for LD A,IXH (measured: the waits are 21 % of all cycles);
; on the Z80 13 T against 8. Phase A now leaves the four in IXL, IXH, IYH and
; IYL (free in MAKE: GENC and SEE own IX and IY only inside themselves), and
; phase B copies the record in the alternate set, so B = to and C = from
; survive it. The cells are still written: the record carries them, and
; UNMAKE, KILUPD, ILLEG and CHKQ read them. go d4: R800 5,965 -> 5,906 c/n
; (-1.0 %), Z80 16,421 -> 16,396 T/n (-0.2 %); mates d4 R800 -1.1 %.
;------------------------------------------------------------------------------
MAKE:   call    MKCORE                  ; (A)-(C): board, record, scores
        IF FZMV
        exx                             ; FZMV: the key, a byte at a time: the mover's term on 'from' and on 'to', the
        IF FZKP                         ; parent's byte and the side's
        ld      a,(PLY)
        add     a,a
        add     a,a
        ld      e,a
        ld      d,HIGH ZKH              ; DE = the parent's key
        ELSE
        ld      de,ZK
        ENDIF
        ld      bc,(MFROM)              ; C = from, B = to
        IF FKEY1
        ld      a,ixh                   ; the mover's row in KT: H = its page, C and B = from and to in it
        add     a,a
        add     a,LOW KRT
        ld      l,a
        ld      h,HIGH KRT
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        or      c
        ld      c,a
        ld      a,l
        or      b
        ld      b,a
        ZMV     0, ZSIDE0
        inc     c
        inc     b
        inc     e
        ZMV     1, ZSIDE1
        inc     c
        inc     b
        inc     e
        ZMV     2, ZSIDE2
        inc     c
        inc     b
        inc     e
        ZMV     3, ZSIDE3
        ELSE
        ld      a,ixh
        add     a,VTH
        ld      h,a
        set     7,c
        set     7,b
        ZMV     0, ZSIDE0
        inc     e
        set     3,c
        set     3,b
        ZMV     1, ZSIDE1
        inc     e
        inc     e
        ld      a,h
        add     a,ZB2H - VTH
        ld      h,a
        ZMV     3, ZSIDE3
        dec     e
        res     3,c
        res     3,b
        ZMV     2, ZSIDE2
        ENDIF
        ld      a,iyh                   ; the victim leaves its square
        or      a
        JRF      z,.zk1
        ld      a,iyl
        ld      l,a
        ld      a,iyh
        call    ZKX
.zk1:   ld      a,ixl
        and     47h
        JOFT    z,.zk2
        ld      a,(MTO)                 ; a promotion: not the pawn on 'to', the new piece (castling: the king, twice)
        ld      l,a
        push    hl
        ld      a,ixh
        call    ZKX
        pop     hl
        push    hl
        ld      h,BRDH
        ld      a,(hl)
        call    ZKX
        pop     hl
        ld      a,ixl
        and     40h
        jr      z,.zk2
        ld      a,l                     ; castling: the rook, H -> F or A -> D
        and     0Fh
        cp      6
        ld      bc,0FE01h               ; O-O: h = g + 1, then f = h - 2
        jr      z,.zr
        ld      bc,003FEh               ; O-O-O: a = c - 2, then d = a + 3
.zr:    ld      a,l
        add     a,c
        ld      l,a
        add     a,b
        ld      b,a
        ld      a,ixh
        and     8
        or      6
        ld      c,a
        call    ZKX
        ld      l,b
        ld      a,c
        call    ZKX
.zk2:   exx
        ELSE
        exx                             ; B2: the key's piece and side terms,
        IF FZKP
        ld      a,(PLY)                 ; FZKP: the parent's key, kept by PLY
        add     a,a
        add     a,a
        ld      l,a
        ld      h,HIGH ZKH
        ld      c,(hl)
        inc     l
        ld      b,(hl)
        inc     l
        ld      e,(hl)
        inc     l
        ld      d,(hl)
        ELSE
        ld      bc,(ZK)                 ; summed in the alternate registers
        ld      de,(ZK+2)
        ENDIF
        IF FUST && !FZKP
        ld      a,(PLY)                 ; FUST: the key before the move, for REPS
        add     a,a
        add     a,a
        ld      l,a
        ld      h,HIGH ZKH
        ld      (hl),c
        inc     l
        ld      (hl),b
        inc     l
        ld      (hl),e
        inc     l
        ld      (hl),d
        ENDIF
        ld      a,(MFROM)               ; the mover leaves 'from'
        ld      l,a
        ld      a,ixh
        ZT
        ld      a,iyh                   ; the victim leaves its square
        or      a
        jr      z,.zk1
        ld      a,iyl
        ld      l,a
        ld      a,iyh
        ZT
.zk1:   ld      a,(MTO)                 ; the piece arriving on 'to'
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        ZT
        ld      a,ixl
        and     40h
        jr      z,.zk2
        ld      a,(MTO)                 ; castling: the rook, H -> F or A -> D
        ld      l,a
        and     0Fh
        cp      6
        jr      nz,.zq
        inc     l                       ; O-O: h, then f
        ld      a,l
        ld      (ZTMP),a
        dec     a
        dec     a
        jr      .zr
.zq:    dec     l                       ; O-O-O: a, then d
        dec     l
        ld      a,l
        ld      (ZTMP),a
        add     a,3
.zr:    ld      (ZTMP+1),a
        ld      a,ixh
        and     8
        or      6
        push    af
        ZT
        ld      a,(ZTMP+1)
        ld      l,a
        pop     af
        ZT
.zk2:   ld      hl,ZCE4 + 4 * 32        ; the side to move
        ld      a,(hl)
        xor     c
        ld      c,a
        inc     l
        ld      a,(hl)
        xor     b
        ld      b,a
        inc     l
        ld      a,(hl)
        xor     e
        ld      e,a
        inc     l
        ld      a,(hl)
        xor     d
        ld      d,a
        ld      (ZK),bc
        ld      (ZK+2),de
        exx
        ENDIF
        ld      a,0CCh                  ; the en passant square
        bit     5,l
        JOFT    z,.mk8
        ld      a,c                     ; double step: the square passed
        add     a,b
        rra
.mk8:   ld      hl,EPSQ
        cp      (hl)
        JOFT    z,.mk8b
        ld      d,(hl)                  ; B2: changed: the old and the new
        ld      (hl),a                  ; square's keys
        IF FMKV
        call    ZCEP
        ELSE
        and     15
        or      16
        call    ZCEX
        ENDIF
        ld      a,d
        IF FMKV
        call    ZCEP
        ELSE
        and     15
        or      16
        call    ZCEX
        ENDIF
.mk8b:  ld      a,(CASTL)               ; castling rights: the masks of the
        or      a                       ; squares left and entered
        JRF      z,.mk9
        ld      d,a
        ld      h,CRMH
        ld      l,c
        and     (hl)
        ld      l,b
        and     (hl)
        cp      d
        jr      z,.mk9
        ld      (CASTL),a               ; B2: changed: the old and new keys
        call    ZCEX
        ld      a,d
        call    ZCEX
.mk9:   ld      hl,STM                  ; (FNULL's NULLK too)
        ld      a,(hl)
        xor     8
        ld      (hl),a
        ret

;------------------------------------------------------------------------------
; MAKEQ (Xaver): MAKE without the Zobrist key, for the
; quiescence's moves outside an evasion node: captures and queening pushes.
;
; Why it is safe. ZK is read by REPS and by the table (TTPRB, TTSTO, the
; API's PV walk), nothing else. TTPRB runs at full-width nodes only, TTSTO
; returns at DEPTH 0, and below a quiescence node there are only quiescence
; nodes. REPS runs at a node only while HMC >= 4; a capture or a pawn move
; sets HMC to 0, and inside the quiescence only an evasion node (FQSC, right
; below the frontier) makes moves that do not, so HMC cannot climb back to 4
; before the tree returns above the move. The record copies ZK as it stands,
; so UNMAKE puts the parent's key back either way. The e.p. square and the
; castling rights are still kept: the generators read them.
; In/Out:   as MAKE, but ZK is not updated (left as the parent's).
; Cycles:   MAKE less the key work: the three ZT terms (48 instructions, 12
;           loads) and the e.p./castling key updates (ZCEX).
;------------------------------------------------------------------------------
MAKEQ:  call    MKCORE
        ld      a,0CCh                  ; the en passant square
        bit     5,l
        JRF      z,.q1
        ld      a,c                     ; double step: the square passed
        add     a,b
        rra
.q1:    ld      (EPSQ),a
        ld      a,(CASTL)               ; castling rights: the masks of the
        or      a                       ; squares left and entered
        IF FTUN && MACH = 2
        jr      z,MAKE.mk9
        ELSE
        jp      z,MAKE.mk9
        ENDIF
        ld      h,CRMH
        ld      l,c
        and     (hl)
        ld      l,b
        and     (hl)
        ld      (CASTL),a
        IF FTUN && MACH = 2
        jr      MAKE.mk9
        ELSE
        jp      MAKE.mk9
        ENDIF

        IF FZMV
;------------------------------------------------------------------------------
; ZKX (FZMV): ZK ^= the term of piece A on square L (what ZT adds up in registers, here in memory). Clobbers A, DE, HL.
; Captures, promotions and castling take it, and the key from scratch.
;------------------------------------------------------------------------------
        IF FKEY1
ZKX:    add     a,a
        add     a,LOW KRT
        ld      e,l
        ld      l,a
        ld      h,HIGH KRT
        ld      a,(hl)
        inc     l
        ld      h,(hl)                  ; H = the page of the piece's row
        or      e
        ld      l,a
        ld      de,ZK
        DUP     3
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        inc     e
        inc     l
        EDUP
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        ret
        ELSE
ZKX:    add     a,VTH
        ld      h,a
        ld      de,ZK
        set     7,l
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        inc     e
        set     3,l
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        inc     e
        ld      a,h
        add     a,ZB2H - VTH
        ld      h,a
        res     3,l
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        inc     e
        set     3,l
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        ret
        ENDIF
        ENDIF

        IF FZKP
;------------------------------------------------------------------------------
; ZKPUT, ZKGET (FZKP): ZK to the node's place in ZKH, and back. About 130 T each with the call. Clobber A, BC, DE, HL
; (ZKGET1: the key of the child, PLY + 1).
;------------------------------------------------------------------------------
ZKPUT:  ld      a,(PLY)
        add     a,a
        add     a,a
        ld      e,a
        ld      d,HIGH ZKH
        ld      hl,ZK
        jr      ZKCPY
ZKGET1: ld      a,(PLY)
        inc     a
        jr      ZKGET + 3
ZKGET:  ld      a,(PLY)
        add     a,a
        add     a,a
        ld      l,a
        ld      h,HIGH ZKH
        ld      de,ZK
ZKCPY:  ldi
        ldi
        ldi
        ldi
        ret
        ENDIF

        IF FMK1
;------------------------------------------------------------------------------
; MAKE1 (FMK1): MAKE for a node at DEPTH 1, whose children are quiescence nodes.
; A move after which HMC is at most 2 is made as MAKEQ makes it, without the
; key. Its child is a quiescence node: TTPRB runs at full-width nodes only and
; TTSTO returns at DEPTH 0, so only REPS reads a key there, and REPS runs only
; while HMC >= 4. The child's HMC is at most 2; its moves are captures and
; queening pushes (HMC 0), or, at an evasion node right below this one, any
; evasion (HMC at most 3 in the grandchild), and below that only captures and
; pushes again. So no REPS runs before the tree returns above the move (the
; argument of MAKEQ, one ply wider). The record keeps the node's key, which
; UNMAKE puts back. A move that leaves HMC at 3 or more takes the key.
;------------------------------------------------------------------------------
MAKE1:  call    MKCORE
        ld      a,(HMC)
        cp      3
        IF FTUN && MACH = 2
        jr      c,MAKEQ + 3             ; (past MAKEQ's and MAKE's CALL MKCORE)
        ELSE
        jp      c,MAKEQ + 3             ; (past MAKEQ's and MAKE's CALL MKCORE)
        ENDIF
        jp      MAKE + 3
        ENDIF

MKCORE: ld      c,(hl)                  ; (A) C = from
        inc     hl
        ld      b,(hl)                  ; B = to
        inc     hl
        ld      e,(hl)                  ; E = flag
        ld      (MFROM),bc              ; MFROM, MTO
        ld      h,BRDH
        ld      l,c
        ld      d,(hl)                  ; D = the mover
        ld      (MFLAG),de              ; MFLAG, MPC
        ld      ixl,e                   ; IXL = the flag, IXH = the mover
        ld      ixh,d
        ld      (hl),0                  ; the mover leaves 'from'
        inc     h
        ld      a,(hl)
        ex      af,af'                  ; A' = the mover's slot
        dec     h
        IF FFLG
        ld      a,e                     ; FFLG: castling, e.p. and promotions leave the line once
        and     0C7h
        jp      nz,.sp
.pl:    ld      a,b
        ELSE
        ld      a,e
        or      a
        ld      a,b
        jp      m,.ep
        ENDIF
        IF FMKV
        ASSERT  FFLG && FVD8 && FPC
        ld      iyl,a                   ; FMKV: IYL = the victim's square, IYH = the victim
        ld      l,a
        ld      a,(hl)
        ld      (hl),d                  ; the piece arriving (.sp: the promotion's)
        ld      (MCAP),a
        ld      iyh,a
        or      a
        jr      nz,.vc
.qa:    inc     h                       ; a quiet move: only the mover's slot
        ex      af,af'
        ld      (hl),a                  ; SLT[to] = the mover's slot
        ld      l,a
        ld      h,PLISTH
        ld      (hl),b                  ; PLIST[slot] = to
        IF FUST
        ld      a,ixh                   ; a pawn 0, else + 1
        and     7
        dec     a
        ld      hl,HMC
        jr      z,.qp
        inc     (hl)
        jp      .mk6
.qp:    ld      (hl),a
        ld      a,(ENDG)                ; (FPST) a pawn move: the next kept term
        add     a,a
        jp      nc,.mk6
        call    PPPUSH
        jp      .mk6
        ASSERT  FPST && !FPBB
        ELSE
        JOFT    .mkb
        ENDIF
.vc:    inc     h                       ; a capture: the mover's slot for the victim's, whose place is struck off
        ld      e,(hl)
        ex      af,af'
        ld      (hl),a
        ld      l,a
        ld      h,PLISTH
        ld      (hl),b
        ld      a,e
        ld      (MCSL),a
        ld      l,a
        ld      (hl),0CCh
        IF !FUST
.mkb:   exx                             ; (B) the record, in the alternate set: B = to and C = from stay
        ld      hl,(UNDOP)
        ld      de,16
        add     hl,de
        ld      (UNDOP),hl
        ex      de,hl
        ld      hl,CASTL
        REPT    UNDLEN + 4 * ((FNET + 1) / 2)
        ldi
        ENDR
        exx
        ld      a,iyh                   ; (the record between: asked again)
        or      a
        JRF      z,.mk5
        ELSE
.vsc:   ld      a,iyh                   ; (B) the caller has pushed the state (UPUSH)
        ENDIF
        ELSE
        IF !FVD8
        ld      (MCSQ),a                ; the victim's square is 'to' (no reader: FVD8 leaves the store out)
        ENDIF
        ld      iyl,a                   ; IYL = the victim's square, IYH = the victim
        ld      l,a
        ld      a,(hl)
        ld      (MCAP),a
        ld      iyh,a
        or      a
        jr      z,.mk2
        inc     h                       ; a capture: the victim leaves its slot
        ld      a,(hl)                  ; (its square is overwritten below)
        ld      (MCSL),a
        ld      l,a
        ld      h,PLISTH
        ld      (hl),0CCh
        IF FFLG
.mk2:   ld      a,d                     ; the piece arriving (.sp: the promotion's)
        ELSE
.mk2:   ld      a,e                     ; the piece arriving: the mover, or
        and     7                       ; the promotion piece of its colour
        jp      nz,.promo
        ld      a,d
        ENDIF
.mk3:   ld      h,BRDH
        ld      l,b
        ld      (hl),a
        inc     h
        ex      af,af'
        ld      (hl),a                  ; SLT[to] = the mover's slot
        ld      l,a
        ld      h,PLISTH
        ld      (hl),b                  ; PLIST[slot] = to
        IF !FFLG
        bit     6,e
        jr      z,.mkb
        ld      a,b                     ; castling: the rook, on the board
        and     0Fh
        cp      6
        ld      a,b
        jr      nz,.qside
        inc     a                       ; O-O: h -> f
        ld      b,a
        sub     2
        ld      c,a
        jr      .rook
.qside: sub     2                       ; O-O-O: a -> d
        ld      b,a
        add     a,3
        ld      c,a
.rook:  call    MOVPC
        ld      bc,(MFROM)              ; (MOVPC took B and C)
        ENDIF
        IF FUST
.mkb:                                   ; (B) the caller has pushed the state (UPUSH)
        ELSE
.mkb:   exx                             ; (B) the record, in the alternate set: B = to and C = from stay
        ld      hl,(UNDOP)
        ld      de,16
        add     hl,de
        ld      (UNDOP),hl
        ex      de,hl
        ld      hl,CASTL
        REPT    UNDLEN
        ldi
        ENDR
        exx
        ENDIF
        IF !FVD8
        ld      de,(SCORE)              ; (C) DE = the score
        ENDIF
        ld      a,iyh
        or      a
        jr      z,.mk5
        ENDIF
        IF FPC
        ld      h,EPCNH                 ; FPC: the victim leaves the piece counts
        or      EPCNL                   ; (L = 0F0h OR its code)
        ld      l,a
        dec     (hl)
        IF FNUM
        ld      l,EPCNL                 ; all men
        dec     (hl)
        ENDIF
        and     0Fh                     ; A = the victim's code again
        ENDIF
        ld      hl,HMC                  ; a capture resets the clock
        ld      (hl),0
        IF FPP
        IF FPPX
; FPPX: the kept term depends only on the pawns, the kings, the side to move and whether PHASE is 0 (PEND). A
; capture by a piece of a piece leaves the pawns where they stood (their slots too), so the term stays kept
; unless the capture takes PHASE to 0 (the phase block below). The kings and the side are checked by PPEV.
        ld      h,a                     ; H = the victim's code
        ld      a,(ENDG)                ; PPEV runs only in the end game (ENDG 80h, set once a search by
        add     a,a                     ; SETEND, which THINK follows by PPOK = 0)
        jr      nc,.ppk
        ld      a,h
        and     7
        dec     a
        jr      z,.ppx                  ; a pawn taken (also e.p.)
        ld      a,ixh
        and     7
        dec     a
        jr      nz,.ppk                 ; a pawn taking (also a promotion)
.ppx:
        IF FPST
        call    PPPUSH                  ; (FPST) the next kept term on the path's stack (keeps BC, DE, H)
        ELSE
        ld      (PPOK),a                ; (A = 0) stale
        ENDIF
        IF FPBB
        call    PBCAP                   ; (FPBB) the pawns' placement (keeps BC, DE, H)
        ENDIF
.ppk:   ld      a,h
        ELSE
        ld      l,LOW PPOK              ; FPP: the kept passed-pawn term is stale
        ld      h,HIGH PPOK
        ld      (hl),0
        ENDIF
        ENDIF
        IF FNET
        ld      a,iyh                   ; FNET: only the phase loses the victim's weight
        and     7
        or      PHWL
        ld      l,a
        ld      h,PHWH
        ld      a,(PHASE)
        sub     (hl)
        ld      (PHASE),a
        IF FNET = 2
        ld      a,iyh                   ; and the value handed on
        add     a,a
        add     a,LOW NWORTH
        ld      l,a
        ld      h,HIGH NWORTH
        IF NMAT
        ld      e,(hl)                  ; both the value and the men's worth
        inc     l
        ld      d,(hl)
        ld      hl,(VAL)
        add     hl,de
        IF FNUM = 2 && FNHAND
        ld      a,(EPCN)
        sub     BNLO
        cp      BNHI - BNLO + 1
        jp      nc,.nohalf
        push    de
        sra     d
        rr      e
        add     hl,de
        pop     de
.nohalf:
        ENDIF
        ld      (VAL),hl
        ld      hl,(MATV)
        add     hl,de
        ld      (MATV),hl
        ELSE
        ld      a,(VAL)
        add     a,(hl)
        ld      (VAL),a
        inc     l
        ld      a,(VAL + 1)
        adc     a,(hl)
        ld      (VAL + 1),a
        ENDIF
        ENDIF
        ELSE
        IF FVD8
        ld      de,(SCORE)
        ENDIF
        add     a,VTH                   ; - the victim's value
        ld      h,a
        ld      a,iyl
        ld      l,a
        ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
        IF FVD8
        ld      (SCORE),de
        ld      a,iyh                   ; the phase loses the victim's weight
        and     7
        or      PHWL
        ld      l,a
        ld      h,PHWH
        ld      a,(PHASE)
        sub     (hl)
        ld      (PHASE),a
        IF FPPX
        jr      nz,.v20                 ; (FPPX) PHASE 0 now: PEND's terms may differ, the kept term is stale
        PPSTALE
.v20:
        ENDIF
        ld      de,(SCORE2)             ; - the victim's end-game value
        ld      a,iyh
        add     a,VT2H
        ld      h,a
        ld      a,iyl
        ld      l,a
        call    VTSUB
        ld      (SCORE2),de
        ENDIF
        ENDIF
        IF !(FMKV && FUST)
        JRF      .mk6
.mk5:   ld      a,ixh                   ; a quiet move: pawn 0, else + 1
        and     7
        dec     a
        ld      hl,HMC
        jr      z,.mk5p
        inc     (hl)
        JOFT    .mk6
.mk5p:  ld      (hl),a
        IF FPP
        IF FPST
        ld      a,(ENDG)                ; (FPST) a pawn move: the next kept term
        add     a,a
        jr      nc,.mk6
        call    PPPUSH
        ELSE
        ld      (PPOK),a                ; FPP: a pawn move: the kept term is stale (A = 0)
        ENDIF
        ENDIF
        IF FPBB
        ld      a,(ENDG)                ; (FPBB) the pawns' placement, kept while PPEV runs (ENDG 80h)
        add     a,a
        call    c,PBMV
        ENDIF
        ENDIF
.mk6:
        IF FNET
        ld      a,ixl
        and     7
        JOFT    z,.v17
        or      PHWL                    ; a promotion: the phase gains the new piece's weight
        ld      l,a
        ld      h,PHWH
        ld      a,(PHASE)
        add     a,(hl)
        ld      (PHASE),a
        IF FNET = 2
        ld      a,HIGH VASK             ; the network is asked next
        ld      (VAL + 1),a
        IF NMAT
        ld      a,ixh                   ; the pawn leaves, the new man comes
        call    MATCHG
        ld      a,ixl
        and     7
        ld      l,a
        ld      a,ixh
        and     8
        or      l
        call    MATCH2
        ENDIF
        ENDIF
.v17:   ld      a,ixl
        ld      l,a                     ; L = the flag
        ret
        ELSE
        IF FVD8
; FVD8: the mover's material is in both of his values, so the change of a score is the difference of two table
; bytes. Over every move that comes here it fits one signed byte: at most 84 with the built-in tables. Nothing checks
; it at run time, so tables from elsewhere (FRTB, FRTF) need a bound over every root, not a measurement on positions.
; A promotion changes the material (a7-b8 would make 97) and castling moves two pieces: both go to .v16.
        ld      a,ixl
        and     47h
        jr      nz,.v16
        ld      a,ixh
        add     a,VTH
        ld      h,a
        VDELTA
        ld      hl,(SCORE)
        add     hl,de
        ld      (SCORE),hl
        ld      a,ixh
        add     a,VT2H
        ld      h,a
        VDELTA
        ld      hl,(SCORE2)
        add     hl,de
        ld      (SCORE2),hl
        ld      a,ixl
        ld      l,a                     ; L = the flag
        ret
.v16:   ld      a,VTH
        ld      hl,SCORE
        call    .vs
        ld      a,VT2H
        ld      hl,SCORE2
        call    .vs
        ld      a,ixl
        and     7
        jr      z,.v17
        or      PHWL                    ; a promotion: the phase gains the new piece's weight
        ld      l,a
        ld      h,PHWH
        ld      a,(PHASE)
        add     a,(hl)
        ld      (PHASE),a
.v17:   ld      a,ixl
        ld      l,a
        ret
; .vs: the score at HL, with the table pages from A on: - the mover on 'from', + the piece on 'to', + the rook's move
.vs:    push    hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        push    af
        add     a,ixh
        ld      h,a
        ld      l,c
        call    VTSUB
        ld      h,BRDH
        ld      l,b
        pop     af
        push    af
        add     a,(hl)
        ld      h,a
        call    VTADD
        pop     af
        ld      h,a
        ld      a,ixl
        and     40h
        jr      z,.vs9
        ld      a,ixh                   ; the rook of the mover's colour
        and     8
        or      6
        add     a,h
        ld      h,a
        ld      a,b                     ; O-O: from to + 1 to to - 1; O-O-O: from to - 2 to to + 1
        and     0Fh
        cp      6
        ld      a,b
        jr      nz,.vsq
        inc     a
        ld      l,a
        call    VTSUB
        ld      a,b
        dec     a
        jr      .vs8
.vsq:   sub     2
        ld      l,a
        call    VTSUB
        ld      a,b
        inc     a
.vs8:   ld      l,a
        call    VTADD
.vs9:   pop     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ret
        ELSE
        ld      a,ixh                   ; - the mover's value on 'from'
        add     a,VTH
        ld      h,a
        ld      l,c
        ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
        ld      h,BRDH                  ; + the value of the piece on 'to'
        ld      l,b
        ld      a,(hl)
        add     a,VTH
        ld      h,a
        ld      a,e
        add     a,(hl)
        ld      e,a
        set     3,l
        ld      a,d
        adc     a,(hl)
        ld      d,a
        ld      a,ixl
        ld      l,a                     ; L = flag
        bit     6,l
        jr      z,.mk7
        ld      a,b                     ; castling: + the rook's move
        and     0Fh                     ; (its squares as in phase A)
        cp      6
        ld      a,b
        jr      nz,.qs2
        inc     a
        ld      b,a
        sub     2
        jr      .rk2
.qs2:   sub     2
        ld      b,a
        add     a,3
.rk2:   ld      c,a                     ; B = the rook's 'from', C = its 'to'
        ld      a,ixh
        and     8                       ; the rook of the mover's colour
        or      6
        add     a,VTH
        ld      h,a
        ld      l,c
        ld      a,e
        add     a,(hl)
        ld      e,a
        set     3,l
        ld      a,d
        adc     a,(hl)
        ld      d,a
        ld      l,b
        ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
        ld      bc,(MFROM)
        ld      l,40h
.mk7:   ld      (SCORE),de
        IF FTP
; FTP: the end-game score SCORE2 by the same terms from VT2 (pages VT2H + code), and the phase: a
; capture takes the victim's weight (PHW), a promotion adds the new piece's. After the record (phase B), so
; UNMAKE gets both back from it. B = to and C = from are kept; L = the flag again at the end. The tapered
; evaluation, this block and EVAL's blend, cost +7.6 % per node (11 Dec 2026: 11,400 -> 12,261 T on the bench).
        ld      de,(SCORE2)
        ld      a,iyh
        or      a
        jr      z,.s21
        and     7                       ; the phase loses the victim's weight
        or      PHWL
        ld      l,a
        ld      h,PHWH
        ld      a,(PHASE)
        sub     (hl)
        ld      (PHASE),a
        IF FPPX
        jr      nz,.s20                 ; (FPPX) PHASE 0 now: PEND's terms may differ, the kept term is stale
        PPSTALE
.s20:
        ENDIF
        ld      a,iyh                   ; - the victim's end-game value
        add     a,VT2H
        ld      h,a
        ld      a,iyl
        ld      l,a
        ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
.s21:   ld      a,ixh                   ; - the mover's on 'from'
        add     a,VT2H
        ld      h,a
        ld      l,c
        ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
        ld      h,BRDH                  ; + the piece's on 'to' (a promotion: the new piece)
        ld      l,b
        ld      a,(hl)
        add     a,VT2H
        ld      h,a
        ld      a,e
        add     a,(hl)
        ld      e,a
        set     3,l
        ld      a,d
        adc     a,(hl)
        ld      d,a
        ld      a,ixl
        and     47h
        jr      z,.s23                  ; neither castling nor a promotion
        and     7
        jr      z,.s2c
        or      PHWL                    ; a promotion: the phase gains the new piece's weight
        ld      l,a
        ld      h,PHWH
        ld      a,(PHASE)
        add     a,(hl)
        ld      (PHASE),a
        jr      .s23
.s2c:   ld      a,ixh                   ; castling: + the rook's move (the squares as in phase A)
        and     8
        or      6
        add     a,VT2H
        ld      h,a
        ld      a,b
        and     0Fh
        cp      6
        ld      a,b
        jr      nz,.s2q
        dec     a                       ; O-O: + on f (to - 1), - on h (to + 1)
        call    .s2add
        ld      a,b
        inc     a
        jr      .s2sub
.s2q:   inc     a                       ; O-O-O: + on d (to + 1), - on a (to - 2)
        call    .s2add
        ld      a,b
        sub     2
.s2sub: ld      l,a
        ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
.s23:   ld      (SCORE2),de
        ld      a,ixl
        ld      l,a                     ; L = the flag (phase C reads its bit 5)
        ENDIF
        ret
        ENDIF
        ENDIF

.ep:    xor     c                       ; en passant: the victim stands on
        and     0Fh                     ; the target's file, the mover's rank
        xor     c
        IF !FMKV
        ld      (MCSQ),a
        ENDIF
        ld      iyl,a
        ld      l,a
        ld      a,(hl)
        ld      (MCAP),a
        ld      iyh,a
        ld      (hl),0
        inc     h
        ld      a,(hl)
        ld      (MCSL),a
        ld      l,a
        ld      h,PLISTH
        ld      (hl),0CCh
        IF FMKV
        ld      h,BRDH                  ; the pawn arrives
        ld      l,b
        ld      (hl),d
        IF !FUST
        jp      .qa
        ELSE
        inc     h
        ex      af,af'
        ld      (hl),a
        ld      l,a
        ld      h,PLISTH
        ld      (hl),b
        jp      .vsc
        ENDIF
        ELSE
        jp      .mk2
        ENDIF
        IF FTP && !FVD8
.s2add: ld      l,a                     ; (FTP) DE += VT2 at square A, page H
        ld      a,e
        add     a,(hl)
        ld      e,a
        set     3,l
        ld      a,d
        adc     a,(hl)
        ld      d,a
        ret
        ENDIF
        IF FFLG
        ASSERT  FPC && FVD8             ; (written for them)
.sp:    ld      a,b
        jp      m,.ep                   ; e.p.: the victim elsewhere, then .mk2
        bit     6,e
        jr      z,.pro
        ld      a,b                     ; castling: the rook first, the king's own squares after it
        and     0Fh
        cp      6
        ld      a,b
        jr      nz,.qside
        inc     a                       ; O-O: h -> f
        ld      b,a
        sub     2
        ld      c,a
        jr      .rook
.qside: sub     2                       ; O-O-O: a -> d
        ld      b,a
        add     a,3
        ld      c,a
.rook:  call    MOVPC
        ld      bc,(MFROM)              ; (MOVPC took B and C)
        ld      de,(MFLAG)
        jr      .sp9
.pro:   ld      a,e
        and     7
        ld      h,a                     ; H = the promotion's type (2, 5, 6, 7)
        ld      a,d                     ; the pawn D leaves the counts, the new piece of its colour enters them
        or      EPCNL
        ld      l,a
        ld      a,h
        ld      h,EPCNH
        dec     (hl)
        ld      h,a
        ld      a,l
        and     0F8h
        or      h
        ld      l,a
        ld      h,EPCNH
        inc     (hl)
        and     0Fh
        ld      d,a                     ; D = the piece arriving (IXH and MPC keep the pawn)
.sp9:   ld      h,BRDH
        jp      .pl
        ELSE
.promo: IF FPC
        ld      h,a                     ; H = the promotion's type (2, 5, 6, 7)
        ld      a,d                     ; FPC: the pawn D leaves the counts ...
        or      EPCNL
        ld      l,a
        ld      a,h
        ld      h,EPCNH
        dec     (hl)
        ld      h,a                     ; H = the type again
        ld      a,l                     ; 0F0h OR the pawn's code (colour + 1)
        and     0F8h                    ; 0F0h OR its colour
        or      h                       ; ... and the new piece of that colour enters them
        ld      l,a
        ld      h,EPCNH
        inc     (hl)
        and     0Fh                     ; A = the new piece's code (.mk3 sets H and L again)
        jp      .mk3
        ELSE
        ld      l,a
        ld      a,d
        and     8
        or      l
        jp      .mk3
        ENDIF
        ENDIF

        IF FVD8 && (!FNOD || MACH != 2)
; VTSUB, VTADD: DE less, plus the 16-bit table value at HL (low byte; the high one 8 further). Clobber A, L.
        IF !FNUM                        ; (no caller there)
VTSUB:  ld      a,e
        sub     (hl)
        ld      e,a
        set     3,l
        ld      a,d
        sbc     a,(hl)
        ld      d,a
        ret
VTADD:  ld      a,e
        add     a,(hl)
        ld      e,a
        set     3,l
        ld      a,d
        adc     a,(hl)
        ld      d,a
        ret
        ENDIF
        ENDIF

;------------------------------------------------------------------------------
; UNMAKE - take back the last MAKE
;
; The record gives back the state and the victim; the piece on 'to' is the
; mover (after a promotion: the pawn of its colour); the victim's square
; follows the flag (e.p. or 'to'); castling moves the rook back (UNCAST).
;
;   In:       HL -> the move entry of the last MAKE; UNDOP.
;   Out:      the position before that move; UNDOP back one record.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   806 T-states per search node on the Z80, 339 cycles on the R800.
;------------------------------------------------------------------------------
        IF !FUST
MAKEC   EQU MAKE                    ; (FUST: the wrappers are in ovl.asm)
UNMAKEC EQU UNMAKE
        ENDIF
UNMAKE:
        IF FPP && !FPPX
        ld      a,(HMC)                 ; FPP: the move taken back reset the clock (HMC is still
        or      a                       ; as its MAKE left it): a capture or a pawn move, the kept
        jr      nz,.u0                  ; passed-pawn term is stale (a clock that wrapped to 0 clears
        ld      (PPOK),a                ; it too, as the 6510)
.u0:
        ENDIF
        ld      c,(hl)                  ; C = from
        inc     hl
        ld      b,(hl)                  ; B = to
        inc     hl
        ld      e,(hl)                  ; E = flag
        IF FUST
        pop     ix                      ; FUST: the return address, then the record's words as they were pushed
        pop     hl
        ld      (MCAP),hl               ; the victim first (MCAP, MCSL)
        ENDIF
        IF FPPX
; FPPX: the term stays kept when the move taken back moved and took no pawn and PHASE is not 0 below it (then the
; parent's PHASE is not 0 either and the pawns stood as they stand now). A clock that wrapped to 0 on a quiet
; piece move keeps it too: the pawns stood.
        ld      a,(HMC)
        or      a
        jr      nz,.u0                  ; neither a capture nor a pawn move
        ld      a,(ENDG)                ; not the end game: PPEV does not run in this search
        add     a,a
        jr      nc,.u0
        IF FPBB
        call    PBUN                    ; (FPBB) the pawns' placement back (keeps BC, E); NZ: a pawn moved or was
        jr      nz,.uc                  ; taken, the very tests below
        ld      a,(PHASE)
        or      a
        jr      nz,.u0
        jr      .uc                     ; PHASE 0 below the move
        ELSE
        IF !FPST
        ld      a,(PHASE)
        or      a
        jr      z,.uc                   ; PHASE 0 below the move
        ENDIF
        ld      a,e
        and     87h
        jr      nz,.uc                  ; e.p. or a promotion
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)                  ; the mover, on 'to'
        and     7
        dec     a
        jr      z,.uc
        IF FUST
        ld      a,(MCAP)                ; the victim
        ELSE
        ld      hl,(UNDOP)              ; the victim, in the move's record (MCAP)
        ld      a,l
        add     a,MCAP - CASTL
        ld      l,a
        jr      nc,.u1
        inc     h
.u1:    ld      a,(hl)
        ENDIF
        and     7
        dec     a
        IF FPST
; FPST: a piece took a piece: the same kept term, stale when PHASE was 0 below the move. Else the move's MAKE took the next
; one (the tests are its own), and the parent's is current again. A level above the stack had shared its last place.
        jr      z,.uc
        ld      a,(PHASE)
        or      a
        jr      nz,.u0
        PPSTALE
        jr      .u0
.uc:    call    PPPOP
        ELSE
        jr      nz,.u0
        ENDIF
        ENDIF
        IF !FPST
.uc:    xor     a
        ld      (PPOK),a
        ENDIF
.u0:
        ENDIF
        IF FUST
        pop     hl
        ld      (SCORE2+1),hl           ; SCORE2, PHASE
        IF !FZKP
        pop     hl
        ld      (ZK+3),hl
        pop     hl
        ld      (ZK+1),hl
        ENDIF
        pop     hl
        ld      (SCORE+1),hl
        pop     hl
        ld      (HMC),hl
        pop     hl
        ld      (CASTL),hl
        ELSE
        exx                             ; the copy in the alternate set
        IF FCEL
        ld      hl,0
.undop:
        ELSE
        ld      hl,(UNDOP)
        ENDIF
        ld      de,CASTL                ; the state and the victim back
        REPT    UNDLEN
        ldi
        ENDR
        ld      bc,-(UNDLEN + 16)       ; UNDOP - 16: the record before
        add     hl,bc
        ld      (UNDOP),hl
        exx
        ENDIF
        ld      a,e
        ld      h,BRDH
        ld      l,b
        ld      d,(hl)                  ; D = the piece on 'to'
        ld      (hl),0
        IF FFLG
        and     47h                     ; FFLG: neither a castling nor a promotion
        JOFT    z,.um0
        and     7
        jr      z,.uca
        ELSE
        and     7
        jr      z,.um0
        ENDIF
        IF FPC
        ld      a,d                     ; a promotion: the pawn returns; FPC: the promoted
        or      EPCNL                   ; piece D leaves the piece counts, the pawn of its colour
        ld      l,a                     ; comes back into them
        ld      h,EPCNH
        dec     (hl)
        IF NMAT
        ld      a,d                     ; the men's worth as before
        call    MATCHG
        ld      a,d
        and     8
        or      1
        call    MATCH2
        ld      a,d
        or      EPCNL
        ld      h,EPCNH
        ENDIF
        and     0F8h
        or      1
        ld      l,a
        inc     (hl)
        and     0Fh
        ld      d,a                     ; D = the pawn
        ld      h,BRDH                  ; H, L = BRD's 'to' again
        ld      l,b
        ELSE
        ld      a,d                     ; a promotion: the pawn returns
        and     8
        or      1
        ld      d,a
        ENDIF
.um0:   inc     h
        ld      a,(hl)                  ; the mover's slot
        ld      l,c
        ld      (hl),a
        dec     h
        ld      (hl),d
        ld      l,a
        ld      h,PLISTH
        ld      (hl),c
        ld      a,(MCAP)
        or      a
        jr      z,.um1
        ld      d,a                     ; D = the victim
        IF FPC
        or      EPCNL                   ; FPC: the victim back into the piece counts
        ld      l,a                     ; (H and L are set again at .um2)
        ld      h,EPCNH
        inc     (hl)
        IF FNUM
        ld      l,EPCNL                 ; all men
        inc     (hl)
        ENDIF
        IF NMAT
        ld      a,d
        call    MATCH2
        ENDIF
        ENDIF
        ld      a,b                     ; the victim returns: to 'to', or for
        bit     7,e                     ; e.p. to the target's file on the
        JRF      z,.um2                  ; mover's rank
        xor     c
        and     0Fh
        xor     c
.um2:   ld      l,a
        ld      h,BRDH
        ld      (hl),d
        inc     h
        ld      a,(MCSL)
        ld      (hl),a
        ld      h,PLISTH
        ld      d,l
        ld      l,a
        ld      (hl),d
.um1:
        IF !FFLG
        bit     6,e
        call    nz,UNCAST
        ENDIF
        ld      hl,STM
        ld      a,(hl)
        xor     8
        ld      (hl),a
        IF FUST
        jp      (ix)
        IF FFLG
.uca:   push    bc                      ; castling: the rook first, the king's own squares after it
        push    de
        call    UNCAST
        pop     de
        pop     bc
        ld      h,BRDH
        ld      l,b
        jr      .um0
        ENDIF
UNCAST: ld      a,b                     ; B = the king's 'to'
        ELSE
        ret
        IF FFLG
.uca:   push    bc                      ; castling: the rook first, the king's own squares after it
        push    de
        call    UNCAST
        pop     de
        pop     bc
        ld      h,BRDH
        ld      l,b
        jr      .um0
        ENDIF
UNCAST: ld      a,b                     ; B = the king's 'to'
        ENDIF
        ld      b,a
        and     0Fh
        cp      6
        ld      a,b
        jr      nz,.qside
        dec     a                       ; O-O: f -> h
        ld      b,a
        add     a,2
        ld      c,a
        jr      MOVPC
.qside: inc     a                       ; O-O-O: d -> a
        ld      b,a
        sub     3
        ld      c,a
; MOVPC - the piece on square B to the empty square C (board and slot). Out: D = piece, E = slot. Clobbers F, DE, HL.
MOVPC:  ld      h,BRDH
        ld      l,b
        ld      d,(hl)
        ld      (hl),0
        inc     h
        ld      e,(hl)
        ld      l,c
        ld      (hl),e
        dec     h
        ld      (hl),d
        ld      l,e
        ld      h,PLISTH
        ld      (hl),c
        ret

        IF FPBB
;------------------------------------------------------------------------------
; The pawns' placement PBB (FPBB): one byte per rank and colour at PBB + 2 x
; rank + colour (colour 0 White, 1 Black), one bit per file, the rank masks
; PBPASS tests the passers on. MAKE and UNMAKE toggle the bits of every pawn
; a move takes off or puts on a square, but only while ENDG = 80h: PPEV, the
; only reader, runs only then, and ENDG changes only at THINK's SETEND, after
; which PBSET builds PBB from the board. The cost falls on the end game's pawn moves and pawn captures:
; PBT about 150 T a bit on the Z80.
;
; PBT: toggle the pawn on square A AND 77h of the colour A AND 08h (0 White,
; 8 Black: the 0x88 square's free bit 3 carries it). Works in the alternate
; registers, which MAKE and UNMAKE clobber anyway. Clobbers A, F, BC', HL'.
;------------------------------------------------------------------------------
PBT:    exx
        ld      c,a
        and     7
        or      LOW PBBIT
        ld      l,a
        ld      h,HIGH PBB
        ld      b,(hl)                  ; B' = the file's bit
        ld      a,c
        rrca
        rrca
        rrca
        rrca                            ; the rank in bits 0-2, the colour in bit 7
        and     87h
        rlca                            ; 2 x rank + colour
        or      LOW PBB
        ld      l,a
        ld      a,b
        xor     (hl)
        ld      (hl),a
        exx
        ret
; PBCAP (MKCORE, a capture by or of a pawn, ENDG 80h): the victim IYH off IYL when it is a pawn, then PBMV when
; the mover IXH is one. PBMV (MKCORE, a pawn's move): the pawn of IXH's colour leaves C (from) and, unless the flag
; IXL promotes it, arrives on B (to). Keep BC, DE, HL (H: MKCORE's victim code). Clobbers A, F.
PBCAP:  ld      a,iyh
        and     7
        dec     a
        jr      nz,.c1                  ; the victim is no pawn
        ld      a,iyh
        and     8
        or      iyl
        call    PBT
.c1:    ld      a,ixh
        and     7
        dec     a
        ret     nz                      ; the mover is no pawn
PBMV:   ld      a,ixh
        and     8
        or      c
        call    PBT
        ld      a,ixl
        and     7
        ret     nz                      ; a promotion: no pawn arrives
        ld      a,ixh
        and     8
        or      b
        jp      PBT
; PBUN (UNMAKE, after a capture or a pawn move, ENDG 80h; the board as the move left it): the same bits again. In:
; C = from, B = to, E = the flag, the record at UNDOP. Out: NZ when a pawn moved or was taken (FPPX's tests), Z
; when neither. Keeps BC, E. Clobbers A, F, D, HL.
PBUN:   ld      h,BRDH
        ld      l,b
        ld      d,(hl)                  ; D = the piece on 'to'
        ld      a,e
        and     7
        jr      nz,.u2                  ; a promotion: a pawn moved, none arrived
        ld      a,d
        and     7
        dec     a
        jr      nz,.u3                  ; no pawn moved: the victim decides
        ld      a,d
        and     8
        or      b
        call    PBT                     ; the pawn leaves 'to'
.u2:    ld      a,d
        and     8
        or      c
        call    PBT                     ; and stands on 'from' again
        call    .u3                     ; (and a pawn it took)
        or      1                       ; NZ
        ret
.u3:    ld      hl,(UNDOP)              ; the victim, in the move's record (records are 16-aligned)
        ld      a,l
        or      MCAP - CASTL
        ld      l,a
        ld      d,(hl)
        ld      a,d
        and     7
        cp      1
        jr      nz,.u5                  ; none, or no pawn: Z
        ld      a,b                     ; its square: 'to', or for e.p. the target's file on the mover's rank
        bit     7,e
        jr      z,.u4
        xor     c
        and     0Fh
        xor     c
.u4:    ld      l,a
        ld      a,d
        and     8
        or      l
        call    PBT
        or      1                       ; NZ
        ret
.u5:    xor     a
        ret
        ASSERT  (UNDO & 0Fh) == 0 && (MCAP - CASTL) < 16
        ENDIF

;------------------------------------------------------------------------------
; EVAL (without FTP) - HL = 8000h + the value for the side to move
;
; SCORE plus the kings' tables (middle or end game by ENDG), signed for the
; side to move. Scores are biased by 8000h, so an unsigned compare orders them
; and 0 - x negates them, as in CalcSim Chess Poly-88.
;------------------------------------------------------------------------------
        IF FTP
;------------------------------------------------------------------------------
; EVAL (FTP, the 2026.1 build) - the tapered evaluation, bit for bit CalcSim Chess C64's
;
; Middle game mg = SCORE + the kings' middle-game table (KPST + 08h + sq); end
; game eg = SCORE2 + the kings' end-game table (KPST + 80h + sq, t11's second
; set, repacked by tools/pstgen.py). CalcSim Chess C64 keeps the kings inside both
; scores; here they are added at EVAL: the 16-bit sums are the same. Then,
; with the phase p = PHASE (N + B + 2 R + 4 Q of both sides) and
; q = min(p, 24) div 3 (0-8) [1]:
;   RV = eg + floor((mg - eg) x q / 8)
; computed as CalcSim Chess C64 computes it, so that every intermediate is the same
; 16-bit value (exact while 3 x |mg - eg| < 32768): q = 8 is mg, q = 0 is eg;
; q = 1, 2, 4 shift d = mg - eg right by 3, 2, 1 bits and q = 3 shifts 3d by
; 3; q = 5, 6, 7 use the mirror identity eg + floor(d q / 8) = mg + floor(-d
; (8 - q) / 8) on e = eg - mg (k = 8 - q = 3, 2, 1). Each shift is arithmetic
; (SRA, RR: floor), where the 6510 needs CMP #80h / ROR for the same result.
; Shifts, not MULUB: the R800's multiplier would need the same sign handling
; and saves nothing at two or three shifts. Then the end-game terms (passed
; pawns, mop-up), the 50-move pressure, the side's sign, the bitbase, the bias.
;
;   In:       SCORE, SCORE2, PHASE, ENDG, the kings' squares, STM, HMC.
;   Out:      HL = 8000h + the value for the side to move.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   459 T-states per search node on the Z80, 175 cycles on the R800.
;
; [1] Chess Programming Wiki, "Tapered Eval",
;     https://www.chessprogramming.org/Tapered_Eval
;------------------------------------------------------------------------------
        IF FNET = 2
        INCLUDE "netev.asm"
        ELSE
EVALQ   EQU     EVAL                    ; (one evaluation for every caller; netev.asm tells them apart)
EVALC   EQU     EVAL
EVALD   EQU     EVAL
EVALN   EQU     EVAL
        IF FNET
EVAL:   ld      a,(PHASE)
        cp      3
        jr      nc,EVNET
        ld      c,a                     ; FDEAD's rule, as below
        ld      a,(EPCN+1)
        ld      b,a
        ld      a,(EPCN+9)
        or      b
        jr      nz,EVNET
        ld      a,c
        cp      2
        jr      c,.dead
        ld      a,(EPCN+2)
        ld      b,a
        ld      a,(EPCN+10)
        or      b
        cp      2
        jr      nz,EVNET
.dead:  ld      hl,8000h
        ret
        ENDIF
        ENDIF
        IF FNET
        IF FCEL
EVNET:  ld      a,0
        ELSE
EVNET:  ld      a,(ENDG)                ; DE = the network's value for White; the mop-up stays beside it: without it the
        ENDIF
        cp      80h                     ; network's games of K + Q and K + R v K end in fifty-move draws
        call    z,MUEV
        JOFT    EVHM
        ELSE
EVAL:
        IF FKEV
        ld      hl,(SCORE)              ; (FKEV) the kings' table values are in SCORE and SCORE2
        ld      de,(SCORE2)             ; (VTINIT, MAKE): HL = mg, DE = eg
        ELSE
        ld      de,(SCORE)              ; mg = SCORE + Kmg(white king) - Kmg(black king, mirrored)
        ld      h,KPSTH
        ld      a,(PLIST)
        or      08h
        ld      l,a
        ld      a,(hl)
        ADDSXM                          ; (inline)
        ld      a,(PLIST+16)
        xor     78h                     ; (sq XOR 70h) OR 08h: bit 3 of a square is 0
        ld      l,a
        ld      a,(hl)
        SUBSXM
        push    de
        ld      de,(SCORE2)             ; eg = SCORE2 + Keg(white king) - Keg(black king, mirrored)
        ld      a,(PLIST)
        or      80h
        ld      l,a
        ld      a,(hl)
        ADDSXM                          ; (inline)
        ld      a,(PLIST+16)
        xor     0F0h                    ; (sq XOR 70h) OR 80h: bit 7 of a square is 0
        ld      l,a
        ld      a,(hl)
        SUBSXM
        pop     hl                      ; HL = mg, DE = eg
        ENDIF
EVALX:                                  ; (FPMK enters here with HL = mg, DE = eg)
        ld      a,(PHASE)
        cp      24
        jr      nc,.q8                  ; phase 24 and up: q = 8, RV = mg
        cp      15
        jr      c,.eside                ; phase 0-14: q <= 4, on d = mg - eg
        ex      de,hl                   ; phase 15-23: on e = eg - mg, base mg
        or      a
        sbc     hl,de                   ; HL = e (A = the phase still)
        cp      21
        jr      nc,.k1                  ; 21-23: q = 7, k = 1: e / 8
        cp      18
        jr      nc,.k2                  ; 18-20: q = 6, k = 2: e / 4
        ld      b,h                     ; 15-17: q = 5, k = 3: 3e / 8
        ld      c,l
        add     hl,hl
        add     hl,bc
.k1:    sra     h
        rr      l
.k2:    sra     h
        rr      l
        sra     h
        rr      l
        add     hl,de                   ; + mg
        jr      .q8
.eside: or      a
        sbc     hl,de                   ; HL = d = mg - eg
        cp      3
        jr      c,.q0                   ; 0-2: q = 0, RV = eg
        cp      6
        jr      c,.q1                   ; 3-5: q = 1: d / 8
        cp      9
        jr      c,.q2                   ; 6-8: q = 2: d / 4
        cp      12
        jr      nc,.q4                  ; 12-14: q = 4: d / 2
        ld      b,h                     ; 9-11: q = 3: 3d / 8
        ld      c,l
        add     hl,hl
        add     hl,bc
.q1:    sra     h
        rr      l
.q2:    sra     h
        rr      l
.q4:    sra     h
        rr      l
        add     hl,de                   ; + eg
        jr      .q8
.q0:
        IF FDEAD
;  FDEAD: with no pawn on the board PHASE 0 is K v K, PHASE 1 K + one minor piece v K, and PHASE 2 with two knights
;  of one side K + N + N v K. None of them can be forced to mate: a draw, where the tables gave K + B v K 267, K + N v K
;  246 and K + N + N v K 521, so that the engine refused a capture that led there (calcsim #4520). A mate that the
;  search finds in K + N + N v K still counts. Only EVAL's PHASE 0-2 path pays for the test.
        ld      c,a                     ; C = the phase
        ld      a,(EPCN+1)              ; a pawn on the board: not dead
        ld      b,a
        ld      a,(EPCN+9)
        or      b
        jr      nz,.qlive
        ld      a,c
        cp      2
        jr      c,.qdead
        ld      a,(EPCN+2)              ; both sides' knights ORed: 2 only for two knights of one side
        ld      b,a
        ld      a,(EPCN+10)
        or      b
        cp      2
        jr      nz,.qlive
.qdead: ld      hl,8000h
        ret
.qlive:
        ENDIF
        ex      de,hl                   ; HL = eg
.q8:    ex      de,hl                   ; DE = RV, white's view
EVNET:                                  ; (FNET's engine has the network's value here)
        ld      a,(ENDG)                ; the end-game terms (ENDG still from SETEND; the 6510's PPMG 0
        cp      80h                     ; order: PPEV1, then MUEV; both are sums)
        jr      nz,EVHM
        IF FPP
        call    PPEV                    ; FPP: passed pawns
        ENDIF
        IF FMU
        call    MUEV                    ; FMU: the mop-up
        ENDIF
        jr      EVHM
        ENDIF
        ELSE
; EVAL without FTP: the untapered evaluation (the note before IF FTP above):
; SCORE plus the two kings' table values for ENDG's phase, from the side to
; move's view, biased by 8000h (HL).
EVAL:   ld      a,(ENDG)
        ld      c,a
        ld      de,(SCORE)
        ld      a,(PLIST)               ; white king
        add     a,c
        ld      l,a
        ld      h,KPSTH
        ld      a,(hl)
        call    ADDSX
        ld      a,(PLIST+16)            ; black king, mirrored
        xor     70h
        add     a,c
        ld      l,a
        ld      a,(hl)
        neg
        call    ADDSX
        IF FPP | FMU
        ld      a,c                     ; the end-game terms (C = ENDG still; ADDSX keeps C), white's
        cp      80h                     ; view, before the side's sign
        jr      nz,EVHM
        IF FPP
        call    PPEV                    ; FPP: passed pawns
        ENDIF
        IF FMU
        call    MUEV                    ; FMU: the mop-up
        ENDIF
        ENDIF
        ENDIF
EVHM:
        IF FHM
        IF FEVI
        ld      a,(HMC)                 ; (FEVI) HMEV's clock test inline: no call at HMC 0
        or      a
        call    nz,HMEV.hm
        ELSE
        call    HMEV                    ; FHM: the last term, white's view (after the end-game terms)
        ENDIF
        ENDIF
EVSGN:  ld      a,(STM)
        or      a
        IF FEVI
        jr      z,.ev1                  ; (FEVI) NEGDE inline
        xor     a
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
.ev1:
        ELSE
        call    nz,NEGDE
        ENDIF
        IF FKPK
        ld      a,(KPKON)               ; FKPK: a K+P v K root with the tables loaded
        or      a
        jp      nz,KPKEV
        ENDIF
EVSGT:  ld      hl,8000h + TEMPO
        add     hl,de
        ret
; ADDSX - DE += A, sign-extended (H and L kept; clobbers AF, B)
        IF FNUM = 1
; NUMTM: the side to move by the men at the root, into EVSGT (THINK, once a move)
NUMTM:  ld      a,(EPCN)
        add     a,LOW NUMTAB
        ld      l,a
        ld      h,HIGH NUMTAB
        ld      a,(hl)
        and     0F0h
        rrca
        rrca
        rrca
        ld      (EVSGT + 1),a
        ret
        ENDIF
        IF (!FNOD || MACH != 2) && !FNUM
ADDSX:  ld      b,a
        add     a,e
        ld      e,a
        ld      a,d
        adc     a,0
        ld      d,a
        ld      a,b
        or      a
        ret     p
        dec     d
        ret
        ENDIF
; NEGDE: DE = -DE (two's complement).
        IF !FNUM
NEGDE:  xor     a
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
        ret
        ENDIF
; NEGHL: HL = -HL.
NEGHL:  xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ret

        IF FHM
;------------------------------------------------------------------------------
; HMEV (FHM) - 50-move progress pressure, CalcSim Chess C64's term
;
; The last step of EVAL in white's view. With the half-move clock HMC > 0, a
; score of +HMT or more loses HMC x 2^HMS but never drops below +HMT;
; mirrored, a score of -HMT or less gains it but never rises above -HMT. HMT
; 150, HMS 1 (2 centipawns a half-move). A move that resets the clock (a
; capture, a pawn move) wins the amount back in the child, so a side that is
; ahead is pushed to make progress before the fifty-move rule (FIDE Laws of
; Chess, article 9.3) can save the defender.
;
;   In:       DE (white's view), HMC.  Out: DE.
;   Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
HMT     EQU     150                     ; (tunable) the threshold, centipawns
HMS     EQU     1                       ; (tunable) the slope as a shift: 2^HMS cp a halfmove
HMEV:
        IF !FNUM
        ld      a,(HMC)
        or      a
        ret     z                       ; no clock: nothing
        ENDIF
.hm:    ld      l,a
        ld      h,0
        REPT    HMS
        add     hl,hl                   ; HL = the penalty HMC << HMS (16 bits)
        ENDR
        bit     7,d
        jr      nz,.neg
        ld      a,e                     ; 0 <= RV < HMT: nothing
        cp      LOW HMT
        ld      a,d
        sbc     a,HIGH HMT
        ret     c
        ex      de,hl                   ; HL = RV, DE = the penalty
        or      a
        sbc     hl,de                   ; X = RV - penalty
        jp      m,.pc                   ; X < 0: HMT
        ld      de,HMT
        sbc     hl,de                   ; (CY = 0 here: RV >= penalty)
        jr      c,.pc                   ; X < HMT: HMT
        add     hl,de
        ex      de,hl                   ; DE = X
        ret
.pc:    ld      de,HMT
        ret
.neg:   ld      b,h                     ; BC = the penalty
        ld      c,l
        ld      hl,HMT
        add     hl,de                   ; RV + HMT
        bit     7,h
        jr      nz,.n1                  ; RV < -HMT
        ld      a,h
        or      l
        ret     nz                      ; -HMT < RV < 0: nothing
.n1:    ex      de,hl                   ; HL = RV
        add     hl,bc                   ; X = RV + penalty
        bit     7,h
        jr      z,.nc                   ; X >= 0: -HMT
        ex      de,hl                   ; DE = X
        ld      hl,HMT
        add     hl,de                   ; X + HMT
        bit     7,h
        ret     nz                      ; X < -HMT: X
        ld      a,h
        or      l
        ret     z                       ; X = -HMT
.nc:    ld      de,-HMT                 ; -HMT < X: -HMT
        ret
        ENDIF

        IF FPP
;------------------------------------------------------------------------------
; PPEV (FPP) - passed pawns in the end game, CalcSim Chess C64's term as LEO III has it
;
; EVAL calls it in the end game only (ENDG = 80h). DE (white's view) +=
; PPV[r] for each passed white pawn on rank r (1-6), -= PPV[7 - r] for each
; passed black pawn; a pawn is passed when no enemy pawn stands ahead of it on
; its own file or a neighbouring one. PPV (end-game half): 0 0 10 15 25 40 60
; 0. Two scans of the slots: the rank bits per file (PPW, PPB; index file + 1,
; the edges 0), then each pawn's test against the enemy masks of three files.
;
; The kept term. The value depends only on the pawns (ENDG is fixed for a
; search), so PPEV keeps it (PPCV) while PPOK = 1; MAKE clears PPOK at a
; capture or a pawn move, UNMAKE when the move it takes back was one (HMC = 0
; before the record comes back), CALCSC and THINK always. CalcSim Chess C64 has the
; same cache. Added on 11 Dec 2026: the mate set, mostly endings, went from
; 15,215 to 11,594 T-states per node (-24 %) with every node count unchanged.
; No pawn on the board (EPCN): 0, nothing kept.
;
;   In:       DE, the slots, PPOK/PPCV.  Out: DE.
;   Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
PPEV:
        IF FPST
        ld      hl,(PPSP)               ; (FPST) the path's kept term: its kings and side, its value, its pawn part
        ld      a,(hl)
        or      a
        jr      z,.new
        ld      a,(PLIST)
        inc     l
        cp      (hl)
        jr      nz,.kp
        ld      a,(PLIST+16)
        inc     l
        cp      (hl)
        jr      nz,.kp
        ld      a,(PHASE)               ; (FPPS, below)
        or      a
        jr      nz,.hit
        ld      a,(STM)
        inc     l
        cp      (hl)
        jr      nz,.kp
.hit:   ld      a,l
        or      3
        inc     a
        ld      l,a
        ld      a,(hl)
        add     a,e
        ld      e,a
        inc     l
        ld      a,(hl)
        adc     a,d
        ld      d,a
        ret
.kp:    push    de                      ; (FPPC, below)
        ld      a,l
        or      7
        ld      l,a
        ld      d,(hl)
        dec     l
        ld      e,(hl)
        jp      .kq
        ELSE
        ld      a,(PPOK)                ; the term kept since it was made: no capture or pawn
        or      a                       ; move made or taken back since (the 6510's PPOK)
        jr      z,.new
        IF FPPK
        ld      a,(PLIST)               ; (FPPK) the term depends on the kings too: a hit needs
        ld      hl,PKKW                 ; both where they stood (PKKW, PKKB)
        cp      (hl)
        jr      nz,.kp
        ld      a,(PLIST+16)
        inc     l
        cp      (hl)
        jr      nz,.kp
        IF PEND & 2
        IF FPPS
        ld      a,(PHASE)               ; (FPPS) PKSQ reads the side only at PHASE 0, and while the
        or      a                       ; term is kept PHASE stays 0 or stays above it (it changes
        jr      nz,.hit                 ; only at a capture or a promotion, which clear PPOK or,
        ENDIF                           ; with FPPX, keep it only above 0)
        ld      a,(STM)                 ; (PEND) and the side to move: the rule of the square reads it
        inc     l
        cp      (hl)
        jr      nz,.kp
        ENDIF
        ENDIF
.hit:   ld      hl,(PPCV)
        add     hl,de
        ex      de,hl
        ret
        IF FPPC
; (FPPC) The same pawns with other kings or another side to move: only the kings' part again, PKONE over the kept
; passers (PPLST) on the kept pawn part PPCV0. A sum of 16-bit terms in another order: the same value, so the trees
; are those of FPPK and PEND without FPPC.
.kp:    push    de
        ld      de,(PPCV0)
        jp      .kq
        ELSE
.kp:    EQU     .new
        ENDIF
        ENDIF
.new:   ld      h,EPCNH
        ld      l,EPCNL+1
        ld      a,(hl)
        ld      l,EPCNL+9
        or      (hl)
        ret     z                       ; no pawn: no term (and nothing kept, as the 6510)
        push    de                      ; the term is summed from 0 in DE, then kept in PPCV
        IF FPBB
        ld      a,(PBON)                ; (FPBB) the pawn part from the kept placement (PBPASS), on at .pbd
        or      a
        jp      nz,PBPASS
        ENDIF
        IF FPPF
; (FPPF) One scan of the slots, the pawns' slots onto the stack, then the passer test over those pawns only.
; The masks hold, by file + 1 (edges 0), the highest "advance against the other side" of each side's pawns:
; PPB the black pawns' rank x 16, PPW the white pawns' (7 - rank) x 16. A white pawn on rank r is passed when
; PPB of its file and both neighbours is at most 16 r (no black pawn above it), a black pawn when PPW is at most
; 16 (7 - r) (no white pawn below it): the passers of the rank-bit masks below, so the same value.
        ld      hl,0                    ; the masks: 0 (ten word stores: 170 T against the loop's 540)
        ASSERT  PPB = PPW + 10
        ld      (PPW),hl
        ld      (PPW+2),hl
        ld      (PPW+4),hl
        ld      (PPW+6),hl
        ld      (PPW+8),hl
        ld      (PPW+10),hl
        ld      (PPW+12),hl
        ld      (PPW+14),hl
        ld      (PPW+16),hl
        ld      (PPW+18),hl
        push    hl                      ; the end mark: slot 0 (a king's, never a pawn's)
        IF FPPL
; (FPPL) Only the slots that held a pawn when CALCSC last set the position up (PWSL, 0-terminated): MAKE never
; puts a pawn into another slot (a pawn keeps its slot until it is taken or promotes), so they are a superset of
; the pawns' slots now.
        ld      d,BRDH
        ld      bc,PWSL
.s1:    ld      a,(bc)                  ; the next slot (0: the end)
        or      a
        jr      z,.s1e
        inc     c
        ld      l,a
        ld      h,PLISTH
        ld      e,(hl)                  ; its square (0CCh, taken: BRD's off-board byte 80h)
        ld      a,(de)
        and     7
        dec     a
        jr      nz,.s1                  ; no pawn there now (taken, or promoted)
        IF FPPY
; (FPPY) the same masks with HL for the mask's address: BC stays the list's pointer, and the test gets square and slot
        ld      a,l
        ld      h,e
        push    hl
        ld      h,HIGH PPW
        and     10h
        ld      a,e
        jr      nz,.s1b
        and     7                       ; white: (7 - rank) x 16 into PPW + file + 1
        add     a,LOW PPW + 1
        ld      l,a
        ld      a,e
        cpl
        and     70h
        cp      (hl)
        jr      c,.s1                   ; the mask keeps the highest
        ld      (hl),a
        jr      .s1
.s1b:   and     7                       ; black: rank x 16 into PPB + file + 1
        add     a,LOW PPB + 1
        ld      l,a
        ld      a,e
        and     70h
        cp      (hl)
        jr      c,.s1
        ld      (hl),a
        jr      .s1
        ELSE
        push    hl                      ; the pawn's slot, for the test
        push    bc
        ENDIF
        ELSE
        ld      hl,PLIST+31             ; slots 31 .. 1 (16, the black king, is no pawn either)
        ld      d,BRDH
.s1:    ld      e,(hl)                  ; the slot's square (0CCh, taken: BRD's off-board byte 80h)
        ld      a,(de)
        and     7
        dec     a
        jr      nz,.s1n                 ; not a pawn
        push    hl                      ; the pawn's slot, for the test
        ENDIF
        IF !FPPY
        ld      b,HIGH PPW
        ld      a,e
        and     7
        bit     4,l
        jr      nz,.s1b
        add     a,LOW PPW + 1           ; white: (7 - rank) x 16 into PPW + file + 1
        ld      c,a
        ld      a,e
        cpl
        jr      .s1u
.s1b:   add     a,LOW PPB + 1           ; black: rank x 16 into PPB + file + 1
        ld      c,a
        ld      a,e
.s1u:   and     70h
        ld      e,a
        ld      a,(bc)
        cp      e
        jr      nc,.s1n                 ; the mask keeps the highest
        ld      a,e
        ld      (bc),a
        ENDIF
        IF FPPL
        IF !FPPY
.s1n:   pop     bc
        jr      .s1
        ENDIF
.s1e:
        ELSE
.s1n:   dec     l
        jr      nz,.s1
        ENDIF
        ld      de,0
        IF FPPC
        IF FPST
        ld      hl,(PPSP)
        ld      a,l
        or      8
        ld      l,a
        ld      (hl),e
        ELSE
        ld      a,e
        ld      (PPLST),a               ; (FPPC) no passer listed yet
        ENDIF
        ENDIF
        IF PEND & 1
        call    PENDA                   ; (PEND bit 0) a pawn ending: DE = (white's pawns - black's) x 2^PESS
        ENDIF
        IF FPPY
.s2:    pop     bc                      ; C = a pawn's slot, or the end mark 0; B = its square
        ld      a,c
        or      a
        jr      z,.s2e
        ELSE
.s2:    pop     hl                      ; a pawn's slot (L), lowest first, or the end mark 0
        ld      a,l
        or      a
        jr      z,.s2e
        ld      c,a                     ; C = the slot
        ld      b,(hl)                  ; B = its square
        ENDIF
        ld      h,HIGH PPW
        ld      a,b
        and     7
        bit     4,c
        jr      nz,.s2b
        add     a,LOW PPB               ; white: PPB of the files f - 1 .. f + 1
        ld      l,a
        ld      a,b
        and     70h                     ; rank x 16
        cp      (hl)
        jr      c,.s2
        inc     l
        cp      (hl)
        jr      c,.s2
        inc     l
        cp      (hl)
        jr      c,.s2                   ; a black pawn above it
        rrca
        rrca
        rrca
        rrca
        call    PPVAL                   ; + PPV[r]
        add     a,e
        ld      e,a
        jr      nc,.s2w
        inc     d
.s2w:   call    PPADD
        jr      .s2
.s2b:   add     a,LOW PPW               ; black: PPW of the files f - 1 .. f + 1
        ld      l,a
        ld      a,b
        cpl
        and     70h                     ; (7 - rank) x 16
        cp      (hl)
        jr      c,.s2
        inc     l
        cp      (hl)
        jr      c,.s2
        inc     l
        cp      (hl)
        jr      c,.s2                   ; a white pawn below it
        rrca
        rrca
        rrca
        rrca
        call    PPVAL                   ; - PPV[7 - r]
        ld      b,a
        ld      a,e
        sub     b
        ld      e,a
        jr      nc,.s2k
        dec     d
.s2k:   call    PPADD
        jr      .s2
.s2e:
        ELSE
        ld      de,0
        IF FPPC
        ld      a,e
        ld      (PPLST),a               ; (FPPC) no passer listed yet
        ENDIF
        IF PEND & 1
        call    PENDA                   ; (PEND bit 0) a pawn ending: DE = (white's pawns - black's) x 2^PESS
        ENDIF
        ld      hl,PPW                  ; the masks: 0
        ld      b,20
        xor     a
.cl:    ld      (hl),a
        inc     l
        djnz    .cl
        ld      c,1                     ; scan 1: slots 1-15 white, 17-31 black
.s1:    call    PPSLOT
        jr      nc,.s1n                 ; not a pawn
        ld      a,(hl)                  ; HL = the pawn's file entry, B = its rank bit
        or      b
        ld      (hl),a
.s1n:   inc     c
        ld      a,c
        cp      16
        jr      nz,.s1b
        inc     c                       ; (slot 16: the black king)
.s1b:   cp      32
        jr      nz,.s1
        ld      c,1                     ; scan 2: each pawn against the enemy masks
.s2:    call    PPSLOT
        jr      nc,.s2n
        push    de
        ld      a,c
        cp      16
        jr      nc,.blk
        ld      de,PPB - PPW            ; white: the black pawns of the files f - 1 .. f + 1
        add     hl,de                   ; (HL = PPW + f + 1 -> PPB + f + 1)
        dec     l
        ld      a,(hl)
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        pop     de
        ld      hl,PPAHD                ; ahead of rank r
        call    PPRT                    ; A AND PPAHD[r]; Z: passed, L = r
        jr      nz,.s2n
        ld      a,l                     ; + PPV[r]
        call    PPVAL
        add     a,e
        ld      e,a
        IF FPPK
        jr      nc,.s2w
        inc     d
        IF FPPC
.s2w:   call    PPADD                   ; (FPPC) listed; PKONE runs over the list below
        ELSE
.s2w:   call    PKONE                   ; (FPPK) the kings' distances to its stop square
        ENDIF
        ELSE
        jr      nc,.s2n
        inc     d
        ENDIF
        jr      .s2n
.blk:   ld      de,PPW - PPB            ; black: the white pawns of the files f - 1 .. f + 1
        add     hl,de
        dec     l
        ld      a,(hl)
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        pop     de
        ld      hl,PPBEH                ; behind rank r (towards rank 1)
        call    PPRT
        jr      nz,.s2n
        ld      a,l                     ; - PPV[7 - r]
        xor     7
        call    PPVAL
        ld      b,a
        ld      a,e
        sub     b
        ld      e,a
        jr      nc,.s2k
        dec     d
.s2k:
        IF FPPK
        IF FPPC
        call    PPADD
        ELSE
        call    PKONE                   ; (FPPK)
        ENDIF
        ENDIF
.s2n:   inc     c
        ld      a,c
        cp      16
        jr      nz,.s2b
        inc     c
.s2b:   cp      32
        jr      nz,.s2
        ENDIF
        IF FPBB
.pbd:                                   ; (FPBB) PBPASS's result joins here
        ENDIF
        IF FPPC
        IF FPST
        ld      hl,(PPSP)
        ld      a,l
        or      6
        ld      l,a
        ld      (hl),e
        inc     l
        ld      (hl),d
        ELSE
        ld      (PPCV0),de              ; (FPPC) the pawn part, then the kings' part over the list
        ENDIF
.kq:    call    PPKQ                    ; DE += PKONE of each kept passer (ppk.asm)
        ENDIF
        IF FPST
        ld      hl,(PPSP)               ; (FPST) kept: the mark, the kings, the side to move, the value
        ld      (hl),1
        inc     l
        ld      a,(PLIST)
        ld      (hl),a
        inc     l
        ld      a,(PLIST+16)
        ld      (hl),a
        inc     l
        ld      a,(STM)
        ld      (hl),a
        inc     l
        ld      (hl),e
        inc     l
        ld      (hl),d
        ELSE
        ld      (PPCV),de               ; kept: PPOK = 1
        ld      a,1
        ld      (PPOK),a
        ENDIF
        IF FPPK && !FPPC                ; (FPPK) the kings the kept term was made for (with FPPC: PPKQ keeps them)
        ld      a,(PLIST)
        ld      (PKKW),a
        ld      a,(PLIST+16)
        ld      (PKKB),a
        IF PEND & 2
        ld      a,(STM)
        ld      (PKST),a
        ENDIF
        ENDIF
        pop     hl
        add     hl,de                   ; DE = RV + the term
        ex      de,hl
        ret
        IF !FPPF
; PPSLOT - CY = slot C holds a pawn of its side (code 1 in slots 1-15, 9 in
; 17-31); then HL = its mask entry (PPW or PPB + file + 1), B = its rank bit,
; and PPRK = its rank. Clobbers A.
PPSLOT: ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        cp      0CCh
        ret     z                       ; captured (Z, NC)
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        and     7
        cp      1
        jr      z,.p
        or      a                       ; NC
        ret
.p:     ld      a,l                     ; the rank: bits 4-6
        rrca
        rrca
        rrca
        rrca
        and     7
        ld      (PPRK),a
        ld      b,1                     ; its bit
        or      a
        jr      z,.p2
.p1:    sla     b
        dec     a
        jr      nz,.p1
.p2:    ld      a,l
        and     7
        add     a,LOW PPW + 1           ; PPW + file + 1, or PPB's for a black pawn
        bit     4,c                     ; (slots 16-31: black)
        jr      z,.p3
        add     a,PPB - PPW
.p3:    ld      l,a
        ld      h,HIGH PPW
        scf
        ret
; PPRT: A = the enemy mask AND (HL + the rank PPRK); Z: no enemy pawn there.
; Out: L = the rank. Clobbers H.
PPRT:   ld      b,a
        ld      a,(PPRK)
        add     a,l
        ld      l,a
        jr      nc,.r1
        inc     h
.r1:    ld      a,(hl)
        and     b
        ld      a,(PPRK)
        ld      l,a
        ret                             ; (LD keeps the flags of the AND)
        ENDIF
        IF FPBB
;------------------------------------------------------------------------------
; PBPASS - PPEV's pawn part from the kept placement PBB (FPBB)
;
; PPEV's recompute (FPPF's scan of the pawns' slots into per-file masks, then
; the passer test of each pawn) cost about 2,850 T on the Z80 and ran 0.20
; times a node on the 1,000 game positions: 4.0 % of the time. With the
; placement kept as rank masks (PBB, one bit per file), the passer test is a
; few mask operations per rank, as in bitboard programs: a white pawn on rank
; r is passed when no black pawn stands on its file or a neighbouring one on
; a rank above r. Going down from rank 6, C holds the files that no black
; pawn above covers (the complement of the black pawns' files spread by one
; file either way); White's passers on rank r are PBB[White, r] AND C. Black's
; mirror the test going up. Each passer adds PPV of its relative rank
; (16-bit sums, the same value in any order) and its slot (SLT of its square)
; joins PPLST for PPKQ, whose sum does not depend on the list's order either;
; PENDA's pawn-ending term is added last. So the value and the list are the
; scan's: the same trees.
;
; A pawn hash keyed by the same placement (128 entries of 32 bytes in the
; first bitbase segment's spare 4 KB) was built first and measured: 69 % hits
; on the game positions (a cold table per search), 780 T a hit; the direct
; computation costs about as much as a hit and needs no table, no segment and
; no 64 KB fallback.
;
;   In:       PBB (PBON = 1), the pushed DE (PPEV.new's frame).
;   Out:      DE = the pawn part, PPLST; continues at PPEV.pbd.
;   Clobbers: A, BC, DE, HL.
;------------------------------------------------------------------------------
        MACRO   PBWR r                  ; White's passers on rank r, then Black's pawns of rank r into C
        ld      a,(PBB + 2 * r)
        and     c
        ld      l,r << 4
        call    nz,PBPW
        IF r > 1
        ld      a,(PBB + 2 * r + 1)
        or      a
        call    nz,PBSPN
        ENDIF
        ENDM
        MACRO   PBBR r                  ; Black's passers on rank r, then White's pawns of rank r into C
        ld      a,(PBB + 2 * r + 1)
        and     c
        ld      l,r << 4
        call    nz,PBPB
        IF r < 6
        ld      a,(PBB + 2 * r)
        or      a
        call    nz,PBSPN
        ENDIF
        ENDM
PBPASS: ld      de,0
        ld      a,e
        ld      (PPLST),a               ; no passer listed yet
        dec     a
        ld      c,a                     ; C = 0FFh: no black pawn above rank 6
        PBWR    6
        PBWR    5
        PBWR    4
        PBWR    3
        PBWR    2
        PBWR    1
        ld      c,0FFh                  ; no white pawn below rank 1
        PBBR    1
        PBBR    2
        PBBR    3
        PBBR    4
        PBBR    5
        PBBR    6
        push    de                      ; + PENDA's pawn-ending term (PEND bit 0)
        ld      de,0
        call    PENDA
        pop     hl
        add     hl,de
        ex      de,hl
        jp      PPEV.pbd
; PBSPN: C = C AND NOT (A spread by one file either way): the files the pawns A (a bit per file) cover.
; Clobbers A, B.
PBSPN:  ld      b,a
        add     a,a
        or      b
        srl     b
        or      b
        cpl
        and     c
        ld      c,a
        ret
; PBPW / PBPB: the passers A (a bit per file, not 0) on the rank whose a-file square is L (rank r x 16): each
; adds PPV of its relative rank (White r, Black 7 - r) to DE, White's with +, Black's with -, and lists its slot
; (PPADD). Keep C. Clobbers A, B, HL.
PBPW:   ld      b,a
        ld      a,l
        rrca
        rrca
        rrca
        rrca                            ; r
        call    PBPV
        jr      PBPL
PBPB:   ld      b,a
        ld      a,l
        cpl
        rrca
        rrca
        rrca
        rrca
        and     7                       ; 7 - r
        call    PBPV
        neg
PBPL:   push    bc
        ld      c,a                     ; C = the signed value
        ld      h,SLTH
.l1:    srl     b
        jr      nc,.l3
        bit     7,c                     ; DE += C, sign-extended (the scan's 16-bit sums, in another order)
        jr      z,.l2
        dec     d
.l2:    ld      a,c
        add     a,e
        ld      e,a
        jr      nc,.l2a
        inc     d
.l2a:   push    hl
        push    bc
        ld      c,(hl)                  ; the passer's slot
        call    PPADD
        pop     bc
        pop     hl
.l3:    inc     l
        ld      a,b
        or      a
        jr      nz,.l1
        pop     bc
        ret
; PBPV: A = PPVE[A] (A = 0-7). Clobbers nothing else.
PBPV:   push    hl
        ld      hl,PPVE
        add     a,l
        ld      l,a
        jr      nc,.v1
        inc     h
.v1:    ld      a,(hl)
        pop     hl
        ret
; PBSET (THINK's set-up, after SETEND): in the end game PBB from the board and PBON = 1; else PBON = 0.
; Clobbers A, BC, HL, BC', HL'.
PBSET:  xor     a
        ld      (PBON),a
        ld      a,(ENDG)
        add     a,a
        ret     nc                      ; not the end game: PPEV does not run
        ld      hl,PBBIT                ; the file bits
        ld      a,1
        ld      b,8
.b1:    ld      (hl),a
        inc     l
        rlca
        djnz    .b1
        ld      l,LOW PBB               ; the placement: empty, then each pawn of the slots 1-31
        xor     a
        ld      b,16
.b2:    ld      (hl),a
        inc     l
        djnz    .b2
        ld      c,1
.b3:    ld      h,PLISTH
        ld      l,c
        ld      l,(hl)                  ; its square (0CCh, taken: BRD's off-board byte 80h)
        ld      h,BRDH
        ld      a,(hl)
        and     7
        dec     a
        jr      nz,.b4
        ld      a,c                     ; slots 16-31 are Black's: bit 4 -> the colour bit 3
        rrca
        and     8
        or      l
        call    PBT
.b4:    inc     c
        ld      a,c
        cp      32
        jr      nz,.b3
        ld      a,1
        ld      (PBON),a
        ret
        ENDIF
; PPVAL: A = PPV[A] (the end-game half). Clobbers H, L.
PPVAL:  ld      hl,PPVE
        add     a,l
        ld      l,a
        jr      nc,.v1
        inc     h
.v1:    ld      a,(hl)
        ret
        IF !FPPF
PPAHD:  DB      0FEh, 0FCh, 0F8h, 0F0h, 0E0h, 0C0h, 80h, 00h  ; the ranks above r
PPBEH:  DB      00h, 01h, 03h, 07h, 0Fh, 1Fh, 3Fh, 7Fh       ; the ranks below r
        ENDIF
PPVE:   DB      0, 0, 10, 15, 25, 40, 60, 0                   ; (tunable) by relative rank, the end game
        ENDIF

        IF FMU
;------------------------------------------------------------------------------
; MUEV (FMU) - the mop-up, CalcSim Chess C64's term
;
; EVAL calls it in the end game only (ENDG = 80h). DE (white's view) += the
; bonus of a side that
;   - has mating material: a rook or a queen, or a bishop and a knight, or two
;     bishops (MUCAN), and
;   - is 5 or more pawn units ahead (N, B 3, R 5, Q 9; MUMAT), against
;   - an opponent without pawns.
; Bonus = EPK1 x (the weak king's distance from the centre, file + rank, 0-6)
;       + EPK2 x (14 - the kings' distance, |file difference| + |rank
;         difference|): the strong side drives the king to the edge and
;         brings its own king closer, which a shallow search cannot see.
; Order as CalcSim Chess C64: nothing when both sides have pawns; white is tried first,
; black only when white does not qualify. CalcSim Chess C64's K+B+N v K corner term is
; not in LEO III or LEO IV and not here.
;
; The weights. LEO III used EPK1 4, EPK2 2. On 11 Dec 2026 a K+P v K game at
; the program's 5-second level queened on move 5 but mated only on ply 31; the same
; game replayed on the 6510 engine at equal depth gave the same moves, so it
; was the evaluation, not the port. Measured at 1,400 nodes a move (about 5 s
; on the MSX's Z80) on 40 random K+Q v K and 40 K+R v K positions, mate length
; in plies, mean / max: 4, 2 gave KQK 20.9 / 61 and KRK 24.9 / 49; 16, 8 gave
; 12.9 / 23 and 21.3 / 41, and the game mated on ply 23. CalcSim Chess C64 then adopted
; 16, 8 after its own self-play test, and 2026.1 ships them (with them, at most
; 6 x 16 + 14 x 8 = 208, still an 8-bit sum: MUBON).
;
;   In:       DE, EPCN, the kings' squares.  Out: DE.
;   Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
; EPK1/EPK2 can be set on the command line (-DEPK1=n -DEPK2=n), as CalcSim Chess C64's tunable symbols (the same
; product tables, 8 bits: 6 x EPK1 + 14 x EPK2 must stay below 256). LEO III: 4, 2.
        IFDEF EPK1
EPK1V   EQU     EPK1
        ELSE
EPK1V   EQU     16                      ; (LEO III: -DEPK1=4)
        ENDIF
        IFDEF EPK2
EPK2V   EQU     EPK2
        ELSE
EPK2V   EQU     8                       ; (LEO III: -DEPK2=2)
        ENDIF
        ASSERT  6 * EPK1V + 14 * EPK2V < 256
        MACRO   MUEVB
MUEV:   ld      h,EPCNH
        ld      l,EPCNL+1               ; white's pawns
        ld      a,(hl)
        or      a
        jr      z,.mu0
        ld      l,EPCNL+9               ; black's pawns
        ld      a,(hl)
        or      a
        ret     nz                      ; both sides have pawns: no term
.mu0:   ld      l,EPCNL                 ; the material of both sides
        call    MUMAT
        ld      (MUA),a
        ld      l,EPCNL+8
        call    MUMAT
        ld      (MUB),a
        ld      l,EPCNL+9               ; white mops up: black has no pawn,
        ld      a,(hl)
        or      a
        jr      nz,.mu2
        ld      l,EPCNL
        call    MUCAN                   ; white can mate,
        jr      nc,.mu2
        ld      a,(MUB)
        ld      b,a
        ld      a,(MUA)
        sub     b                       ; and is 5 or more ahead
        jr      c,.mu2
        cp      5
        jr      c,.mu2
        ld      a,(PLIST)               ; B = the strong king (white's), A = the weak
        ld      b,a
        ld      a,(PLIST+16)
        call    MUBON
        add     a,e                     ; DE += the bonus
        ld      e,a
        ret     nc
        inc     d
        ret
.mu2:   ld      h,EPCNH                 ; black mops up: white has no pawn,
        ld      l,EPCNL+1
        ld      a,(hl)
        or      a
        ret     nz
        ld      l,EPCNL+8
        call    MUCAN                   ; black can mate,
        ret     nc
        ld      a,(MUA)
        ld      b,a
        ld      a,(MUB)
        sub     b                       ; and is 5 or more ahead
        ret     c
        cp      5
        ret     c
        ld      a,(PLIST+16)            ; B = the strong king (black's), A = the weak
        ld      b,a
        ld      a,(PLIST)
        call    MUBON
        ld      c,a                     ; DE -= the bonus
        ld      a,e
        sub     c
        ld      e,a
        ret     nc
        dec     d
        ret
        ENDM
        MACRO   MUMATB
; MUMAT: A = 3 (N + B) + 5 R + 9 Q of the colour whose counts start at L
; (EPCNL or EPCNL + 8; H = EPCNH). 8 bits: the counts are small. Clobbers B, L.
MUMAT:  inc     l
        inc     l
        ld      a,(hl)                  ; knights (code 2)
        inc     l
        inc     l
        inc     l
        add     a,(hl)                  ; + bishops (code 5)
        ld      b,a
        add     a,a
        add     a,b                     ; 3 x the minor pieces
        ld      b,a
        inc     l
        ld      a,(hl)                  ; rooks (code 6): + 5 x
        add     a,a
        add     a,a
        add     a,(hl)
        add     a,b
        ld      b,a
        inc     l
        ld      a,(hl)                  ; queens (code 7): + 9 x
        add     a,a
        add     a,a
        add     a,a
        add     a,(hl)
        add     a,b
        ret
; MUCAN: CY = the colour whose counts start at L (EPCNL or EPCNL + 8; H =
; EPCNH) has mating material: a rook or a queen, two bishops, or a bishop and a
; knight. Clobbers A, L.
MUCAN:  ld      a,l
        or      6
        ld      l,a
        ld      a,(hl)                  ; rooks
        inc     l
        or      (hl)                    ; or queens
        jr      nz,.cy
        dec     l
        dec     l
        ld      a,(hl)                  ; bishops (code 5)
        or      a
        ret     z                       ; none: NC (OR clears the carry)
        cp      2
        jr      nc,.cy                  ; two or more
        ld      a,l
        and     0F8h
        or      2
        ld      l,a
        ld      a,(hl)                  ; one bishop: and a knight?
        or      a
        ret     z
.cy:    scf
        ret
        ENDM
        MACRO   MUBONB
; MUBON: A = the mop-up bonus for the weak king on square A (0x88) and the
; strong king on square B: MUT1[centre distance] + MUT2[the kings' distance].
; Clobbers B, C, H, L.
MUBON:  ld      c,a                     ; C = the weak king
        and     7
        call    MUCD
        ld      h,a                     ; H = its file's distance from the centre
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     7
        call    MUCD
        add     a,h                     ; + its rank's: 0-6
        ld      hl,MUT1
        add     a,l
        ld      l,a
        jr      nc,.c1
        inc     h
.c1:    ld      a,(hl)                  ; EPK1 x the centre distance
MUBONN: push    af                      ; (KBNB comes in here: C = the weak king)
        ld      a,b                     ; the kings' file difference
        and     7
        ld      l,a
        ld      a,c
        and     7
        sub     l
        jr      nc,.d1
        neg
.d1:    ld      l,a                     ; L = |file difference|
        ld      a,b                     ; the rank difference
        rrca
        rrca
        rrca
        rrca
        and     7
        ld      h,a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     7
        sub     h
        jr      nc,.d2
        neg
.d2:    add     a,l                     ; the distance 0-14
        ld      hl,MUT2
        add     a,l
        ld      l,a
        jr      nc,.c2
        inc     h
.c2:    pop     bc                      ; B = the centre term
        ld      a,(hl)                  ; EPK2 x (14 - the distance)
        add     a,b
        ret
; MUCD: A = the distance of file or rank A (0-7) from the centre: 3 2 1 0 0 1 2 3
MUCD:   cp      4
        jr      c,.lo
        sub     4
        ret
.lo:    cpl                             ; 3 - A = (255 - A) + 4 (mod 256)
        add     a,4
        ret
; The product tables (the 6510's EPM1, EPM2).
MUT1:
        DUP     7, I
        DB      (I * EPK1V) & 0FFh
        EDUP
MUT2:
        DUP     15, I
        DB      ((14 - I) * EPK2V) & 0FFh
        EDUP
        ENDM
        IF !FNOV                        ; (FNOV: in ovl.asm)
        MUEVB
        MUMATB
        MUBONB
        ENDIF
        ENDIF

;------------------------------------------------------------------------------
; SETEND - which king table: the end game when each side has no queen, or a
; queen and at most one minor piece (Michniewski's rule [1]). ENDG = 80h (end
; game) or 08h (middle game): the column offset of the king's table in KPST.
; Decided once per THINK at the root, as in CalcSim Chess Poly-88. SIDEOK tests one
; side (C = its first slot). Clobbers AF, BC, DE, HL.
;
; [1] T. Michniewski, "Simplified Evaluation Function", Chess Programming Wiki.
;------------------------------------------------------------------------------
        MACRO   SIDEOKB                 ; (SIDEOK's body: assembled here, or with FOVS in ovl.asm)
        ld      d,0                     ; D = queens
        ld      e,0                     ; E = other material (R 5, N/B 3)
        ld      b,16
.so1:   ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        cp      0CCh
        jr      z,.so3
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        and     7
        cp      7
        jr      nz,.so2
        inc     d
        jr      .so3
.so2:   cp      6
        jr      nz,.so2b
        ld      a,e
        add     a,5
        ld      e,a
        jr      .so3
.so2b:  cp      2
        jr      z,.minor
        cp      5
        jr      nz,.so3
.minor: ld      a,e
        add     a,3
        ld      e,a
.so3:   inc     c
        djnz    .so1
        ld      a,d
        or      a
        ld      a,1
        ret     z
        ld      a,e
        cp      4
        ld      a,1
        ret     c
        xor     a
        ret
        ENDM
        IF !FOVS
SIDEOK: SIDEOKB
        ENDIF
; SETEND: ENDG = 80h (the end-game king table) when both sides qualify by
; SIDEOK, else 08h.
        MACRO   SETENDB                 ; (SETEND's body: assembled here, or with FOVM in ovl.asm)
        ld      c,0
        call    SIDEOK
        ld      (MTMP),a
        ld      c,16
        call    SIDEOK
        ld      hl,MTMP
        and     (hl)
        ld      a,08h
        jr      z,.se1
        ld      a,80h
.se1:   ld      (ENDG),a
        ret
        ENDM
        IF !FOVM
SETEND: SETENDB
        ENDIF
