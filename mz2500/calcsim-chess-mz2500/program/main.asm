;==============================================================================
; CalcSim Chess MZ-2500 - 2026.1: the program around the engine
; (M-008, 13 Dec 2026; first version: boot, clock, board, engine)
;
; Copyright 1976 Peter Jennings, benlo.com (MicroChess); CHESS8080-2026,
; CHESS64-2026 and Xaver by the calcsim project. MIT License.
;
; The engine is Xaver 1 built for the MZ-2500 (engine/, MACHINE=2) at 0100h,
; driven only through its API's jump table. This file is the machine around
; it: the memory map, the 50 Hz clock, the graphic board, the text panel.
;
; Memory (DESIGN.md 4; Z80 window = 8 KB, block = 8 KB of the 512 KB space):
;   window 0-1  0000h-3FFFh  blocks 0Ch, 0Dh: this page 0 (boot, IM 2
;                            vector), the engine's code and tables
;   window 2-3  4000h-7FFFh  blocks 00h, 01h: the engine's RAM and stack
;   window 4-5  8000h-BFFFh  blocks 02h, 03h: page 2, the program's own pair
;                            (UISEG); the engine swaps its table in while it
;                            thinks, this program swaps VRAM in to draw
;   window 6    C000h-DFFFh  block 0Eh: this program's code
;   window 7    E000h-FFFFh  block 0Fh: this program's data and stack
; The engine's segments (ENG_INIT's list): 04h 06h 08h 0Ah 10h 12h 14h 16h
; (the table: 8 x 16 KB = 16,384 entries), 18h (KPK, side to move), 1Ah (KPK,
; defender, and the book at its B000h), 1Ch, 1Eh. An MZ-2531's 256 KB.
;
; Boot (M-002, M-003): the IPL reads the program into the blocks of its load
; list, in this order: 0Ch 0Dh 02h 03h 0Eh 0Ah 18h 19h 1Ah 1Bh (tools/
; mkimage.py), sets windows 0-6 to 0Ch 0Dh 00h 01h 02h 03h 0Eh and jumps to
; 0000h. Window 7 is still the IPL's block 0Fh then; BOOT copies this
; program's window-7 part from block 0Ah, where the IPL put it, into 0Fh (the
; IPL is finished: 0Fh is free). Block 0Ah then joins the table.
;==============================================================================

        DEVICE  NOSLOT64K

; ---- the engine's API (engine/src/core.asm: fixed jump table) ----
ENG_INIT        EQU     0100h
ENG_NEW         EQU     0103h
ENG_LEGAL       EQU     0109h
ENG_PLAY        EQU     010Ch
ENG_TAKE        EQU     010Fh
ENG_THINK       EQU     0112h
ENG_STATE       EQU     0115h
ENG_TIMER       EQU     0121h
ENG_BOARD       EQU     0124h
ENG_DATA        EQU     0127h
ENG_SETTK       EQU     012Ah           ; the MZ edition's clock hook (M-010)
ENG_SETEMM      EQU     012Dh           ; the MZ edition's table backend (M-014)
USEEMM          EQU     1               ; the EMM table when an EMM is fitted (M-014)

; ---- the machine (MZ-2500 I/O map) ----
MRSEL           EQU     0B4h            ; memory controller: the mapping register B5h writes next
MRDATA          EQU     0B5h            ; its block; MRSEL then steps by one
GCSEL           EQU     0BCh            ; graphics controller: register number (bit 7: count up)
GCDATA          EQU     0BDh
IOCSEL          EQU     0C6h            ; I/O controller: bits 7-4 whose vector C7h sets, 3-0 enables
IOCVEC          EQU     0C7h
PIT0            EQU     0E4h            ; 8253 channel 0 (CLK0 = 24 MHz / 768 = 31.25 kHz)
PITCTL          EQU     0E7h
PIOB            EQU     0EAh            ; Z80 PIO port B: the selected key row (down = 0)
PIOA            EQU     0E8h            ; Z80 PIO port A: bits 3-0 key row, 4 STB, 5 CH80
TCSEL           EQU     0F4h            ; text CRTC: register number
TCDATA          EQU     0F5h
KANJICTL        EQU     0CFh            ; bit 7: the kanji ROM (bank bits 6-0, 2 KB) in place of PCG0

BLK_TVRAM       EQU     38h             ; text VRAM
BLK_BOOK        EQU     28h             ; the book: extended graphics VRAM (MZ-2531), blocks 28h-2Fh
BOOKPLY         EQU     20              ; tools/mzbook.py --maxply
BLK_PCG         EQU     39h             ; PCG RAM (PCG0 at 0000h-07FFh), or the kanji ROM's window
BLK_GVRAM       EQU     20h             ; graphics plane B (then R, G, I), two blocks each
UISEG           EQU     02h             ; the program's page-2 pair

; ---- the screen (640 x 200, 16 colours IGRB; text 80 x 25, 8-line cells) ----
SQW             EQU     7               ; a square: 7 bytes = 56 dots wide ...
SQH             EQU     24              ; ... 24 lines high (the pixels are ~0.42 : 1)
BX0             EQU     2               ; the board's left edge in bytes (= text column 2)
C_DARK          EQU     6               ; olive brown (R + G at 4/7)
C_LIGHT         EQU     15              ; white
C_WFILL         EQU     15
C_WLINE         EQU     0
C_BFILL         EQU     0
C_BLINE         EQU     8               ; grey: the black pieces' inner lines
C_LAST          EQU     14              ; bright yellow: the last move's squares
C_CUR           EQU     13              ; bright cyan: the cursor
C_SEL           EQU     12              ; bright green: the picked piece
TICKHZ          EQU     50

;==============================================================================
; page 0 (block 0Ch)
;==============================================================================
        ORG     0000h
BOOT:   di
        ld      sp,0E000h               ; top of window 6 until window 7 is ours
        ld      de,0700h + 0Fh          ; window 7 = block 0Fh
        call    MAPW
        ld      de,0200h + 0Ah          ; window 2 = block 0Ah (where the IPL put window 7's part)
        call    MAPW
        ld      hl,4000h
        ld      de,0E000h
        ld      bc,2000h
        ldir
        ld      de,0200h + 00h          ; window 2 = block 00h again
        call    MAPW
        ld      hl,4000h                ; the engine's RAM, 4000h-7FFFh: zeros, as the harness gives it
        ld      de,4001h
        ld      bc,3FFFh
        ld      (hl),l
        ldir
        ld      sp,STACK
        jp      MAIN

;------------------------------------------------------------------------------
; MAPW: window D shows block E. Clobbers C.
;------------------------------------------------------------------------------
MAPW:   ld      c,MRSEL
        out     (c),d
        inc     c
        out     (c),e
        ret

        ORG     0080h
IVT:    DW      ISR                     ; IM 2, I = 00h: vector 80h = the 8253's OUT0

        ORG     0100h
        INCBIN  "../engine/build/core.bin"
ENGEND:
        ASSERT  ENGEND <= 4000h
        SAVEBIN "../build/img-0000.bin", 0000h, 4000h

;==============================================================================
; window 6 (block 0Eh): code
;==============================================================================
        ORG     0C000h
MAIN:   xor     a
        ld      i,a
        im      2
        ; the clock: 8253 channel 0 in mode 3, 625 counts of 31.25 kHz = 50.000 Hz; the
        ; I/O controller raises the timer's interrupt on each rising edge of OUT0
        ld      a,36h                   ; channel 0, LSB then MSB, mode 3, binary
        out     (PITCTL),a
        ld      a,625 & 0FFh
        out     (PIT0),a
        ld      a,625 >> 8
        out     (PIT0),a
        ld      a,40h | 04h             ; the timer's vector next; enable the timer only
        out     (IOCSEL),a
        ld      a,IVT & 0FFh
        out     (IOCVEC),a
        ld      a,70h                   ; PIO port A: CH80 (80 columns), STB, HCLG as the IPL left it
        out     (PIOA),a
        ld      hl,TCINIT                   ; the text window for 80 columns at 200 lines
.tc:    ld      a,(hl)
        cp      0FFh
        jr      z,.tc1
        out     (TCSEL),a
        inc     hl
        ld      a,(hl)
        out     (TCDATA),a
        inc     hl
        jr      .tc
.tc1:   call    GFXINIT
        call    FONTINIT
        call    TXTCLR
        call    SNDINIT
        call    MEMPROBE                ; HL = the segment list, C = its length; BOOKON
        ; the engine: our segment list, the UI's pair, 50 Hz, Z80 paths
        ld      a,TICKHZ
        ld      b,4                     ; bit 2: the caller's segments
        ld      d,UISEG
        call    ENG_INIT
        ld      (ENAME),hl
        ld      a,b
        ld      (ESEGS),a
        call    ENG_TIMER
        ld      (TIMERP),hl
        ld      hl,SHOWCLK              ; the clocks keep running on screen while the engine thinks (M-010)
        call    ENG_SETTK
        IF USEEMM
        ld      a,(EMMSK)               ; an EMM: the table there (M-014; ENG_SETEMM empties it, 0.9 s)
        or      a
        jr      z,.noemm
        ld      hl,EMTAB
        call    ENG_SETEMM
        ld      (EZKP),hl
.noemm:
        ENDIF
        ei
        call    DATAOK
        ld      a,3
        ld      (LEVEL),a
        ld      a,8
        ld      (COMPSIDE),a            ; the computer plays Black
        ld      a,12
        ld      (CURSQ),a               ; the cursor starts on e2
        ld      a,0FFh                  ; no key held at start
        ld      hl,KOLD
        ld      b,14
.k0:    ld      (hl),a
        inc     hl
        djnz    .k0

;------------------------------------------------------------------------------
; NEWGAME / LOOP: the game. The loop shows the clocks, the level and the
; status; on the computer's turn it thinks and plays, on the player's turn
; it waits for one key and acts on it.
;------------------------------------------------------------------------------
NEWGAME:
        call    ENG_NEW
        xor     a
        ld      (OVER),a
        ld      (INLEN),a
        ld      (CURON),a
        ld      h,a
        ld      l,a
        ld      (MYPLY),hl
        ld      (CLKW),hl
        ld      (CLKB),hl
        ld      (STATUS),hl
        dec     a
        ld      (SELSQ),a
        ld      (LASTF),a
        ld      (LASTT),a
        ld      (SHOWNW),hl             ; FFFFh: the clocks are shown at the first pass
        ld      (SHOWNB),hl
        call    TXTCLR
        call    PANEL
        call    SHOWSND
        ld      hl,BOARD0               ; every square differs from "drawn": all drawn
        ld      de,BOARD0 + 1
        ld      bc,63
        ld      (hl),0FFh
        ldir
        call    REDRAW
        call    LISTDRAW
LOOP:   call    SETCLK
        call    SHOWCLK
        call    SHOWLVL
        call    SHOWSTAT
        ld      a,(OVER)
        or      a
        jr      nz,.human
        ld      a,(COMPSIDE)
        ld      hl,BOARD + 96           ; the side to move (0 White, 8 Black)
        cp      (hl)
        jr      nz,.human
        call    COMPMV
        jr      LOOP
.human: call    SHOWIN
        call    GETKEY
        call    DOKEY
        jr      LOOP

;------------------------------------------------------------------------------
; ISR: the 50 Hz tick. Counts the engine's TIMER, our TICKS and, once a
; second, the running clock (CLKPTR: White's, Black's or a dummy). Runs on
; whatever stack is active (the engine's while it thinks: 4 bytes) and never
; touches page 2 or the memory controller (plat.asm's rule).
;------------------------------------------------------------------------------
ISR:    push    af
        push    hl
        ld      hl,(TIMERP)
        inc     (hl)
        jr      nz,.i1
        inc     hl
        inc     (hl)
.i1:    ld      hl,(TICKS)
        inc     hl
        ld      (TICKS),hl
        ld      hl,SUBT
        dec     (hl)
        jr      nz,.i2
        ld      (hl),TICKHZ
        ld      hl,(CLKPTR)
        inc     (hl)
        jr      nz,.i2
        inc     hl
        inc     (hl)
.i2:    ld      hl,SNDT                 ; a tone running: its last tick silences it (M-015)
        ld      a,(hl)
        or      a
        jr      z,.i3
        dec     (hl)
        jr      nz,.i3
        push    de
        ld      a,8
        ld      e,0
        call    OPNW
        pop     de
.i3:    pop     hl
        pop     af
        ei
        reti

;------------------------------------------------------------------------------
; SETCLK: CLKPTR = the side to move's clock, or the dummy when the game is over.
;------------------------------------------------------------------------------
SETCLK: ld      hl,CLKDUM
        ld      a,(OVER)
        or      a
        jr      nz,.c1
        ld      hl,CLKW
        ld      a,(BOARD + 96)
        or      a
        jr      z,.c1
        ld      hl,CLKB
.c1:    ld      (CLKPTR),hl             ; one instruction: the ISR never sees half a pointer
        ret

;------------------------------------------------------------------------------
; COMPMV: the computer's move at the level's seconds (no node limit).
;------------------------------------------------------------------------------
COMPMV: call    SHOWIN                  ; (the typed move, played, leaves the input line)
        call    BOOKMV                  ; the book first (M-011)
        jr      c,.think
        ld      d,0
        call    SANGEN
        push    bc
        push    de
        call    ENG_PLAY
        pop     de
        pop     bc
        jr      c,.think                ; (a key collision: the move is not legal here)
        call    AFTERMV
        call    BEEPCM
        ld      hl,(STATUS)
        ld      a,h
        or      l
        ret     nz
        ld      hl,S_BOOK
        ld      (STATUS),hl
        ret
.think: ld      hl,S_THINK
        call    STATHL
        ld      a,(LEVEL)
        ld      e,a
        ld      d,0
        ld      hl,LEVSEC - 1
        add     hl,de
        ld      l,(hl)
        ld      h,0
        ld      de,TICKHZ
        call    MUL16                   ; HL = ticks
        ld      de,0
        xor     a
        call    ENG_THINK               ; HL = the result block: from, to, flag
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        and     7
        ld      d,a
        call    SANGEN
        push    bc
        push    de
        call    ENG_PLAY
        pop     de
        pop     bc
        jr      c,.err
        call    AFTERMV
        jp      BEEPCM
.err:   ld      hl,S_EERR               ; the engine's own move refused: stop the game
        ld      (STATUS),hl
        ld      a,1
        ld      (OVER),a
        ret

;------------------------------------------------------------------------------
; TRYMOVE: the player's move B = from, C = to (0x88), D = promotion type (0
; = queen). Illegal: the status says so and nothing else changes.
;------------------------------------------------------------------------------
TRYMOVE:
        call    SANGEN
        push    bc
        push    de
        call    ENG_PLAY
        pop     de
        pop     bc
        jr      c,.ill
        call    AFTERMV
        ld      a,(OVER)                ; the player's move ended the game: its tone
        or      a
        ret     z
        jp      BEEPEND
.ill:   ld      hl,S_ILLEG
        ld      (STATUS),hl
        ld      hl,TP_ILL
        ld      a,8
        jp      BEEP

;------------------------------------------------------------------------------
; AFTERMV: a move was played (B from, C to, D promotion type; BOARD still
; holds the position before it). Records it, draws the changed squares and
; the move list, and reads the game's state.
;------------------------------------------------------------------------------
AFTERMV:
        ; the promotion piece for the record: a pawn that reaches rank 1 or 8
        ld      a,b
        call    SQ8
        ld      e,a
        push    de
        ld      d,0
        ld      hl,BOARD
        add     hl,de
        pop     de
        ld      a,(hl)
        and     7
        cp      1
        ld      e,0
        jr      nz,.a1
        ld      a,c
        and     70h
        jr      z,.a0
        cp      70h
        jr      nz,.a1
.a0:    ld      a,d
        or      a
        jr      nz,.a2
        ld      a,7                     ; 0 = queen
.a2:    ld      e,a
.a1:    ld      hl,(MYPLY)              ; MREC + 3 x ply = from, to, promotion type
        push    hl
        push    de                      ; E = the promotion type
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,MREC
        add     hl,de
        pop     de
        ld      (hl),b
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),e
        pop     hl
        inc     hl
        ld      (MYPLY),hl
        ; the last-move squares: old ones redrawn plain, new ones marked
        ld      a,(LASTF)
        call    DIRTY
        ld      a,(LASTT)
        call    DIRTY
        ld      a,b
        call    SQ8
        ld      (LASTF),a
        call    DIRTY
        ld      a,c
        call    SQ8
        ld      (LASTT),a
        call    DIRTY
        call    REDRAW                  ; (BOARD now holds the new position)
        call    CLKDIRTY
        call    ENG_STATE
        ld      (MVSTATE),a
        call    SANPUT                  ; the move's SAN with "+" or "#" into the record
        call    LISTDRAW
        ; the state after the move: the status text, and whether the game is over
        ld      hl,0
        ld      (STATUS),hl
        ld      a,(MVSTATE)
        ld      b,a
        bit     1,b                     ; mate: the side to move now has lost
        jr      z,.s0
        ld      hl,S_MATEW
        ld      a,(BOARD + 96)
        or      a
        jr      nz,.sm
        ld      hl,S_MATEB
.sm:    ld      (STATUS),hl
        jr      .so
.s0:    ld      hl,STATTAB
.s1:    ld      a,(hl)                  ; mask, string; 0 ends
        or      a
        jr      z,.s3
        and     b
        jr      nz,.s2
        inc     hl
        inc     hl
        inc     hl
        jr      .s1
.s2:    inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (STATUS),de
        ld      a,b
        and     3Eh                     ; stalemate, the draws: the game is over
        jr      z,.s3
.so:    ld      a,1
        ld      (OVER),a
.s3:    ld      hl,(MYPLY)              ; the record's end: 400 plies
        ld      de,MAXPLY
        or      a
        sbc     hl,de
        ret     c
        ld      hl,S_LONG
        ld      (STATUS),hl
        ld      a,1
        ld      (OVER),a
        ret
STATTAB:
        DB      04h
        DW      S_STALE
        DB      08h
        DW      S_FIFTY
        DB      10h
        DW      S_REP
        DB      20h
        DW      S_MAT
        DB      01h
        DW      S_CHECK
        DB      0

;------------------------------------------------------------------------------
; SQ8: A = 0x88 square -> A = 8 x rank + file. SQ88: the reverse.
;------------------------------------------------------------------------------
SQ8:    push    bc
        ld      b,a
        and     70h
        rrca
        ld      c,a
        ld      a,b
        and     07h
        or      c
        pop     bc
        ret
SQ88:   push    bc
        ld      b,a
        and     38h
        rlca
        ld      c,a
        ld      a,b
        and     07h
        or      c
        pop     bc
        ret

;------------------------------------------------------------------------------
; DIRTY: A = square (8 x rank + file; FFh = none): drawn again at the next
; REDRAW. REDRAW: the squares whose piece changed or that were marked.
;------------------------------------------------------------------------------
DIRTY:  cp      64
        ret     nc
        push    hl
        push    de
        ld      e,a
        ld      d,0
        ld      hl,BOARD0
        add     hl,de
        ld      (hl),0FFh
        pop     de
        pop     hl
        ret
REDRAW: push    bc
        ld      de,BOARD
        call    ENG_BOARD
        ld      c,0
.r1:    ld      b,0
        ld      hl,BOARD
        add     hl,bc
        ld      a,(hl)
        ld      hl,BOARD0
        add     hl,bc
        cp      (hl)
        jr      z,.r2
        ld      (hl),a
        push    bc
        call    DRAWSQ
        pop     bc
.r2:    inc     c
        bit     6,c
        jr      z,.r1
        pop     bc
        ret

;------------------------------------------------------------------------------
; GETKEY: waits for a key (A = its code, KEYTAB), showing the clocks while it
; waits. The CPU halts between ticks.
; SCAN: one pass over the 14 rows (Z80 PIO: port A bits 3-0 the row, bit 4
; STB, bit 5 CH80 kept on; port B the row, a key down = 0). A key counts when
; it goes down; the first such key of the pass is returned (A = 0: none).
;------------------------------------------------------------------------------
GETKEY: call    SCAN
        or      a
        ret     nz
        call    SHOWCLK
        halt
        jr      GETKEY
SCAN:   push    bc
        push    de
        push    hl
        ld      hl,KOLD
        ld      b,0                     ; the row
        ld      e,0                     ; the code found
.s1:    ld      a,b
        or      70h
        out     (PIOA),a
        ex      (sp),hl                 ; 38 T: port B answers one gate-array cycle
        ex      (sp),hl                 ; (1.33 us = 8 T) after a row change
        in      a,(PIOB)
        ld      c,(hl)                  ; the row's last state
        ld      (hl),a
        cpl
        and     c                       ; up before, down now
        jr      z,.s4
        ld      d,a
        ld      a,e
        or      a
        jr      nz,.s4                  ; a key of this pass already taken
        push    hl
        ld      a,b                     ; KEYTAB + 8 x row + the lowest new bit
        add     a,a
        add     a,a
        add     a,a
        ld      l,a
        ld      h,0
        push    de
        ld      de,KEYTAB
        add     hl,de
        pop     de
.s2:    srl     d
        jr      c,.s3
        inc     hl
        jr      .s2
.s3:    ld      e,(hl)
        pop     hl
.s4:    inc     hl
        inc     b
        ld      a,b
        cp      14
        jr      c,.s1
        ld      a,e
        pop     hl
        pop     de
        pop     bc
        ret

; the key codes by matrix position (the MZ-2500's key matrix, rows 0-13 on
; PIO port B, the row on port A bits 3-0; 0 = not used):
; 81h-88h F1-F8, 0Dh RETURN, 20h SPACE, 08h BS, 1Bh ESC (and BREAK),
; 1Ch right, 1Dh left, 1Eh up, 1Fh down, letters and digits as ASCII
KEYTAB: DB      81h, 82h, 83h, 84h, 85h, 86h, 87h, 88h          ; 0: F1-F8
        DB      0, 0, '8', '9', 0, 0, 0, 0                      ; 1: F9 F10, keypad 8 9
        DB      '0', '1', '2', '3', '4', '5', '6', '7'          ; 2: keypad 0-7
        DB      0, 20h, 0Dh, 1Eh, 1Fh, 1Dh, 1Ch, 1Bh            ; 3: TAB SPACE CR up down left right BREAK
        DB      0, 'a', 'b', 'c', 'd', 'e', 'f', 'g'            ; 4: / a-g
        DB      'h', 'i', 'j', 'k', 'l', 'm', 'n', 'o'          ; 5
        DB      'p', 'q', 'r', 's', 't', 'u', 'v', 'w'          ; 6
        DB      'x', 'y', 'z', 0, 0, 0, 0, 0                    ; 7
        DB      '0', '1', '2', '3', '4', '5', '6', '7'          ; 8
        DB      '8', '9', 0, 0, 0, 0, 0, 0                      ; 9
        DB      0, 0, 0, 0, 08h, 1Bh, 0, 0                      ; 10: BS ESC
        DB      0, 0, 0, 0, 0, 0, 0, 0                          ; 11
        DB      0, 0, 0, 0, 0, 0, 0, 0                          ; 12
        DB      0, 0, 0, 0, 0, 0, 0, 0                          ; 13

;------------------------------------------------------------------------------
; DOKEY: A = key code: the player's command.
;------------------------------------------------------------------------------
DOKEY:  ld      b,a
        ld      hl,(STATUS)             ; "illegal move" lasts until the next key
        ld      de,S_ILLEG
        or      a
        sbc     hl,de
        jr      nz,.d0
        ld      (STATUS),hl             ; HL = 0
.d0:    ld      a,b
        ld      hl,KEYCMD
.d1:    ld      b,(hl)                  ; code, routine; 0 ends: a character
        inc     b
        dec     b
        jp      z,K_CHAR
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        cp      b
        jr      nz,.d1
        ex      de,hl
        jp      (hl)
KEYCMD: DB      81h
        DW      K_GO
        DB      82h
        DW      K_TWO
        DB      83h
        DW      K_SND
        DB      85h
        DW      K_LEVEL
        DB      87h
        DW      K_NEW
        DB      1Ch
        DW      K_CUR
        DB      1Dh
        DW      K_CUR
        DB      1Eh
        DW      K_CUR
        DB      1Fh
        DW      K_CUR
        DB      20h
        DW      K_PICK
        DB      0Dh
        DW      K_ENTER
        DB      08h
        DW      K_BACK
        DB      1Bh
        DW      K_ESC
        DB      0

; F1: the computer takes the side to move and plays it now
K_GO:   ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(BOARD + 96)
        ld      (COMPSIDE),a
        jp      CLKDIRTY
; F2: two players on / off (off: the computer plays the side not to move)
K_TWO:  ld      a,(COMPSIDE)
        inc     a
        ld      a,0FFh
        jr      nz,.t1
        ld      a,(BOARD + 96)
        xor     8
.t1:    ld      (COMPSIDE),a
        jp      CLKDIRTY
; F5: the next level (1-6)
K_LEVEL:
        ld      a,(LEVEL)
        inc     a
        cp      7
        jr      c,.l1
        ld      a,1
.l1:    ld      (LEVEL),a
        ret
; F3: sound on / off (M-015)
K_SND:  ld      a,(SNDON)
        xor     1
        ld      (SNDON),a
        jp      SHOWSND
; F7: a new game (the computer keeps its side)
K_NEW:  pop     hl                      ; DOKEY's return into LOOP: the game starts over
        jp      NEWGAME
; arrows: the first press shows the cursor, the next ones move it
K_CUR:  ld      b,a
        ld      a,(CURON)
        or      a
        jr      z,.c5
        ld      a,(CURSQ)
        ld      c,a
        call    DIRTY
        ld      a,b
        cp      1Ch
        jr      nz,.c1
        ld      a,c                     ; right
        and     7
        cp      7
        ret     z
        inc     c
        jr      .c4
.c1:    cp      1Dh
        jr      nz,.c2
        ld      a,c                     ; left
        and     7
        ret     z
        dec     c
        jr      .c4
.c2:    cp      1Eh
        ld      a,c
        jr      nz,.c3
        cp      56                      ; up
        ret     nc
        add     a,8
        ld      c,a
        jr      .c4
.c3:    cp      8                       ; down
        ret     c
        sub     8
        ld      c,a
.c4:    ld      a,c
        ld      (CURSQ),a
.c5:    ld      a,1
        ld      (CURON),a
        ld      a,(CURSQ)
        call    DIRTY
        jp      REDRAW
; SPACE: pick the piece under the cursor, or put the picked one down there
K_PICK: ld      a,(CURON)
        or      a
        ld      a,1Ch                   ; (not yet shown: show it)
        jr      z,K_CUR
        ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(SELSQ)
        cp      0FFh
        jr      nz,.p2
        ld      a,(CURSQ)               ; pick: a piece of the side to move
        ld      e,a
        ld      d,0
        ld      hl,BOARD
        add     hl,de
        ld      a,(hl)
        or      a
        ret     z
        and     8
        ld      hl,BOARD + 96
        cp      (hl)
        ret     nz
        ld      a,e
        ld      (SELSQ),a
        call    DIRTY
        jp      REDRAW
.p2:    ld      c,a                     ; put down: SELSQ -> CURSQ
        ld      a,0FFh
        ld      (SELSQ),a
        ld      a,c
        call    DIRTY
        call    REDRAW
        ld      a,(CURSQ)
        cp      c
        ret     z                       ; on the same square: put back
        call    SQ88
        ld      b,a
        ld      a,c
        call    SQ88
        ld      c,b
        ld      b,a                     ; B = from, C = to
        ld      d,0                     ; a promotion makes a queen
        jp      TRYMOVE
; RETURN: play the typed move (e2e4, e7e8n), or act as SPACE
K_ENTER:
        ld      a,(INLEN)
        cp      4
        jr      c,K_PICK
        ld      a,(OVER)
        or      a
        ret     nz
        ld      hl,INBUF
        call    SQTXT
        ld      b,a
        call    SQTXT
        ld      c,a
        ld      a,(INLEN)
        ld      d,0
        cp      5
        jr      c,.e2
        ld      a,(hl)                  ; q r b n -> 7 6 5 2
        ld      d,7
        cp      'q'
        jr      z,.e2
        dec     d
        cp      'r'
        jr      z,.e2
        dec     d
        cp      'b'
        jr      z,.e2
        ld      d,2
.e2:    xor     a
        ld      (INLEN),a
        jp      TRYMOVE
SQTXT:  ld      a,(hl)                  ; "e2" at HL -> A = 0x88 square, HL + 2
        sub     'a'
        ld      e,a
        inc     hl
        ld      a,(hl)
        sub     '1'
        inc     hl
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      e
        ret
; BS: delete a typed character, else take back a move (two against the
; computer, so that the player is to move again)
K_BACK: ld      a,(INLEN)
        or      a
        jr      z,.b1
        dec     a
        ld      (INLEN),a
        ret
.b1:    call    BACK1
        ret     c
        ld      a,(COMPSIDE)
        ld      hl,BOARD + 96
        cp      (hl)
        call    z,BACK1                 ; the player's own move as well
        xor     a
        ld      (OVER),a
        ld      hl,S_BACK
        ld      (STATUS),hl
        ret
BACK1:  ld      hl,(MYPLY)
        ld      a,h
        or      l
        scf
        ret     z
        dec     hl
        ld      (MYPLY),hl
        call    ENG_TAKE
        ld      a,(LASTF)
        call    DIRTY
        ld      a,(LASTT)
        call    DIRTY
        ld      a,0FFh                  ; the move before becomes the last one shown
        ld      (LASTF),a
        ld      (LASTT),a
        ld      hl,(MYPLY)
        ld      a,h
        or      l
        jr      z,.k1
        dec     hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,MREC
        add     hl,de
        ld      a,(hl)
        call    SQ8
        ld      (LASTF),a
        call    DIRTY
        inc     hl
        ld      a,(hl)
        call    SQ8
        ld      (LASTT),a
        call    DIRTY
.k1:    call    REDRAW
        call    CLKDIRTY
        call    LISTDRAW
        or      a
        ret
; ESC: clear the typed move and the picked piece
K_ESC:  xor     a
        ld      (INLEN),a
        ld      a,(SELSQ)
        call    DIRTY
        ld      a,0FFh
        ld      (SELSQ),a
        jp      REDRAW
; a character: a file, a rank or a promotion piece, in the order "e7e8q"
K_CHAR: ld      b,a
        ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(INLEN)
        cp      5
        ret     nc
        ld      c,a
        ld      a,b
        bit     0,c
        jr      nz,.h2
        ld      a,c
        cp      4
        ld      a,b
        jr      z,.h3
        cp      'a'                     ; positions 0, 2: a file
        ret     c
        cp      'h' + 1
        ret     nc
        jr      .h4
.h2:    cp      '1'                     ; positions 1, 3: a rank
        ret     c
        cp      '8' + 1
        ret     nc
        jr      .h4
.h3:    cp      'q'                     ; position 4: q r b n
        jr      z,.h4
        cp      'r'
        jr      z,.h4
        cp      'b'
        jr      z,.h4
        cp      'n'
        ret     nz
.h4:    ld      e,c
        ld      d,0
        ld      hl,INBUF
        add     hl,de
        ld      (hl),b
        inc     c
        ld      a,c
        ld      (INLEN),a
        ret

;------------------------------------------------------------------------------
; DATAOK: the KPK tables and the book are already in their segments (the IPL
; loaded them); ENG_DATA is asked for each segment and told "loaded" when the
; engine's segment is the one the disk filled.
;------------------------------------------------------------------------------
DATAOK: ld      hl,DATTAB
.d1:    ld      a,(hl)
        or      a
        ret     z
        push    hl
        ld      b,0                     ; ask
        call    ENG_DATA
        pop     hl
        inc     hl
        jr      c,.d2                   ; the engine holds no segment for it
        cp      (hl)
        jr      nz,.d2                  ; not where the disk put it
        dec     hl
        ld      a,(hl)
        push    hl
        ld      b,1                     ; loaded
        call    ENG_DATA
        pop     hl
        inc     hl
.d2:    inc     hl
        jr      .d1
DATTAB: DB      1, 18h                  ; kpk-a.bin in segment 18h
        DB      2, 1Ah                  ; kpk-d.bin in segment 1Ah (8000h)
        DB      0                       ; (the engine's own book, id 3, stays off: the program's book, M-011)

;------------------------------------------------------------------------------
; MEMPROBE: what the machine has. The extended main RAM (MZ-2531: blocks
; 10h-1Fh) answers a written pattern; without it a read gives FFh and writes
; are lost (the MZ-2521). With it the engine gets 12 segments
; (table 8 = 16,384 entries, KPK loaded by the IPL into 18h-1Bh); without it
; (MZ-2521, 128 KB) 4 (table 2 = 4,096 entries, no KPK). The book lies in the
; extended graphics VRAM (blocks 28h-2Dh, loaded by the IPL): BOOKON when its
; header "MZBK" is there. Out: HL = the segment list, C = its length.
;------------------------------------------------------------------------------
MEMPROBE:
        ld      e,10h
        call    MAPPG2
        ld      hl,8000h
        ld      (hl),5Ah
        ld      a,(hl)
        cp      5Ah
        jr      nz,.small
        ld      (hl),0A5h
        ld      a,(hl)
        cp      0A5h
        jr      nz,.small
        ld      a,1
        ld      (EXTRAM),a
        ld      hl,SEGL
        ld      c,SEGN
        jr      .book
.small: ld      hl,SEGL2
        ld      c,SEGN2
.book:  push    hl
        push    bc
        ld      e,BLK_BOOK
        call    MAPPG2
        ld      hl,8000h
        ld      de,S_MZBK
        ld      b,4
.b1:    ld      a,(de)
        cp      (hl)
        jr      nz,.b2
        inc     hl
        inc     de
        djnz    .b1
        ld      a,1
        ld      (BOOKON),a
.b2:    call    UIPG2
        call    EMPROBE                 ; EMMSK: the EMM's size (M-014)
        pop     bc
        pop     hl
        ret
S_MZBK: DB      "MZBK"
SEGL2:  DB      04h, 06h, 08h, 0Ah
SEGN2   EQU     4

;------------------------------------------------------------------------------
; BOOKMV: the program's opening book (tools/mzbook.py, M-011). Out: CY =
; no book move; NC = B from, C to (0x88). The key: XOR of ZTAB[code][square]
; over BOARD's pieces, ZCRT[castling rights], ZSIDEK with Black to move (page
; 2 = the program's pair, where the tables are). The entries of the key's
; bucket (key bits 31-24) are read through page 2 from the book in the
; extended VRAM (6 bytes an entry: key bits 0-23, from, to, weight); the weights pick one at random (the 50 Hz tick count and the
; Z80's R register: the moment the player's move came).
;------------------------------------------------------------------------------
BOOKMV: ld      a,(BOOKON)
        or      a
        scf
        ret     z
        ld      hl,(MYPLY)              ; the book's lines end by ply 20
        ld      de,BOOKPLY
        or      a
        sbc     hl,de
        ccf
        ret     c
        call    UIPG2
        ; the key in BKEY (4 bytes)
        ld      hl,0
        ld      (BKEY),hl
        ld      (BKEY + 2),hl
        ld      c,0                     ; the square
.k1:    ld      hl,BOARD
        ld      b,0
        add     hl,bc
        ld      a,(hl)
        or      a
        jr      z,.k2
        ld      h,a                     ; ZTAB + 256 code + 4 square
        ld      a,c
        add     a,a
        add     a,a
        ld      l,a
        ld      de,ZTAB
        add     hl,de
        call    BKXOR
.k2:    inc     c
        bit     6,c
        jr      z,.k1
        ld      a,(BOARD + 97)          ; the castling rights
        and     0Fh
        add     a,a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,ZCRT
        add     hl,de
        call    BKXOR
        ld      a,(BOARD + 96)
        or      a
        ld      hl,ZSIDEK
        call    nz,BKXOR
        ; the bucket: the offsets of bucket b and b + 1 (header, block 28h)
        ld      e,BLK_BOOK
        call    MAPPG2
        ld      a,(BKEY + 3)
        ld      l,a
        ld      h,0
        add     hl,hl
        ld      de,8004h
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ; DE = start
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ; BC = end
        ld      h,b
        ld      l,c
        or      a
        sbc     hl,de                   ; HL = the bucket's length
        ld      (BKLEN),hl
        ld      a,d                     ; page 2 = blocks 28h + start / 8 KB and the next
        rlca
        rlca
        rlca
        and     07h
        add     a,BLK_BOOK
        push    de
        ld      e,a
        call    MAPPG2
        pop     de
        ld      a,d
        and     1Fh
        or      80h
        ld      d,a                     ; DE = the bucket in page 2
        xor     a
        ld      (BKN),a
        ld      hl,0
        ld      (BKSUM),hl
.e1:    ld      hl,(BKLEN)
        ld      a,h
        or      l
        jr      z,.e4
        ld      bc,-6
        add     hl,bc
        ld      (BKLEN),hl
        ld      hl,BKEY                 ; the entry's key bits 0-23 = BKEY's? (bits 24-31: the bucket)
        ld      b,3
        push    de
.e2:    ld      a,(de)
        cp      (hl)
        jr      nz,.e3
        inc     de
        inc     hl
        djnz    .e2
        ld      a,(BKN)                 ; a candidate: from, to, weight into BKC (at most 16)
        cp      16
        jr      nc,.e3
        inc     a
        ld      (BKN),a
        dec     a
        ld      c,a
        add     a,a
        add     a,c
        ld      c,a
        ld      b,0
        ld      hl,BKC
        add     hl,bc
        ld      a,(de)
        ld      (hl),a
        inc     de
        inc     hl
        ld      a,(de)
        ld      (hl),a
        inc     de
        inc     hl
        ld      a,(de)
        ld      (hl),a
        ld      c,a
        ld      b,0
        ld      hl,(BKSUM)
        add     hl,bc
        ld      (BKSUM),hl
.e3:    pop     de
        ld      hl,6
        add     hl,de
        ex      de,hl
        jr      .e1
.e4:    call    UIPG2
        ld      a,(BKN)
        or      a
        scf
        ret     z
        ; the pick: r = (R XOR the tick count's low byte) mod the weights' sum (at most 255 subtractions),
        ; then the entry whose weight range holds r
        ld      a,r
        ld      hl,TICKS
        xor     (hl)
        ld      l,a
        ld      h,0
        ld      de,(BKSUM)
.p1:    or      a
        sbc     hl,de
        jr      nc,.p1
        add     hl,de                   ; HL = r < BKSUM
        ld      ix,BKC
.p2:    ld      e,(ix+2)
        ld      d,0
        or      a
        sbc     hl,de
        jr      c,.p3
        inc     ix
        inc     ix
        inc     ix
        jr      .p2
.p3:    ld      b,(ix+0)
        ld      c,(ix+1)
        or      a
        ret
; BKXOR: BKEY ^= the 4 bytes at HL
BKXOR:  push    bc
        ld      de,BKEY
        ld      b,4
.x1:    ld      a,(de)
        xor     (hl)
        ld      (de),a
        inc     hl
        inc     de
        djnz    .x1
        pop     bc
        ret

;------------------------------------------------------------------------------
; GFXINIT: 640 x 200 in 16 colours (register 0Eh: 200 lines, 640 dots, the
; graphics over the background), start address 0, no split, no wrap; then
; the four planes cleared.
;------------------------------------------------------------------------------
GFXINIT:
        ld      hl,GCINIT
.g1:    ld      a,(hl)
        cp      0FFh
        jr      z,.g2
        out     (GCSEL),a
        inc     hl
        ld      a,(hl)
        out     (GCDATA),a
        inc     hl
        jr      .g1
.g2:    ld      b,4                     ; clear each plane by the CPU (no reliance on the clear function)
        ld      e,BLK_GVRAM
.g3:    push    bc
        push    de
        call    MAPPG2
        ld      hl,8000h
        ld      de,8001h
        ld      bc,3FFFh
        ld      (hl),0
        ldir
        pop     de
        pop     bc
        inc     e
        inc     e
        djnz    .g3
        jp      UIPG2
; The text CRTC's display window (registers 03h top line, 05h bottom line,
; 07h first column, 08h last column): the IPL leaves the 40-column window
; (columns 0Ah-5Ah), which in 80 columns cuts column 0 off; 0Bh-5Bh is the
; 80-column window at 200 lines.
TCINIT: DB      03h, 26h, 05h, 0FEh, 07h, 0Bh, 08h, 5Bh
        DB      0FFh
GCINIT: DB      0Eh, 07h                ; 640 dots, 200 lines, PRI
        DB      10h, 00h, 11h, 00h      ; start address 0
        DB      12h, 0FFh, 13h, 7Fh     ; wrap: none
        DB      14h, 00h, 15h, 00h, 16h, 00h, 17h, 00h  ; no split
        DB      18h, 0FFh               ; all planes shown
        DB      0FFh

;------------------------------------------------------------------------------
; FONTINIT: the text font. The PCG RAM is blank after the IPL (it writes its
; own messages with kanji ROM characters), so the program fills PCG0 with
; the kanji ROM's own ANK characters (codes 00h-FFh), reduced from 8 x 16 to
; 8 x 8 dots by OR-ing each pair of lines: the 200-line screen's 8-line text
; cells then show the machine's own letters, and the disk carries no ROM byte.
; The ANK font: kanji ROM 6000h + 32 c, 16 bytes = the left half (8 x 16 dots)
; of a 16 x 16 cell, the right half (16 bytes) unused; kanji banks 0Ch-0Fh
; (2 KB each = 64 characters). Each bank is staged in FONTBUF, as the ROM and
; PCG0 share the window. ~4 x 64 x 300 T = 77,000 T = 13 ms.
;------------------------------------------------------------------------------
FONTINIT:
        ld      a,4                     ; window 4 = block 39h
        out     (MRSEL),a
        ld      a,BLK_PCG
        out     (MRDATA),a
        ld      b,0Ch                   ; the kanji ROM bank
.k1:    push    bc
        ld      a,b
        or      80h
        out     (KANJICTL),a
        ld      hl,8000h
        ld      de,FONTBUF
        ld      c,64                    ; characters in the bank
.k2:    push    bc
        ld      b,8
.k3:    ld      a,(hl)                  ; line 2n OR line 2n + 1
        inc     hl
        or      (hl)
        inc     hl
        ld      (de),a
        inc     de
        djnz    .k3
        ld      bc,16                   ; past the cell's right half
        add     hl,bc
        pop     bc
        dec     c
        jr      nz,.k2
        xor     a
        out     (KANJICTL),a            ; PCG0 back in the window
        pop     bc
        push    bc
        ld      a,b
        sub     0Ch
        add     a,a                     ; 512 bytes a bank: D = 80h + 2 x (bank - 0Ch)
        add     a,80h
        ld      d,a
        ld      e,0
        ld      hl,FONTBUF
        ld      bc,512
        ldir
        pop     bc
        inc     b
        ld      a,b
        cp      10h
        jr      nz,.k1
        jp      UIPG2

;------------------------------------------------------------------------------
; MAPPG2: page 2 = blocks E, E + 1. UIPG2: page 2 = the program's pair.
;------------------------------------------------------------------------------
UIPG2:  ld      e,UISEG
MAPPG2: ld      a,4
        out     (MRSEL),a
        ld      a,e
        out     (MRDATA),a
        inc     a
        out     (MRDATA),a
        ret

;------------------------------------------------------------------------------
; TXTCLR: the text screen blank (spaces, white, PCG font). PRINT: HL = a
; 00h-ended string, DE = the cell (80 x row + column). Text VRAM goes through
; page 2 while they run.
;------------------------------------------------------------------------------
TXTCLR: ld      e,BLK_TVRAM
        call    MAPPG2
        ld      hl,8000h
        ld      bc,0800h
.t1:    ld      (hl),' '
        set     3,h
        ld      (hl),07h
        res     3,h
        set     4,h
        ld      (hl),00h
        res     4,h
        inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,.t1
        jr      UIPG2
PRINT:  push    hl
        push    de
        ld      e,BLK_TVRAM
        call    MAPPG2
        pop     de
        pop     hl
        ld      a,d
        add     a,80h                   ; cell -> 8000h + cell
        ld      d,a
.p1:    ld      a,(hl)
        or      a
        jr      z,UIPG2
        ld      (de),a
        inc     hl
        inc     de
        jr      .p1

;------------------------------------------------------------------------------
; The text panel (columns PANELX-79; the board takes columns 0-57):
;   0-2   title, edition, engine     4-5  the clocks (">" = to move)
;   6     the level                  8    the status     9  the typed move
;   11-19 the move list (the last 9 full moves)
;   21-22 the keys                   23-24 the MicroChess credit
; Rank digits in column 0 at each square's middle row, files on row 24.
;------------------------------------------------------------------------------
PANELX  EQU     60
PANELW  EQU     20
ROW_CLK EQU     4
ROW_LVL EQU     6
ROW_ST  EQU     8
ROW_IN  EQU     9
ROW_LST EQU     11
LISTN   EQU     9
MAXPLY  EQU     400

PANEL:  ld      hl,PANTXT               ; row, string; FFh ends
.q1:    ld      a,(hl)
        cp      0FFh
        jr      z,.q2
        inc     hl
        call    ROWCELL
        call    PRINT
        inc     hl                      ; past the string's 0
        jr      .q1
.q2:    ld      a,2
        call    ROWCELL
        ld      hl,(ENAME)
        call    PRINT
        ld      a,3                     ; what the machine gave: the table's size, the book
        call    ROWCELL
        ld      hl,S_TT4
        ld      a,(EXTRAM)
        or      a
        jr      z,.q2a
        ld      hl,S_TT16
.q2a:
        IF USEEMM                       ; (an EMM on either machine holds the table)
        ld      a,(EMMSK)
        or      a
        jr      z,.q3
        ld      hl,S_TT64
        inc     a
        jr      nz,.q3
        ld      hl,S_TT128
        ENDIF
.q3:    call    PRINT
        ld      a,3
        call    ROWCELL
        ld      hl,8
        add     hl,de
        ex      de,hl
        ld      hl,S_NOBK
        ld      a,(BOOKON)
        or      a
        jr      z,.q4
        ld      hl,S_BKON
.q4:    call    PRINT
        ; ranks 8 .. 1 at the middle row of each square, column 0
        ld      b,8
        ld      c,'8'
        ld      de,1 * 80 + 0
.r1:    push    bc
        push    de
        ld      a,c
        ld      (CH1),a
        ld      hl,CH1
        call    PRINT
        pop     de
        ld      hl,3 * 80
        add     hl,de
        ex      de,hl
        pop     bc
        dec     c
        djnz    .r1
        ; files a .. h under the board
        ld      b,8
        ld      c,'a'
        ld      de,24 * 80 + BX0 + 3
.f1:    push    bc
        push    de
        ld      a,c
        ld      (CH1),a
        ld      hl,CH1
        call    PRINT
        pop     de
        ld      hl,SQW
        add     hl,de
        ex      de,hl
        pop     bc
        inc     c
        djnz    .f1
        ret
PANTXT: DB      0, "CalcSim Chess", 0
        DB      1, "MZ-2500  2026.1", 0
        DB      20, "F1 go  F2 2 players", 0
        DB      21, "F5 level F7 new game", 0
        DB      23, "Copyright 1976 Peter", 0
        DB      24, "Jennings benlo.com", 0
        DB      0FFh

;------------------------------------------------------------------------------
; Sound (M-015): short tones from the YM2203's SSG channel A, as the chess
; computers of the time beeped: the computer's move, an illegal move, the end
; of the game. The OPN is at C8h (address) / C9h (data) (I/O map p. 8); its
; SSG runs at phiM / 4 = 500 kHz (phiM 2 MHz; the SSG prescaler's default
; 1/4), a tone of period TP sounds at 500,000 / (16 TP) = 31,250 / TP Hz.
; The ISR ends a tone after SNDT ticks (1/50 s). Mixer (register 7) = 3Eh:
; tone A only; bits 7-6 = 0 keep the OPN's I/O ports inputs, as the machine
; reads its switches there (I/O map p. 8, port A/B).
;------------------------------------------------------------------------------
OPNADR  EQU     0C8h
OPNDAT  EQU     0C9h
TP_MOVE EQU     36                      ; 868 Hz, the computer's move
TP_ILL  EQU     142                     ; 220 Hz, an illegal move
TP_END  EQU     71                      ; 440 Hz, the end of the game

; OPNW: A = register, E = its value. The waits are the YM2203's write waits
; at phiM = 2 MHz: 17 phiM (8.5 us, 51 T) after the address and after an
; SSG register's data (Yamaha YM2203 application manual, write-wait table);
; each wait here is about 90 T. Keeps BC, DE, HL.
OPNW:   out     (OPNADR),a
        call    .wait
        ld      a,e
        out     (OPNDAT),a
.wait:  push    bc                      ; 12 + 8 + 4 x 13 + 8 + 11 + 11 (the RET) = 102 T
        ld      b,5
        djnz    $
        pop     bc
        ret

; SNDINIT: the SSG silent, channel A's tone the only voice. Interrupts off.
SNDINIT:
        ld      a,8
        ld      e,0
        call    OPNW
        ld      a,7
        ld      e,3Eh
        jr      OPNW

; BEEP: HL = the tone period TP, A = its length in ticks. Nothing with the
; sound off. Clobbers A, C, E.
BEEP:   ld      c,a
        ld      a,(SNDON)
        or      a
        ret     z
        di                              ; (the ISR writes the OPN too: no address
        xor     a                       ; latch between ours and our data)
        ld      e,l
        call    OPNW
        ld      a,1
        ld      e,h
        call    OPNW
        ld      a,8
        ld      e,12                    ; channel A's level (of 15)
        call    OPNW
        ld      a,c
        ld      (SNDT),a
        ei
        ret
; BEEPCM: the computer has moved: a short high tone, or the end's tone
BEEPCM: ld      a,(OVER)
        or      a
        jr      nz,BEEPEND
        ld      hl,TP_MOVE
        ld      a,4
        jr      BEEP
BEEPEND:
        ld      hl,TP_END
        ld      a,25
        jr      BEEP

; SHOWSND: panel row 22, "BS back F3 sound on" / "off"
SHOWSND:
        call    LINE
        ld      hl,S_SND
        ld      de,LINEBUF
        ld      bc,17
        ldir
        ld      hl,S_ON
        ld      a,(SNDON)
        or      a
        jr      nz,.s1
        ld      hl,S_OFF
.s1:    ld      bc,2
        ldir
        ld      a,(SNDON)               ; "off": its third letter
        or      a
        jr      nz,.s2
        ld      a,(hl)
        ld      (de),a
.s2:    ld      a,22
        jp      PUTLINE

;------------------------------------------------------------------------------
; ROWCELL: A = panel row -> DE = its first cell (80 x row + PANELX). Keeps HL.
;------------------------------------------------------------------------------
ROWCELL:
        push    hl
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; 16 row
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl                   ; 64 row
        add     hl,de
        ld      de,PANELX
        add     hl,de
        ex      de,hl
        pop     hl
        ret

;------------------------------------------------------------------------------
; LINE: LINEBUF filled with PANELW spaces (and its 0). PUTLINE: A = row:
; LINEBUF printed there.
;------------------------------------------------------------------------------
LINE:   push    bc
        push    hl
        ld      hl,LINEBUF
        ld      b,PANELW
.l1:    ld      (hl),' '
        inc     hl
        djnz    .l1
        ld      (hl),0
        pop     hl
        pop     bc
        ret
PUTLINE:
        call    ROWCELL
        ld      hl,LINEBUF
        jp      PRINT

;------------------------------------------------------------------------------
; STATHL: HL = the status text (row ROW_ST). SHOWSTAT: STATUS, or the default
; "Your move" / "White to move" / "Black to move".
;------------------------------------------------------------------------------
SHOWSTAT:
        ld      hl,(STATUS)
        ld      a,h
        or      l
        jr      nz,STATHL
        ld      hl,S_YOUR
        ld      a,(COMPSIDE)
        inc     a
        jr      nz,STATHL
        ld      hl,S_WTM
        ld      a,(BOARD + 96)
        or      a
        jr      z,STATHL
        ld      hl,S_BTM
STATHL: call    LINE
        ld      de,LINEBUF
.t1:    ld      a,(hl)
        or      a
        jr      z,.t2
        ld      (de),a
        inc     hl
        inc     de
        jr      .t1
.t2:    ld      a,ROW_ST
        jp      PUTLINE

;------------------------------------------------------------------------------
; SHOWIN: "Move: e2e4_" on row ROW_IN.
;------------------------------------------------------------------------------
SHOWIN: call    LINE
        ld      hl,S_MOVE
        ld      de,LINEBUF
        ld      bc,6
        ldir
        ld      a,(INLEN)
        or      a
        jr      z,.i1
        ld      c,a
        ld      hl,INBUF
        ldir
.i1:    ld      a,'_'
        ld      (de),a
        ld      a,ROW_IN
        jp      PUTLINE

;------------------------------------------------------------------------------
; SHOWLVL: "Level 3      5 s" on row ROW_LVL.
;------------------------------------------------------------------------------
SHOWLVL:
        call    LINE
        ld      hl,S_LEVEL
        ld      de,LINEBUF
        ld      bc,6
        ldir
        ld      a,(LEVEL)
        ld      c,a
        add     a,'0'
        ld      (de),a
        ld      b,0
        ld      hl,LEVSEC - 1
        add     hl,bc
        ld      l,(hl)
        ld      h,0
        ld      de,LINEBUF + 9
        call    NUM3
        ld      hl,S_SECS
        ld      de,LINEBUF + 12
        ld      bc,8
        ldir
        ld      a,ROW_LVL
        jp      PUTLINE

;------------------------------------------------------------------------------
; SHOWCLK: the two clocks, when a second has passed since they were shown.
; "> White  mmm:ss", the ">" at the side to move.
;------------------------------------------------------------------------------
SHOWCLK:
        ld      hl,(CLKW)
        ld      de,(SHOWNW)
        or      a
        sbc     hl,de
        jr      nz,.w1
        ld      hl,(CLKB)
        ld      de,(SHOWNB)
        or      a
        sbc     hl,de
        ret     z
.w1:    ld      hl,(CLKW)
        ld      (SHOWNW),hl
        ld      hl,(CLKB)
        ld      (SHOWNB),hl
        ld      hl,(CLKW)
        ld      de,S_WHITE
        ld      c,0
        ld      a,ROW_CLK
        call    .one
        ld      hl,(CLKB)
        ld      de,S_BLACK
        ld      c,8
        ld      a,ROW_CLK + 1
.one:   push    af
        push    hl
        call    LINE
        ld      a,(OVER)                ; the marker: this side is to move
        or      a
        jr      nz,.o1
        ld      a,(BOARD + 96)
        cp      c
        jr      nz,.o1
        ld      a,'>'
        ld      (LINEBUF),a
.o1:    ld      a,(COMPSIDE)            ; who plays this side: "CPU", "you", or (two players) nobody named
        ld      hl,S_CPU
        cp      c
        jr      z,.o2
        inc     a
        jr      z,.o3
        ld      hl,S_YOU
.o2:    push    de
        ld      de,LINEBUF + 9
        ld      bc,3
        ldir
        pop     de
.o3:    ex      de,hl
        ld      de,LINEBUF + 2
        ld      bc,5
        ldir
        pop     hl
        ld      c,60
        call    DIV8                    ; HL = minutes, A = seconds
        push    af
        ld      de,LINEBUF + 14
        call    NUM3
        ld      a,':'
        ld      (LINEBUF + 17),a
        pop     af
        ld      l,a
        ld      h,0
        ld      c,10
        call    DIV8
        add     a,'0'
        ld      (LINEBUF + 19),a
        ld      a,l
        add     a,'0'
        ld      (LINEBUF + 18),a
        pop     af
        jp      PUTLINE
; CLKDIRTY: the clock rows drawn again at the next SHOWCLK (the side to move,
; or who plays which side, has changed)
CLKDIRTY:
        ld      hl,0FFFFh
        ld      (SHOWNW),hl
        ret

;------------------------------------------------------------------------------
; LISTDRAW: the move list, the last LISTN full moves: "12. e2-e4  e7-e5".
;------------------------------------------------------------------------------
LISTDRAW:
        push    bc
        call    UIPG2                   ; the SAN record lives in the program's page 2
        ld      hl,(MYPLY)              ; full moves begun = (plies + 1) / 2
        inc     hl
        srl     h
        rr      l
        ld      (LTOTAL),hl
        ld      de,LISTN
        or      a
        sbc     hl,de
        jr      nc,.n1
        ld      hl,0
.n1:    ld      (LFIRST),hl
        ld      b,0                     ; the list's row
.n2:    push    bc
        call    LINE
        ld      hl,(LFIRST)
        ld      e,b
        ld      d,0
        add     hl,de                   ; HL = the full move's index
        push    hl
        ld      de,(LTOTAL)
        or      a
        sbc     hl,de
        pop     hl
        jr      nc,.n4                  ; past the record: a blank row
        push    hl
        inc     hl
        ld      de,LINEBUF
        call    NUM3
        ld      a,'.'
        ld      (LINEBUF + 3),a
        pop     hl
        add     hl,hl                   ; White's ply
        push    hl
        ld      de,LINEBUF + 5
        call    MOVESTR
        pop     hl
        inc     hl                      ; Black's ply, if played
        ld      de,(MYPLY)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      nc,.n4
        ld      de,LINEBUF + 13
        call    MOVESTR
.n4:    pop     bc
        ld      a,b
        add     a,ROW_LST
        call    PUTLINE
        inc     b
        ld      a,b
        cp      LISTN
        jr      c,.n2
        pop     bc
        ret
;------------------------------------------------------------------------------
; MOVESTR: HL = ply -> its SAN at DE (from SANREC, page 2 = the program's).
;------------------------------------------------------------------------------
MOVESTR:
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      bc,SANREC
        add     hl,bc
.m1:    ld      a,(hl)
        or      a
        ret     z
        ld      (de),a
        inc     hl
        inc     de
        jr      .m1

;------------------------------------------------------------------------------
; SANGEN: B = from, C = to (0x88), D = promotion type (0 = queen), in the
; position BOARD holds (before the move): its standard algebraic notation,
; without "+"/"#", into SANBUF (FIDE Laws of Chess, Appendix C). Pieces by
; letter (N B R Q K), pawns by the file they capture from, "x" for a capture
; (en passant included: a pawn that changes file captures), "=Q" for a
; promotion, O-O / O-O-O for the king's two-file step. When another piece of
; the same kind can reach the square too (ENG_LEGAL's list), the move names
; the file it starts from, else the rank, else both (C.10). Keeps BC, DE.
;------------------------------------------------------------------------------
SANGEN: push    bc
        push    de
        ld      a,b
        ld      (SFROM),a
        ld      a,c
        ld      (STO),a
        ld      a,d
        ld      (SPROM),a
        ld      a,b
        call    PIECEAT
        and     7
        ld      (SPC),a
        ld      a,c
        call    PIECEAT
        ld      (SCAP),a
        ld      hl,SANBUF
        ld      a,(SPC)
        cp      1
        jr      z,.pawn
        cp      3
        jr      nz,.piece
        ld      a,c                     ; the king two files over: castling
        sub     b
        cp      2
        jr      z,.oo
        cp      0FEh
        jr      nz,.piece
        ld      de,S_OOO
        jr      .copy
.oo:    ld      de,S_OO
.copy:  ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        or      a
        jr      nz,.copy
        jr      .done
.piece: ld      a,(SPC)
        call    PLETTER
        ld      (hl),a
        inc     hl
        call    DISAMB
        ld      a,(SCAP)
        or      a
        jr      z,.to
        ld      (hl),'x'
        inc     hl
.to:    ld      a,(STO)
        call    SQNAME
        jr      .end
.pawn:  ld      a,(SFROM)
        xor     c
        and     7
        jr      z,.pto                  ; the same file: no capture
        ld      a,(SFROM)
        and     7
        add     a,'a'
        ld      (hl),a
        inc     hl
        ld      (hl),'x'
        inc     hl
.pto:   ld      a,c
        call    SQNAME
        ld      a,c
        and     70h
        jr      z,.prom
        cp      70h
        jr      nz,.end
.prom:  ld      (hl),'='
        inc     hl
        ld      a,(SPROM)
        or      a
        jr      nz,.pr1
        ld      a,7
.pr1:   call    PLETTER
        ld      (hl),a
        inc     hl
.end:   ld      (hl),0
.done:  pop     de
        pop     bc
        ret
S_OO:   DB      "O-O", 0
S_OOO:  DB      "O-O-O", 0
; PLETTER: A = piece type -> its letter
PLETTER:
        push    hl
        push    de
        ld      e,a
        ld      d,0
        ld      hl,PIECECH
        add     hl,de
        ld      a,(hl)
        pop     de
        pop     hl
        ret
PIECECH: DB     0, 'P', 'N', 'K', 0, 'B', 'R', 'Q'
; PIECEAT: A = 0x88 square -> A = BOARD's piece code there. Keeps the rest.
PIECEAT:
        call    SQ8
        push    hl
        push    de
        ld      e,a
        ld      d,0
        ld      hl,BOARD
        add     hl,de
        ld      a,(hl)
        pop     de
        pop     hl
        ret
; DISAMB: HL = the SAN so far; the from-square's file, rank or both when
; another piece of the kind reaches STO. HL advanced past what it wrote.
DISAMB: ld      (SANP),hl
        xor     a
        ld      (SAMB),a
        call    ENG_LEGAL               ; HL = the list (from, to, flag, -), BC = entries
.d1:    ld      a,b
        or      c
        jr      z,.d5
        ld      e,(hl)                  ; from
        inc     hl
        ld      a,(STO)
        cp      (hl)
        jr      nz,.d4
        ld      a,(SFROM)
        cp      e
        jr      z,.d4                   ; the move itself
        ld      a,e
        call    PIECEAT
        and     7
        push    hl
        ld      hl,SPC
        cp      (hl)
        pop     hl
        jr      nz,.d4
        ld      a,(SAMB)                ; bit 0 another one, 1 on the same file, 2 on the same rank
        or      1
        ld      d,a
        ld      a,(SFROM)
        xor     e
        and     07h
        jr      nz,.d2
        set     1,d
.d2:    ld      a,(SFROM)
        xor     e
        and     70h
        jr      nz,.d3
        set     2,d
.d3:    ld      a,d
        ld      (SAMB),a
.d4:    inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      .d1
.d5:    ld      hl,(SANP)
        ld      a,(SAMB)
        bit     0,a
        ret     z
        bit     1,a
        jr      nz,.d6
        ld      a,(SFROM)               ; the file names it
        and     7
        add     a,'a'
        ld      (hl),a
        inc     hl
        ret
.d6:    bit     2,a
        jr      nz,.d7
        ld      a,(SFROM)               ; the rank names it
        rrca
        rrca
        rrca
        rrca
        and     7
        add     a,'1'
        ld      (hl),a
        inc     hl
        ret
.d7:    ld      a,(SFROM)               ; both
        jp      SQNAME

;------------------------------------------------------------------------------
; SANPUT: SANBUF with "#" (mate) or "+" (check) from MVSTATE into the record,
; SANREC + 8 x (MYPLY - 1), page 2 = the program's.
;------------------------------------------------------------------------------
SANPUT: call    UIPG2
        ld      hl,(MYPLY)
        dec     hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,SANREC
        add     hl,de
        ex      de,hl
        ld      hl,SANBUF
.p1:    ld      a,(hl)
        or      a
        jr      z,.p2
        ld      (de),a
        inc     hl
        inc     de
        jr      .p1
.p2:    ld      a,(MVSTATE)
        ld      c,'#'
        bit     1,a
        jr      nz,.p3
        ld      c,'+'
        bit     0,a
        jr      z,.p4
.p3:    ld      a,c
        ld      (de),a
        inc     de
.p4:    xor     a
        ld      (de),a
        ret

SQNAME: push    af                      ; A = 0x88 square -> "e2" at (HL)
        and     07h
        add     a,'a'
        ld      (hl),a
        inc     hl
        pop     af
        rrca
        rrca
        rrca
        rrca
        and     07h
        add     a,'1'
        ld      (hl),a
        inc     hl
        ret

;------------------------------------------------------------------------------
; NUM3: HL (< 1000) as 3 characters at DE, right-aligned. Keeps DE.
; DIV8: HL = HL / C, A = the remainder (C < 128). Clobbers B.
;------------------------------------------------------------------------------
NUM3:   push    bc
        push    de
        inc     de
        inc     de
        ld      b,3
.u1:    push    bc
        ld      c,10
        call    DIV8
        add     a,'0'
        ld      (de),a
        dec     de
        pop     bc
        ld      a,h
        or      l
        jr      z,.u2
        djnz    .u1
        jr      .u4
.u2:    dec     b
        jr      z,.u4
.u3:    ld      a,' '
        ld      (de),a
        dec     de
        djnz    .u3
.u4:    pop     de
        pop     bc
        ret
DIV8:   xor     a
        ld      b,16
.v1:    add     hl,hl
        rla
        cp      c
        jr      c,.v2
        sub     c
        inc     l
.v2:    djnz    .v1
        ret

;------------------------------------------------------------------------------
; DRAWSQ: C = square (8 x rank + file), A = piece code or 0. Writes the four
; graphics planes directly (blocks 20h-27h through page 2), byte by byte:
;   dot = background where the silhouette S is clear,
;         the piece's line colour where the line mask L is set,
;         the piece's fill colour elsewhere in S.
; One plane at a time: the byte for plane p is
;   (bg_p AND NOT S) OR (fill_p AND S AND NOT L) OR (line_p AND L),
; with bg_p, fill_p, line_p = FFh or 00h by bit p of each colour.
; Cost ~ 4 x 168 x 90 T = 60,000 T = 10 ms a square (64 squares: 0.65 s).
;------------------------------------------------------------------------------
DRAWSQ: ld      (DPC),a
        ; the square's colour: a1 (file + rank even) dark
        ld      a,c
        rrca
        rrca
        rrca
        xor     c
        and     1
        ld      b,C_DARK
        jr      z,.s1
        ld      b,C_LIGHT
.s1:    ld      a,(LASTF)               ; the last move's squares, then the cursor, then the picked piece
        cp      c
        jr      z,.s1l
        ld      a,(LASTT)
        cp      c
        jr      nz,.s1c
.s1l:   ld      b,C_LAST
.s1c:   ld      a,(CURON)
        or      a
        jr      z,.s1s
        ld      a,(CURSQ)
        cp      c
        jr      nz,.s1s
        ld      b,C_CUR
.s1s:   ld      a,(SELSQ)
        cp      c
        jr      nz,.s1e
        ld      b,C_SEL
.s1e:   ld      a,b
        ld      (DBG),a
        ; the VRAM address of its top-left byte: (7 - rank) x 24 x 80 + BX0 + 7 x file
        ld      a,c
        rrca
        rrca
        rrca
        and     7
        cpl
        and     7                       ; 7 - rank
        ld      l,a
        ld      h,0
        ld      de,SQH * 80
        call    MUL16                   ; HL = (7 - rank) x 1920
        ld      a,c
        and     7
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        sub     b                       ; 7 x file
        add     a,BX0
        ld      e,a
        ld      d,0
        add     hl,de
        ld      (DADR),hl
        ; the piece: masks and colours
        ld      a,(DPC)
        and     7
        jr      z,.empty
        ld      e,a
        ld      d,0
        ld      hl,KIDX - 1
        add     hl,de
        ld      a,(hl)                  ; 0 K, 1 Q, 2 R, 3 B, 4 N, 5 P
        ld      l,a                     ; x 300 bytes (3 masks of 100)
        ld      h,0
        ld      de,300
        call    MUL16
        ld      de,PMASK
        add     hl,de
        ld      (DSM),hl                ; S
        ld      de,100
        add     hl,de
        ld      a,(DPC)
        bit     3,a
        jr      nz,.blk
        ld      (DLM),hl                ; L1 for white
        ld      a,C_WFILL
        ld      b,C_WLINE
        jr      .col
.blk:   add     hl,de
        ld      (DLM),hl                ; L3 for black
        ld      a,C_BFILL
        ld      b,C_BLINE
.col:   ld      (DFILL),a
        ld      a,b
        ld      (DLINE),a
        jr      .planes
.empty: ld      hl,0
        ld      (DSM),hl
.planes:
        xor     a
        ld      (DPL),a
.pl:    ld      a,(DPL)                 ; page 2 = plane p (blocks 20h + 2p, + 1)
        add     a,a
        add     a,BLK_GVRAM
        ld      e,a
        call    MAPPG2
        ld      a,(DPL)
        ld      b,a
        ld      a,(DBG)
        call    PBYTE
        ld      (VBG),a
        ld      a,(DFILL)
        call    PBYTE
        ld      (VFILL),a
        ld      a,(DLINE)
        call    PBYTE
        ld      (VLINE),a
        ld      hl,(DADR)
        ld      de,8000h
        add     hl,de                   ; HL = the row's first byte in page 2
        ld      de,(DSM)
        ld      ix,(DLM)
        ld      c,0                     ; the row
.row:   push    hl
        ld      b,SQW
        ld      a,(DSM+1)
        or      a
        jr      z,.bgrow                ; no piece
        ld      a,c
        sub     2
        cp      20
        jr      nc,.bgrow               ; above or below the piece's 20 rows
        ld      a,(VBG)                 ; the margin byte, the 5 piece bytes, the margin byte
        ld      (hl),a
        inc     hl
        ld      b,5
.pb:    ld      a,(de)                  ; S
        push    bc
        ld      b,a
        cpl
        push    hl
        ld      hl,VBG
        and     (hl)                    ; bg AND NOT S
        ld      c,a
        ld      a,(ix+0)                ; L
        cpl
        and     b                       ; S AND NOT L
        ld      hl,VFILL
        and     (hl)
        or      c
        ld      c,a
        ld      a,(ix+0)
        ld      hl,VLINE
        and     (hl)                    ; line AND L
        or      c
        pop     hl
        ld      (hl),a
        inc     hl
        inc     de
        inc     ix
        pop     bc
        djnz    .pb
        ld      a,(VBG)
        ld      (hl),a
        jr      .next
.bgrow: ld      a,(VBG)
.bg1:   ld      (hl),a
        inc     hl
        djnz    .bg1
.next:  pop     hl
        push    de
        ld      de,80
        add     hl,de
        pop     de
        inc     c
        ld      a,c
        cp      SQH
        jr      c,.row
        ld      hl,DPL
        inc     (hl)
        ld      a,(hl)
        cp      4
        jp      c,.pl
        jp      UIPG2
; PBYTE: A = colour, B = plane: A = FFh if the colour has the plane's bit, else 00h
PBYTE:  inc     b
.b1:    rrca
        djnz    .b1
        sbc     a,a
        ret
; MUL16: HL = HL x DE (small factors). Clobbers A, B.
MUL16:  push    bc
        ld      b,h
        ld      c,l
        ld      hl,0
        ld      a,16
.m1:    add     hl,hl
        ex      de,hl
        add     hl,hl
        ex      de,hl
        jr      nc,.m2
        add     hl,bc
.m2:    dec     a
        jr      nz,.m1
        pop     bc
        ret
; the piece type (1 P, 2 N, 3 K, 4 -, 5 B, 6 R, 7 Q) -> the mask set (K Q R B N P)
KIDX:   DB      5, 4, 0, 0, 3, 2, 1

; seconds a move by level 1-6
LEVSEC: DB      1, 2, 5, 10, 30, 60

S_YOUR:  DB     "Your move", 0
S_WTM:   DB     "White to move", 0
S_BTM:   DB     "Black to move", 0
S_THINK: DB     "Thinking...", 0
S_BOOK:  DB     "Book move", 0
S_TT16:  DB     "TT 16K", 0
S_TT4:   DB     "TT 4K", 0
S_TT64:  DB     "TT 64K", 0
S_TT128: DB     "TT 128K", 0
S_BKON:  DB     "book", 0
S_NOBK:  DB     "no book", 0
S_ILLEG: DB     "Illegal move", 0
S_SND:   DB     "BS back F3 sound "     ; 17 characters, then "on" / "off": 20, PANELW
S_ON:    DB     "on", 0
S_OFF:   DB     "off", 0
S_EERR:  DB     "Engine error", 0
S_MATEW: DB     "1-0 Checkmate", 0
S_MATEB: DB     "0-1 Checkmate", 0
S_STALE: DB     "1/2-1/2 Stalemate", 0
S_FIFTY: DB     "1/2-1/2 50 moves", 0
S_REP:   DB     "1/2-1/2 Repetition", 0
S_MAT:   DB     "1/2-1/2 Material", 0
S_CHECK: DB     "Check!", 0
S_LONG:  DB     "Game record full", 0
S_BACK:  DB     "Move taken back", 0
S_MOVE:  DB     "Move: "
S_LEVEL: DB     "Level "
S_SECS:  DB     " s/move", 0
S_CPU:   DB     "CPU"
S_YOU:   DB     "you"
S_WHITE: DB     "White"
S_BLACK: DB     "Black"

        ASSERT  $ <= 0DC00h
        INCLUDE "emm.asm"               ; the EMM table's backend at DC00h (M-014)
CODE6END:
        ASSERT  CODE6END <= 0E000h
        SAVEBIN "../build/img-c000.bin", 0C000h, 2000h

;==============================================================================
; window 7 (block 0Fh, loaded into 0Ah): data and stack
;==============================================================================
        ORG     0E000h
SEGN    EQU     12
SEGL:   DB      04h, 06h, 08h, 0Ah, 10h, 12h, 14h, 16h, 18h, 1Ah, 1Ch, 1Eh
PMASK:
        INCLUDE "gen/pieces.inc"
ENAME:  DW      0
ESEGS:  DB      0
TIMERP: DW      TDUMMY                  ; (until ENG_TIMER: a tick before it lands here)
TDUMMY: DW      0
TICKS:  DW      0
LEVEL:  DB      0
SNDON:  DB      1                       ; F3: the tones on (1) or off (0)
SNDT:   DB      0                       ; the running tone's ticks left (0: silent)
COMPSIDE: DB    0                       ; the computer's side: 0 White, 8 Black, FFh none
CURSQ:  DB      0                       ; squares as 8 x rank + file; FFh = none
CURON:  DB      0
SELSQ:  DB      0FFh
LASTF:  DB      0FFh
LASTT:  DB      0FFh
OVER:   DB      0
INLEN:  DB      0
INBUF:  DS      5
MYPLY:  DW      0
CLKW:   DW      0                       ; seconds
CLKB:   DW      0
CLKDUM: DW      0
CLKPTR: DW      CLKDUM
SUBT:   DB      TICKHZ
SHOWNW: DW      0
SHOWNB: DW      0
STATUS: DW      0
LTOTAL: DW      0
LFIRST: DW      0
KOLD:   DS      14
CH1:    DB      0, 0
LINEBUF: DS     PANELW + 1
BOARD0: DS      64                      ; the pieces as drawn
EXTRAM: DB      0                       ; 1: the MZ-2531's extended RAM is there
BOOKON: DB      0                       ; 1: the book is in the extended VRAM
BKEY:   DS      4
BKLEN:  DW      0
BKN:    DB      0
BKSUM:  DW      0
BKC:    DS      3 * 16
MVSTATE: DB     0                       ; ENG_STATE after the last move
SANBUF: DS      8                       ; SANGEN's result
SFROM:  DB      0
STO:    DB      0
SPROM:  DB      0
SPC:    DB      0
SCAP:   DB      0
SAMB:   DB      0
SANP:   DW      0
BOARD:  DS      102
DPC:    DB      0
DBG:    DB      0
DFILL:  DB      0
DLINE:  DB      0
DADR:   DW      0
DSM:    DW      0
DLM:    DW      0
DPL:    DB      0
VBG:    DB      0
VFILL:  DB      0
VLINE:  DB      0
MREC:   DS      3 * MAXPLY              ; the game: from, to (0x88), promotion type
FONTBUF: DS      512
DATA7END:
        ASSERT  DATA7END <= 0FE00h
STACK   EQU     0000h                   ; grows down from FFFFh
        SAVEBIN "../build/img-e000.bin", 0E000h, 2000h

; page 2 (blocks 02h, 03h): the program's own pair (UISEG), not loaded with data
SANREC  EQU     8000h                   ; the game's SAN, 8 bytes a ply (MAXPLY x 8 = 3,200 bytes)
        ORG     9000h
        INCLUDE "gen/bookkeys.inc"      ; ZTAB (16 x 64 x 4), ZCRT (16 x 4), ZSIDEK
        ASSERT  $ <= 0C000h
        SAVEBIN "../build/img-8000.bin", 8000h, 4000h
