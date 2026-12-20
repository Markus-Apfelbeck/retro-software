;==============================================================================
; pmk.asm - a quiet move at the frontier settled before it is made (FPMK)
;
; Half of the quiescence's nodes end on their stand pat. Their parent at DEPTH 1
; had made the move, tested its legality, entered the node, evaluated it and
; taken the move back, some 3,200 T for the sentence "this move does not raise
; alpha". In the middle game that sentence needs no board: EVAL is a function of
; SCORE, SCORE2, PHASE and HMC, and a quiet move changes the first two by its
; piece's table values and the clock by one.
;
; The test is exact, not a margin: it applies only where the node would have
; come to the same end, and everything else is made and searched as before:
;   - DEPTH 1 with FUTON (so not in check), a quiet move without a flag that
;     moves a rook or makes a piece, no king move, ENDG not 80h (PPEV and MUEV
;     read the board);
;   - the clock after the move below 4, so no test for a repetition in the
;     child, or ALPHA not below the draw's value, so that a draw changes nothing;
;   - the score after the move <= ALPHA: the child's stand pat >= its beta;
;   - the mover does not leave its own king's line, nor the enemy king's, and
;     does not attack the enemy king from 'to': so the move is legal and the
;     child, not in check, reaches its stand pat. A line counts as left unless
;     some other piece stands between the king and the square; on his own
;     king's, only an enemy bishop, rook or queen next behind him matters.
; The node is counted (NODEC, with its clock test) and LEGAL too, so the tree,
; its node count and every result are the same.
;
; D. F. Beal, "A generalised quiescence search algorithm", Artificial
; Intelligence 43 (1990), 85-98, for the stand pat as a bound.
;==============================================================================

;------------------------------------------------------------------------------
; PMK: can the quiet move at MVCUR be settled?
;   In:       MVCUR, ALPHA, STM, HMC, the scores; the conditions on the node
;             (DEPTH 1, FUTON) and on the move (no 87h flag, quiet) hold.
;   Out:      NC: settled, it does not raise alpha; CY: make it.
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
        MACRO   PMKB
PMK:    ld      a,(ENDG)
        add     a,a
        ret     c                       ; the end game
        ld      hl,(MVCUR)
        ld      e,(hl)                  ; E = from
        inc     l
        ld      d,(hl)                  ; D = to
        inc     l
        bit     6,(hl)
        scf
        ret     nz                      ; castling
        ld      h,BRDH
        ld      l,d
        ld      a,(hl)
        or      a
        scf
        ret     nz                      ; a losing capture that waited (FSEEO gives it order score 0)
        ld      l,e
        ld      a,(hl)
        ld      ixh,a                   ; IXH = the mover, IXL = to
        ld      b,a
        and     7
        cp      3
        scf
        ret     z                       ; a king move
        ld      a,d
        ld      ixl,a
        ld      hl,HMC
        ld      c,(hl)                  ; C = the clock
        ld      a,b
        and     7
        dec     a
        jr      z,.h                    ; a pawn: the clock is 0
        ld      a,c
        inc     a
        cp      4
        jr      c,.h
        ld      a,(ALPHA+1)             ; the child may be a draw (a repetition, the clock): nothing to alpha from 0 up
        add     a,a
        ccf
        ret     c
        ld      a,c
        inc     a
.h:     ld      (hl),a                  ; the child's clock, for EVAL
        push    bc
        push    de
        ld      a,b
        add     a,VT2H
        ld      h,a
        PMDIFF                          ; BC = the end-game value's change
        push    bc
        ld      a,h
        add     a,VTH - VT2H
        ld      h,a
        PMDIFF                          ; BC = the middle game's
        ld      hl,(SCORE)
        add     hl,bc
        pop     bc
        ex      de,hl
        ld      hl,(SCORE2)
        add     hl,bc
        ex      de,hl                   ; HL = mg, DE = eg after the move
        call    EVALX                   ; HL = the score after it, for the mover (STM is still his)
        pop     de
        pop     bc
        ld      a,c
        ld      (HMC),a
        ld      a,(ALPHA)
        sub     l
        ld      a,(ALPHA+1)
        sbc     a,h
        ret     c                       ; above alpha: the child goes on
        ld      a,(STM)
        call    PMKING
        call    PMLINE                  ; his own king's line through 'from'
        call    nz,PMPIN
        scf
        ret     nz
        ld      a,(STM)
        xor     8
        call    PMKING
        call    PMLINE                  ; the enemy king's
        scf
        ret     nz
        jp      PMATK
        ENDM

; PMDIFF: BC = the table value on D less that on E; H = the table's page (kept)
        MACRO   PMDIFF
        IF FVD8                         ; (VDELTA's argument: the low bytes are enough)
        ld      l,d
        ld      a,(hl)
        ld      l,e
        sub     (hl)
        ld      c,a
        add     a,a
        sbc     a,a
        ld      b,a
        ELSE
        ld      l,d
        ld      c,(hl)
        set     3,l
        ld      b,(hl)
        ld      l,e
        ld      a,c
        sub     (hl)
        ld      c,a
        set     3,l
        ld      a,b
        sbc     a,(hl)
        ld      b,a
        ENDIF
        ENDM

        MACRO   PMKLB
; PMHIT: the move at MVCUR is settled: the child's node is counted, with its clock test, and the loop goes on
PMHIT:  ld      hl,LEGAL
        inc     (hl)
        call    NODEC
        ld      a,(ABORT)
        or      a
        jp      nz,SRRET
        jp      SRNEXT
        IF FQCK
; PMCHK (FQCK): CY when the quiet move at MVCUR gives a direct check (castling is not asked). Its child, in check right
; below the frontier, searches every evasion (FQSC). Clobbers AF, BC, DE, HL, IX.
PMCHK:  ld      hl,(MVCUR)
        ld      e,(hl)                  ; E = from
        inc     l
        ld      a,(hl)
        ld      ixl,a                   ; IXL = to
        inc     l
        bit     6,(hl)
        ret     nz                      ; (NC, from the caller's compare)
        ld      h,BRDH
        ld      l,e
        ld      a,(hl)
        ld      ixh,a                   ; IXH = the mover
        ld      a,(STM)
        xor     8
        call    PMKING
        jp      PMATK
        ENDIF
; PMKING: C = the king's square of the side A (0, 8); A = E = from
PMKING: add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      c,(hl)
        ld      a,e
        ret
; PMPIN: PMLINE found the line from the king to the mover open: NZ when an enemy bishop, rook or queen is the next
; piece behind him (whatever its direction), Z when none is. Clobbers A, B, L.
PMPIN:  ld      a,l
        add     a,b
        ld      l,a
        ld      a,(hl)
        or      a
        jr      z,PMPIN
        ld      b,a
        xor     ixh
        and     8
        ret     z                       ; a piece of his own
        ld      a,b                     ; (the board's edge, 80h, counts as type 0)
        and     7
        cp      5
        sbc     a,a
        inc     a
        ret
; PMATK: does the mover attack the king on C from 'to' (IXL)? NC: no
PMATK:  ld      a,ixl
        sub     c
        add     a,77h
        ld      l,a
        ld      h,ATKH
        ld      b,(hl)
        ld      a,ixh
        or      0F0h
        ld      l,a                     ; (CHKQ's bit of the piece)
        ld      a,(hl)
        and     b
        ret     z
        cp      10h
        ret     c                       ; a pawn or a knight: check
        ld      a,ixl                   ; a slider: is the line open?
        call    PMLINE
        ret     z                       ; (NC)
        scf
        ret
; PMLINE: Z when no line joins the king on C with the square A, or a piece other than the mover (on E) stands between
; them; NZ when the line is open. NC always. Keeps C, E. Clobbers A, B, D, HL.
PMLINE: ld      d,a
        sub     c
        add     a,77h
        ld      l,a
        ld      h,DIRTH
        ld      a,(hl)
        or      a
        ret     z
        ld      b,a                     ; B = the step from the king
        ld      h,BRDH
        ld      l,c
.w:     ld      a,l
        add     a,b
        ld      l,a
        cp      d
        jr      z,.o
        ld      a,(hl)
        or      a
        jr      z,.w
        ld      a,l
        cp      e
        jr      z,.o
        xor     a
        ret
.o:     or      1
        ret
        ENDM

;------------------------------------------------------------------------------
; SEEX - the sign of the capture at MVCUR by exchange, often without the exchange (FSEEF)
;
; Both callers want the sign alone, and both have just heard from ATTOPP that the square is defended, with HL at
; the defender it found. That defender bounds the exchange: the least valuable one, which the enemy uses, costs no
; more, so after "he takes" the mover's side keeps at most victim - attacker + defender. Below zero the capture
; loses whatever follows. Else, and when the defender is the king (H = ATKH; his value bounds nothing), SEE.
; Half of the exchanges end here (52 % on the go set); SEE is 3,970 T a call.
;   In:       ATTOPP's HL; MVCUR.   Out: S set: the capture loses.   Clobbers: what SEE does.
;------------------------------------------------------------------------------
        MACRO   SEEXB                   ; (ovl.asm on the 128K, where the window is short; search.asm on the others)
SEEX:   ld      a,h
        cp      BRDH
        jp      nz,SEE
        ld      a,(hl)
        or      8                       ; SEEVS
        ld      l,a
        inc     h
        ld      b,(hl)                  ; B = the defender's value
        ld      hl,(MVCUR)
        ld      c,(hl)
        inc     l
        ld      l,(hl)
        ld      h,BRDH
        ld      a,(hl)
        or      8
        ld      e,a                     ; E = the victim's place in SEEVS
        ld      l,c
        ld      a,(hl)
        or      8
        ld      l,a
        inc     h
        ld      a,(hl)
        ld      l,e
        sub     (hl)                    ; A = attacker - victim (above 0: the callers' rank test)
        ld      c,a
        ld      a,b
        cp      c
        jp      nc,SEE
        sbc     a,a                     ; S: negative
        ret
        ENDM
