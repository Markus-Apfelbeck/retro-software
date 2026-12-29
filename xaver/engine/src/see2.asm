;==============================================================================
; see2.asm - the helpers of the static exchange evaluation (see.asm)
;
; Two routines: SEELVA finds the next capturer (the least valuable attacker),
; SEEBK backs the gain list up into the exchange's value. They were carried
; over from CalcSim Chess C64's 6510 SEE on 11 Dec 2026 with the rest of SEE, and are
; tested with it: equal trees on the 6510 and the Z80 (see.asm's header has the
; measurements). A third, SEEATK (does one piece attack the target?), was folded
; into SEELVA in 2026.2 (below).
;
; Placement. Until 2026.2 the code filled the gap that genc.asm's ALIGN 256
; leaves before its page-aligned table GCT, when the engine's program area had
; about 42 bytes left; the quiet-stage generator GENQ took that gap, and these routines now follow tt.asm.
;==============================================================================

        IF FSEE
;------------------------------------------------------------------------------
; SEELVA - the least valuable attacker of the target, for the side to capture
;
; Flips the side in IYH (SEE calls it once per capture, so the sides alternate),
; then walks that colour's 16 piece-list slots (PLIST, 0CCh marks a captured
; piece) and keeps the cheapest piece that attacks the target SEET on the board
; as it now stands (capturers already used are off BRD, which uncovers
; x-rays). A pawn ends the walk at once: nothing is cheaper. Ties go to the
; lowest slot, as on the 6510, so both engines pick the same capturer. The best
; value so far rides in IXH, its square in IXL.
;
;   In:       IYH = the side that captured last (0 White, 8 Black); SEET, BRD,
;             PLIST, ATK, DIRT.
;   Out:      carry set: C = the attacker's square, A = its value (SEEVS);
;             carry clear: no attacker. IYH = the side to capture now.
;   Clobbers: A, BC, DE, HL, IX, AF', flags (IY kept).
;   Cycles:   a slot rejected by the vector test: 24 instructions, 4 loads;
;             go d4: 7.2 slots visited per node, 183 Z80 T or 58 R800 cycles
;             per slot with entry, exit and hits included.
;
; The attack test (Xaver: 4.3 % less time a node on the Z80, 5.2 % on the R800; adopted). Until then SEELVA
; looked up each piece's value, skipped the pieces not cheaper than the best so
; far and called SEEATK (ATK's vector test, then the slider's line walk) for the
; rest: per SEE call about 35 slots and 26 SEEATK calls, almost all of them
; answered "not along this vector". The test is now inline and comes first, the
; value only for a piece that attacks. One table look-up answers the geometry
; for every piece kind: ATK, indexed by the 0x88 difference from - target +
; 77h (built by ATKINI and shared with the check test CHKQ), holds a bit for
; each piece code that can attack along that vector on an empty board;
; ATK[0F0h + code] gives the code's own bit. That AND rejects at once the
; victim's own slot (vector 0: ATK[77h] = 0) and a square emptied by the
; exchange (code 0), so the old explicit tests for both are gone. Pawns,
; knights and kings are then decided; a slider walks from the target towards
; the piece through DIRT's step and must find every square between empty (the
; 6510 walks from the piece; the squares tested are the same). The slot index
; rides in B (slot AND 0Fh = 0 ends the side), which frees HL for the look-ups
; and drops SEEATK's CALL/RET and PUSH/POP. The choice is unchanged: the minimum
; value, the lowest slot of it. go d4: SEELVA + SEEATK 724 -> 418 R800 cycles a
; node; all: Z80 16,396 -> 15,697 T a node (-4.3 %), R800 5,906 -> 5,599 (-5.2 %).
        IF FSEG
; (FSEG) The attackers found from the target outward, as a move generator finds them, instead of testing every
; slot of the side: the pawns' two squares, the knights' eight steps, the first piece on each diagonal (bishop,
; queen) and on each rank and file (rook, queen), the king's square; a kind the side does not have (EPCN) is not
; looked for, and the search ends once nothing left to look at can be cheaper. A piece the exchange has used is
; off BRD, so a line runs on to the slider behind it, as the slot walk's line test does. The choice is the slot
; walk's: the least value, and of equal values (a knight and a bishop, two of a kind) the lowest slot (SGC compares
; SLT). On the 1,000 game positions the slot walk cost about 1,930 T a call on the Z80 (0.45 calls a node).
        MACRO   SGKT step               ; a knight of the side on T + step?
        ld      a,e
        add     a,step
        ld      l,a
        ld      a,(hl)
        xor     d
        cp      2
        call    z,SGC3
        ENDM
        MACRO   SGKTL step              ; a knight of the side on T + step?
        HOPL    e, step
        ld      a,(hl)
        xor     d
        cp      2
        call    z,SGC3
        ENDM
        MACRO   SGRAY step, judge       ; the first piece from T along step, judged by SGSD or SGSO
        ld      l,e
1:      RSTEP   step
        ld      a,(hl)
        or      a
        jr      z,1B                    ; empty (or emptied by the exchange): on along the line
        call    judge
        ENDM
SEELVA: ld      a,(SEET)
        ld      e,a                     ; E = the target
        ld      a,iyh
        xor     8
        ld      iyh,a                   ; the side to capture now
        ld      d,a                     ; D = its colour (0, 8)
        ld      b,0FFh                  ; B = the best value so far (none), C its square, IXL its slot
        ld      h,BRDH
        or      1
        ld      c,a                     ; C = the side's pawn (until a pawn is found)
        ld      a,d                     ; White's pawns take on T from T - 11h and T - 0Fh, Black's from T + 0Fh and
        or      a                       ; T + 11h; the lower square first
        ld      a,e
        jr      nz,.pb
        sub     20h
.pb:    add     a,0Fh
        ld      l,a
        ld      a,(hl)
        cp      c
        JRF      nz,.p2                  ; no pawn of the side on the lower square
        inc     l
        inc     l
        ld      a,(hl)
        cp      c
        jr      nz,.p1                  ; on the lower square only
        inc     h                       ; on both: the lower slot
        ld      a,(hl)
        dec     l
        dec     l
        cp      (hl)
        dec     h
        jr      nc,.pf                  ; the lower square's slot is the lower (slots differ)
        inc     l
        inc     l
        jr      .pf
.p1:    dec     l
        dec     l
        jr      .pf
.p2:    inc     l
        inc     l
        ld      a,(hl)
        cp      c
        JRF      nz,.kn
.pf:    ld      c,l                     ; a pawn: nothing is cheaper
        ld      a,1
        scf
        ret
.kn:    ld      a,d                     ; knights (if the side has one)
        or      EPCNL + 2
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        ld      h,BRDH
        or      a
        jr      z,.dg
        SGKT    21h
        SGKTL   1Fh
        SGKT    12h
        SGKT    0Eh
        SGKT    0F2h
        SGKT    0EEh
        SGKT    0E1h
        SGKTL   0DFh
.dg:    ld      a,d                     ; the diagonals (if the side has a bishop or a queen)
        or      EPCNL + 5
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        inc     l
        inc     l
        or      (hl)
        ld      h,BRDH
        jr      z,.dg9
        SGRAY   11h, SGSD
        SGRAY   0Fh, SGSD
        SGRAY   0EFh, SGSD
        SGRAY   0F1h, SGSD
.dg9:   ld      a,b
        cp      4
        jr      c,.fd                   ; a knight or a bishop: nothing left is cheaper
        ld      a,d                     ; the ranks and files (if the side has a rook or a queen)
        or      EPCNL + 6
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        inc     l
        or      (hl)
        ld      h,BRDH
        jr      z,.or9
        SGRAY   01h, SGSO
        SGRAY   0FFh, SGSO
        SGRAY   10h, SGSO
        SGRAY   0F0h, SGSO
.or9:   ld      a,b
        inc     a
        jr      nz,.fd                   ; any attacker: the king is dearer
        ld      a,d                     ; the king, if it still stands on its square next to T
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      l,(hl)
        ld      h,BRDH
        ld      a,(hl)
        xor     d
        cp      3
        jr      nz,.none                ; used by the exchange
        ld      a,l
        sub     e
        add     a,77h
        ld      c,l
        ld      l,a
        ld      h,ATKH
        ld      a,(hl)
        and     04h                     ; a king's step (ATK, PBITS)
        jr      z,.none
        ld      a,40
        scf
        ret
.none:  or      a                       ; (NC) none
        ret
.fd:    ld      a,b                     ; A = the value, C = the square
        scf
        ret
; SGSD / SGSO: the first piece A on a diagonal / on a rank or file from T (at L): the side's bishop (3) or queen
; (9) / rook (5) or queen (9) is a candidate (SGC). SGC3: a knight or bishop at L. SGC: the piece at L of value A
; replaces the best (B, C, IXL) if it is cheaper, or as cheap and in a lower slot. Keep D, E, H. Clobber A, L.
        IF FSGJ
SGSD:   xor     d
        and     0FDh
        cp      5                       ; 5 or 7
        ret     nz
        bit     1,(hl)
        jr      z,SGC3
        ld      a,9
        jr      SGC
SGSO:   xor     d
        and     0FEh
        cp      6                       ; 6 or 7
        ret     nz
        bit     0,(hl)
        ld      a,5
        jr      z,SGC
        ld      a,9
        jr      SGC
        ELSE
SGSD:   xor     d
        cp      5
        jr      z,SGC3
        cp      7
        ret     nz
        ld      a,9
        jr      SGC
SGSO:   xor     d
        cp      7
        jr      z,.q
        cp      6
        ret     nz
        ld      a,5
        jr      SGC
.q:     ld      a,9
        jr      SGC
        ENDIF
SGC3:   ld      a,3
SGC:    cp      b
        jr      c,.take                 ; cheaper
        ret     nz                      ; dearer
        inc     h                       ; as cheap: the lower slot
        ld      a,(hl)
        dec     h
        cp      ixl
        ret     nc
        ld      a,b
.take:  ld      b,a
        ld      c,l
        inc     h
        ld      a,(hl)
        ld      ixl,a                   ; its slot (SLT)
        dec     h
        ret
        ELSE
        IF FSEU
; (FSEU) The slot walk unrolled, as GENC's (FGCU): IX = PLIST + the side's first slot, each slot one LD A,(IX+k),
; a compare with the captured mark and CALL NZ,SEESL (genc.asm's gap), which tests the piece and keeps the best
; value in B and its square in SEEBS; a pawn ends the walk from inside SEESL. The slots in order, the test and the
; choice (the cheapest, the first of equal value) are the loop's: the same attacker.
SEELVA: ld      b,0FFh                  ; B = the best value so far (none)
        ld      a,(SEET)
        ld      e,a                     ; E = the target
        ld      a,iyh
        xor     8
        ld      iyh,a
        IF FSEA
; (FSEA) One unrolled walk per side with the slots' absolute addresses: LD A,(nn) instead of LD A,(IX+k), 14 T
; against 21 on the Z80 and about half the R800's cycles (the indexed load's displacement fetch and wait), for
; 128 more bytes. Without it FSEU's walk cost the R800 about what the loop did.
        jp      nz,SEELVB
SLK_    DEFL    0
        DUP     16
        ld      a,(PLIST+SLK_)
        cp      0CCh
        call    nz,SEESL
SLK_    DEFL    SLK_ + 1
        EDUP
        jp      SEELVE
SEELVB:
        DUP     16
        ld      a,(PLIST+SLK_)
        cp      0CCh
        call    nz,SEESL
SLK_    DEFL    SLK_ + 1
        EDUP
SEELVE:
        ELSE
        add     a,a
        ld      ixl,a                   ; IX = PLIST + slot 0 or 16
        ld      ixh,PLISTH
SLK_    DEFL    0
        DUP     16
        ld      a,(ix+SLK_)
        cp      0CCh
        call    nz,SEESL                ; on the board: does it attack the target?
SLK_    DEFL    SLK_ + 1
        EDUP
        ENDIF
        ld      a,b
        cp      0FFh
        ret     z                       ; (NC) none
        ld      a,(SEEBS)
        ld      c,a
        ld      a,b
        scf
        ret
        ELSE
SEELVA: ld      ixh,0FFh
        ld      a,(SEET)
        ld      e,a                     ; E = the target
        ld      a,iyh
        xor     8
        ld      iyh,a
        add     a,a
        ld      b,a                     ; B = slot 0 or 16
.l1:    ld      l,b
        ld      h,PLISTH
        ld      a,(hl)
        cp      0CCh
        jr      z,.nx                   ; captured
        ld      c,a                     ; C = its square
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)                  ; its code (0: emptied by the exchange)
        add     a,0F0h
        ld      l,a
        ld      h,ATKH
        ld      d,(hl)                  ; D = the code's bit
        ld      a,c
        sub     e
        add     a,77h
        ld      l,a                     ; L = the vector's index (DIRT's too)
        ld      a,(hl)
        and     d
        jr      z,.nx                   ; no attack along this vector
        and     70h
        jr      z,.hit                  ; a pawn, knight or king: attacks
        ld      h,DIRTH                 ; a slider: the squares between empty?
        ld      d,(hl)                  ; D = the step from the target towards C
        ld      h,BRDH
        ld      a,e
.w1:    add     a,d
        cp      c
        jr      z,.hit                  ; the line is empty
        ld      l,a
        ld      a,(hl)
        or      a
        ld      a,l
        jr      z,.w1
        jr      .nx                     ; blocked
.hit:   ld      l,c                     ; its value (SEEVS)
        ld      h,BRDH
        ld      a,(hl)
        or      8
        ld      l,a
        inc     h
        ld      a,(hl)
        cp      ixh
        jr      nc,.nx                  ; not cheaper than the best so far
        ld      ixh,a
        ld      ixl,c
        dec     a
        jr      z,.yp                   ; a pawn: none cheaper
.nx:    inc     b
        ld      a,b
        and     0Fh
        jr      nz,.l1
        ld      a,ixh
        cp      0FFh
        ret     z                       ; (NC) none
        ld      c,ixl
        scf
        ret
.yp:    inc     a                       ; A = 1, C = its square
        scf
        ret
        ENDIF
        ENDIF                           ; (FSEG)


;------------------------------------------------------------------------------
; SEEBK - back the gain list up into the exchange's value (the swap algorithm's
; second half)
;
; From the deepest entry down to gain[0]: gain[d-1] = -max(-gain[d-1], gain[d]),
; that is, the side to move at depth d-1 either stops (keeping -gain[d-1]) or
; captures (getting gain[d]), whichever is better for it. The comparison is
; signed in 8 bits; the Z80 tests it with the P/V flag after SUB (overflow
; flips the sign), the exact counterpart of the 6510's "SBC; BVC; EOR #$80", so
; overflowing gains resolve the same way on both processors.
;
;   In:       SEEP = the low byte of the deepest gain's address; the list SEEG.
;   Out:      A = gain[0], the exchange's value; S flag set if negative.
;   Clobbers: AF, BC, E, HL; the list is overwritten.
;   Cycles:   95 to 108 T per entry backed up on the MSX's Z80.
SEEBK:
        ld      hl,SEEP
        ld      l,(hl)
        ld      a,l
        sub     SEEG & 0FFh
        jr      z,.s5
        ld      b,a
.s4:    ld      c,(hl)                  ; C = gain[d]
        dec     l
        xor     a
        sub     (hl)
        ld      e,a                     ; E = -gain[d-1]
        sub     c                       ; -gain[d-1] >= gain[d] (signed)?
        jp      po,.s4v
        xor     80h
.s4v:   jp      p,.s4k
        ld      e,c                     ; else gain[d]
.s4k:   ld      a,e
        neg
        ld      (hl),a
        djnz    .s4
.s5:    ld      a,(SEEG)
        or      a
        ret
        ENDIF

;------------------------------------------------------------------------------
; CXSAFE (FCXS; from the CHESSMSX development line, X-073, after CalcSim Chess C64 LEO VI.1; on Xaver II by xaver3/T):
; does the check that led to this node earn the check extension?
;   Every check has earned a ply since B0, after the earliest programs' practice of following forcing moves deeper
;   (Shannon 1950, sec. 6; the check extension as such: Kozdrowicki and Cooper, COKO III, CACM 16/7 (1973)). A check
;   that simply loses the checking piece forces nothing: the reply takes it, and the ply is spent on a line the
;   parent already rates as bad. Later programs extended only checks that are safe by static exchange evaluation;
;   CHESS64's form, ported:
;   - no piece of the side in check (STM) reaches MTO: yes;
;   - else SEE with its least valuable such piece taking first: a gain <= 0, or no more than what the check
;     itself took (MCAP, SEE's value of it), is an even or winning check for the checker: yes;
;   - else the checker is lost; a discovered check still earns the ply (with MTO emptied the king stays in check:
;     CHKME), since the side in check must answer it first. Otherwise no.
;   Pins of the side in check are not seen (a pinned piece counts as a taker), as in every SEE here.
; In: MTO, MCAP (the move that led here: MAKE's cells, as CHKQ reads them), STM, BRD, PLIST.
; Out: A = 1 NZ yes, A = 0 Z no. Clobbers all, IX, IY, SEE's cells; MVCUR kept.
;------------------------------------------------------------------------------
        IF FCXS
CXSAFE: ld      a,(MTO)
        ld      (SEET),a
        ld      a,(STM)                 ; SEELVA flips the side first: the side in check
        xor     8
        ld      iyh,a
        call    SEELVA                  ; C = its least valuable taker's square, A = the value; NC: none
        jr      nc,.yes
        ld      a,c
        ld      (CXMV),a                ; a move entry for SEE: the taker, then MTO
        ld      a,(MTO)
        ld      (CXMV+1),a
        ld      hl,(MVCUR)
        push    hl
        ld      hl,CXMV
        ld      (MVCUR),hl
        call    SEE                     ; A = the side in check's gain when it takes first (signed pawns)
        pop     hl
        ld      (MVCUR),hl
        or      a
        jp      m,.yes                  ; it loses taking: the check holds
        jr      z,.yes
        ld      b,a
        ld      a,(MCAP)                ; what the check took (0: nothing)
        and     7
        add     a,SEEVS & 0FFh
        ld      l,a
        ld      h,SEEVS >> 8
        ld      a,(hl)
        cp      b
        jr      nc,.yes                 ; taken >= the reply's gain: not a losing check
        ld      a,(MTO)                 ; losing: a discovered check still earns the ply
        ld      l,a
        ld      h,BRDH
        ld      b,(hl)
        ld      (hl),0
        push    hl
        push    bc
        call    CHKME                   ; NZ: the king attacked with MTO empty
        pop     bc
        pop     hl
        ld      (hl),b                  ; (LD keeps CHKME's flags)
        ret     nz                      ; A = 1
        xor     a
        ret
.yes:   ld      a,1
        or      a
        ret
        ENDIF
