;==============================================================================
; board.asm - the board: squares of 14 x 24 dots (7 cells, 3 rows), the same in both picture modes
;
; A square is composed in SQBUF (24 rasters of 7 bytes, each two dots of any colour, bits 6-4 and 2-0) and then written;
; the standard mode shows every second raster of it. tools/pieces.py holds the drawings.
;==============================================================================

; SQ64: A = a 0x88 square -> 0-63. Clobbers BC.
SQ64:   ld      b,a
        and     70h
        rrca
        ld      c,a
        ld      a,b
        and     7
        or      c
        ret
; SQ88: A = 0-63 -> 0x88. Clobbers BC.
SQ88:   ld      b,a
        and     38h
        add     a,a
        ld      c,a
        ld      a,b
        and     7
        or      c
        ret
; SQTXT: A = 0-63 -> "e4" at DE, DE + 2. Clobbers AF.
SQTXT:  push    af
        and     7
        add     a,'a'
        ld      (de),a
        inc     de
        pop     af
        rrca
        rrca
        rrca
        and     7
        add     a,'1'
        ld      (de),a
        inc     de
        ret

; SYNC: the program's copy of the position (ENG_BOARD) and the check mark. Out: A = ENG_STATE's bits.
; Clobbers all registers.
SYNC:   ld      de,UBUF
        call    A_BOARD
        call    A_STATE
        ld      (MVSTATE),a
        ld      c,0FFh
        and     ST_CHECK
        jr      z,.s3
        ld      a,(USTM)                ; the king of the side to move (code 3 or 11)
        or      3
        ld      hl,UBRD
        ld      c,0
.s1:    cp      (hl)
        jr      z,.s3
        inc     hl
        inc     c
        jr      .s1
.s3:    ld      a,c
        ld      (CHKSQ),a
        ld      a,(MVSTATE)
        ret

; DRAWBRD: the coordinates and all squares. Clobbers all registers.
DRAWBRD:
        ld      hl,VLOCK
        inc     (hl)
        ld      bc,0800h                ; B = 8 down to 1, C = 0 to 7 from the top and from the left
.l1:    push    bc
        ld      a,(FLIP)
        or      a
        ld      a,b                     ; the rank of row C: 8 - C, or 1 + C with Black at the bottom
        jr      z,.l2
        ld      a,c
        inc     a
.l2:    add     a,'0'
        push    af
        ld      a,c
        add     a,a
        add     a,c
        inc     a
        ld      b,a                     ; its row: 3 C + 1
        ld      c,1
        call    CELL
        pop     af
        call    PRCH
        pop     bc
        push    bc
        ld      a,(FLIP)
        or      a
        ld      a,c                     ; the file of column C: C, or 7 - C
        jr      z,.l3
        ld      a,7
        sub     c
.l3:    add     a,'a'
        push    af
        ld      a,c
        add     a,a
        add     a,a
        add     a,a
        sub     c
        add     a,BRDCOL + 3
        ld      c,a
        ld      b,24
        call    CELL
        pop     af
        call    PRCH
        pop     bc
        inc     c
        djnz    .l1
        ld      hl,VLOCK
        dec     (hl)
        xor     a
.d1:    push    af
        call    DRAWSQ
        pop     af
        inc     a
        cp      64
        jr      c,.d1
        ret

; DRAWSQ: square A (0-63) with its piece, its marks and the cursor. Clobbers all registers.
DRAWSQ: ld      (DSQ),a
        ld      c,a
        call    SQSTATE                 ; (game.asm: what the square shows from now on, for DRAWCHG)
        ld      hl,SHOWN
        ld      a,c
        call    ADDA
        ld      (hl),b
        ld      a,c
        and     7
        ld      e,a                     ; E = file, D = rank
        ld      a,c
        rrca
        rrca
        rrca
        and     7
        ld      d,a
        add     a,e                     ; a1 (an even sum) is dark
        rrca
        ld      a,C_DARK
        jr      nc,.c0
        ld      a,C_LIGHT
.c0:    ld      (SQBG),a
        ld      a,(FLIP)                ; the square's row and column on the screen
        or      a
        jr      nz,.f1
        ld      a,7
        sub     d
        ld      d,a
        jr      .f2
.f1:    ld      a,7
        sub     e
        ld      e,a
.f2:    ld      a,d
        add     a,a
        add     a,d
        ld      b,a                     ; row 3 x, cell 7 x + BRDCOL
        ld      a,e
        add     a,a
        add     a,a
        add     a,a
        sub     e
        add     a,BRDCOL
        ld      c,a
        call    CELL
        ld      (SQAD),hl
        ld      a,(DSQ)                 ; the marks, the strongest last
        ld      c,a
        ld      hl,MARKTAB
.m1:    ld      e,(hl)                  ; a cell that holds a square, and that mark's colour
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,d
        or      e
        jr      z,.m2
        ld      a,(de)
        cp      c
        jr      nz,.m3
        ld      a,(hl)
        ld      (SQBG),a
.m3:    inc     hl
        jr      .m1
.m2:    ld      a,(SQBG)                ; the empty square
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      b
        ld      hl,SQBUF
        ld      de,SQBUF + 1
        ld      bc,SQBYTES - 1
        ld      (hl),a
        ldir
        ld      a,(DSQ)
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        or      a
        call    nz,SQPIECE
        ld      a,(DSQ)                 ; the cursor: a frame of one dot and two rasters
        ld      hl,CURSQ
        cp      (hl)
        call    z,SQFRAME
        ld      hl,VLOCK
        inc     (hl)
        ld      a,(VMODE)               ; the standard mode: every second raster, 4 blocks
        cp      VFINE
        ld      a,7                     ; (bytes of SQBUF skipped after each raster written)
        jr      nz,.v0
        xor     a
.v0:    ld      (SQSKIP),a
        ld      de,SQBUF
        ld      hl,(SQAD)
        ld      b,3                     ; three rows of text
.v1:    push    bc
        push    hl
        ld      a,(VBLK)
        ld      b,a
.v2:    push    bc
        push    hl
        ld      bc,0700h + V_BIT8
.v3:    ld      a,(de)
        call    VPUT
        inc     de
        inc     hl
        djnz    .v3
        ld      a,(SQSKIP)
        add     a,e
        ld      e,a
        jr      nc,.v4
        inc     d
.v4:    pop     hl
        ld      a,(VSTEP)
        add     a,h
        ld      h,a
        pop     bc
        djnz    .v2
        pop     hl
        ld      bc,CELLS
        add     hl,bc
        pop     bc
        djnz    .v1
        ld      hl,VLOCK
        dec     (hl)
        ret
MARKTAB: DW     LASTFR
        DB      C_LAST
        DW      LASTTO
        DB      C_LAST
        DW      CHKSQ
        DB      C_CHECK
        DW      HINTFR
        DB      C_SEL
        DW      HINTTO
        DB      C_SEL
        DW      SELSQ
        DB      C_SEL
        DW      0

; SQPIECE: the piece A (code 1-15) over SQBUF. A dot's two bits: 0 the square, 1 outline, 2 body, 3 inner line.
; White: black, white, black; Black: black, black, white. Clobbers all main registers.
SQPIECE:
        ld      c,a
        and     8
        ld      hl,PALW
        jr      z,.p0
        ld      hl,PALB
.p0:    ld      de,SQPAL + 1            ; SQPAL[0] = the square's colour
        ld      a,(SQBG)
        ld      (SQPAL),a
        ldi
        ldi
        ldi
        inc     c                       ; (LDI took three from C)
        inc     c
        inc     c
        ld      hl,SQNIB                ; SQNIB[n] = the byte of the dots n >> 2 and n AND 3
        ld      b,0
.n1:    ld      a,b
        rrca
        rrca
        and     3
        call    .pal
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      d,a
        ld      a,b
        and     3
        call    .pal
        or      d
        ld      (hl),a
        inc     hl
        inc     b
        bit     4,b
        jr      z,.n1
        ld      a,c                     ; the drawing: P N B R Q K in the file, the engine's types 1 2 5 6 7 3
        and     7
        ld      hl,PORDER
        call    ADDA
        ld      l,(hl)                  ; x 96
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,PIECES
        add     hl,de
        ld      de,SQBUF
        ld      b,24
.r1:    push    bc
        ld      b,3                     ; three bytes of two nibbles, then one nibble
.r2:    ld      a,(hl)
        rrca
        rrca
        rrca
        rrca
        call    .nib
        ld      a,(hl)
        call    .nib
        inc     hl
        djnz    .r2
        ld      a,(hl)
        rrca
        rrca
        rrca
        rrca
        call    .nib
        inc     hl
        pop     bc
        djnz    .r1
        ret
.nib:   and     0Fh                     ; a nibble's two dots to (DE)
        push    hl
        ld      hl,SQNIB
        add     a,l
        ld      l,a                     ; (SQNIB within a page: asserted)
        ld      a,(hl)
        pop     hl
        ld      (de),a
        inc     de
        ret
.pal:   push    hl
        ld      hl,SQPAL
        add     a,l
        ld      l,a
        ld      a,(hl)
        pop     hl
        ret
PALW:   DB      BLACK, WHITE, BLACK
PALB:   DB      BLACK, BLACK, WHITE
PORDER: DB      0, 0, 1, 5, 0, 2, 3, 4

; SQFRAME: the cursor's frame in SQBUF. Clobbers AF, BC, HL.
SQFRAME:
        ld      hl,SQBUF
        call    .bar
        ld      b,20                    ; the sides: the left dot of byte 0, the right dot of byte 6
.f1:    ld      a,(hl)
        and     0Fh
        or      C_CURS << 4
        ld      (hl),a
        ld      a,6
        call    ADDA
        ld      a,(hl)
        and     0F0h
        or      C_CURS
        ld      (hl),a
        inc     hl
        djnz    .f1
.bar:   ld      b,14
.f2:    ld      (hl),C_CURS * 11h
        inc     hl
        djnz    .f2
        ret

; MARKSQ: the square whose number lies at HL gets the number A (0FFh: none): the old and the new one redrawn.
; Clobbers all registers.
MARKSQ: ld      b,(hl)
        ld      (hl),a
        cp      b
        ret     z
        push    af
        ld      a,b
        cp      64
        call    c,DRAWSQ
        pop     af
        cp      64
        call    c,DRAWSQ
        ret
