;==============================================================================
; screen.asm - the Ace's screen: 32 x 24 characters, white on black, bit 7 inverts one.
; Everything is written through 2400h and 2C00h, where the processor waits for the beam and no dots appear.
;==============================================================================
BRDROW    EQU 2                 ; the board: rows 2-17, columns 2-17 (squares of 2 x 2 characters); ranks in column 0, files in row 18
BRDCOL    EQU 2
PANCOL    EQU 20                ; the panel: columns 20-31
CLKROW    EQU 2                 ; White's clock, Black's below it
LEVROW    EQU 5
TWOROW    EQU 6                 ; "TWO PLAYERS"
KEYROW    EQU 7
LISTROW   EQU 9                 ; the move list: rows 9-12, a full move each
LISTN     EQU 4
STATROW   EQU 15                ; the status: rows 15 (inverse) and 16
INROW     EQU 21                ; the move being made
INV       EQU 80h
MARKCH    EQU 112               ; characters 112-127: four marked squares, made as they are needed

; SETCHARS: the program's 128 characters into the character memory. Clobbers AF, BC, DE, HL
SETCHARS:
        ld      hl,TILES
        ld      de,CHARS
        ld      bc,256
        ldir                            ; codes 0-31
        ld      hl,LETTERS              ; 32-95
        ld      bc,512
        ldir
        ld      hl,TILES + 256          ; 96-111; (112-127 when a mark needs them)
        ld      bc,128
        ldir
        ret

; ROMCHARS: the Ace's own set again. 0-31: quarter squares, bit 0 top right, 1 top left, 2 bottom right. 32-126: the ROM holds 7, 6 or 7 rows of each,
; read here and now; 127 all 8. Clobbers AF, BC, DE, HL
ROMCHARS:
        ld      de,CHARS
        ld      c,0
.block: ld      a,c
        rra                             ; CY = bit 0
        sbc     a,a
        and     0Fh
        ld      l,a
        ld      a,c
        and     2
        ld      a,l
        jr      z,.b1
        or      0F0h
.b1:    call    .four
        ld      a,c
        and     4
        jr      z,.b2
        ld      a,0Fh
.b2:    call    .four
        inc     c
        bit     5,c
        jr      z,.block
        ld      hl,1D7Bh
        ld      bc,31 * 256 + 7         ; 32-62: rows 1 to 7
        call    .set
        ld      bc,32 * 256 + 6         ; 63-94: rows 1 to 6
        call    .set
        ld      bc,32 * 256 + 7         ; 95-126
        call    .set
        ld      bc,8                    ; 127
        ldir
        ret
.four:  ld      b,4
.f1:    ld      (de),a
        inc     de
        djnz    .f1
        ret
.set:   push    bc                      ; B characters of C stored rows, empty rows around them
        xor     a
        ld      (de),a
        inc     de
        ld      b,0
        ld      a,c
        ldir
        cp      7
        jr      z,.s1
        xor     a
        ld      (de),a
        inc     de
.s1:    pop     bc
        djnz    .set
        ret

; SCRAD: B = row, C = column -> HL. Clobbers AF
SCRAD:  ld      a,b
        rrca
        rrca
        rrca
        ld      l,a
        and     3
        add     a,HIGH SCREEN
        ld      h,a
        ld      a,l
        and     0E0h
        or      c
        ld      l,a
        ret

; PRCH: A = a character at HL, small letters as capitals; HL + 1. Clobbers AF
PRCH:   cp      'a'
        jr      c,.p1
        cp      'z' + 1
        jr      nc,.p1
        sub     20h
.p1:    ld      (hl),a
        inc     hl
        ret

; PRAT: B = row, C = column, HL = a 0-terminated string. BC kept; HL = the cell behind it. Clobbers AF, DE
PRAT:   ex      de,hl
        call    SCRAD
.p1:    ld      a,(de)
        or      a
        ret     z
        inc     de
        call    PRCH
        jr      .p1

; PANEL: B = row, HL = a string, padded to column 31, and a blank before it, in column 19, where a move from 100 on has its first digit.
; Out: HL = the place in column 19. Clobbers AF, C, DE
PANEL:  ld      c,PANCOL
        call    PRAT
.pad:   ld      a,l                     ; column 0 of the next row: done
        and     31
        jr      z,.end
        ld      (hl),' '
        inc     hl
        jr      .pad
.end:   ld      de,PANCOL - 1 - 32
        add     hl,de
        ld      (hl),' '
        ret

; INVERT: B = row, C = column, D = characters: inverted. Clobbers AF, D, HL
INVERT: call    SCRAD
.i1:    set     7,(hl)
        inc     hl
        dec     d
        jr      nz,.i1
        ret

; CLS: Clobbers BC, DE, HL
CLS:    ld      hl,SCREEN
        ld      de,SCREEN + 1
        ld      bc,767
        ld      (hl),' '
        ldir
        ret

;------------------------------------------------------------------------------
; DRAWCLKS: both clocks, the side to move's inverse while a clock runs. From the IRQ, and under DI from the main loop (CLKBUF is shared).
; "WHITE  0:07", from ten minutes on one blank less, from a hundred on 12 characters. Clobbers AF, BC, DE, HL
;------------------------------------------------------------------------------
DRAWCLKS:
        ld      b,CLKROW
        ld      hl,(CLKW)
        ld      de,T_WHITE
        call    .one
        ld      hl,(CLKB)
        ld      de,T_BLACK
.one:   push    bc                      ; B = the row
        push    hl
        ex      de,hl
        ld      de,CLKBUF
        ld      bc,5
        ldir
        pop     hl
        ld      bc,60                   ; A = the minutes' hundreds and so on: HL / 60, at most 1,092
        ld      a,0FFh
        push    de
        ld      de,0
.min:   or      a
        sbc     hl,bc
        jr      c,.sec
        inc     de
        jr      .min
.sec:   add     hl,bc
        ld      a,l                     ; A = the seconds
        ex      de,hl                   ; HL = the minutes
        pop     de
        push    af
        ld      a,' '
        ld      (de),a
        inc     de
        ld      a,h                     ; below ten minutes a second blank
        or      a
        jr      nz,.wide
        ld      a,l
        cp      10
        jr      nc,.wide
        ld      a,' '
        ld      (de),a
        inc     de
.wide:  call    NUMLEFT
        ld      a,':'
        ld      (de),a
        inc     de
        pop     af
        ld      b,'0' - 1
.ten:   inc     b
        sub     10
        jr      nc,.ten
        add     a,'0' + 10
        ld      c,a
        ld      a,b
        ld      (de),a
        inc     de
        ld      a,c
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        pop     bc
        push    bc
        ld      a,(RUNSIDE)             ; no clock runs (game over): both plain
        inc     a
        jr      z,.plain
        ld      a,(USTM)                ; 0 or 8
        rrca
        rrca
        rrca
        add     a,CLKROW
        cp      b
        jr      nz,.plain
        ld      hl,CLKBUF               ; inverse as it is written, so that nothing flickers
.inv:   ld      a,(hl)
        or      a
        jr      z,.plain
        set     7,(hl)
        inc     hl
        jr      .inv
.plain: ld      hl,CLKBUF
        call    PANEL
        pop     bc
        inc     b
        ret

; NUMLEFT: HL (0-9999) in decimal at DE, no blanks before it; DE behind it. Clobbers AF, BC, HL
NUMLEFT:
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
        xor     a
        ld      (NUMLZ),a
        ret
.dig:   xor     a
.d1:    or      a
        sbc     hl,bc
        jr      c,.d2
        inc     a
        jr      .d1
.d2:    add     hl,bc
        ld      c,a
        ld      a,(NUMLZ)
        or      c
        ld      (NUMLZ),a
        ret     z                       ; a leading zero
        ld      a,c
        add     a,'0'
        ld      (de),a
        inc     de
        ret

;------------------------------------------------------------------------------
; The board
;------------------------------------------------------------------------------
; DRAWBRD: all 64 squares and the coordinates. Clobbers all but IY'
DRAWBRD:
        xor     a
.d1:    push    af
        call    DRAWSQ
        pop     af
        inc     a
        cp      64
        jr      c,.d1
        ld      c,0
.d2:    ld      a,(FLIP)                ; display row c shows rank 8 - c (flipped: rank 1 + c), display column c file c (flipped: 7 - c)
        dec     a
        and     7                       ; 7 as White sees it, 0 flipped
        xor     c
        add     a,'1'
        ld      e,a
        ld      a,(FLIP)
        dec     a
        cpl
        and     7
        xor     c
        add     a,'A'
        ld      d,a
        push    bc
        ld      a,c
        add     a,a
        ld      c,a
        add     a,BRDROW
        ld      b,a
        push    bc
        ld      c,0
        call    SCRAD
        ld      (hl),e
        pop     bc
        ld      a,c
        add     a,BRDCOL
        ld      c,a
        ld      b,BRDROW + 16
        call    SCRAD
        ld      (hl),d
        pop     bc
        inc     c
        bit     3,c
        jr      z,.d2
        ret

; DRAWSQ: A = square 0-63, with its man and its mark: the last move grey, the square taken striped, the cursor a dotted frame, the strongest last.
; A king in check: his square shown empty while HIDESQ names it. Clobbers AF, BC, DE, HL, IX, IY
DRAWSQ: ld      (DSQ),a
        ld      c,a
        and     7
        ld      e,a                     ; E = file
        ld      a,c
        rrca
        rrca
        rrca
        and     7
        ld      d,a                     ; D = rank
        ld      a,(FLIP)
        dec     a
        and     7                       ; 7: White at the bottom, row 7 - rank, column file; 0: Black, row rank, column 7 - file
        ld      c,a
        xor     d
        add     a,a
        add     a,BRDROW
        ld      b,a
        ld      a,c
        xor     e
        xor     7
        add     a,a
        add     a,BRDCOL
        ld      c,a
        call    SCRAD
        ld      (DCELL),hl
        ld      a,d                     ; the colour: a1 (rank + file even) is dark
        add     a,e
        rrca
        and     80h
        ld      c,a                     ; C = 80h on a light square: every character inverse
        ld      de,(DSQ)                ; E = the square
        ld      hl,LASTFR               ; the marks lie behind each other: LASTFR, LASTTO, SELSQ, CURSQ
        ASSERT  LASTTO = LASTFR + 1 && SELSQ = LASTFR + 2 && CURSQ = LASTFR + 3
        ld      b,0
        ld      d,0FFh                  ; D = the mark, 0-3, or none
.mark:  ld      a,(hl)
        cp      e
        jr      nz,.m1
        ld      d,b
.m1:    inc     hl
        inc     b
        bit     2,b
        jr      z,.mark
        ld      a,(HIDESQ)
        cp      e
        ld      a,0
        jr      z,.man
        ld      a,e
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
.man:   or      a
        ld      b,0FFh                  ; B = the shape's first cell (0-44), or none
        jr      z,.shape
        ld      b,a
        and     7
        dec     a                       ; type - 1
        cp      4
        jr      c,.t1
        dec     a                       ; (no type 4: no gap)
.t1:    add     a,a
        add     a,a
        add     a,a
        ld      e,a
        ld      a,c                     ; solid: White on dark, Black on light
        rlca
        rlca
        rlca
        rlca                            ; 8 on a light square
        xor     b
        and     8
        rrca                            ; 4: the outline
        or      e
        ld      b,a
.shape: ld      hl,(DCELL)
        inc     d
        jr      nz,MARKED
        ld      a,b
        inc     a
        jr      z,.empty
        ld      a,b
        cp      32
        jr      c,PUT4
        add     a,64                    ; codes 96-111
        jr      PUT4
.empty: ld      a,' '
        or      c
        ld      (hl),a
        inc     l
        ld      (hl),a
        ld      de,31
        add     hl,de
        ld      (hl),a
        inc     l
        ld      (hl),a
        ret
; PUT4: A = the first of four characters, C = 80h inverse, HL = the square's top left cell. Clobbers AF, DE, HL
PUT4:   or      c
        ld      (hl),a
        inc     l
        inc     a
        ld      (hl),a
        inc     a
        ld      de,31
        add     hl,de
        ld      (hl),a
        inc     l
        inc     a
        ld      (hl),a
        ret

; MARKED: D = the mark + 1, B = the shape, C, HL as above: characters MARKCH + 4 x mark made of the shape and, on its ground, the pattern
MARKED: dec     d
        push    hl
        push    bc
        push    de
        ld      a,d                     ; the pattern: 0 and 1 the last move, 2 the square taken, 3 the cursor
        or      a
        jr      z,.p1
        dec     a
.p1:    ld      hl,PATTERNS
        call    ADD32
        push    hl
        pop     ix                      ; IX = the pattern
        ld      a,d
        ld      hl,CHARS + 8 * MARKCH
        call    ADD32
        push    hl
        pop     iy                      ; IY = the characters
        ld      a,b
        inc     a
        jr      z,.empty
        ld      l,b                     ; the shape's bytes: 8 a cell
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,TILES
        push    hl
        add     hl,de
        ex      de,hl                   ; DE = the shape
        pop     hl
        ld      bc,GROUND
        add     hl,bc                   ; HL = its ground
        ld      b,32
.b1:    ld      a,(ix)
        and     (hl)
        ld      c,a
        ld      a,(de)
        or      c
        ld      (iy),a
        inc     de
        inc     hl
        inc     ix
        inc     iy
        djnz    .b1
        jr      .put
.empty: ld      b,32
.b2:    ld      a,(ix)
        ld      (iy),a
        inc     ix
        inc     iy
        djnz    .b2
.put:   pop     de
        pop     bc
        pop     hl
        ld      a,d
        add     a,a
        add     a,a
        add     a,MARKCH
        jr      PUT4
; ADD32: HL += 32 x A. Clobbers AF
ADD32:  rrca
        rrca
        rrca
        jp      ADDA

; BLINK: the king in check, off his square for a quarter of the time while you think. From WAITKEY, once a picture. Clobbers all
BLINK:  ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(CHKSQ)
        cp      64
        ret     nc
        ld      c,a
        ld      a,(FRAMES)
        and     31
        ld      b,0FFh
        jr      z,.b1
        cp      24
        ret     nz
        ld      b,c
.b1:    ld      a,b
        ld      (HIDESQ),a
        ld      a,c
        jp      DRAWSQ
; UNBLINK: he stands on it again. Keeps A
UNBLINK:
        push    af
        ld      a,(HIDESQ)
        cp      64
        jr      nc,.u1
        ld      c,a
        ld      a,0FFh
        ld      (HIDESQ),a
        ld      a,c
        call    DRAWSQ
.u1:    pop     af
        ret

;------------------------------------------------------------------------------
; The panel
;------------------------------------------------------------------------------
DRAWPAN:
        di
        call    DRAWCLKS
        ei
        ld      hl,T_CLKOFF             ; as long as they are stopped
        ld      a,(CLKON)
        or      a
        jr      z,.w0
        ld      hl,T_NONE
.w0:    ld      b,CLKROW + 2
        call    PANEL
        ld      de,MSGBUF               ; "LEVEL AVG10"
        ld      hl,T_LEVEL
        call    STRCPY
        push    de
        call    LEVNAME                 ; HL = the level's 5 characters
        pop     de
        ld      bc,5
        ldir
        xor     a
        ld      (de),a
        ld      b,LEVROW
        ld      hl,MSGBUF
        call    PANEL
        ld      hl,T_NONE
        ld      a,(TWOPL)
        or      a
        jr      z,.w1
        ld      hl,T_TWOPL
.w1:    ld      b,TWOROW
        call    PANEL
        ld      b,KEYROW
        ld      hl,T_KEYS1
        call    PANEL
        ; fall through

; DRAWLIST: the last four full moves, "5 C1F4 C8F5", the one to be made as "...". Clobbers AF, BC, DE, HL
DRAWLIST:
        ld      a,(EDITF)               ; in the set-up: its keys, six lines
        or      a
        ld      hl,T_SETKEYS
        ld      b,LISTROW
        jp      nz,.keys
        ld      hl,T_NONE               ; (which may still stand there)
        ld      b,LISTROW + 4
        call    PANEL
        ld      hl,T_NONE
        ld      b,LISTROW + 5
        call    PANEL
        ld      hl,(NPL)                ; the full move being played, from 0: (ply + (Black began)) / 2
        ld      a,(STARTST)
        or      a
        jr      z,.l0
        inc     hl
.l0:    srl     h
        rr      l
        ld      de,LISTN - 1
        or      a
        sbc     hl,de
        jr      nc,.l1
        ld      hl,0
.l1:    ld      b,LISTROW
.line:  push    bc
        push    hl
        ld      de,MSGBUF
        push    hl
        add     hl,hl                   ; White's ply; Black's is the next. When Black began, ply 0 is Black's
        ld      a,(STARTST)
        or      a
        jr      z,.p0
        dec     hl
.p0:    ex      (sp),hl
        inc     hl
        call    NUMLEFT
        call    .blank
        pop     hl
        push    hl
        ld      bc,(NPL)
        bit     7,h                     ; no White move before Black's first
        jr      nz,.none
        or      a
        sbc     hl,bc
        jr      z,.dots                 ; to be made
        jr      nc,.empty               ; the whole line lies ahead
        pop     hl
        push    hl
        call    MV4
        jr      nz,.black               ; a promotion's letter took the blank
        jr      .gap
.none:  ld      hl,T_DOTS
        call    STRCPY
.gap:   call    .blank
.black: pop     hl
        inc     hl
        push    hl
        ld      bc,(NPL)
        or      a
        sbc     hl,bc
        jr      z,.dots
        jr      nc,.end
        pop     hl
        push    hl
        call    MV4
        jr      .end
.empty: ld      de,MSGBUF
        jr      .end
.dots:  ld      hl,T_DOTS
        call    STRCPY
.end:   pop     hl
        xor     a
        ld      (de),a
        pop     hl
        pop     bc
        push    bc
        push    hl
        ld      hl,MSGBUF + 12
        ld      a,(MSGBUF + 2)          ; a digit here: the number has three, and the first goes into column 19
        sub     '0'
        cp      10
        push    af
        jr      nc,.short
        inc     hl
.short: ld      (hl),0                  ; (a promotion late in the game may be one too long)
        ld      de,-12
        add     hl,de
        call    PANEL
        pop     af
        jr      nc,.ready
        ld      a,(MSGBUF)
        ld      (hl),a
.ready: pop     hl
        pop     bc
        inc     hl
        inc     b
        ld      a,b
        cp      LISTROW + LISTN
        jp      c,.line
        ret
.blank: ld      a,' '
        ld      (de),a
        inc     de
        ret
.keys:  push    hl
        call    PANEL
        pop     hl
        call    STRLEN
        inc     a
        call    ADDA
        inc     b
        ld      a,b
        cp      STATROW
        jr      nz,.keys
        ret

; MV4: HL = a ply -> "E2E4" at DE and, for a promotion, its letter; NZ then. Clobbers AF, BC, HL
MV4:    push    de
        call    RECAD
        pop     de
        call    .sq
        inc     hl
        call    .sq
        inc     hl
        ld      a,(hl)
        and     7
        ret     z
        ld      hl,T_PLET
        call    ADDA
        ld      a,(hl)
        ld      (de),a
        inc     de
        or      a
        ret
.sq:    ld      a,(hl)
        and     77h
        call    SQ64
        jp      SQTXT

; SETSTAT: HL = the status: its first line inverse, what follows "|" below it. Clobbers AF, BC, DE, HL
SETSTAT:
        ld      de,STATBUF              ; the first line apart: at most 12 characters and the 0
.s1:    ld      a,(hl)
        or      a
        jr      z,.s2
        inc     hl
        cp      "|"
        jr      z,.s2
        ld      (de),a
        inc     de
        jr      .s1
.s2:    xor     a
        ld      (de),a
        push    hl
        ld      hl,STATBUF
        call    STRLEN
        ld      b,STATROW
        push    af
        call    PANEL
        pop     af
        ld      d,a
        or      a
        ld      c,PANCOL
        call    nz,INVERT
        pop     hl
        ld      b,STATROW + 1
        jp      PANEL
STATBUF: DS     16

; CBTHINK: the engine's callback after each depth (IX = the result block; interrupts on, the engine's stack): depth and move in the status
CBTHINK:
        ld      de,MSGBUF
        ld      hl,T_THINK
        call    STRCPY
        ld      l,(ix + R_DEPTH)
        ld      h,0
        call    NUM3
        ld      hl,T_BEST
        call    STRCPY
        ld      a,(ix + R_BEST)
        call    SQ64
        call    SQTXT
        ld      a,(ix + R_BEST + 1)
        call    SQ64
        call    SQTXT
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        jr      SETSTAT

; DRAWIN: "MOVE: " and what is typed, or else the squares of piece and cursor. Clobbers AF, BC, DE, HL
DRAWIN: ld      de,MSGBUF
        ld      hl,T_MOVE
        call    STRCPY
        ld      a,(INLEN)
        or      a
        jr      z,.d1
        ld      hl,INBUF
        ld      c,a
        ld      b,0
        ldir
        jr      .d3
.d1:    ld      a,(SELSQ)
        ld      c,a
        cp      64
        call    c,SQTXT
        ld      a,(CURSQ)
        cp      64
        jr      nc,.d3
        cp      c
        call    nz,SQTXT
.d3:    ld      hl,MSGBUF + 13          ; blanks up to there: 7 characters at most
.d4:    ld      a,' '
        ld      (de),a
        inc     de
        ld      a,e
        cp      l
        jr      nz,.d4
        xor     a
        ld      (de),a
        ld      bc,INROW * 256 + BRDCOL
        ld      hl,MSGBUF
        jp      PRAT

; REDRAW: the whole screen of the game. Clobbers all
REDRAW: xor     a
        ld      (CLKVIS),a
        call    CLS
        ld      a,1
        ld      (CLKVIS),a
        ld      bc,0 * 256 + BRDCOL
        ld      hl,T_NAME
        call    PRAT
        call    DRAWBRD
        call    DRAWPAN
        call    SHOWSTAT
        jr      DRAWIN

; TEXTPAGE: HL = lines from row 0 on, C = 0 as they are, else centred; 0FFh ends them. Clobbers AF, BC, DE, HL
TEXTPAGE:
        push    bc
        xor     a
        ld      (CLKVIS),a
        push    hl
        call    CLS
        pop     hl
        pop     bc
        ld      b,0
.t1:    ld      a,(hl)
        cp      0FFh
        ret     z
        push    hl
        push    bc
        ld      a,c
        or      a
        jr      z,.t2
        call    STRLEN
        ld      c,a
        ld      a,32
        sub     c
        srl     a
        ld      c,a
.t2:    call    PRAT
        pop     bc
        pop     hl
        call    STRLEN
        inc     a
        call    ADDA
        inc     b
        jr      .t1

TITLEP: ld      hl,TITLET
        ld      c,1
        jr      TEXTPAGE
; TITLEN: the engine's name on the title page, then a key
TITLEN: ld      de,MSGBUF
        ld      hl,T_ENGINE
        call    STRCPY
        ld      hl,(ENAME)
        call    STRCPY
        ld      hl,T_NET
        call    STRCPY
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        call    STRLEN
        ld      c,a
        ld      a,32
        sub     c
        srl     a
        ld      c,a
        ld      b,5
        call    PRAT
        ld      bc,20 * 256 + 10
        ld      hl,T_ANYKEY
        call    PRAT
        call    KFLUSH
        jp      GETKEY

; I (or ?): the keys, on a page of their own
CMD_I:  ld      hl,HELPT
        ld      c,0
        call    TEXTPAGE
        call    KFLUSH
        call    GETKEY
        jp      REDRAW
