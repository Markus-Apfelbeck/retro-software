; The terminal: an ECMA-48 parser (states: ground, ESC, CSI, a skipped byte, a control string)
; driving the screen operations, with Shift-JIS in the ground state.
;
; Emulations (milestone 1): the ANSI-BBS subset of the ANSI-BBS server document and the VT100's
; cursor and erase functions: C0 BEL (BEEP) BS HT LF VT FF CR, DEL (ignored, or BS: CTRL+F2);
; ESC 7 8 D E M c, ESC [ (CSI), ESC  # (one byte skipped), ESC ] P ^ _ (strings, swallowed
; up to BEL or ESC \);
; CSI A B C D E F G H f J K L M d m n s u, CSI ? 25 h/l and CSI > 5 h/l (the cursor), others
; ignored. CSI n L / M insert and delete lines (VT102, ANSI.SYS); CSI 6 n is answered with the
; cursor's place, ESC [ row ; column R, and CSI 5 n with ESC [ 0 n (ECMA-48 DSR, CPR).
; The screen is 80 columns x 24 rows. Writing in the last column leaves the cursor there until
; the next printable character (deferred wrap). A full-width character takes two columns and
; wraps first when only one is left.

ST_GROUND   EQU 0
ST_ESC      EQU 1
ST_CSI      EQU 2
ST_SKIP     EQU 3
ST_STRING   EQU 4
ST_STRESC   EQU 5
ST_SJIS2    EQU 6

COLS        EQU 80
ROWS        EQU 24
MAXPAR      EQU 8

; term_init: home, default colours, the screen as screen_init left it (all colour 0).
term_init:
        XOR     A
        LD      (pstate),A
        LD      (cur_x),A
        LD      (cur_y),A
        LD      (wrapnext),A
        LD      (sav_x),A
        LD      (sav_y),A
        LD      (attr_bold),A
        LD      (attr_rev),A
        LD      (attr_ul),A
        LD      (attr_hid),A
        LD      A,7
        LD      (attr_fg),A
        XOR     A
        LD      (attr_bg),A
        LD      A,1
        LD      (cur_on),A
        JP      apply_colours

; apply_colours: the current attributes -> the pixel-pair table and the fill byte.
; Reverse swaps the two colours first; bold then brightens the colour the glyph is drawn in, so
; the background is always one of the eight (the grid's attribute holds it in 3 bits).
apply_colours:
        LD      A,(attr_fg)
        LD      D,A
        LD      A,(attr_bg)
        LD      E,A
        LD      A,(attr_rev)
        OR      A
        JR      Z,.nr
        LD      A,D
        LD      D,E
        LD      E,A
.nr:    LD      A,E                 ; a bright colour reversed into the background: its normal form
        AND     7
        LD      E,A
        LD      A,(attr_bold)
        OR      A
        JR      Z,.nb
        SET     3,D                 ; bold: the bright colour
.nb:    LD      A,(attr_hid)        ; hidden: the glyph in the background colour (the grid says so too)
        OR      A
        JR      Z,.nh
        LD      D,E
.nh:    LD      A,E                 ; the grid's attribute: foreground 0-3, background 4-6
        RLCA
        RLCA
        RLCA
        RLCA
        OR      D
        LD      (cur_attr),A
        JP      set_colours

; term_put: A = one received byte.
term_put:
        LD      C,A
        IF      PETFONT
        LD      A,(charset)         ; PETSCII: its own screen (pet.asm)
        CP      2
        LD      A,C
        JP      Z,pet_put
        ENDIF
        LD      A,(kflags)          ; literal mode (SHIFT+F1): a control code shows as ^ and code+40h
        AND     KF_LIT
        JR      Z,term_put_c
        LD      A,C
        CP      20h
        JR      NC,term_put_c
        ADD     A,40h
        PUSH    AF
        LD      A,'^'
        CALL    term_put_raw
        POP     AF
; term_put_raw: A = a byte through the terminal whatever literal mode says (CSTERM's own texts).
term_put_raw:
        LD      C,A
        IF      PETFONT
        LD      A,(charset)         ; PETSCII: CSTERM's texts as PETSCII
        CP      2
        LD      A,C
        JP      Z,pet_local
        ENDIF
term_put_c:
        LD      A,(pstate)
        OR      A
        JP      Z,ground
        CALL    run_flush           ; inside a sequence: the pending run is drawn first (vdp.asm)
        DEC     A
        JP      Z,st_esc
        DEC     A
        JP      Z,st_csi
        DEC     A
        JR      Z,.skip
        DEC     A
        JR      Z,.string
        DEC     A
        JR      Z,.stresc
        ; ST_SJIS2
        XOR     A
        LD      (pstate),A
        LD      A,C
        CALL    sjis_trail
        JR      NC,.trail_ok
        ; not a trail byte: the lead byte shows as the geta mark, the byte is read again
        PUSH    BC
        CALL    put_geta
        POP     BC
        LD      A,C
        JR      term_put
.trail_ok:
        LD      A,(sjis_lead)
        LD      D,A
        LD      E,C
        JP      put_full
.skip:  XOR     A
        LD      (pstate),A
        RET
.string:
        LD      A,C
        CP      07h                 ; BEL ends a control string
        JR      Z,.endstr
        CP      1Bh
        RET     NZ
        LD      A,ST_STRESC
        LD      (pstate),A
        RET
.stresc:                            ; ESC \ (ST) ends it; anything else: still in the string
        LD      A,C
        CP      '\\'
        JR      Z,.endstr
        LD      A,ST_STRING
        LD      (pstate),A
        RET
.endstr:
        XOR     A
        LD      (pstate),A
        RET

; sjis_lead_p: A = byte -> carry if it starts a Shift-JIS pair (81h-9Fh, E0h-FCh).
sjis_lead_p:
        CP      81h
        CCF
        RET     NC
        CP      0A0h
        RET     C
        CP      0E0h
        CCF
        RET     NC
        CP      0FDh
        RET

; sjis_trail: A = byte -> no carry if it is a trail byte (40h-7Eh, 80h-FCh).
sjis_trail:
        CP      40h
        RET     C
        CP      7Fh
        JR      Z,.no
        CP      0FDh
        CCF
        RET
.no:    SCF
        RET

ground:
        LD      A,C
        CP      20h
        JP      C,control
        CP      7Fh
        JR      Z,.del
        LD      A,(charset)
        OR      A
        JR      NZ,.single          ; CP437 mode: every byte is one cell
        LD      A,C
        CALL    sjis_lead_p
        JR      NC,.single
        LD      (sjis_lead),A
        LD      A,ST_SJIS2
        LD      (pstate),A
        RET
.single:
        LD      A,C
        JP      put_half
.del:   LD      A,(kflags)          ; DEL: ignored (the default), or a backspace (CTRL+F2; the Datapack's
        AND     KF_DELBS            ; B and N, Vol. 2 p. 115, p. 165)
        RET     Z
        CALL    run_flush
        JP      do_bs

control:
        CALL    run_flush           ; a control code: the pending run is drawn first
        CP      1Bh
        JR      Z,.esc
        CP      0Dh
        JP      Z,do_cr
        CP      0Ah
        JP      Z,do_lf
        CP      0Bh
        JP      Z,do_lf
        CP      0Ch
        JP      Z,do_ff
        CP      08h
        JP      Z,do_bs
        CP      09h
        JP      Z,do_ht
        CP      07h
        JP      Z,do_bel
        RET
.esc:   LD      A,ST_ESC
        LD      (pstate),A
        RET

; ---- ESC

st_esc:
        LD      A,C
        CP      '['
        JR      NZ,.n1
        LD      A,ST_CSI
        LD      (pstate),A
        XOR     A
        LD      (npar),A
        LD      (pmark),A
        LD      HL,params
        LD      B,MAXPAR
.clr:   LD      (HL),A
        INC     HL
        DJNZ    .clr
        RET
.n1:    LD      B,ST_GROUND
        CP      '('
        JR      Z,.skip1
        CP      ')'
        JR      Z,.skip1
        CP      '#'
        JR      Z,.skip1
        CP      ']'
        JR      Z,.str
        CP      'P'
        JR      Z,.str
        CP      '^'
        JR      Z,.str
        CP      '_'
        JR      Z,.str
        PUSH    AF
        XOR     A
        LD      (pstate),A
        POP     AF
        CP      '7'
        JP      Z,do_save
        CP      '8'
        JP      Z,do_restore
        CP      'D'
        JP      Z,do_index
        CP      'E'
        JR      Z,.nel
        CP      'M'
        JP      Z,do_rindex
        CP      'c'
        JP      Z,do_reset
        RET
.nel:   CALL    do_cr
        JP      do_index
.skip1: LD      A,ST_SKIP
        LD      (pstate),A
        RET
.str:   LD      A,ST_STRING
        LD      (pstate),A
        RET

; ---- CSI

st_csi:
        LD      A,C
        CP      '0'
        JR      C,.notdig
        CP      '9'+1
        JR      NC,.notdig
        ; a digit: params[npar] = params[npar] x 10 + digit, held at 255
        LD      HL,params
        LD      A,(npar)
        CP      MAXPAR
        RET     NC
        LD      E,A
        LD      D,0
        ADD     HL,DE
        LD      A,(HL)
        CP      26
        JR      NC,.big
        LD      B,A
        ADD     A,A
        ADD     A,A
        ADD     A,B
        ADD     A,A                 ; x 10
        LD      B,A
        LD      A,C
        SUB     '0'
        ADD     A,B
        JR      NC,.put
.big:   LD      A,255
.put:   LD      (HL),A
        RET
.notdig:
        CP      ';'
        JR      NZ,.notsep
        LD      HL,npar
        INC     (HL)
        RET
.notsep:
        CP      40h
        JR      NC,.final
        CP      '<'
        JR      C,.inter
        LD      (pmark),A           ; < = > ? : a private marker
        RET
.inter: RET                         ; an intermediate byte (20h-2Fh): ignored
.final: PUSH    AF
        XOR     A
        LD      (pstate),A
        LD      HL,npar
        INC     (HL)                ; the count of parameters
        POP     AF
        LD      HL,pmark
        LD      B,(HL)
        INC     B
        DEC     B
        JR      NZ,csi_private
        CP      'A'
        JP      Z,csi_cuu
        CP      'B'
        JP      Z,csi_cud
        CP      'C'
        JP      Z,csi_cuf
        CP      'D'
        JP      Z,csi_cub
        CP      'E'
        JP      Z,csi_cnl
        CP      'F'
        JP      Z,csi_cpl
        CP      'G'
        JP      Z,csi_cha
        CP      'H'
        JP      Z,csi_cup
        CP      'f'
        JP      Z,csi_cup
        CP      'd'
        JP      Z,csi_vpa
        CP      'J'
        JP      Z,csi_ed
        CP      'K'
        JP      Z,csi_el
        CP      'L'
        JP      Z,csi_il
        CP      'M'
        JP      Z,csi_dl
        CP      'n'
        JP      Z,csi_dsr
        CP      'm'
        JP      Z,csi_sgr
        CP      's'
        JP      Z,do_save
        CP      'u'
        JP      Z,do_restore
        RET

; CSI ? 25 h/l (VT), CSI > 5 h/l (the PC-9801 consoles' cursor switch, hypothesis H-J1).
csi_private:
        LD      E,A
        LD      A,(params)
        LD      D,A
        LD      A,B
        CP      '?'
        JR      NZ,.gt
        LD      A,D
        CP      25
        RET     NZ
        LD      A,E
        CP      'h'
        JR      Z,cursor_show
        CP      'l'
        JR      Z,cursor_hide
        RET
.gt:    CP      '>'
        RET     NZ
        LD      A,D
        CP      5
        RET     NZ
        LD      A,E
        CP      'l'
        JR      Z,cursor_show
        CP      'h'
        JR      Z,cursor_hide
        RET

cursor_show:
        LD      A,1
        LD      (cur_on),A
        RET
cursor_hide:
        XOR     A
        LD      (cur_on),A
        RET

; par1: A = the first parameter, 0 read as 1.
par1:
        LD      A,(params)
        OR      A
        RET     NZ
        INC     A
        RET

csi_cuu:
        CALL    par1
        LD      B,A
        LD      A,(cur_y)
        SUB     B
        JR      NC,.ok
        XOR     A
.ok:    LD      (cur_y),A
        JP      nowrap
csi_cud:
        CALL    par1
        LD      B,A
        LD      A,(cur_y)
        ADD     A,B
        JR      C,.max
        CP      ROWS
        JR      C,.ok
.max:   LD      A,ROWS-1
.ok:    LD      (cur_y),A
        JP      nowrap
csi_cuf:
        CALL    par1
        LD      B,A
        LD      A,(cur_x)
        ADD     A,B
        JR      C,.max
        CP      COLS
        JR      C,.ok
.max:   LD      A,COLS-1
.ok:    LD      (cur_x),A
        JP      nowrap
csi_cub:
        CALL    par1
        LD      B,A
        LD      A,(cur_x)
        SUB     B
        JR      NC,.ok
        XOR     A
.ok:    LD      (cur_x),A
        JP      nowrap
csi_cnl:
        CALL    csi_cud
        XOR     A
        LD      (cur_x),A
        RET
csi_cpl:
        CALL    csi_cuu
        XOR     A
        LD      (cur_x),A
        RET
csi_cha:
        CALL    par1
        DEC     A
        CP      COLS
        JR      C,.ok
        LD      A,COLS-1
.ok:    LD      (cur_x),A
        JP      nowrap
csi_vpa:
        CALL    par1
        DEC     A
        CP      ROWS
        JR      C,.ok
        LD      A,ROWS-1
.ok:    LD      (cur_y),A
        JP      nowrap
csi_cup:
        CALL    par1
        DEC     A
        CP      ROWS
        JR      C,.y
        LD      A,ROWS-1
.y:     LD      (cur_y),A
        LD      A,(params+1)
        OR      A
        JR      NZ,.x1
        INC     A
.x1:    DEC     A
        CP      COLS
        JR      C,.x
        LD      A,COLS-1
.x:     LD      (cur_x),A
        JP      nowrap

; ED: 0 cursor to end, 1 start to cursor, 2 all (the cursor stays; ANSI-BBS notes that many
; boards expect a home with 2J, so it homes as well).
csi_ed:
        LD      A,(params)
        CP      2
        JR      Z,.all
        CP      1
        JR      Z,.start
        ; 0: the rest of this line, then the rows below
        CALL    el_right
        LD      A,(cur_y)
        INC     A
        CP      ROWS
        RET     NC
        LD      C,A
        LD      A,ROWS
        SUB     C
        LD      B,A
        JP      clear_rows
.start: CALL    el_left
        LD      A,(cur_y)
        OR      A
        RET     Z
        LD      B,A
        LD      C,0
        JP      clear_rows
.all:   LD      BC,ROWS*256+0
        CALL    clear_rows
        XOR     A
        LD      (cur_x),A
        LD      (cur_y),A
        JP      nowrap

csi_el:
        LD      A,(params)
        CP      1
        JR      Z,el_left
        CP      2
        JR      Z,.all
        JR      el_right
.all:   LD      A,(cur_y)
        LD      C,A
        LD      B,1
        JP      clear_rows
el_right:
        LD      A,(cur_x)
        LD      B,A
        LD      A,COLS
        SUB     B
        LD      B,A
        LD      A,(cur_y)
        LD      C,A
        LD      A,(cur_x)
        JP      clear_cells
el_left:
        LD      A,(cur_x)
        INC     A
        LD      B,A
        LD      A,(cur_y)
        LD      C,A
        XOR     A
        JP      clear_cells

; IL (CSI n L): n empty lines at the cursor's row (in the current background), the rows below it
; move down and the bottom ones are lost; DL (CSI n M): n rows from the cursor's row go, the rows
; below move up, n empty lines come in at the bottom. n is 1 when 0 or missing and at most the
; rows from the cursor's to the bottom. Both put the cursor in column 1 (VT102 user guide:
; "the cursor is reset to the first column"; ANSI.SYS the same). The picture moves by the VDP's
; HMMM a row at a time (copy_row, both pages), the grid with it.
csi_il:
        CALL    il_count            ; B = n, A = the rows that move
        PUSH    BC
        OR      A
        JR      Z,.clr
        LD      C,A                 ; from the bottom: row ROWS-1-n -> ROWS-1, and so on up
        LD      A,ROWS-1
        SUB     B
        LD      D,A                 ; D = the source, E = the destination
        LD      E,ROWS-1
.mv:    PUSH    BC
        PUSH    DE
        LD      A,D
        LD      B,E
        CALL    move_row
        POP     DE
        POP     BC
        DEC     D
        DEC     E
        DEC     C
        JR      NZ,.mv
.clr:   POP     BC                  ; B = n: the rows from the cursor's
        LD      A,(cur_y)
        LD      C,A
        CALL    clear_rows
        JR      il_home
csi_dl:
        CALL    il_count
        PUSH    BC
        OR      A
        JR      Z,.clr
        LD      C,A                 ; from the top: row cur_y+n -> cur_y, and so on down
        LD      A,(cur_y)
        LD      E,A
        ADD     A,B
        LD      D,A
.mv:    PUSH    BC
        PUSH    DE
        LD      A,D
        LD      B,E
        CALL    move_row
        POP     DE
        POP     BC
        INC     D
        INC     E
        DEC     C
        JR      NZ,.mv
.clr:   POP     BC                  ; B = n: the bottom rows
        LD      A,ROWS
        SUB     B
        LD      C,A
        CALL    clear_rows
il_home:
        XOR     A
        LD      (cur_x),A
        JP      nowrap
; il_count: B = n (1 for 0, at most the rows from the cursor's to the bottom), A = the rows that move.
il_count:
        CALL    par1
        LD      B,A
        LD      A,(cur_y)
        LD      C,A
        LD      A,ROWS
        SUB     C                   ; the rows from the cursor's to the bottom
        CP      B
        JR      NC,.n
        LD      B,A
.n:     SUB     B
        RET
; move_row: A = the source row, B = the destination row: the picture (both pages) and the grid.
move_row:
        LD      C,A
        PUSH    BC
        LD      A,B
        CALL    row_y
        EX      DE,HL               ; DE = the destination's line
        POP     BC
        PUSH    BC
        PUSH    DE
        LD      A,C
        CALL    row_y               ; HL = the source's line
        POP     DE
        CALL    copy_row
        POP     BC
        PUSH    BC
        LD      A,B
        CALL    map_row
        EX      DE,HL               ; DE = the destination's cells
        POP     BC
        PUSH    DE
        LD      A,C
        CALL    map_row             ; HL = the source's cells
        POP     DE
        LD      BC,2*COLS
        LDIR
        RET

; DSR (CSI n n): 6 asks the cursor's place, answered ESC [ row ; column R (1-based); 5 asks the
; terminal's status, answered ESC [ 0 n (ECMA-48 8.3.35, 8.3.14). Boards send ESC [ 6 n to see
; whether the caller speaks ANSI, often after moving the cursor far down and right to learn the
; screen's size. The answer goes to the line as if typed (io_put), whatever the local echo says.
csi_dsr:
        LD      A,(params)
        CP      5
        JR      Z,.st
        CP      6
        RET     NZ
        CALL    .csi
        LD      A,(cur_y)
        INC     A
        CALL    put_dec
        LD      A,';'
        CALL    io_put
        LD      A,(cur_x)
        INC     A
        CALL    put_dec
        LD      A,'R'
        JP      io_put
.st:    CALL    .csi
        LD      A,'0'
        CALL    io_put
        LD      A,'n'
        JP      io_put
.csi:   LD      A,1Bh
        CALL    io_put
        LD      A,'['
        JP      io_put
; put_dec: A = 1-99 to the line in decimal.
put_dec:
        LD      B,'0'-1
.t:     INC     B
        SUB     10
        JR      NC,.t
        ADD     A,10+'0'
        LD      C,A
        LD      A,B
        CP      '0'
        CALL    NZ,io_put
        LD      A,C
        JP      io_put

; ul_half: HL = a half-width glyph's 8 lines -> HL = the same, with the bottom line set when
; SGR 4 is on (a copy in kbuf+16; the glyph may be in ROM). ul_two: the same for a cell drawn as
; two pages' rows (16 bytes: lines 7 and 15 set). AF, BC, DE kept.
ul_half:
        PUSH    BC
        LD      BC,8
        JR      ul_copy
ul_two:
        PUSH    BC
        LD      BC,16
ul_copy:
        PUSH    AF
        LD      A,(attr_ul)
        OR      A
        JR      Z,.no
        PUSH    DE
        PUSH    BC
        LD      DE,kbuf+16
        LDIR
        POP     BC
        LD      HL,kbuf+16
        LD      A,0FCh
        LD      (kbuf+16+7),A
        BIT     4,C
        JR      Z,.one
        LD      (kbuf+16+15),A
.one:   POP     DE
.no:    POP     AF
        POP     BC
        RET

; clear_rows: B rows from row C; clear_cells: B cells from column A of row C. The picture and
; the grid both: no half of a full-width character is left behind.
clear_rows:
        PUSH    BC
        CALL    fill_rows
        POP     BC
.map:   LD      A,C
        CALL    map_row
        PUSH    BC
        LD      B,COLS
        CALL    grid_blank
        POP     BC
        INC     C
        DJNZ    .map
        RET
clear_cells:
        LD      (cc_col),A
        LD      A,B
        LD      (cc_cnt),A
        LD      A,C
        LD      (cc_row),A
        ; the right half of a full-width character at the left edge: its left half goes too
        LD      A,(cc_col)
        CALL    map_cell
        INC     HL
        BIT     7,(HL)
        JR      Z,.redge
        LD      A,(cc_col)
        DEC     A
        CALL    .one
.redge: ; the left half of one at the right edge: its right half goes too
        LD      A,(cc_col)
        LD      B,A
        LD      A,(cc_cnt)
        ADD     A,B                 ; the cell after the last
        CP      COLS
        JR      NC,.body
        LD      B,A
        LD      A,(cc_row)
        LD      C,A
        LD      A,B
        PUSH    AF
        CALL    map_cell
        INC     HL
        BIT     7,(HL)
        POP     BC                  ; B = that column
        JR      Z,.body
        LD      A,B
        CALL    .one
.body:  LD      A,(cc_cnt)
        LD      B,A
        LD      A,(cc_row)
        LD      C,A
        LD      A,(cc_col)
        PUSH    BC
        PUSH    AF
        CALL    fill_cells
        POP     AF
        POP     BC
        CALL    map_cell
        JP      grid_blank
.one:   ; clears one cell at column A of row cc_row, picture and grid
        PUSH    AF
        LD      A,(cc_row)
        LD      C,A
        POP     AF
        PUSH    AF
        LD      B,1
        PUSH    BC
        CALL    fill_cells
        POP     BC
        POP     AF
        CALL    map_cell
        LD      B,1
        JP      grid_blank

; grid_blank: B cells from HL in the grid become spaces in the current attribute.
grid_blank:
        LD      A,(cur_attr)
        AND     7Fh
        LD      C,A
.c:     LD      (HL),' '
        INC     HL
        LD      (HL),C
        INC     HL
        DJNZ    .c
        RET

; map_row: A = row -> HL = its first cell in the grid (2 bytes a cell: the character byte, then the
; attribute; 160 bytes a row).
map_row:
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL               ; x 32
        LD      D,H
        LD      E,L
        ADD     HL,HL
        ADD     HL,HL               ; x 128
        ADD     HL,DE               ; x 160
        LD      DE,grid
        ADD     HL,DE
        RET
; map_cell: A = column, C = row -> HL = the cell's character byte (its attribute at HL + 1).
map_cell:
        PUSH    AF
        LD      A,C
        CALL    map_row
        POP     AF
        LD      E,A
        LD      D,0
        ADD     HL,DE
        ADD     HL,DE
        RET

; SGR: 0 reset, 1 bold, 22 not bold, 4 underline, 24 not underlined, 7 reverse, 27 not reverse,
; 8 hidden, 28 not hidden, 30-37/39 foreground, 40-47/49 background; 5 (blink, an iCE bright
; background on ANSI boards) comes later.
csi_sgr:
        LD      HL,params
        LD      A,(npar)
        LD      B,A
.next:  LD      A,(HL)
        INC     HL
        CP      38
        JR      Z,.ext
        CP      48
        JR      Z,.ext
        PUSH    HL
        PUSH    BC
        CALL    .one
        POP     BC
        POP     HL
.cont:  DJNZ    .next
        JP      apply_colours
.ext:   ; 38/48 (256 or direct colours) are not shown: they and their arguments change nothing
        LD      A,B
        CP      2
        JR      C,.cont             ; no selector follows
        DEC     B
        LD      A,(HL)              ; the selector: 5 takes one more, 2 three more
        INC     HL
        LD      C,1
        CP      5
        JR      Z,.skip
        LD      C,3
        CP      2
        JR      NZ,.cont
.skip:  LD      A,B
        CP      2
        JR      C,.cont
        DEC     B
        INC     HL
        DEC     C
        JR      NZ,.skip
        JR      .cont
.one:   OR      A
        JR      NZ,.n0
        LD      (attr_bold),A
        LD      (attr_rev),A
        LD      (attr_ul),A
        LD      (attr_hid),A
        LD      A,7
        LD      (attr_fg),A
        XOR     A
        LD      (attr_bg),A
        RET
.n0:    CP      1
        JR      NZ,.n1
        LD      (attr_bold),A
        RET
.n1:    CP      22
        JR      NZ,.n22
        XOR     A
        LD      (attr_bold),A
        RET
.n22:   CP      7
        JR      NZ,.n7
        LD      (attr_rev),A
        RET
.n7:    CP      27
        JR      NZ,.n27
        XOR     A
        LD      (attr_rev),A
        RET
.n27:   CP      4
        JR      NZ,.n4
        LD      (attr_ul),A
        RET
.n4:    CP      24
        JR      NZ,.n24
        XOR     A
        LD      (attr_ul),A
        RET
.n24:   CP      8
        JR      NZ,.n8
        LD      (attr_hid),A
        RET
.n8:    CP      28
        JR      NZ,.n28
        XOR     A
        LD      (attr_hid),A
        RET
.n28:   CP      39
        JR      NZ,.n39
        LD      A,7
        LD      (attr_fg),A
        RET
.n39:   CP      49
        JR      NZ,.n49
        XOR     A
        LD      (attr_bg),A
        RET
.n49:   CP      30
        RET     C
        CP      38
        JR      NC,.bg
        SUB     30
        LD      (attr_fg),A
        RET
.bg:    CP      40
        RET     C
        CP      48
        JR      C,.bg0
        CP      90                  ; 90-97: the bright foregrounds, colours 8-15
        RET     C
        CP      98
        JR      NC,.bbg
        SUB     90-8
        LD      (attr_fg),A
        RET
.bbg:   CP      100                 ; 100-107: the bright backgrounds, shown as the normal ones
        RET     C
        CP      108
        RET     NC
        SUB     100-40
.bg0:   SUB     40
        LD      (attr_bg),A
        RET

; ---- the operations

nowrap:
        XOR     A
        LD      (wrapnext),A
        RET

do_cr:
        XOR     A
        LD      (cur_x),A
        JR      nowrap

do_lf:
do_index:
        CALL    nowrap
        LD      A,(cur_y)
        CP      ROWS-1
        JR      NC,.scroll
        INC     A
        LD      (cur_y),A
        RET
.scroll:
        CALL    scroll_up
        ; the grid moves up a row; the bottom row is empty in the current background
        LD      HL,grid+2*COLS
        LD      DE,grid
        LD      BC,2*COLS*(ROWS-1)
        LDIR
        LD      HL,grid+2*COLS*(ROWS-1)
        LD      B,COLS
        JP      grid_blank

; reverse index: up a row; at the top the screen would scroll down (milestone 1: stays).
do_rindex:
        CALL    nowrap
        LD      A,(cur_y)
        OR      A
        RET     Z
        DEC     A
        LD      (cur_y),A
        RET

do_ff:
        LD      BC,ROWS*256+0
        CALL    clear_rows
        XOR     A
        LD      (cur_x),A
        LD      (cur_y),A
        JR      nowrap

do_bs:
        CALL    nowrap
        LD      A,(cur_x)
        OR      A
        RET     Z
        DEC     A
        LD      (cur_x),A
        RET

do_ht:
        CALL    nowrap
        LD      A,(cur_x)
        OR      7
        INC     A
        CP      COLS
        JR      C,.ok
        LD      A,COLS-1
.ok:    LD      (cur_x),A
        RET

; do_bel: the bell, the main ROM's BEEP (00C0h, MSX2 Technical Handbook appendix 1: the PSG's tone,
; as BASIC's BEEP). The BIOS takes every register; the terminal's are kept. (The turbo R's PCM, as the
; FS-A1GT's own voice guide, is a later option.)
do_bel:
        PUSH    BC
        PUSH    DE
        PUSH    HL
        PUSH    IX
        PUSH    IY
        CALL    BEEP
        POP     IY
        POP     IX
        POP     HL
        POP     DE
        POP     BC
        RET

do_save:
        LD      A,(cur_x)
        LD      (sav_x),A
        LD      A,(cur_y)
        LD      (sav_y),A
        RET
do_restore:
        LD      A,(sav_x)
        LD      (cur_x),A
        LD      A,(sav_y)
        LD      (cur_y),A
        JP      nowrap

do_reset:
        CALL    term_init
        JR      do_ff

; wrap_if_needed: B = the columns the next character needs; wraps (CR LF) when they don't fit
; or a wrap is pending.
wrap_if_needed:
        LD      A,(wrapnext)
        OR      A
        JR      NZ,.wrap
        LD      A,(cur_x)
        ADD     A,B
        CP      COLS+1
        RET     C
.wrap:  CALL    do_cr
        JP      do_lf

; advance: B = columns just written.
advance:
        LD      A,(cur_x)
        ADD     A,B
        CP      COLS
        JR      C,.ok
        LD      A,1
        LD      (wrapnext),A
        LD      A,COLS-1
        LD      (cur_x),A
        RET
.ok:    LD      (cur_x),A
        RET

; put_half: A = a single-byte character at the cursor.
put_half:
        LD      (ph_char),A
        PUSH    AF
        LD      B,1
        CALL    wrap_if_needed
        CALL    unhalf
        POP     AF
        LD      C,A
        LD      A,(charset)
        OR      A
        JR      Z,.font             ; Shift-JIS: the machine's font
        LD      A,C
        CP      80h
        JR      C,.font
        CP      0B0h                ; code page 437's shades, blocks and box drawing: drawn here
        JR      C,.asc
        CP      0E0h
        JR      NC,.asc
        SUB     0B0h
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL               ; x 16
        LD      DE,cp437_glyphs
        ADD     HL,DE
        CALL    ul_two
        LD      A,(cur_y)
        LD      C,A
        LD      A,(cur_x)
        PUSH    BC
        CALL    draw_two
        POP     BC
        JR      .grid
.asc:   CALL    cp437_glyph         ; its other upper half: composed or drawn here
        JR      .half
.font:  CALL    run_try             ; on the R800 into the pending run, drawn later with the rest
        JR      NC,.one
        LD      A,(cur_y)
        LD      C,A
        JR      .grid
.one:   LD      A,(ph_char)
        CALL    font_glyph
.half:  CALL    ul_half
        LD      A,(cur_y)
        LD      C,A
        LD      A,(cur_x)
        PUSH    BC
        CALL    draw_half
        POP     BC
.grid:  LD      A,(cur_x)
        CALL    map_cell
        LD      A,(ph_char)
        LD      (HL),A
        INC     HL
        LD      A,(cur_attr)
        AND     7Fh
        LD      (HL),A
        LD      B,1
        JP      advance

; put_full: D = lead, E = trail byte (valid) -> the full-width character at the cursor.
put_full:
        LD      (pf_lead),DE        ; E the trail byte, D the lead: kept for the grid
        PUSH    DE
        LD      B,2
        CALL    wrap_if_needed
        CALL    unhalf
        LD      A,(cur_x)
        INC     A
        CALL    unhalf_at
        POP     DE
        CALL    full_glyph
        JP      C,put_geta.draw     ; no glyph: the geta mark
.glyph:
        LD      A,(attr_ul)         ; underlined: the bottom line of both halves, on both pages
        OR      A
        JR      Z,.nul
        LD      A,0FCh
        LD      (kleft+7),A
        LD      (kleft+15),A
        LD      (kright+7),A
        LD      (kright+15),A
.nul:   LD      A,(cur_y)
        LD      C,A
        LD      A,(cur_x)
        LD      HL,kleft
        PUSH    BC
        CALL    draw_two
        POP     BC
        LD      A,(cur_x)
        INC     A
        LD      HL,kright
        CALL    draw_two
.map:   LD      A,(cur_y)
        LD      C,A
        LD      A,(cur_x)
        CALL    map_cell
        LD      A,(cur_attr)
        AND     7Fh
        LD      C,A
        LD      A,(pf_lead+1)       ; the left cell: the lead byte
        LD      (HL),A
        INC     HL
        LD      (HL),C
        INC     HL
        LD      A,(pf_lead)         ; the right cell: the trail byte, marked as the second half
        LD      (HL),A
        INC     HL
        LD      A,C
        OR      80h
        LD      (HL),A
        LD      B,2
        JP      advance

; put_geta: the full-width "〓" drawn from two half-width cells (no kanji ROM, or a broken pair).
; full_glyph: D = lead, E = trail byte (valid) -> kleft and kright hold the character's two
; halves (16 bytes each: page 0's lines, then page 1's); carry when there is no glyph (the geta
; mark stands for it). Also used for the MSX-JE conversion line (je.asm).
full_glyph:
        CALL    sjis_jis
        LD      A,D
        CP      28h                 ; row 8, 21h-40h: the box drawing, drawn by this program
        JR      NZ,.font
        LD      A,E
        SUB     21h
        CP      20h
        JR      NC,.font
        CALL    box_load
        OR      A
        RET
.font:  ; the kanji rows (30h-4Eh, 50h-73h) come from the kanji ROM; the rest is looked up
        LD      A,D
        CP      30h
        JR      C,.ext
        CP      74h
        JR      NC,.ext
        CP      4Fh
        JR      NZ,.load
        JR      .chk
.ext:   CALL    kx_find             ; drawn by this program, or from another code?
        JR      NC,.chk
        OR      A
        JR      NZ,.alias
        CALL    kx_load
        OR      A
        RET
.alias: LD      D,A
        LD      E,C
        JR      .load
.chk:   CALL    kx_rom_has          ; a code the kanji ROM has right? (else it has another glyph
        CCF                         ; there, or none: the geta mark)
        RET     C
.load:  JP      kanji_load          ; carry: no kanji ROM

put_geta:
        LD      DE,81ACh            ; the geta mark's own Shift-JIS code for the grid
        LD      (pf_lead),DE
        LD      B,2
        CALL    wrap_if_needed
.draw:  LD      A,(cur_y)
        LD      C,A
        LD      A,(cur_x)
        LD      HL,geta
        CALL    ul_half
        PUSH    BC
        CALL    draw_half
        POP     BC
        LD      A,(cur_x)
        INC     A
        LD      HL,geta
        CALL    ul_half
        CALL    draw_half
        JP      put_full.map

geta:   DB      0,0FCh,0FCh,0,0,0FCh,0FCh,0

; unhalf: the cell at the cursor is about to be overwritten: if it is half of a full-width
; character, the other half is cleared (picture and grid).
unhalf:
        LD      A,(cur_x)
unhalf_at:
        CP      COLS
        RET     NC
        LD      (uh_col),A
        LD      A,(cur_y)
        LD      C,A
        LD      A,(uh_col)
        CALL    map_cell
        INC     HL
        BIT     7,(HL)
        JR      Z,.left
        RES     7,(HL)              ; a right half: its left half goes
        LD      A,(uh_col)
        DEC     A
        JR      .clr
.left:  LD      A,(uh_col)          ; the left half of one? (the next cell is its right half)
        INC     A
        CP      COLS
        RET     NC
        INC     HL
        INC     HL
        BIT     7,(HL)
        RET     Z
.clr:   LD      (uh_col),A
        LD      A,(cur_y)
        LD      C,A
        LD      A,(uh_col)
        CALL    map_cell
        LD      B,1
        CALL    grid_blank
        LD      A,(cur_y)
        LD      C,A
        LD      A,(uh_col)
        LD      B,1
        JP      fill_cells
