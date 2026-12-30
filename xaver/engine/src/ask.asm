;==============================================================================
; ask.asm - ASKB: a quiet move whose child ends at once is not made (FASK)
;
; One made move in five serves a quiescence child that CHILD0 or CHILD1 cuts by its stand pat without asking the
; network: the value is the parent's own, for a quiet move takes no man. Everything that decides this can be asked
; before the move is made. ASKB does so for the plain cases and leaves all others to SRMK.
;
; Why the answer is the same. The mover's value v (VAL, for the mover) lies more than NMARG below ALPHA, so EVALC does
; not ask. Then EVNET changes v by the clock alone: HMEV takes twice HMC, 6 at most here, off its distance from zero,
; which NMARG covers; the mop-up and NFEW say nothing while both sides have a pawn. So the child's evaluation is
; -ALPHA or more: the move scores ALPHA, the node counts, and only LEGAL has changed. A repetition needs a clock of 4.
; The tests of legality, check and threat are those the move meets after MAKE; they read the board, STM, MFROM, MTO
; and MFLAG, which stand here as after MAKE while they run.
;
;   In:       SRMK's: MVCUR, a move that EVF has passed if a king makes it or the side is in check; HMC, VAL, LEGAL.
;   Out:      comes back with the position unchanged when the move must be made. Else the move is done with: on at
;             SRABT with DE = HL = ALPHA.
;   Clobbers: AF, BC, DE, HL, IXL, MFROM, MTO, MFLAG, ATBY, THRV.
;==============================================================================
        IFNDEF  FLATE
        DEFINE  FLATE 0                 ; 1: late quiet moves near the horizon are dropped (LATEQ), 2: not at DEPTH 1, 3: untried for check and legality
        ENDIF
        MACRO   ASKBB
        ASSERT  FCH0 && FMK1 && FDP1 && FEVL && FKPM && FABR && FTHR && FLMR && (FNET = 2) && !FUST
        ASSERT  NMARG >= 6 && (EPCNL & 9) = 0
ASKB:
        IF FLATE
        ld      a,(LEGAL)
LATEC:  cp      6                       ; (LATES writes the number: 0FFh takes the rule out)
        call    nc,LATEQ                ; (does not come back when the move is done with)
        ENDIF
        ld      hl,(VAL)
        ld      de,(ALPHA)
        ld      a,(STM)
        or      a
        jr      nz,.black
SWN1:   ld      bc,8000h - VBIAS + NMARG
        add     hl,bc                   ; White: v + NMARG < ALPHA?
        sbc     hl,de                   ; (CY = 0: VAL is below 7000h)
        ret     nc
        jr      .low
.black: add     hl,de                   ; Black: v = 8000h + VBIAS - VAL
        jr      c,.low
SWN2:   ld      de,-(8000h + VBIAS + NMARG + 1)
        add     hl,de
        ret     nc
.low:   ld      a,(VAL+1)
        bit     6,a                     ; VASK: a promotion before, the network is asked
        ret     nz
        ld      a,(HMC)
        cp      3
        ret     nc
        ld      hl,EPCN + 1
        ld      a,(hl)
        or      a
        ret     z
        set     3,l
        ld      a,(hl)
        or      a
        ret     z
        ld      hl,(MVCUR)
        ld      c,(hl)                  ; C = from, B = to, E = the flag, D = the order score
        inc     l
        ld      b,(hl)
        inc     l
        ld      e,(hl)
        inc     l
        ld      d,(hl)
        ld      a,e
        and     0C7h
        ret     nz
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
        or      a
        ret     nz
        ld      a,(DEPTH)
        dec     a
        jr      z,.try
        ld      a,(INCHK)               ; DEPTH 2 or more: only a move that LMR takes to DEPTH 0 (SRCALL's tests)
        rra
        ret     c
        ld      a,d
        cp      37h + 2 * FKLR
        ret     nc
        ld      a,(LEGAL)
        inc     a                       ; this move's number
SWL1:   cp      LMIN
        ret     c
        cp      32
        jr      c,.n
        ld      a,31
.n:     ld      l,a
        ld      a,(DEPTH)
        ld      h,a
        IF N48Z
        cp      7                       ; (as in SEARCH: row 0)
        jr      c,.d
        xor     a
        ELSE
        cp      8
        jr      c,.d
        ld      a,7
        ENDIF
.d:     rrca
        rrca
        rrca
        or      l
        ld      l,a
        ld      a,h
        ld      h,LMRT >> 8
        dec     a
        cp      (hl)
        jr      z,.try
        ret     nc                      ; R below DEPTH - 1
        IF FLATE
.try:   call    ASKLT
        jr      nz,ASKBK
        jr      ASKCU
; ASKLT: the move BC with the flag E is put on the board, for ILNK and CHKQ. Z: it is legal and gives no check
ASKLT:
        ELSE
.try:
        ENDIF
        ld      (MFROM),bc
        ld      a,e
        ld      (MFLAG),a
        ld      ixl,a
        ld      h,BRDH
        ld      l,c
        ld      d,(hl)
        ld      (hl),0
        ld      l,b
        ld      (hl),d
        ld      hl,STM
        ld      a,(hl)
        xor     8
        ld      (hl),a
        ld      a,(INCHK)               ; ILLEGS: EVF has tested evasions and king moves
        rra
        jr      c,.legal
        ld      a,d
        and     7
        cp      3
        jr      z,.legal
        call    ILNK
        IF FLATE
        ret     nz
        ELSE
        jr      nz,ASKBK
        ENDIF
.legal: call    CHKQ
        or      a
        IF FLATE
        ret
ASKCU:
        ELSE
        jr      nz,ASKBK
        ENDIF
        ld      a,(DEPTH)
        dec     a
        jr      z,.cut
        call    THRT
        jr      nz,ASKBK
.cut:   pop     hl                      ; (SRMK goes on at the next move)
        call    ASKBK
        ld      hl,LEGAL
        inc     (hl)
        call    NODEC
        ld      hl,(ALPHA)
        ld      d,h
        ld      e,l
        jp      SRABT
ASKBK:  ld      hl,STM                  ; the board and the side as before
        ld      a,(hl)
        xor     8
        ld      (hl),a
        ld      bc,(MFROM)
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
ASKTK:  ld      (hl),0                  ; (LATEQ: the man that stood there)
        ld      l,c
        ld      (hl),a
        ret
        ENDM

; LATEQ: late-move pruning. In a window of one point, not in check, at DEPTH 1, 2 and 3 a quiet move, or a losing capture that has waited, is dropped once
; 8, 6 and 10 legal moves stand before it, unless it gives check, castles or brings a pawn to the 6th or 7th rank. The count and the exemptions are
; Willi's, the 68000 engine's. A dropped move counts as legal and as no node. In: A = LEGAL, 6 or more. Comes back to ASKB when the rule does not
; apply, to ASKB's caller when it applies and the move must be made for its check, and otherwise goes on at the next move.
;
; Can the move give check at all? Not if 'from' is on no line with the king and the man attacks nothing along the vector from 'to' to him (CHKQ's two
; look-ups, before anything is moved). Such a move is dropped without the test of its legality: an illegal one is then counted, which LMRT sees at
; DEPTH 3 alone (its rows 1 and 2 are constant from the third move on), so there the move is tried in any case.
;
; LATES: with less than 3 seconds as the move's limit, which is what an average of 1 second gives, the rule is off: there it lost 10 Elo to the engine
; without it (4,000 pairs of model games, [-17.0, -3.3]); at 2 and 5 seconds it lost nothing, at 10 it gains 16.
;
; The code's end has room for LATEB; the parts that few moves reach lie in the ends of other parts in bank 0 (ncache.asm).
        MACRO   LATEB
LATEQ:  ld      c,a
        ld      hl,(ALPHA)              ; the window first: it settles half of the calls, mostly by its low byte
        ld      b,h
        inc     hl
        ld      a,(BETA)
        cp      l
        ret     nz
        ld      a,(BETA+1)
        cp      h
        ret     nz
        ld      a,b
        cp      HIGH MATEL + 5          ; the side is being mated: every move
        ret     c
        ld      a,(DEPTH)
        cp      4
        ret     nc
        add     a,LOW LATEN - 1
        ld      l,a
        ld      h,HIGH LATEN
        ld      a,c
        cp      (hl)
        ret     c
        ld      a,(INCHK)
        rra
        ret     c
        ld      hl,(MVCUR)
        ld      c,(hl)
        inc     l
        ld      b,(hl)
        inc     l
        ld      e,(hl)
        inc     l
        ld      a,(hl)
        cp      37h                     ; a capture, a killer
        ret     nc
        ld      a,e
        and     0C7h
        ret     nz
        ld      h,BRDH
        ld      l,c
        ld      a,(hl)
        and     7
        dec     a
        jp      z,LATEP
LATEM:  ld      a,(hl)                  ; (HL = 'from' on the board)
        or      0F0h
        ld      l,a
        ld      h,ATKH
        ld      d,(hl)                  ; D = the man's bit
        ld      a,(STM)
        xor     8
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      a,77h
        sub     (hl)
        ld      e,a                     ; E = 77h - the other king
        add     a,c
        ld      l,a
        ASSERT  DIRTH = PLISTH - 1
        dec     h
        ld      a,(hl)
        or      a
        jp      nz,LATEF
        ld      a,e
        jp      LATEV
        ENDM

        MACRO   LATEN1
LATEN:
        IF FTUN
        FITLATE                         ; (fitted.asm; LATE0 below: the least one)
        ELSE
        db      8,6,10                  ; the moves before it, by DEPTH
        ENDIF
        ASSERT  (LATEN >> 8) = ((LATEN + 2) >> 8)
        ENDM
        MACRO   LATES1                  ; HL = the move's limit in ticks. Clobbers AF
LATES:  ld      a,l
        cp      150
        ld      a,h
        sbc     a,0                     ; CY: less than 3 seconds
        IF FPHAS
        jp      PHASES
        ELSE
        jp      LATET
        ENDIF
        ENDM
; FPHAS, PHASES: the search's numbers for the root's phase: the middle game's set or the other (core.asm). When the phase changes, the numbers in the code are
; turned into the other set: a place and the exclusive or of its two values for each byte, the four-page delta values by their difference, and the reductions
; that differ in LMRT. Then LATET with CY as LATES leaves it. Keeps BC, DE, HL.
        IF FPHAS
QDIFF   EQU     (QDELTA - XQDELTA) & 0FFh
        ENDIF
        MACRO   PHASE1
PHASES: push    hl
        push    de
        push    bc
        push    af
        call    PHSUM                   ; A = the units
        cp      9
        ccf
        sbc     a,a
        ld      d,a                     ; D = 0FFh: nine or more
        ld      hl,EPCN + 7
        ld      a,(hl)
        set     3,l
        or      (hl)
        neg                             ; CY: a queen
        sbc     a,a
        and     d                       ; 0FFh: the middle game
        ld      hl,PHSET
        cp      (hl)
        jr      z,.same
        ld      (hl),a
        ld      d,a
        and     QDIFF ^ (-QDIFF & 0FFh)
        xor     QDIFF
        ld      c,a                     ; DC = QDIFF or -QDIFF
        ld      hl,VQT
        ld      b,8
.delta: ld      a,(hl)
        add     a,c
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        adc     a,d
        ld      (hl),a
        inc     hl
        djnz    .delta
        ld      hl,PHASL
        ld      b,PHASN
.code:  ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(de)
        xor     (hl)
        ld      (de),a
        inc     hl
        djnz    .code
        ld      d,HIGH LMRT
        ld      hl,PHASR
        ld      b,PHAS1
.none:  ld      e,(hl)                  ; no reduction or one
        inc     hl
        ld      a,(de)
        xor     1
        ld      (de),a
        djnz    .none
        ld      b,PHAS2
.two:   ld      e,(hl)                  ; one or two
        inc     hl
        ld      a,(de)
        xor     3
        ld      (de),a
        djnz    .two
.same:  pop     af
        pop     bc
        pop     de
        pop     hl
        jp      LATET
PHSET:  db      0                       ; the set in the code: 0FFh the middle game's
        ENDM
        MACRO   PHASB at, now, other    ; a byte whose value differs
        IF ((now) ^ (other)) & 0FFh
        dw      at
        db      ((now) ^ (other)) & 0FFh
        ENDIF
        ENDM
        MACRO   PHASW at, now, other
        PHASB   at, LOW (now), LOW (other)
        PHASB   at + 1, HIGH ((now) & 0FFFFh), HIGH ((other) & 0FFFFh)
        ENDM
        MACRO   PHASE2
PHASL:
        PHASW   SWN1 + 1, 8000h - VBIAS + NMARG, 8000h - VBIAS + XNMARG
        PHASW   SWN2 + 1, -(8000h + VBIAS + NMARG + 1), -(8000h + VBIAS + XNMARG + 1)
        PHASW   SWN3 + 1, NMARG, XNMARG
        PHASW   SWN4 + 1, NMARG + 1, XNMARG + 1
        PHASW   SWN5 + 1, NMARG, XNMARG
        PHASB   SWN6 + 1, 2 * NMARG + 1, 2 * XNMARG + 1
        PHASW   NBETA + 1, -NULE, -XNULE
        PHASW   SRMSK.swu2 + 1, -NULE, -XNULE
        PHASW   MARGT, -RFM1, -XRFM1
        PHASW   MARGT + 2, -RFM2, -XRFM2
        PHASW   MARGT + 4, -RFM3, -XRFM3
        PHASW   MARGT + 6, FUTM, XFUTM
        PHASW   MARGT + 8, FUT2, XFUT2
        PHASW   MARGT + 10, RAZ2, XRAZ2
        PHASW   MARGT + 12, RAZ3, XRAZ3
        PHASW   ID1F.swa1 + 1, -ASPW, -XASPW
        PHASW   ID1F.swa2 + 1, 2 * ASPW, 2 * XASPW
        PHASW   EVSGT + 1, 8000h + TEMPO, 8000h + XTEMPO
        FITPHAS
PHASN   EQU     ($ - PHASL) / 3
        ENDM
        MACRO   PHASE3
PHASR:
        FITLIST
        ENDM
LATE0   EQU     6 - FTUN                ; the first move that LATEQ sees: the least number of LATEN, of both sets
        MACRO   LATET1
LATET:  sbc     a,a
        or      LATE0
        ld      (LATEC + 1),a
        ret
        ENDM
        MACRO   LATEP1                  ; a pawn: to the 6th or 7th rank?
LATEP:  ld      a,(STM)
        or      a
        ld      a,b
        jr      z,.w
        cpl
.w:     and     70h
        cp      50h
        ret     nc
        jp      LATEM
        ENDM
        MACRO   LATEV1                  ; A = 77h - the other king: does the man attack him from 'to'?
LATEV:  add     a,b
        ld      l,a
        ld      h,ATKH
        ld      a,(hl)
        and     d
        jp      z,LATED
        jp      LATEF
        ENDM
        MACRO   LATED1
LATED:  ld      a,(DEPTH)
        cp      3
        jp      nz,LATEO
        jp      LATEF
        ENDM
        MACRO   LATEF1                  ; the move is tried, as ASKB does
LATEF:  ld      e,0                     ; (no special move)
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
        ld      (ASKTK + 1),a
        call    ASKLT
        jp      LATEG
        ENDM
        MACRO   LATEG1
LATEG:  push    af
        call    ASKBK
        xor     a
        ld      (ASKTK + 1),a
        pop     af
        jp      z,LATEO
        pop     hl
        ret                             ; it is made, by ASKB's caller
        ENDM
        MACRO   LATEO1                  ; dropped
LATEO:  pop     hl
        pop     hl
        ld      hl,LEGAL
        inc     (hl)
        jp      SRNEXT
        ENDM

; FCHK (FQCK, with FFUT): quiet checks at the last ply. FUTR comes here at DEPTH 1 with a plain move that the futility prunes, HL = its entry, DE = the
; list's end. It and all behind it are asked, in the list's order: does the moved man himself attack the other king from 'to'? King moves, castling and
; discovered checks count as none. A move without check is dropped, as FUTR does; the first with one is made, and the picking goes on behind it. A
; promotion ends the walk: the picking goes on with it. The from-square cannot stand between 'to' and the king unless the slider checked already.
; A quiet target square lies mostly on no line with the king at all, so the square is asked before the man. Some 180 T a move.
        MACRO   FCHKB
FCHK:   ld      a,e
        ld      (.el + 1),a
        ld      a,d
        ld      (.eh + 1),a
        ld      a,(STM)
        xor     8
        ld      e,a
        or      3
        ld      (.kc + 1),a             ; his king's code
        sla     e
        ld      d,PLISTH
        ld      a,(de)
        ld      e,a
        ld      a,77h
        sub     e
        ld      (.kv + 1),a             ; 77h - his square
        ld      d,ATKH
.n:     ld      c,(hl)                  ; C = from
        inc     l
        ld      a,(hl)
        inc     l
.kv:    add     a,0                     ; (operands: this node's)
        ld      e,a                     ; E = the vector from the king to 'to'
        ld      a,(hl)
        and     0C7h
        jr      nz,.special
        ld      a,(de)
        or      a
        jr      nz,.near
.skip:  inc     l                       ; (an entry lies within a page)
        inc     hl
        ld      a,l
.el:    cp      0
        jr      nz,.n
        ld      a,h
.eh:    cp      0
        jr      nz,.n
        jp      SREND
.special:
        cp      40h
        jr      z,.skip                 ; castling
        dec     l
        dec     l
        ld      (MVCUR),hl
        jp      SRLP1
.near:  ld      b,a                     ; B = the men that attack along it
        ld      a,e
        ld      e,c
        ld      c,a                     ; C = the vector
        ld      d,BRDH
        ld      a,(de)
        or      0F0h
        ld      e,a
        ld      d,ATKH
        ld      a,(de)                  ; the man's bit
        and     b
        jr      z,.skip
        cp      10h
        jr      nc,.slider
        cp      4
        jr      z,.skip                 ; the king
.check: dec     l
        dec     l
        ld      (MVCUR),hl
        jp      SRMK
.slider:
        ld      a,0EEh
        sub     c
        ld      e,a
        ld      d,DIRTH
        ld      a,(de)
        ld      b,a                     ; B = the step from 'to' towards him
        dec     l
        ld      a,(hl)
        inc     l
        ld      d,BRDH
.w:     add     a,b
        ld      e,a
        ld      a,(de)
        or      a
        ld      a,e
        jr      z,.w
        ld      a,(de)
        ld      d,ATKH
.kc:    cp      0
        jr      nz,.skip
        jr      .check
        ENDM
