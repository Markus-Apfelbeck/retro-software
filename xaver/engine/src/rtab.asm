;==============================================================================
; rtab.asm - piece-square tables conditioned at the root (FRTF)
;
; A rook wants a file without pawns and a king does not want one beside it. As
; terms of EVAL these two statements scored +14.3 Elo [+3.3, +25.2] at fixed
; nodes, and cost 4.5 % of the time a node however the pawn files were kept (counts
; in MAKE and UNMAKE, deltas, a term in the undo record). This file takes the
; pawn files once, at the root of the search. A rook's bonus is then a number
; a file and a king's penalty a number a file as well, so both can stand in the
; value pages VT and VT2 that MAKE adds and subtracts anyway: a node costs
; what it did before.
;
; What is lost. The tables keep the root's files while the search opens and
; closes some. On the middle-game evaluations of 1,000 searches from games
; (2,048 nodes each) both sides' pawn files were still the root's in 56 % of
; them, and the frozen terms correlated with the true ones at 0.89.
;
; The terms, middle game only (ENDG not 80h), centipawns, owner's view:
;   a rook on a file without pawns RTOPEN, without its own pawns only RTHALF;
;   a king, for each of its file and the neighbours on the board that holds no
;   pawn of its own, -RTKING.
; In an end game all of them are 0 and the pages hold the set they were built with.
;
; The pages change only by differences: RTD keeps, for each of the four pieces and
; each file, the number the pages hold now. A root whose files are the last
; root's changes nothing. SCORE and SCORE2 are then taken from scratch (CALCSC),
; since MAKE summed them up with the tables of the search before.
;==============================================================================

        IFNDEF RTOPEN
        DEFINE RTOPEN 28
        ENDIF
        IFNDEF RTHALF
        DEFINE RTHALF 12
        ENDIF
        IFNDEF RTKING
        DEFINE RTKING 20
        ENDIF

; Pawn flags by file + 1, 1 = a pawn of that colour (files 0 and 9, off the board, count as held):
; white at RTF, black at RTF + 10h, on the move stack, which is empty until GENLEG.
RTF     EQU     MVSTK
        ASSERT  (RTF & 0FFh) = 0

;------------------------------------------------------------------------------
; RTSET - SETEND, then the tables and the scores for this root
;
;   In:       the root position.
;   Out:      ENDG; VT, VT2, RTD; SCORE, SCORE2 and the rest of CALCSC's cells.
;   Clobbers: AF, BC, DE, HL, BC', DE', HL', MVSTK's first 32 bytes.
;   Cycles:   once per THINK.
;------------------------------------------------------------------------------
RTSET:  call    SETEND
        sub     80h                     ; the flags' start: 1 in an end game (every file held: every
        jr      nz,.mg                  ; term 0), 0 in the middle game
        inc     a
        jr      .fill
.mg:    xor     a
.fill:  ld      hl,RTF
        ld      b,20h
.f1:    ld      (hl),a
        inc     l
        djnz    .f1
        inc     b                       ; B = 1
        ld      l,0                     ; the files beside the board: held
        ld      (hl),b
        ld      l,9
        ld      (hl),b
        ld      l,10h
        ld      (hl),b
        ld      l,19h
        ld      (hl),b
        ld      de,PLIST
        ld      b,32
.p1:    ld      a,(de)
        inc     e
        ld      l,a
        ld      h,BRDH                  ; (a captured slot's 0CCh reads the board's off-board 80h)
        ld      a,(hl)
        and     0Fh
        ld      c,a
        and     7
        dec     a
        jr      nz,.p2
        ld      a,c                     ; 1 or 9: the colour's bit 3 twice is 10h
        and     8
        add     a,a
        ld      c,a
        ld      a,l
        and     7
        inc     a
        or      c
        ld      l,a
        ld      h,RTF >> 8
        ld      (hl),1
.p2:    djnz    .p1

        ld      de,RTD                  ; white rook, white king, black rook, black king: 8 files each
        ld      hl,RTF + 1
        ld      b,VTH + 6
        call    .rook
        ld      b,VTH + 3
        call    .king
        ld      l,11h
        ld      b,VTH + 14
        call    .rook
        ld      b,VTH + 11
        call    .king
        jp      CALCSC

; .rook: the eight files of the rook whose value page is B; HL = its own flags at file 0. .king: the king's.
; DE runs through RTD; HL is kept.
.rook:  push    hl
.r1:    ld      c,0
        ld      a,(hl)
        or      a
        jr      nz,.r3                  ; its own pawn: 0
        ld      c,RTHALF
        ld      a,l
        xor     10h
        ld      l,a
        ld      a,(hl)                  ; the other side's
        or      a
        jr      nz,.r2
        ld      c,RTOPEN
.r2:    ld      a,l
        xor     10h
        ld      l,a
.r3:    call    .col
        jr      nz,.r1
        pop     hl
        ret
.king:  push    hl
.k1:    dec     l
        ld      a,(hl)                  ; how many of the three files are held
        inc     l
        add     a,(hl)
        inc     l
        add     a,(hl)
        dec     l
        ld      c,-3 * RTKING           ; C = RTKING x (that number - 3)
        jr      .k3
.k2:    ex      af,af'
        ld      a,c
        add     a,RTKING
        ld      c,a
        ex      af,af'
        dec     a
.k3:    or      a
        jr      nz,.k2
        call    .col
        jr      nz,.k1
        pop     hl
        ret

; .col: file (L AND 15) - 1 of the value page B and of its end-game page takes the number C (the owner's view).
; L and DE go to the next file; NZ while one is left. Keeps B, H; clobbers AF, C.
.col:   ld      a,c
        bit     3,b                     ; (the page's low digit is the piece code)
        jr      z,.c1
        neg                             ; black: white's view
.c1:    ex      de,hl
        ld      c,(hl)                  ; what the pages hold now
        ld      (hl),a
        inc     l
        ex      de,hl
        sub     c
        jr      z,.c2                   ; no change on this file
        push    hl
        push    de
        ld      e,a                     ; DE = the difference
        rla
        sbc     a,a
        ld      d,a
        ld      a,l
        and     0Fh
        dec     a
        ld      l,a
        ld      h,b
        call    .add
        ld      a,b
        add     a,VT2H - VTH
        ld      h,a
        call    .add
        pop     de
        pop     hl
.c2:    inc     l
        ld      a,l
        and     0Fh
        cp      9
        ret
; .add: DE onto the eight squares of file L in page H (low byte at [sq], high byte at [sq + 8]). Keeps DE, HL.
.add:   ld      a,(hl)
        add     a,e
        ld      (hl),a
        set     3,l
        ld      a,(hl)
        adc     a,d
        ld      (hl),a
        ld      a,l
        add     a,8
        ld      l,a
        jp      p,.add
        res     7,l
        ret
        ASSERT  3 * RTKING <= 63 && RTOPEN <= 63, "RTD's differences are signed bytes"
