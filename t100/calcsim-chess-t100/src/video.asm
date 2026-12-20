;==============================================================================
; video.asm - the video memory, text, and the panel beside the board
;
; The processor reaches the video memory only through ports, one access in each horizontal retrace (TR pp.39-43):
; about 15,300 bytes a second, the program's scarcest resource. So the panel keeps a copy of what it shows (PSH) and
; writes only the cells that change.
;
; In the two picture modes a text cell must hold its character in every block of the video memory (the rasters of a
; row lie 2,048 bytes apart in the fine mode, pairs of them 4,096 apart in the standard one), so a character costs
; eight or four writes; in the text mode one.
;==============================================================================
VTEXT   EQU 0                   ; VMODE
VSTD    EQU 1
VFINE   EQU 2

; VPUT: A = the byte, C = V_BIT8 or 0 (the ninth bit), HL = the address. The address changes only under the read
; signal, so an interrupt at any point writes nothing wrong. Keeps BC, DE, HL.
VPUT:   push    af
        ld      a,h
        or      V_RD
        out     (V_ADDRH),a
        ld      a,l
        out     (V_ADDRL),a
        pop     af
        out     (V_DATA),a
        ld      a,h
        or      c
        out     (V_ADDRH),a             ; the write signal: everything stands
        in      a,(V_STAT)              ; asks for the access (sets busy)
.w1:    in      a,(V_STAT)
        and     V_BUSY
        jr      nz,.w1
.w2:    in      a,(V_STAT)              ; (TR's flow chart: busy gone, then come back)
        and     V_BUSY
        jr      z,.w2
        ld      a,h
        or      V_RD
        out     (V_ADDRH),a
        ret

; VINIT: the video chips as the ROM sets them, the 80-column text mode, cleared
VINIT:  ld      a,82h
        out     (V_PPI1),a
        ld      a,89h
        out     (V_PPI2),a
        ld      a,14
        out     (CRTC_REG),a
        ld      hl,CRTCTAB
        ld      b,0
.c1:    ld      a,b
        out     (CRTC_REG),a
        ld      a,(hl)
        out     (CRTC_DATA),a
        inc     hl
        inc     b
        ld      a,b
        cp      16
        jr      nz,.c1
        ld      a,VTEXT
; SETMODE: A = VTEXT, VSTD or VFINE: the picture off, the mode set, the 25 rows blank, the picture on.
; Clobbers all main registers.
SETMODE:
        ld      (VMODE),a
        ld      hl,VLOCK
        inc     (hl)
        ld      e,a
        add     a,a
        add     a,e
        ld      hl,MODETAB
        call    ADDA
        ld      a,0F0h                  ; HD46505S register 8: no display (as the ROM does, OBS)
        call    SKEW
        ld      a,(hl)
        out     (V_MODE),a
        inc     hl
        ld      a,(hl)
        ld      (VBLK),a
        inc     hl
        ld      a,(hl)
        ld      (VSTEP),a
        ld      hl,0                    ; every block: 25 rows of the colour white and 80 blanks
        ld      a,(VBLK)
        ld      b,a
        ld      c,0
.b1:    push    bc
        push    hl
        ld      b,PANROWS
.b2:    push    bc
        ld      a,V_COLOUR + WHITE
        call    VPUT
        inc     hl
        ld      b,CELLS - 1
        ld      a,' '
.b3:    ld      a,' '
        call    VPUT
        inc     hl
        djnz    .b3
        pop     bc
        djnz    .b2
        pop     hl
        pop     bc
        ld      a,(VSTEP)
        add     a,h
        ld      h,a
        djnz    .b1
        ld      hl,PSH                  ; the panel's copy: blank
        ld      de,PSH + 1
        ld      bc,PANROWS * (PANW + 1) - 1
        ld      (hl),' '
        ldir
        ld      hl,VLOCK
        dec     (hl)
        ld      a,50h                   ; the display on
; SKEW: A to the controller's register 8
SKEW:   push    af
        ld      a,8
        out     (CRTC_REG),a
        pop     af
        out     (CRTC_DATA),a
        ret
MODETAB: DB     MODE_TEXT, 1, 0         ; the mode port, the blocks, the step of the address's high byte
        DB      MODE_STD, 4, 10h
        DB      MODE_FINE, 8, 08h
; 80 x 25 (TR p.38, and what the ROM writes for WIDTH 80, OBS); the cursor off, the start address 0
CRTCTAB: DB     113, 81, 93, 38h, 31, 6, 25, 28, 0F0h, 7, 20h, 7, 0, 0, 0, 0

; CELL: B = row, C = cell -> HL = row x 81 + cell. Clobbers AF.
CELL:   push    de
        ld      l,b
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; x 16
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl                   ; x 64
        add     hl,de
        ld      e,b
        ld      d,0
        add     hl,de
        ld      e,c
        add     hl,de
        pop     de
        ret

; PRCH: A = a character at cell HL, in every block; HL + 1 after. Clobbers AF.
PRCH:   push    bc
        push    hl
        push    de
        ld      e,a
        ld      a,(VBLK)
        ld      b,a
        ld      a,(VSTEP)
        ld      d,a
        ld      c,0
.p1:    ld      a,e
        call    VPUT
        ld      a,h
        add     a,d
        ld      h,a
        djnz    .p1
        pop     de
        pop     hl
        pop     bc
        inc     hl
        ret

; PRAT: HL = a 0-terminated text at row B, cell C, in colour E (the whole row's: its cell 0). Outside the panel.
; Clobbers AF, DE, HL.
PRAT:   push    hl
        ld      hl,VLOCK
        inc     (hl)
        push    bc
        ld      c,0
        call    CELL
        pop     bc
        ld      a,e
        or      V_COLOUR
        call    PRCH
        pop     de
        call    CELL
.a1:    ld      a,(de)
        or      a
        jr      z,.a2
        call    PRCH
        inc     de
        jr      .a1
.a2:    ld      hl,VLOCK
        dec     (hl)
        ret

; PROW: the panel's row B: HL = a 0-terminated text (its first 21 characters), in colour E, the rest blank. Writes
; only what differs from PSH. Called by the program and by the tick (main registers only, reentrant).
; Clobbers AF, BC, DE, HL.
PROW:   push    hl
        ld      hl,VLOCK
        inc     (hl)
        ld      c,PANCOL
        call    CELL
        push    hl                      ; (the cell, then the text under it)
        ld      a,e
        or      V_COLOUR
        push    af
        ld      l,b                     ; PSH + 22 x row
        ld      h,0
        ld      e,b
        ld      d,h
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,de                   ; x 11
        add     hl,hl
        ld      de,PSH
        add     hl,de
        ex      de,hl                   ; DE = the copy
        pop     af
        pop     hl                      ; HL = the cell; the text on the stack
        call    .put
        ld      b,PANW
.r1:    ex      (sp),hl
        ld      a,(hl)
        or      a
        jr      z,.r2
        inc     hl
        jr      .r3
.r2:    ld      a,' '
.r3:    ex      (sp),hl
        call    .put
        djnz    .r1
        pop     hl
        ld      hl,VLOCK
        dec     (hl)
        ret
.put:   ex      de,hl
        cp      (hl)
        jr      z,.same
        ld      (hl),a
        ex      de,hl
        call    PRCH
        inc     de
        ret
.same:  inc     hl
        ex      de,hl
        inc     hl
        ret

; PROWS: the text number A in the panel's row B, colour E. Clobbers AF, BC, DE, HL.
PROWS:  call    STRA
        jr      PROW
; PBLANK: the panel's rows B to C blank. Clobbers AF, DE, HL; B = C + 1 after.
PBLANK: push    bc
        ld      hl,T_NONE
        ld      e,WHITE
        call    PROW
        pop     bc
        inc     b
        ld      a,c
        cp      b
        jr      nc,PBLANK
        ret
; PCLEAR: the whole panel blank. Clobbers AF, BC, DE, HL.
PCLEAR: ld      bc,PANROWS - 1
        jr      PBLANK

; STR / STRA: HL (or A) = a text's number -> HL = the text in the chosen language. Clobbers AF.
STR:    ld      a,l
STRA:   push    de
        ld      l,a
        ld      h,0
        add     hl,hl
        ld      de,STRTAB + 2
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,STRTAB
        add     hl,de
        pop     de
        ret
; STRCPY: the text at HL to DE, without its 0. Clobbers AF; HL, DE after the text.
STRCPY: ld      a,(hl)
        or      a
        ret     z
        ld      (de),a
        inc     hl
        inc     de
        jr      STRCPY
; STRACPY: the text number A to DE. Clobbers AF, HL; DE after it.
STRACPY:
        call    STRA
        jr      STRCPY
; STRPAD: the text at HL to DE, padded with blanks to B characters. Clobbers AF, B, HL; DE after.
STRPAD: ld      a,(hl)
        or      a
        jr      z,.p1
        inc     hl
        jr      .p2
.p1:    ld      a,' '
.p2:    ld      (de),a
        inc     de
        djnz    STRPAD
        ret

; NUM: HL (unsigned) in decimal at DE, no leading zeros. Clobbers AF, BC, HL; DE after.
NUM:    xor     a
        ld      (NUML),a
        ld      bc,10000
        call    .dig
        ld      bc,1000
        call    .dig
        ld      bc,100
        call    .dig
        ld      bc,10
        call    .dig
        ld      a,l
        add     a,'0'
        ld      (de),a
        inc     de
        ret
.dig:   call    DIVS                    ; A = the digit
        ld      c,a
        ld      a,(NUML)                ; a digit other than 0 written yet, or this one?
        or      c
        ret     z
        ld      (NUML),a
        ld      a,c
        add     a,'0'
        ld      (de),a
        inc     de
        ret
