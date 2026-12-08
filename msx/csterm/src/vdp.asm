; The screen: SCREEN 7 (512 x 212, 16 of 512 colours), interlaced (R#9 IL and EO), so 424 lines
; show from two pages: page 0 and page 1 alternate field by field (TH Chapter 4: R#9, R#2).
;
; A text row is 16 screen lines: 8 lines on each page. A half-width cell is 6 x 8 pixels on each
; page; a full-width (kanji) character is two cells side by side. 80 columns use 480 pixels.
; The rows sit in a ring of 32 rows of 8 lines per page; R#23 (the vertical scroll) says which
; ring row is on top, so a scroll is one register and two cleared rows.
;
; Cells are drawn by the VDP's HMMC command (high-speed byte transfer from the CPU), fills by
; HMMV, copies by HMMM, the cursor by LMMV with XOR (TH Chapter 4, the VDP commands).

; ---- registers

; vdp_reg_di: B = value, C = register; interrupts must be off.
vdp_reg_di:
        LD      A,B
        OUT     (VDP_CTRL),A
        LD      A,C
        OR      80h
        OUT     (VDP_CTRL),A
        RET

; vdp_reg: B = value, C = register; keeps R#8..R#23's save area current.
vdp_reg:
        CALL    run_flush           ; a pending run first
        DI
        CALL    vdp_reg_di
        EI
        LD      A,C
        CP      8
        RET     C
        CP      24
        RET     NC
        PUSH    HL
        LD      HL,RG8SAV-8
        ADD     A,L
        LD      L,A
        JR      NC,.nc
        INC     H
.nc:    LD      (HL),B
        POP     HL
        RET

; vdp_s2: A = status register S#2 (bit 7 TR, bit 0 CE). Interrupts are off only for the
; moment R#15 points at S#2 (the BIOS's interrupt reads S#0); they come back on afterwards, so
; the RS-232C cartridge's receive interrupt never waits long.
vdp_s2:
        DI
        LD      A,2
        OUT     (VDP_CTRL),A
        LD      A,8Fh               ; R#15 = 2
        OUT     (VDP_CTRL),A
        IN      A,(VDP_CTRL)
        PUSH    AF
        XOR     A
        OUT     (VDP_CTRL),A
        LD      A,8Fh               ; R#15 = 0, as the BIOS expects
        OUT     (VDP_CTRL),A
        POP     AF
        EI
        RET

; vdp_idle: waits until no command runs (S#2 CE = 0), moving what the cartridge received into the
; ring meanwhile. When the last command is known finished (vdp_free: an HMMC the R800 fed to its
; last byte) the poll, 5 VDP accesses, is skipped; the flag is cleared, since the caller starts a
; command next (G26).
vdp_idle:
        LD      A,(vdp_free)
        OR      A
        JR      NZ,.known
.poll:  CALL    vdp_s2
        RRCA
        RET     NC
        CALL    ring_fill           ; the VDP still works: meanwhile the line's bytes into the ring
        JR      .poll
.known: XOR     A
        LD      (vdp_free),A
        RET

; vdp_cmd: HL = 11 bytes for R#36..R#46 (SX/DX ... CMD): waits, then starts the command.
vdp_cmd:
        CALL    vdp_idle
        DI
        LD      A,36
        OUT     (VDP_CTRL),A
        LD      A,17+80h            ; R#17 = 36, auto-increment
        OUT     (VDP_CTRL),A
        LD      BC,11*256+VDP_INDR
        OTIR
        EI
        RET

; vdp_cmd15: HL = 15 bytes for R#32..R#46 (SX, SY, DX, DY, NX, NY, CLR, ARG, CMD).
vdp_cmd15:
        CALL    vdp_idle
        DI
        LD      A,32
        OUT     (VDP_CTRL),A
        LD      A,17+80h
        OUT     (VDP_CTRL),A
        LD      BC,15*256+VDP_INDR
        OTIR
        EI
        RET

; ---- the mode

; screen_init: SCREEN 7, interlaced, our palette, both pages cleared, the ring at 0.
screen_init:
        CALL    run_flush           ; a pending run first
        LD      A,7
        CALL    CHGMOD
        LD      BC,00h*256+7        ; backdrop colour 0
        CALL    vdp_reg
        LD      A,(RG8SAV)
        OR      20h+02h             ; TP: colour 0 is a colour, not transparent; SPD: no sprites
                                    ; (the ring of rows fills all 256 lines of both pages, where
                                    ; SCREEN 7 keeps its sprite tables: text became sprites, #3357)
        LD      B,A
        LD      C,8
        CALL    vdp_reg
        LD      A,(RG8SAV+1)
        OR      80h+08h+04h         ; LN 212 lines, IL interlace, EO the two pages alternate
        LD      B,A
        LD      C,9
        CALL    vdp_reg
        LD      BC,3Fh*256+2        ; page 1 (A16) with EO: pages 0 and 1 shown in turn
        CALL    vdp_reg
        XOR     A
        LD      (scrbase),A
        LD      (vdp_free),A        ; poll before the first command
        LD      BC,00h*256+23
        CALL    vdp_reg
        CALL    palette_init
        ; clear 512 x 512 (both pages) in four HMMVs of 256 x 256
        LD      HL,0
        CALL    .quarter
        LD      HL,256
        CALL    .quarter
        RET
.quarter:                           ; HL = DY
        LD      (cmdblk+2),HL       ; DY
        LD      HL,0
        LD      (cmdblk+0),HL       ; DX = 0
        CALL    .one
        LD      HL,256
        LD      (cmdblk+0),HL       ; DX = 256
.one:   LD      HL,256
        LD      (cmdblk+4),HL       ; NX
        LD      (cmdblk+6),HL       ; NY
        XOR     A
        LD      (cmdblk+8),A        ; CLR
        LD      (cmdblk+9),A        ; ARG
        LD      A,0C0h              ; HMMV
        LD      (cmdblk+10),A
        LD      HL,cmdblk
        JP      vdp_cmd

; palette_init: the 16 ANSI colours (0-7 normal, 8-15 bright) at 3 bits a channel.
palette_init:
        LD      HL,palette
; palette_load: HL = 16 entries of 2 bytes into the palette registers.
palette_load:
        LD      BC,0*256+16
        CALL    vdp_reg             ; R#16 = 0: the palette pointer
        LD      BC,32*256+VDP_PAL
        DI
        OTIR
        EI
        RET

; Each entry: 0RRR0BBB, 00000GGG (TH Chapter 4, the palette registers).
palette:
        DB      00h,0               ; 0 black
        DB      50h,0               ; 1 red
        DB      00h,5               ; 2 green
        DB      50h,3               ; 3 yellow (brown)
        DB      05h,0               ; 4 blue
        DB      55h,0               ; 5 magenta
        DB      05h,5               ; 6 cyan
        DB      55h,5               ; 7 white (light grey)
        DB      22h,2               ; 8 dark grey
        DB      72h,2               ; 9 bright red
        DB      22h,7               ; 10 bright green
        DB      72h,7               ; 11 bright yellow
        DB      27h,2               ; 12 bright blue
        DB      77h,2               ; 13 bright magenta
        DB      27h,7               ; 14 bright cyan
        DB      77h,7               ; 15 bright white

; ---- coordinates

; row_y: A = screen row (0-31) -> HL = its first line on page 0 (0-255) in the ring.
row_y:
        ADD     A,A
        ADD     A,A
        ADD     A,A                 ; row x 8
        LD      HL,scrbase
        ADD     A,(HL)              ; wraps within 256 lines: the ring
        LD      L,A
        LD      H,0
        RET

; col_x: A = column (0-79) -> HL = its first pixel (column x 6).
col_x:
        LD      L,A
        LD      H,0
        ADD     HL,HL               ; x 2
        LD      D,H
        LD      E,L
        ADD     HL,HL               ; x 4
        ADD     HL,DE               ; x 6
        RET

; ---- colours

; set_colours: D = foreground, E = background (0-15) -> the pixel-pair table.
; A byte of SCREEN 7 holds two pixels, the left one in the high nibble.
set_colours:
        CALL    run_flush           ; a pending run first
        LD      A,E
        RLCA
        RLCA
        RLCA
        RLCA
        LD      B,A                 ; bg << 4
        LD      A,D
        RLCA
        RLCA
        RLCA
        RLCA
        LD      C,A                 ; fg << 4
        LD      A,B
        OR      E
        LD      (pairs+0),A         ; 00: bg bg
        LD      A,B
        OR      D
        LD      (pairs+1),A         ; 01: bg fg
        LD      A,C
        OR      E
        LD      (pairs+2),A         ; 10: fg bg
        LD      A,C
        OR      D
        LD      (pairs+3),A         ; 11: fg fg
        LD      A,B
        OR      E
        LD      (fillbyte),A
        RET

; expand: HL = 8 row bytes (pixels in bits 7..2) -> cellbuf: 24 bytes for HMMC.
expand:
        LD      DE,cellbuf
        LD      B,8
.row:   LD      A,(HL)
        INC     HL
        PUSH    BC
        LD      C,A
        RLCA
        RLCA
        AND     3
        CALL    .pair
        LD      A,C
        RRCA
        RRCA
        RRCA
        RRCA
        AND     3
        CALL    .pair
        LD      A,C
        RRCA
        RRCA
        AND     3
        CALL    .pair
        POP     BC
        DJNZ    .row
        RET
.pair:  PUSH    HL
        LD      HL,pairs
        ADD     A,L
        LD      L,A
        JR      NC,.p1
        INC     H
.p1:    LD      A,(HL)
        LD      (DE),A
        INC     DE
        POP     HL
        RET

; ---- drawing

; cell_send: cellbuf -> the 6 x 8 cell at column A, ring line HL (page 0) + page B (0/1).
cell_send:
        CALL    hmmc_start
        LD      HL,cellbuf+1
        LD      C,23
        CALL    is_r800                 ; on the R800 the S1990 spaces VDP accesses 8.7 us apart,
        JR      C,.fast                 ; longer than the VDP takes for a byte: no TR to wait for
.byte:  CALL    vdp_s2
        RLCA                        ; TR -> carry
        JR      NC,.byte
        LD      A,(HL)
        OUT     (VDP_INDR),A
        INC     HL
        DEC     C
        JR      NZ,.byte
        RET
.fast:  LD      B,C
        LD      C,VDP_INDR
        OTIR
        ; the last byte is in. The S1990 holds the R800's next VDP access at least 8 us back so that
        ; the VDP keeps up (turbo R TH 1.1.5), the same guarantee the bytes above rely on without
        ; TR: by then the VDP has stored the last byte and the command has ended
        LD      A,1
        LD      (vdp_free),A
        RET

; is_r800: carry when the program runs on the R800 (cpumode 1 or 2).
is_r800:
        LD      A,(cpumode)
        DEC     A
        CP      2
        RET

; hmmc_start: an HMMC of the 6 x 8 cell at column A, ring line HL (page 0) + page B (0/1), with
; (cellbuf) as its first byte; R#17 is left at R#44 for the other 23. hmmc_go: the same with the
; width already in cmdblk+4 (NX).
hmmc_start:
        PUSH    HL
        LD      HL,6
        LD      (cmdblk+4),HL       ; NX
        POP     HL
hmmc_go:
        PUSH    BC
        PUSH    HL
        CALL    col_x
        LD      (cmdblk+0),HL       ; DX
        POP     HL
        POP     BC
        LD      A,H
        ADD     A,B                 ; page 1 = line + 256
        LD      H,A
        LD      (cmdblk+2),HL       ; DY
        LD      HL,8
        LD      (cmdblk+6),HL       ; NY
        LD      A,(cellbuf)
        LD      (cmdblk+8),A        ; CLR = the first byte
        XOR     A
        LD      (cmdblk+9),A        ; ARG: right, down
        LD      A,0F0h              ; HMMC
        LD      (cmdblk+10),A
        CALL    vdp_idle
        DI
        LD      A,36
        OUT     (VDP_CTRL),A
        LD      A,17+80h
        OUT     (VDP_CTRL),A
        LD      HL,cmdblk
        LD      BC,11*256+VDP_INDR
        OTIR
        LD      A,44+80h            ; R#17 = 44 (CLR), AII: no auto-increment
        OUT     (VDP_CTRL),A
        LD      A,17+80h
        OUT     (VDP_CTRL),A
        EI                          ; the data port needs no lock: R#17 stays where it is
        RET

; PAIR_BUF / PAIR_OUT: A holds a glyph row turned so that one pixel pair is in bits 1-0; its
; screen byte (pairs, H = HIGH(pairs)) goes to cellbuf at DE, and with PAIR_OUT to the VDP too.
PAIR_BUF MACRO
        AND     3
        ADD     A,LOW(pairs)
        LD      L,A
        LD      A,(HL)
        LD      (DE),A
        INC     DE
        ENDM
PAIR_OUT MACRO
        AND     3
        ADD     A,LOW(pairs)
        LD      L,A
        LD      A,(HL)
        OUT     (VDP_INDR),A
        LD      (DE),A
        INC     DE
        ENDM
PAIR_VDP MACRO
        AND     3
        ADD     A,LOW(pairs)
        LD      L,A
        LD      A,(HL)
        OUT     (VDP_INDR),A
        ENDM
        ASSERT  HIGH(pairs) == HIGH(pairs+3), "pairs must not cross a 256-byte page"

; ---- runs (G26): on the R800 the characters from the machine's font that
; put_half writes one after another on a row, in the same colours and without underline, are
; not drawn one by one: run_try collects them (run_row, run_col, run_n; the grid holds the
; characters) and run_flush draws them together, with one HMMC on page 0 and one VDP copy to
; page 1, so a cell costs its 24 data bytes instead of two commands and 48 bytes. A run is drawn
; before anything else reaches the screen (every drawing routine, set_colours and vdp_reg start
; with run_flush), before any byte but a printable one is acted on (term.asm), and when the line
; falls quiet (the main loop).

; GLYPH_ROW: C = the glyph row byte of the character in the grid cell at DE' (the font plus the
; row at BC'); DE' moves to the next cell. Main H and L are kept.
GLYPH_ROW MACRO
        EXX
        LD      A,(DE)
        INC     DE
        INC     DE
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,BC
        LD      A,(HL)
        EXX
        LD      C,A
        ENDM

; run_try: the character just put at the cursor (put_half, from the machine's font) joins the
; pending run when it can: carry then (the caller only writes the grid). No carry: draw it
; yourself (the Z80, or underline). Changes A, B, HL.
run_try:
        LD      A,(attr_ul)
        OR      A
        RET     NZ
        CALL    is_r800
        RET     NC
        LD      A,(run_n)
        OR      A
        JR      Z,.new
        LD      B,A
        LD      A,(cur_y)
        LD      HL,run_row
        CP      (HL)
        JR      NZ,.other
        LD      A,(run_col)
        ADD     A,B
        LD      HL,cur_x
        CP      (HL)
        JR      NZ,.other
        LD      A,B
        INC     A
        LD      (run_n),A
        SCF
        RET
.other: CALL    run_flush
.new:   LD      A,(cur_y)
        LD      (run_row),A
        LD      A,(cur_x)
        LD      (run_col),A
        LD      A,1
        LD      (run_n),A
        SCF
        RET

; run_flush: draws the pending run, if there is one. Keeps the main registers (the alternate set,
; used nowhere else in CSTERM, is not kept).
run_flush:
        PUSH    AF
        LD      A,(run_n)
        OR      A
        JR      Z,.none
        PUSH    BC
        PUSH    DE
        PUSH    HL
        CALL    run_draw
        POP     HL
        POP     DE
        POP     BC
.none:  POP     AF
        RET

; run_draw: the run's run_n cells, page 0 by one HMMC whose bytes are made between two VDP
; accesses, page 1 by an HMMM copy of them. dt_col and dt_line serve as scratch (no cell is
; being drawn), cellbuf+4 holds the first cell's grid address.
run_draw:
        LD      A,(run_n)
        LD      (dt_col),A          ; n
        XOR     A
        LD      (run_n),A           ; nothing pending any more
        LD      A,(run_col)
        CALL    col_x
        LD      (cmd15+0),HL        ; SX
        LD      (cmd15+4),HL        ; DX
        LD      A,(run_row)
        CALL    row_y
        LD      (dt_line),HL
        LD      (cmd15+2),HL        ; SY: page 0
        INC     H
        LD      (cmd15+6),HL        ; DY: page 1
        LD      A,(dt_col)
        LD      L,A
        LD      H,0
        ADD     HL,HL
        LD      D,H
        LD      E,L
        ADD     HL,HL
        ADD     HL,DE               ; NX = 6 n
        LD      (cmdblk+4),HL
        LD      (cmd15+8),HL
        LD      HL,8
        LD      (cmd15+10),HL       ; NY
        XOR     A
        LD      (cmd15+12),A        ; CLR
        LD      (cmd15+13),A        ; ARG
        LD      A,0D0h              ; HMMM
        LD      (cmd15+14),A
        LD      A,(run_row)
        LD      C,A
        LD      A,(run_col)
        CALL    map_cell            ; HL = the first cell
        LD      (cellbuf+4),HL
        LD      L,(HL)              ; its glyph's row 0: the first byte goes with the command
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,(CGTABL)
        ADD     HL,DE
        LD      C,(HL)
        LD      DE,cellbuf
        LD      H,HIGH(pairs)
        LD      A,C
        RLCA
        RLCA
        PAIR_BUF
        LD      A,C
        RRCA
        RRCA
        RRCA
        RRCA
        PAIR_BUF
        LD      A,C
        RRCA
        RRCA
        PAIR_BUF
        LD      A,(run_col)
        LD      HL,(dt_line)
        LD      B,0
        CALL    hmmc_go
        LD      A,(cellbuf+1)
        OUT     (VDP_INDR),A
        LD      A,(cellbuf+2)
        OUT     (VDP_INDR),A
        EXX                         ; set up only now: vdp_idle may have called the cartridge
        LD      HL,(cellbuf+4)
        INC     HL
        INC     HL
        EX      DE,HL               ; DE' = the second cell
        LD      BC,(CGTABL)         ; BC' = the font + the glyph row (0)
        EXX
        LD      H,HIGH(pairs)
        LD      A,(dt_col)
        LD      E,A                 ; E = n
        LD      D,8                 ; D = the glyph rows to go
        DEC     A
        LD      B,A                 ; row 0: the cells after the first
        CALL    run_cells           ; the rest of the bytes (ram.asm: in page 3)
        LD      A,1                 ; the HMMC has ended (cell_send)
        LD      (vdp_free),A
        LD      HL,cmd15            ; page 1: the VDP copies the run from page 0
        JP      vdp_cmd15

; stream_cell (R800 only): the 8 glyph rows at HL expanded straight to the VDP, at column A, ring
; line (dt_line) + page B; the bytes stay in cellbuf as well. The S1990 holds each VDP access
; 8 us after the one before (TH 1.1.5); the R800 makes the next byte in that time, so the
; expansion costs little beyond the transfer itself (G26).
stream_cell:
        PUSH    HL
        PUSH    AF
        PUSH    BC
        LD      B,H
        LD      C,L
        LD      DE,cellbuf
        LD      H,HIGH(pairs)
        LD      A,(BC)              ; row 0 first: its first byte goes with the command (CLR)
        RLCA
        RLCA
        PAIR_BUF
        LD      A,(BC)
        RRCA
        RRCA
        RRCA
        RRCA
        PAIR_BUF
        LD      A,(BC)
        RRCA
        RRCA
        PAIR_BUF
        POP     BC                  ; B = the page
        POP     AF                  ; the column
        LD      HL,(dt_line)
        CALL    hmmc_start
        LD      A,(cellbuf+1)
        OUT     (VDP_INDR),A
        LD      A,(cellbuf+2)
        OUT     (VDP_INDR),A
        POP     BC
        INC     BC                  ; rows 1-7, each byte sent as it is made
        LD      DE,cellbuf+3
        LD      H,HIGH(pairs)
.row:   LD      A,(BC)
        RLCA
        RLCA
        PAIR_OUT
        LD      A,(BC)
        RRCA
        RRCA
        RRCA
        RRCA
        PAIR_OUT
        LD      A,(BC)
        RRCA
        RRCA
        PAIR_OUT
        INC     BC
        LD      A,E
        CP      LOW(cellbuf+24)
        JR      NZ,.row
        LD      A,1                 ; ended, as after cell_send's last byte
        LD      (vdp_free),A
        RET

; draw_half: the half-width glyph HL (8 bytes, pixels in bits 7..2) at column A, screen row C,
; in the current colours, the same on both pages (each glyph line shown twice).
draw_half:
        CALL    run_flush           ; a pending run first
        LD      (dt_col),A
        PUSH    HL
        LD      A,C
        CALL    row_y
        LD      (dt_line),HL
        CALL    is_r800
        POP     HL
        JR      NC,.z80
        LD      A,(dt_col)
        LD      B,0
        CALL    stream_cell         ; page 0 made while sent, page 1 from cellbuf
        LD      A,(dt_col)
        LD      HL,(dt_line)
        LD      B,1
        JP      cell_send
.z80:   CALL    expand
        LD      A,(dt_col)
        LD      HL,(dt_line)
        LD      B,0
        CALL    cell_send
        LD      A,(dt_col)
        LD      HL,(dt_line)
        LD      B,1
        JP      cell_send

; draw_two: a cell whose page-0 rows are at HL and page-1 rows at HL+8, column A, screen row C.
draw_two:
        CALL    run_flush           ; a pending run first
        LD      (dt_col),A
        LD      (dt_rows),HL
        LD      A,C
        CALL    row_y
        LD      (dt_line),HL
        CALL    is_r800
        JR      NC,.z80
        LD      HL,(dt_rows)
        LD      A,(dt_col)
        LD      B,0
        CALL    stream_cell
        LD      HL,(dt_rows)
        LD      DE,8
        ADD     HL,DE
        LD      A,(dt_col)
        LD      B,1
        JP      stream_cell
.z80:   LD      HL,(dt_rows)
        CALL    expand
        LD      A,(dt_col)
        LD      HL,(dt_line)
        LD      B,0
        CALL    cell_send
        LD      HL,(dt_rows)
        LD      DE,8
        ADD     HL,DE
        CALL    expand
        LD      A,(dt_col)
        LD      HL,(dt_line)
        LD      B,1
        JP      cell_send

; fill_cells: B = count of cells from column A on screen row C with the background (both pages).
fill_cells:
        CALL    run_flush           ; a pending run first
        PUSH    BC
        CALL    col_x
        LD      (cmdblk+0),HL       ; DX
        POP     BC
        PUSH    BC
        LD      L,B
        LD      H,0
        ADD     HL,HL
        LD      D,H
        LD      E,L
        ADD     HL,HL
        ADD     HL,DE               ; count x 6
        LD      (cmdblk+4),HL       ; NX
        POP     BC
        LD      A,C
        CALL    row_y
        LD      B,1
        JR      fill_rows.go
; fill_rows: B = rows from screen row C, full width, with the background (both pages).
fill_rows:
        CALL    run_flush           ; a pending run first
        LD      HL,0
        LD      (cmdblk+0),HL       ; DX
        LD      HL,480
        LD      (cmdblk+4),HL       ; NX
        LD      A,C
        PUSH    BC
        CALL    row_y
        POP     BC
        ; a block of rows may wrap the ring: one row at a time
.go:    LD      (cmdblk+2),HL       ; DY (page 0)
        LD      HL,8
        LD      (cmdblk+6),HL       ; NY
        LD      A,(fillbyte)
        LD      (cmdblk+8),A
        XOR     A
        LD      (cmdblk+9),A
        LD      A,0C0h              ; HMMV
        LD      (cmdblk+10),A
        PUSH    BC
        LD      HL,cmdblk
        CALL    vdp_cmd
        LD      HL,(cmdblk+2)
        INC     H                   ; page 1
        LD      (cmdblk+2),HL
        LD      HL,cmdblk
        CALL    vdp_cmd
        POP     BC
        DEC     B
        RET     Z
        INC     C
        LD      A,C
        PUSH    BC
        CALL    row_y
        POP     BC
        JR      .go

; cursor_xor: inverts the bottom line of the cursor's cell on both pages (shows or hides it).
; Under PETSCII a cell is two columns wide.
cursor_xor:
        CALL    run_flush           ; a pending run first
        LD      A,(charset)
        CP      2
        LD      A,(cur_x)
        LD      HL,6
        JR      NZ,.w
        ADD     A,A
        LD      L,12
.w:     LD      (cmdblk+4),HL
        CALL    col_x
        LD      (cmdblk+0),HL
        LD      A,(cur_y)
        CALL    row_y
        LD      DE,7
        ADD     HL,DE
        LD      (cmdblk+2),HL
        LD      HL,1
        LD      (cmdblk+6),HL
        LD      A,0Fh
        LD      (cmdblk+8),A
        XOR     A
        LD      (cmdblk+9),A
        LD      A,83h               ; LMMV, logical operation XOR
        LD      (cmdblk+10),A
        LD      HL,cmdblk
        CALL    vdp_cmd
        LD      HL,(cmdblk+2)
        INC     H
        LD      (cmdblk+2),HL
        LD      HL,cmdblk
        JP      vdp_cmd

; scroll_up: the terminal rows 0..strow-1 move up one row; the status row (strow: 24, or 25 under
; PETSCII) stays. The ring turns one row (R#23 += 8); the old status row, now screen row strow-1,
; is copied down to screen row strow; screen row strow-1 becomes the new empty bottom line (the
; current background, as ANSI-BBS asks); the old top row, now ring row 31, is cleared to black for
; later (the ring's rows below the status line are on the screen and must stay black).
scroll_up:
        CALL    run_flush           ; a pending run first
        LD      A,(strow)
        CALL    row_y
        PUSH    HL                  ; the status row's line before the turn
        LD      A,(scrbase)
        ADD     A,8
        LD      (scrbase),A
        LD      B,A
        LD      C,23
        CALL    vdp_reg
        LD      A,(strow)
        CALL    row_y
        EX      DE,HL               ; DE = its line after the turn
        POP     HL
        CALL    copy_row
        LD      A,(strow)
        DEC     A
        LD      C,A
        LD      B,1
        CALL    fill_rows
        LD      A,(fillbyte)
        PUSH    AF
        XOR     A
        LD      (fillbyte),A
        LD      BC,1*256+31
        CALL    fill_rows
        POP     AF
        LD      (fillbyte),A
        RET

; copy_row: HMMM of one row (480 x 8) from page-0 line HL to page-0 line DE, on both pages.
copy_row:
        CALL    run_flush           ; a pending run first
        LD      (cmd15+2),HL        ; SY
        LD      (cmd15+6),DE        ; DY
        LD      HL,0
        LD      (cmd15+0),HL        ; SX
        LD      (cmd15+4),HL        ; DX
        LD      HL,480
        LD      (cmd15+8),HL        ; NX
        LD      HL,8
        LD      (cmd15+10),HL       ; NY
        XOR     A
        LD      (cmd15+12),A
        LD      (cmd15+13),A
        LD      A,0D0h              ; HMMM
        LD      (cmd15+14),A
        LD      HL,cmd15
        CALL    vdp_cmd15
        LD      HL,cmd15+3
        INC     (HL)                ; SY + 256: page 1
        LD      HL,cmd15+7
        INC     (HL)                ; DY + 256
        LD      HL,cmd15
        JP      vdp_cmd15
