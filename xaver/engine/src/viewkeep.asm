; viewkeep.asm - the views' sums kept by the king's place (FVKP; the 128K's network, xnetzz.asm)
;
; A king's move that changes his view's half of the board or its zone asks for sums that no ply has. Made from the men they cost 32 sums of some 16
; rows; but the same view was made not long ago, and since then 5.6 rows have changed on average. So the last sums of every view are kept, with the
; men's squares that they stand for, and made anew from there. There are eight: two sides, two halves of the board, two zones.
;
; The sum k of a view lies in the page of its own rows, at L = C0h + side + 2 x half, where a pawn on the first rank would be, so the loop finds it
; without another pointer; the zone's rows are in other banks. The squares, 32 a view in PLIST's order, are in bank 7 (KEPT), and so is this code,
; which writes the changed rows as code for ANEW. A slot's man is the root's (ROOTC). After a promotion in the tree he may not be: such a
; view is made from all men on the board and not kept. If the root has other men in the slots than the last one, nothing kept holds (KEPT + 0 = FFh; a
; king's slot is never empty).
        MODULE  NX
KEPT    EQU     0CC00h
BKT     EQU     KEPT + 100h             ; three lists of rows, L and the operation: 40h the view's own first group, 80h the other side's, C0h queens and pawns
BKTP    EQU     BKT                     ; +1, +2, +3: their ends; +0 the rows
ROOTC   EQU     BKT + 20h
MOSTR   EQU     32                      ; rows at most (RUNS holds no more): beyond, all men
        ASSERT  LOW KEPT = 0 && LOW BUFSQ = 80h
        ORG     0F800h                  ; (above the value cache)
NC7K:
; DIFF: C = the view (0 White's, 10h Black's), HL = its mask, the men in BUFSQ, PROMO. RUNS = the code of the rows, ANEW's three numbers.
DIFF:   ld      a,(hl)
        ld      (KMASK + 1),a
        and     2
        ld      b,a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        or      b
        ld      b,a
        or      0C0h
        ld      (ANEWH + 1),a
        ld      (KSH + 1),a
        ld      (ANEWS + 1),a
        ld      (KSS + 1),a
        dec     l
        dec     l
        ld      a,(hl)
        ld      (KZONE + 1),a
        rlca
        rlca
        or      b
        rrca
        rrca
        rrca
        ld      e,a
        ld      d,HIGH KEPT
        ld      a,c
        add     a,a
        ld      (KSIDE + 1),a
        add     a,a
        add     a,a
        sub     c
        ld      (KFLIP + 1),a           ; 70h: upside down
        call    NOROWS
        ld      a,LOW ROOTC
        ld      (KCODL + 1),a
        ld      a,HIGH ROOTC
        ld      (KCODH + 1),a
        ld      a,(PROMO)
        or      a
        jr      nz,.promoted
        ld      hl,BUFSQ
        ld      a,(de)
        inc     a
        jp      z,.whole
        ld      b,8
.slot:
        REPT    4
        ld      a,(de)
        cp      (hl)
        call    nz,CHANGED
        inc     l
        inc     e
        ENDR
        djnz    .slot
        jp      EMIT
.promoted:
        ld      a,LOW BUFCD
        ld      (KCODL + 1),a
        ld      a,HIGH BUFCD
        ld      (KCODH + 1),a
        ld      a,0C4h                  ; (a place that nothing reads)
        ld      (ANEWH + 1),a
        ld      (KSH + 1),a
        jr      .all
.whole: ld      a,e
        and     0E0h
        ld      e,a
        ld      hl,BUFSQ
        ld      bc,32
        ldir
        call    NOROWS
.all:   ld      a,LOW NSTRT
        ld      (ANEWS + 1),a
        ld      (KSS + 1),a
        ld      hl,BUFSQ
        ld      b,32
.man:   ld      a,(hl)
        cp      0CCh
        jr      z,.none
        push    bc
        push    hl
        ld      b,a
        call    MANOF
        ld      a,86h
        call    KROW
        pop     hl
        pop     bc
.none:  inc     l
        djnz    .man
        jr      EMIT
; CHANGED: the slot at HL, whose square A was
CHANGED: push   bc
        push    de
        push    hl
        ld      c,a
        ld      a,(BKTP)
        cp      MOSTR - 1
        jr      nc,.over
        ld      a,(hl)
        ld      (de),a
        ld      b,a
        push    bc
        call    MANOF
        ld      a,b
        cp      0CCh
        ld      a,86h
        call    nz,KROW
        pop     bc
        ld      a,c
        cp      0CCh
        ld      b,a
        ld      a,96h
        call    nz,KROW
        pop     hl
        pop     de
        pop     bc
        ret
.over:  pop     hl
        pop     de
        pop     bc
        pop     hl                      ; (the return address)
        jp      DIFF.whole
; NOROWS: the three lists are empty. Clobbers A, HL.
NOROWS: ld      hl,BKTP
        ld      (hl),0
        inc     l
        ld      (hl),40h
        inc     l
        ld      (hl),80h
        inc     l
        ld      (hl),0C0h
        ret
; MANOF: the man of the slot at HL: D = his rows' place, E = his list. Clobbers A, HL.
MANOF:  ld      a,l
        and     1Fh
!KCODL: add     a,0
        ld      l,a
!KCODH: ld      h,0
        ld      a,(hl)
!KSIDE: or      0
        add     a,LOW MEN7
        ld      l,a
        ld      h,HIGH MEN7
        ld      d,(hl)
        set     4,l
        ld      a,(hl)
        and     30h
        rrca
        rrca
        rrca
        rrca
        ld      e,a
        ret
; KROW: the row of the man D, E on the square B comes (A = 86h) or leaves (96h). Clobbers A, HL.
KROW:    ld      (.op + 1),a
        ld      a,b
!KFLIP: xor     0
        ld      l,a
        and     70h
        rrca
        ld      h,a
        ld      a,l
        and     7
        or      h
        add     a,d
!KMASK: xor     0
        ld      h,HIGH BKTP
        ld      l,LOW BKTP
        inc     (hl)
        ld      l,e
        push    bc
        ld      b,(hl)
        inc     (hl)
        inc     (hl)
        ld      l,b
        pop     bc
        ld      (hl),a
        inc     l
.op:    ld      (hl),0
        ret
; EMIT: the lists as code. Zone 0: one run that goes from the pages F0h to D0h and E0h; zone 1: three runs, for its second half has a bank for
; each group, and a fourth that calls them.
EMIT:   ld      de,RUNS
!KZONE: ld      a,0
        or      a
        jr      nz,.three
        ld      a,e
        ld      (ANEWC + 1),a
        ld      l,0C0h
        call    LIST
        ld      a,(BKTP + 1)
        cp      40h
        jr      z,.e
        ld      hl,0ACCBh               ; RES 5,H
        call    TWO
        ld      l,40h
        call    LIST
        ld      hl,0A4CBh               ; RES 4,H; SET 5,H
        call    TWO
        ld      hl,0ECCBh
        jr      .e2
.e:     ld      hl,0A4CBh
.e2:    call    TWO
        ld      l,80h
        call    LIST
.ret:   ld      a,0C9h
        ld      (de),a
        ret
.three: ld      a,e
        ld      (KSF + 1),a
        ld      l,0C0h
        call    LIST
        call    .ret
        inc     e
        ld      a,e
        ld      (SPLG),a
        ld      hl,0ACCBh
        call    TWO
        ld      a,e
        ld      (KSD + 1),a
        ld      l,40h
        call    LIST
        call    .ret
        inc     e
        ld      a,e
        ld      (SPLH),a
        ld      hl,0A4CBh
        call    TWO
        ld      hl,0ECCBh
        call    TWO
        ld      a,e
        ld      (KSE + 1),a
        ld      l,80h
        call    LIST
        call    .ret
        inc     e
        ld      a,e
        ld      (ANEWC + 1),a
        ld      a,(KSF + 1)
        ld      c,0CDh
        call    .jump
        ld      a,(SPLG)
        call    .jump
        ld      a,(SPLH)
        ld      c,0C3h
.jump:  ld      b,a
        ld      a,c
        ld      (de),a
        inc     e
        ld      a,b
        ld      (de),a
        inc     e
        ld      a,HIGH RUNS
        ld      (de),a
        inc     e
        ret
TWO:    ld      a,l
        ld      (de),a
        inc     e
        ld      a,h
        ld      (de),a
        inc     e
        ret
; LIST: the rows of the list that begins at L: LD L,n and ADD A,(HL) or SUB (HL). Clobbers A, BC, HL.
LIST:   ld      a,l
        rlca
        rlca
        and     3
        ld      h,HIGH BKTP
        push    hl
        ld      l,a
        ld      b,(hl)
        pop     hl
        ld      a,b
        sub     l
        ret     z
        rrca
        ld      b,a
.r:     ld      a,2Eh
        ld      (de),a
        inc     e
        ld      a,(hl)
        ld      (de),a
        inc     l
        inc     e
        ld      a,(hl)
        ld      (de),a
        inc     l
        inc     e
        djnz    .r
        ret
; ROOTS: the men of the root's slots (BUFCD); if a slot has another man than at the last root, nothing kept holds
ROOTS:  ld      hl,BUFCD
        ld      de,ROOTC
        ld      bc,32 * 256
.r:     ld      a,(hl)
        or      a
        jr      z,.n
        ld      a,(de)
        cp      (hl)
        jr      z,.n
        ld      a,(hl)
        ld      (de),a
        inc     c
.n:     inc     l
        inc     e
        djnz    .r
        ld      a,c
        or      a
        ret     z
        ld      hl,KEPT
        ld      de,32
        ld      b,8
.k:     ld      (hl),0FFh
        add     hl,de
        djnz    .k
        ret
SPLG:   db      0
SPLH:   db      0
        BLOCK   (40h - ($ & 3Fh)) & 3Fh
MEN7:   NXMENT
NC7KE:
        ASSERT  (LOW MEN7 & 3Fh) = 0 && NC7KE <= ZXIM2J && (HIGH ROOTC) = HIGH BKT
        DISPLAY "FVKP: ",/D,NC7KE - NC7K," bytes in bank 7"
        ENDMODULE
