; PETSCII: the Commodore 64's character stream on a 40 x 25 screen , for the boards
; that send it. CTRL+F1 reaches it after Shift-JIS and code page 437. The font is the C64's
; character ROM 901225-01 (PETFONT 1: its 4 KB image from the build's petfont.bin, in bank 2 of
; the MegaROM and after the program in the 32 KB form). The build takes it from its media pack;
; no ROM image is part of CSTERM's own source.
;
; What is shown follows the C64's screen editor as its user's guide describes it:
; - printable bytes 20h-7Fh and A0h-FFh become screen codes (20h-3Fh as they are, 40h-5Fh - 40h,
;   60h-7Fh - 20h, A0h-BFh - 40h, C0h-FEh - 80h, FFh = 5Eh), drawn from the character ROM's set
;   in force: upper case and graphics (the start), or lower and upper case (0Eh; 8Eh back). A
;   switch changes every character on the screen, as the C64's does;
; - reverse (12h on, 92h off; RETURN turns it off) adds 80h to the screen code: the ROM's
;   reversed glyphs;
; - the 16 colour codes (05h 1Ch 1Eh 1Fh 81h 90h 95h-9Ch 9Eh 9Fh) set the colour of what follows,
;   on a black background; the palette is the C64's, rounded to the V9938's 3 bits a channel;
; - RETURN (0Dh, 8Dh) goes to the start of the next line; cursor down 11h, up 91h, right 1Dh,
;   left 9Dh; HOME 13h; CLR 93h (clear and home); DEL 14h deletes left of the cursor, INST 94h
;   opens a space at it; right past column 40 and printing in column 40 go on at the next line,
;   and the screen scrolls up past the 25th; other control codes do nothing.
; A cell is 12 x 16 pixels on screen: two of the terminal's 6-pixel columns; the 8 pixels of a
; glyph line become 12 by doubling pixels 0, 2, 4 and 6, and each line shows on both pages.
; The grid (docs/GRID.md) holds 40 x 25 cells of 2 bytes: the screen code (bit 7 reverse), then
; the colour.
; In the MegaROM this code sits in bank 1 (the messages' bank, in the second window while the
; terminal runs); pet_glyph, which brings bank 2 in for the font, is in bank 0 (glyph.asm).

PCOLS       EQU 40
PROWS       EQU 25
PET_FG0     EQU 14                  ; the colour at the start: light blue, the C64's own

; pet_enter: PETSCII on: the C64's palette, 25 rows and the key line under them, the screen and
; the grid cleared, the upper-case set, the cursor home.
pet_enter:
        LD      A,(je_on)           ; MSX-JE's window is Shift-JIS
        OR      A
        CALL    NZ,je_off
        XOR     A
        LD      (pstate),A
        LD      (pet_case),A
        LD      (pet_rvs),A
        LD      (wrapnext),A
        INC     A
        LD      (cur_on),A
        LD      A,PET_FG0
        LD      (pet_fg),A
        LD      A,PROWS
        LD      (strow),A
        LD      HL,pal_c64
        CALL    palette_load
        LD      BC,(PROWS+1)*256+0  ; the 25 rows and the old key line (row 24)
        CALL    pet_clear.fill
        JP      status_draw

; pet_leave: back to the 80 x 24 terminal (Shift-JIS): its palette, the screen and grid cleared.
pet_leave:
        XOR     A
        LD      (pstate),A
        LD      A,24
        LD      (strow),A
        CALL    palette_init
        CALL    term_init
        LD      DE,0                ; black, rows 0-25
        CALL    set_colours
        LD      BC,26*256+0
        CALL    fill_rows
        CALL    apply_colours
        LD      HL,grid
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,80*24-7*256
        CALL    grid_blank
        JP      status_draw

; pet_put: A = a received byte.
pet_put:
        CP      20h
        JR      C,pet_ctl
        CP      80h
        JR      C,.print
        CP      0A0h
        JR      C,pet_ctl
.print: CP      0FFh
        JR      NZ,.n1
        LD      A,5Eh
        JR      .sc
.n1:    CP      0C0h
        JR      C,.n2
        SUB     80h
        JR      .sc
.n2:    CP      0A0h
        JR      C,.n3
        SUB     40h
        JR      .sc
.n3:    CP      60h
        JR      C,.n4
        SUB     20h
        JR      .sc
.n4:    CP      40h
        JR      C,.sc
        SUB     40h
.sc:    LD      C,A
        LD      A,(pet_rvs)
        OR      A
        LD      A,C
        JR      Z,.nr
        OR      80h
.nr:    CALL    pet_cell
        JP      pet_right

pet_ctl:
        LD      HL,pet_colours
        LD      BC,16*256+0
.cc:    CP      (HL)
        JR      Z,.col
        INC     HL
        INC     C
        DJNZ    .cc
        LD      HL,pet_ctab
        LD      B,A
.t:     LD      A,(HL)
        INC     HL
        OR      A
        RET     Z                   ; not one: nothing
        CP      B
        JR      Z,.go
        INC     HL
        INC     HL
        JR      .t
.go:    LD      A,(HL)
        INC     HL
        LD      H,(HL)
        LD      L,A
        JP      (HL)
.col:   LD      A,C
        LD      (pet_fg),A
        RET

; the colour codes in the C64's colour order 0-15
pet_colours:
        DB      90h,05h,1Ch,9Fh,9Ch,1Eh,1Fh,9Eh,81h,95h,96h,97h,98h,99h,9Ah,9Bh
pet_ctab:
        DB      0Dh
        DW      pet_cr
        DB      8Dh
        DW      pet_cr
        DB      11h
        DW      pet_down
        DB      91h
        DW      pet_up
        DB      1Dh
        DW      pet_right
        DB      9Dh
        DW      pet_left
        DB      13h
        DW      pet_home
        DB      93h
        DW      pet_clear
        DB      12h
        DW      pet_rvs_on
        DB      92h
        DW      pet_rvs_off
        DB      14h
        DW      pet_del
        DB      94h
        DW      pet_ins
        DB      0Eh
        DW      pet_lower
        DB      8Eh
        DW      pet_upper
        DB      0

pet_rvs_on:
        LD      A,1
        LD      (pet_rvs),A
        RET
pet_rvs_off:
        XOR     A
        LD      (pet_rvs),A
        RET

pet_cr:
        XOR     A
        LD      (cur_x),A
        LD      (pet_rvs),A
; pet_down: a line down; past the last the screen scrolls up.
pet_down:
        LD      A,(cur_y)
        CP      PROWS-1
        JR      NC,pet_scroll
        INC     A
        LD      (cur_y),A
        RET
pet_scroll:
        XOR     A                   ; the new bottom line: the black background
        LD      (fillbyte),A
        CALL    scroll_up
        LD      HL,grid+2*PCOLS
        LD      DE,grid
        LD      BC,2*PCOLS*(PROWS-1)
        LDIR
        LD      HL,grid+2*PCOLS*(PROWS-1)
        LD      B,PCOLS
        JP      pet_blank

pet_up:
        LD      A,(cur_y)
        OR      A
        RET     Z
        DEC     A
        LD      (cur_y),A
        RET

pet_right:
        LD      A,(cur_x)
        INC     A
        CP      PCOLS
        JR      NC,.next
        LD      (cur_x),A
        RET
.next:  XOR     A
        LD      (cur_x),A
        JR      pet_down

pet_left:
        LD      A,(cur_x)
        OR      A
        JR      Z,.up
        DEC     A
        LD      (cur_x),A
        RET
.up:    LD      A,(cur_y)
        OR      A
        RET     Z
        DEC     A
        LD      (cur_y),A
        LD      A,PCOLS-1
        LD      (cur_x),A
        RET

pet_home:
        XOR     A
        LD      (cur_x),A
        LD      (cur_y),A
        RET

pet_clear:
        LD      BC,PROWS*256+0
.fill:  XOR     A                   ; B rows from row C, black; the grid all spaces
        LD      (fillbyte),A
        CALL    fill_rows
        LD      HL,grid
        LD      C,4
.g:     LD      B,250
        PUSH    BC
        CALL    pet_blank
        POP     BC
        DEC     C
        JR      NZ,.g
        JR      pet_home

; pet_del: the character left of the cursor goes, the rest of the line moves left; in column 1
; the last cell of the line above is cleared and the cursor goes there.
pet_del:
        LD      A,(cur_x)
        OR      A
        JR      NZ,.mid
        LD      A,(cur_y)
        OR      A
        RET     Z
        DEC     A
        LD      (cur_y),A
        LD      A,PCOLS-1
        LD      (cur_x),A
        LD      A,20h
        JP      pet_cell
.mid:   DEC     A
        LD      (cur_x),A
        CALL    pet_here
        LD      D,H
        LD      E,L
        INC     HL
        INC     HL
        LD      A,(cur_x)
        LD      B,A
        LD      A,PCOLS-1
        SUB     B
        ADD     A,A
        JR      Z,.last
        LD      C,A
        LD      B,0
        LDIR
.last:  EX      DE,HL
        LD      B,1
        CALL    pet_blank
        JR      pet_redraw

; pet_ins: a space opens at the cursor; the line's last character is lost.
pet_ins:
        LD      A,(cur_x)
        CP      PCOLS-1
        JR      NC,.blank
        LD      A,(cur_y)
        LD      C,A
        LD      B,PCOLS-1
        CALL    pet_map
        INC     HL                  ; the last cell's last byte
        LD      D,H
        LD      E,L
        DEC     HL
        DEC     HL
        LD      A,(cur_x)
        LD      B,A
        LD      A,PCOLS-1
        SUB     B
        ADD     A,A
        LD      C,A
        LD      B,0
        LDDR
.blank: CALL    pet_here
        LD      B,1
        CALL    pet_blank
; pet_redraw: the cells from the cursor to the end of its line, from the grid.
pet_redraw:
        LD      A,(cur_x)
.l:     PUSH    AF
        LD      B,A
        LD      A,(cur_y)
        LD      C,A
        CALL    pet_draw_xy
        POP     AF
        INC     A
        CP      PCOLS
        JR      C,.l
        RET

pet_lower:
        LD      A,1
        JR      pet_setcase
pet_upper:
        XOR     A
; pet_setcase: A = the character set (0 upper case and graphics, 1 lower and upper case). Every
; cell whose glyph differs between the two (all but the spaces, digits and signs 20h-3Fh) is drawn
; again, as the C64 shows the whole screen in the set in force.
pet_setcase:
        LD      HL,pet_case
        CP      (HL)
        RET     Z
        LD      (HL),A
        LD      C,0
.row:   PUSH    BC
        CALL    ring_fill           ; the line goes on while the screen is drawn again
        POP     BC
        LD      B,0
.col:   PUSH    BC
        CALL    pet_map
        LD      A,(HL)
        AND     7Fh
        CP      20h
        JR      C,.draw
        CP      40h
        JR      C,.skip
.draw:  POP     BC
        PUSH    BC
        CALL    pet_draw_xy
.skip:  POP     BC
        INC     B
        LD      A,B
        CP      PCOLS
        JR      C,.col
        INC     C
        LD      A,C
        CP      PROWS
        JR      C,.row
        RET

; pet_cell: A = a screen code into the cell at the cursor, in the colour in force, and drawn.
pet_cell:
        PUSH    AF
        CALL    pet_here
        POP     AF
        LD      (HL),A
        INC     HL
        LD      A,(pet_fg)
        LD      (HL),A
        LD      A,(cur_x)
        LD      B,A
        LD      A,(cur_y)
        LD      C,A
; pet_draw_xy: the cell at column B, row C drawn from the grid.
pet_draw_xy:
        PUSH    BC
        CALL    pet_map
        LD      E,(HL)              ; the screen code
        INC     HL
        LD      A,(HL)              ; the colour
        PUSH    DE
        LD      D,A
        RRCA
        RRCA
        RRCA
        RRCA
        AND     7
        LD      E,A                 ; the background
        LD      A,D
        AND     0Fh
        LD      D,A
        CALL    set_colours
        POP     DE
        LD      A,E
        CALL    pet_glyph
        POP     BC
        PUSH    BC
        LD      A,B
        ADD     A,A
        LD      HL,kleft
        CALL    draw_half
        POP     BC
        LD      A,B
        ADD     A,A
        INC     A
        LD      HL,kright
        JP      draw_half

; pet_here: HL = the grid cell at the cursor.
pet_here:
        LD      A,(cur_x)
        LD      B,A
        LD      A,(cur_y)
        LD      C,A
; pet_map: B = column (0-39), C = row (0-24) -> HL = the cell (80 bytes a row).
pet_map:
        LD      L,C
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL               ; x 16
        LD      D,H
        LD      E,L
        ADD     HL,HL
        ADD     HL,HL               ; x 64
        ADD     HL,DE               ; x 80
        LD      E,B
        LD      D,0
        ADD     HL,DE
        ADD     HL,DE
        LD      DE,grid
        ADD     HL,DE
        RET

; pet_blank: B cells from HL become spaces in the colour in force.
pet_blank:
        LD      A,(pet_fg)
        LD      C,A
.c:     LD      (HL),20h
        INC     HL
        LD      (HL),C
        INC     HL
        DJNZ    .c
        RET

; pet_local: A = a byte of CSTERM's own texts (ASCII; Shift-JIS pairs are left out, escape
; sequences passed over) as PETSCII: RETURN for CR, LF dropped, BS the cursor left, letters in the set
; in force.
pet_local:
        LD      C,A
        LD      A,(pstate)
        OR      A
        JR      Z,.g
        DEC     A
        JR      NZ,.csi
        LD      A,C                 ; after ESC: [ starts a CSI, anything else ends it
        CP      '['
        LD      A,2
        JR      Z,.st
        XOR     A
.st:    LD      (pstate),A
        RET
.csi:   DEC     A
        JR      NZ,.end             ; 3: a Shift-JIS trail byte, left out
        LD      A,C                 ; 2: a CSI ends at its final byte
        CP      40h
        RET     C
.end:   XOR     A
        LD      (pstate),A
        RET
.g:     LD      A,C
        CP      1Bh
        JR      NZ,.n
        LD      A,1
        LD      (pstate),A
        RET
.n:     CP      0Dh
        JP      Z,pet_cr
        CP      08h
        JP      Z,pet_left
        CP      20h
        RET     C
        CP      7Fh
        JR      C,.asc
        CALL    sjis_lead_p         ; Shift-JIS: the pair is left out
        RET     NC
        LD      A,3
        LD      (pstate),A
        RET
.asc:   CP      'a'
        JR      C,.up
        CP      'z'+1
        JP      NC,pet_put
        SUB     20h                 ; a-z: 41h-5Ah
        JP      pet_put
.up:    CP      'A'
        JP      C,pet_put
        CP      'Z'+1
        JP      NC,pet_put
        LD      C,A
        LD      A,(pet_case)
        OR      A
        LD      A,C
        JP      Z,pet_put           ; the upper-case set: 41h-5Ah are the capitals
        ADD     A,80h               ; the lower-case set: C1h-DAh
        JP      pet_put

; pet_key: C = a key that is not a command, as the C64's keyboard would send it: the cursor keys,
; HOME, CLS (SHIFT+HOME) as CLR, INS, BS and DEL as DEL, RETURN, ESC as the C64's arrow key (5Fh),
; CTRL+C as RUN/STOP; CTRL+1-8 the colours black, white, red, cyan, purple, green, blue, yellow,
; CTRL+9 reverse on, CTRL+0 off, as on the C64; a-z as 41h-5Ah and A-Z as C1h-DAh (the C64's
; unshifted and shifted letters); the other ASCII signs 20h-5Fh as they are; nothing else.
pet_key:
        LD      A,C
        LD      HL,pet_keys
.k:     LD      B,(HL)
        INC     B
        DEC     B
        JR      Z,.nk
        INC     HL
        CP      B
        JR      Z,.hit
        INC     HL
        JR      .k
.hit:   LD      A,(HL)
        JP      key_out
.nk:    CP      80h                 ; CTRL and a digit, as the timer hook marked it
        JR      C,.dg
        CP      8Ah
        RET     NC
        SUB     80h
        JR      .cd
.dg:    CP      '0'
        JR      C,.asc
        CP      '9'+1
        JR      NC,.asc
        LD      B,A
        LD      A,6                 ; CTRL held?
        CALL    SNSMAT
        AND     2
        LD      A,B
        JR      NZ,.asc
        SUB     '0'
.cd:    LD      HL,pet_cdig
        ADD     A,L
        LD      L,A
        JR      NC,.c
        INC     H
.c:     LD      A,(HL)
        JP      key_out
.asc:   CP      'a'
        JR      C,.up
        CP      'z'+1
        RET     NC
        SUB     20h
        JP      key_out
.up:    CP      'A'
        JR      C,.p
        CP      'Z'+1
        JR      NC,.p
        ADD     A,80h
        JP      key_out
.p:     CP      20h
        RET     C
        CP      60h
        RET     NC
        JP      key_out
pet_keys:
        DB      1Eh,91h,1Fh,11h,1Ch,1Dh,1Dh,9Dh,0Bh,13h,0Ch,93h,12h,94h,08h,14h,7Fh,14h
        DB      0Dh,0Dh,1Bh,5Fh,03h,03h,0
pet_cdig:
        DB      92h,90h,05h,1Ch,9Fh,9Ch,1Eh,1Fh,9Eh,12h

; The C64's colours (Pepto's measured VIC-II palette, rounded to 3 bits a channel), in the
; palette registers' form 0RRR0BBB, 00000GGG.
pal_c64:
        DB      00h,0               ; 0 black
        DB      77h,7               ; 1 white
        DB      31h,1               ; 2 red
        DB      35h,5               ; 3 cyan
        DB      34h,2               ; 4 purple
        DB      22h,4               ; 5 green
        DB      13h,1               ; 6 blue
        DB      53h,5               ; 7 yellow
        DB      31h,2               ; 8 orange
        DB      20h,2               ; 9 brown
        DB      42h,3               ; 10 light red
        DB      22h,2               ; 11 dark grey
        DB      33h,3               ; 12 grey
        DB      44h,6               ; 13 light green
        DB      35h,3               ; 14 light blue
        DB      44h,4               ; 15 light grey
