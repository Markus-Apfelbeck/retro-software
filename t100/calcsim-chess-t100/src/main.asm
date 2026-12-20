;==============================================================================
; main.asm - CalcSim Chess T100: the program around the Xaver engine for the
; Toshiba T100 and the Toshiba Pasopia PA7010
;
; What this is. The platform layer: picture, keyboard, clock, sound, disk, the
; game record and the commands. The engine is ../../../xaver/engine assembled for
; these machines (core.asm MACH 3) and is reached through its jump table (0100h).
; The game layer descends from CalcSim Chess ZX Spectrum's, the average-time rule
; from CalcSim Chess MSX's (both in this repository).
;
; One program serves both machines: they share the hardware used here. Only the
; character set (katakana on the Pasopia) and some key legends differ; the model is
; told by two bytes of its ROM, which the boot sector hands over.
;
; Memory, all 64 KB RAM (the ROM is switched out for good):
;   0000h-00FFh  not used
;   0100h-3FFFh  the engine; 4000h-7FFFh its RAM and its stack
;   8000h-BFFFh  its transposition table, 2,048 entries in four sub-tables; each leaves two pages free:
;     8E00h-8FFFh  the interrupt vectors, the program's stack (STKTOP)
;     9E00h, AE00h, BE00h  the game record, a page pair for each of its three bytes a ply
;   C000h-C5FFh  the opening book
;   C600h-FFFFh  this program, its variables and the texts of the chosen language
;
; Copyright 2026 Markus Apfelbeck. MIT License (LICENSE). The engine descends
; from Peter Jennings' MicroChess (1976; NOTICE).
;==============================================================================
        DEVICE  NOSLOT64K
        INCLUDE "hw.inc"
        INCLUDE "gen/engine.inc"        ; API_TAB, QSTG, TTCLRS (from the engine's t100.sym)
        INCLUDE "gen/version.inc"       ; VERSION
        INCLUDE "gen/strid.inc"         ; S_...: the texts' numbers

; the engine's jump table (xaver/engine/src/core.asm, fixed for good)
A_INIT    EQU API_TAB + 00h
A_NEW     EQU API_TAB + 03h
A_SETFEN  EQU API_TAB + 06h
A_LEGAL   EQU API_TAB + 09h
A_PLAY    EQU API_TAB + 0Ch
A_TAKEBK  EQU API_TAB + 0Fh
A_THINK   EQU API_TAB + 12h
A_STATE   EQU API_TAB + 15h
A_ABORT   EQU API_TAB + 1Bh
A_SETCB   EQU API_TAB + 1Eh
A_TIMER   EQU API_TAB + 21h
A_BOARD   EQU API_TAB + 24h
A_DATA    EQU API_TAB + 27h
        ASSERT  API_TAB = 0100h

; the result block (ENG_RESULT)
R_BEST    EQU 0                 ; from, to, flag (0x88)
R_SCORE   EQU 3
R_DEPTH   EQU 5
R_KIND    EQU 6                 ; 0 search, 1 book, 2 the only legal move
R_NODES   EQU 7
R_TICKS   EQU 11
R_PVN     EQU 13
R_PV      EQU 14
R_SIZE    EQU 38

; ENG_STATE's bits
ST_CHECK  EQU 01h
ST_MATE   EQU 02h
ST_STALE  EQU 04h
ST_FIFTY  EQU 08h
ST_REP3   EQU 10h
ST_INSUF  EQU 20h

TPS       EQU 65                ; ticks a second: 3,993,600 / 256 / 240, exactly
CTCCON    EQU 240
MAXPL     EQU 400               ; plies in the record (the engine's MAXNP)

IM2TAB    EQU 8E00h             ; the CTC's four vectors (channel 2 is the tick)
STKTOP    EQU 9000h             ; the program's stack, down to 8E08h
RECF      EQU 9E00h             ; the record: from | 80h when it captures
RECT      EQU 0AE00h            ;   to | 80h check | 08h mate
RECI      EQU 0BE00h            ;   bits 0-2 the promotion piece, 3-5 the piece moved, 6 castling
        ASSERT  MAXPL <= 200h
WORK      EQU 8000h             ; sub-table 0 serves the disk routines as a buffer; TTWIPE empties it afterwards
BOOK      EQU 0C000h

; the screen: 25 rows of 81 cells, cell 0 the row's colour
CELLS     EQU 81
BRDCOL    EQU 3                 ; the board: cells 3-58, rows 0-23; ranks in cell 1, files in row 24
PANCOL    EQU 59                ; the panel: its colour cell, then 21 characters
PANW      EQU 21
PANROWS   EQU 25
; the panel's rows
P_NAME    EQU 0
P_ENG     EQU 1
P_CLKW    EQU 3
P_CLKB    EQU 4
P_LEV     EQU 5
P_LIST    EQU 7                 ; the move list, eight full moves
LISTN     EQU 8
P_STAT    EQU 16                ; the status, two rows
P_INFO    EQU 18                ; the search: depth and score, then two rows of the line it expects
P_IN      EQU 21                ; the typed move
P_KEYS    EQU 22                ; three rows of keys

; the squares' colours
        IFNDEF BOARDCOL                 ; (two other pairs, for a decision: build.sh passes COLOURS on)
        DEFINE  BOARDCOL 0
        ENDIF
        IF BOARDCOL == 0
C_LIGHT   EQU YELLOW
C_DARK    EQU GREEN
C_LAST    EQU CYAN              ; the last move
C_SEL     EQU MAGENTA           ; the piece taken, and a hint's two squares
C_CURS    EQU RED               ; the cursor: a frame, the square stays visible
        ELSE
C_LIGHT   EQU CYAN
C_LAST    EQU YELLOW
        IF BOARDCOL == 1
C_DARK    EQU BLUE
C_SEL     EQU MAGENTA
C_CURS    EQU RED
        ELSE
C_DARK    EQU MAGENTA
C_SEL     EQU GREEN
C_CURS    EQU BLUE
        ENDIF
        ENDIF
C_CHECK   EQU RED               ; a king in check

E_MATE    EQU 1
E_STALE   EQU 2
E_REP     EQU 3
E_FIFTY   EQU 4
E_INSUF   EQU 5
E_TIME    EQU 6
E_LIMIT   EQU 7

        ORG     BOOK
        INCBIN  "../../../xaver/engine/data/book.bin"
        ASSERT  $ <= 0C600h
        DS      0C600h - $, 0

;------------------------------------------------------------------------------
; START - entered by the loader (stage.asm): interrupts off, the ROM out, BC = the ROM's bytes 0327h and 0328h
;------------------------------------------------------------------------------
        ORG     0C600h
START:  di
        ld      sp,STKTOP
        ld      hl,0CAh + 12h * 256     ; the Pasopia's T-BASIC 1.1 (OBS); anything else is taken for a T100, whose
        or      a                       ; character set has no katakana: the safe side
        sbc     hl,bc
        jr      nz,.m1
        ld      a,1
        ld      (PASOPIA),a
.m1:    ld      a,0CFh                  ; the PIO: port A out, port B in, bit by bit, no interrupt
        out     (PIO_AC),a
        xor     a
        out     (PIO_AC),a
        ld      a,07h
        out     (PIO_AC),a
        ld      a,0CFh
        out     (PIO_BC),a
        ld      a,0FFh
        out     (PIO_BC),a
        ld      a,07h
        out     (PIO_BC),a
        xor     a
        out     (PIO_A),a
        ld      a,CTC_STOP
        out     (CTC0),a
        out     (CTC1),a
        out     (CTC2),a
        out     (CTC3),a
        ld      hl,IRQ                  ; the vectors: every channel's the tick's (only channel 2 interrupts)
        ld      (IM2TAB),hl
        ld      (IM2TAB + 2),hl
        ld      (IM2TAB + 4),hl
        ld      (IM2TAB + 6),hl
        ld      a,IM2TAB >> 8
        ld      i,a
        im      2
        ld      a,IM2TAB & 0FFh
        out     (CTC0),a
        call    VINIT
        call    TITLE                   ; drawn before the engine's 0.8 s of table making
        ld      a,TPS
        ld      b,4                     ; the program's list of three segments (core.asm, MACH 3): the table, two
        ld      c,3                     ; that stay unused
        ld      hl,SEGL
        ld      d,0
        call    A_INIT                  ; (returns with interrupts on: the CTC is still stopped)
        ld      (ENAME),hl
        di
        xor     a                       ; the generator's stage flag: a search sets it, ENG_INIT up to Xaver III.1 does
        ld      (QSTG),a                ; not, and RAM is random at power-on
        ld      a,3                     ; the book lies where the engine reads it: checked and switched on
        ld      b,1
        call    A_DATA
        call    A_TIMER
        ld      (TIMERP),hl
        ld      hl,CBTHINK
        call    A_SETCB
        ld      a,CTC_T256I             ; the tick
        out     (CTC2),a
        ld      a,CTCCON
        out     (CTC2),a
        ei
        ld      a,LEVDEF
        ld      (LEVEL),a
        ld      a,1
        ld      (SOUND),a
        call    ASKLANG
        call    ASKPIC
        call    NEWGAME
        jp      MAINLP
SEGL:   DB      0, 0, 0

;==============================================================================
; IRQ - the tick, 65 a second (CTC channel 2)
;
; Runs on whatever stack is in use, the engine's during a search (its contract allows handler and callback 256 bytes
; there). Uses AF, BC, DE, HL only: the search keeps state in IX, IY and the alternate registers. It writes to the
; video memory only while VLOCK is 0, i.e. while nothing it interrupted is in the middle of a write.
;==============================================================================
IRQ:    push    af
        push    bc
        push    de
        push    hl
        ld      hl,(TIMERP)             ; the engine's clock (ENG_TIMER)
        inc     (hl)
        jr      nz,.i1
        inc     hl
        inc     (hl)
.i1:    ld      hl,TICK
        inc     (hl)
        ld      a,(SNDT)                ; a tone ends
        or      a
        jr      z,.i2
        dec     a
        ld      (SNDT),a
        jr      nz,.i2
        ld      (SPK),a
        ld      a,CTC_STOP
        out     (CTC1),a
.i2:    call    CLKTICK
        call    KSCAN
        ld      a,(CLKDRT)              ; a clock to draw, one a tick
        or      a
        call    nz,CLKSHOW
        pop     hl
        pop     de
        pop     bc
        pop     af
        ei
        reti                            ; (the CTC watches for it: the daisy chain)

; CLKTICK: the running clock advances one tick; at a whole second it is marked for drawing
CLKTICK:
        ld      a,(RUNSIDE)
        cp      0FFh
        ret     z
        ld      hl,FRW
        ld      de,CLKW
        ld      c,1
        or      a
        jr      z,.t1
        ld      hl,FRB
        ld      de,CLKB
        ld      c,2
.t1:    inc     (hl)
        ld      a,(hl)
        cp      TPS
        ret     c
        ld      (hl),0
        ld      a,(CLKDRT)
        or      c
        ld      (CLKDRT),a
        ex      de,hl                   ; HL = the side's seconds
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,(COUNTD)
        or      a
        jr      z,.up
        ld      a,d
        or      e
        jr      z,.flag
        dec     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ld      a,d
        or      e
        ret     nz
.flag:  ld      a,(FLAGF)               ; the flag falls, once
        cp      0FFh
        ret     nz
        ld      a,(RUNSIDE)
        ld      (FLAGF),a
        ld      a,(THINKF)
        or      a
        jp      nz,A_ABORT              ; the engine's own: its search ends now
        ret
.up:    inc     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ret

; CLKSHOW: one clock marked in CLKDRT (bit 0 White's, 1 Black's) drawn, if the panel shows the game and the video
; memory is free
CLKSHOW:
        ld      a,(CLKVIS)
        or      a
        ret     z
        ld      a,(VLOCK)
        or      a
        ret     nz
        ld      hl,CLKDRT
        bit     0,(hl)
        jr      z,.b
        res     0,(hl)
        xor     a
        ld      b,P_CLKW
        jr      .d
.b:     res     1,(hl)
        ld      a,8
        ld      b,P_CLKB
.d:     ld      (CLKS),a                ; the side
        push    bc
        or      a
        ld      hl,S_WHITE
        jr      z,.n
        ld      hl,S_BLACK
.n:     call    STR
        ld      de,CLKBUF
        ld      b,8                     ; the colour's name in eight characters
        call    STRPAD
        ld      hl,(CLKW)
        ld      a,(CLKS)
        or      a
        jr      z,.h
        ld      hl,(CLKB)
.h:     call    HMS
        ld      a,' '
        ld      (de),a
        inc     de
        ld      a,(TWOPL)               ; who plays it
        or      a
        jr      nz,.e
        ld      a,(CLKS)
        ld      hl,ENGSIDE
        cp      (hl)
        ld      hl,T_XAVER
        jr      z,.w
        ld      hl,S_YOU
        call    STR
.w:     call    STRCPY
.e:     xor     a
        ld      (de),a
        pop     bc
        ld      e,WHITE
        ld      a,(CLKS)                ; the running clock's row in yellow
        ld      hl,RUNSIDE
        cp      (hl)
        jr      nz,.c
        ld      e,YELLOW
.c:     ld      hl,CLKBUF
        jp      PROW

; HMS: HL seconds -> "h:mm:ss" at DE, DE after it. Clobbers AF, BC, HL.
HMS:    ld      bc,3600
        call    DIVS
        add     a,'0'
        ld      (de),a
        inc     de
        ld      a,':'
        ld      (de),a
        inc     de
        ld      bc,60
        call    DIVS
        call    TWODIG
        ld      a,':'
        ld      (de),a
        inc     de
        ld      a,l
; TWODIG: A (0-99) as two digits at DE. Clobbers AF, B, C.
TWODIG: ld      b,'0' - 1
.t1:    inc     b
        sub     10
        jr      nc,.t1
        add     a,'0' + 10
        ld      c,a
        ld      a,b
        ld      (de),a
        inc     de
        ld      a,c
        ld      (de),a
        inc     de
        ret
; DIVS: A = HL / BC, HL = HL mod BC (the quotient below 256, by subtraction). Clobbers F.
DIVS:   xor     a
.d1:    or      a
        sbc     hl,bc
        jr      c,.d2
        inc     a
        jr      .d1
.d2:    add     hl,bc
        ret

; BEEP: a tone. H = channel 1's constant (3,993,600 / 16 / H / 2 Hz), L = its length in ticks. Clobbers AF.
BEEP:   ld      a,(SOUND)
        or      a
        ret     z
        di
        ld      a,CTC_T16
        out     (CTC1),a
        ld      a,h
        out     (CTC1),a
        ld      a,l
        ld      (SNDT),a
        ld      a,SPEAKER
        ld      (SPK),a
        out     (PIO_A),a
        ei
        ret

;==============================================================================
; The keyboard: twelve scan lines of eight keys (TR pp.18-22; PB 1-2-4, 5-3). Every tick reads them all, and a key is
; queued when it is down after two ticks up, so keys may overlap as in fast typing, and a bouncing contact counts once.
; While the engine thinks only the line of SPACE and BREAK is read: either stops the search.
;==============================================================================
K_LEFT    EQU 08h
K_RIGHT   EQU 09h
K_DOWN    EQU 0Ah
K_UP      EQU 0Bh
K_DEL     EQU 0Ch
K_RET     EQU 0Dh
K_ESC     EQU 1Bh
K_PF1     EQU 81h

; the codes by line and return bit (PB fig. 1-2-8). Keys whose legends differ between the models are taken by place:
; the key right of P's neighbours ("= +" on the T100, "^" on the Pasopia) and the one right of L ("; :" and "; +")
; both mean '+'; "/ ?" means '?'. The keypad's digits and '-' are the main keys'.
KMAP:   DB      0, 0, 0, 0, 0, 0, 0, 0                          ; GRAPH SHIFT CAPS - CTRL KANA
        DB      "01234567"
        DB      "89-", K_DOWN, K_UP, 0, 0, K_RET                ; HOME, pad '.'
        DB      K_RIGHT, K_ESC, K_DEL, 0, 0, 0, 0, 0            ; TAB
        DB      0, 0, 0, K_ESC, 0, K_LEFT, 0, ' '               ; LABEL KANJI COPY BREAK INS
        DB      K_PF1, K_PF1 + 1, K_PF1 + 2, K_PF1 + 3, K_PF1 + 4, K_PF1 + 5, K_PF1 + 6, K_PF1 + 7
        DB      "104ry", 0, "+", 0
        DB      "238tu7", 0, 0
        DB      "-56fh9", 0, 0
        DB      "qwegjiop"
        DB      "asdvnkl+"
        DB      "zxcbm", 0, 0, "?"

KSCAN:  ld      a,(THINKF)
        or      a
        jr      z,.all
        ld      a,(SPK)                 ; thinking: SPACE or BREAK only
        or      21h
        out     (PIO_A),a
        push    hl
        pop     hl
        in      a,(PIO_B)
        and     88h                     ; bit 7 SPACE, 3 BREAK
        cp      88h
        ret     z
        jp      A_ABORT
.all:   ld      hl,K1
        ld      de,KMAP
        ld      b,12
        ld      c,11h                   ; block A, line 0
.l1:    ld      a,(SPK)
        or      c
        out     (PIO_A),a
        push    bc                      ; (the lines settle: 33 T-states before the read)
        push    hl
        pop     hl
        in      a,(PIO_B)
        cpl                             ; 1 = down
        ld      b,a                     ; B = now, (HL) = a tick ago, (HL + 12) = two ticks ago
        ld      c,(hl)
        ld      (hl),a
        push    de
        ld      de,12
        add     hl,de
        ld      a,(hl)
        ld      (hl),c
        sbc     hl,de                   ; (carry clear from the ADD)
        pop     de
        or      c
        cpl
        and     b                       ; newly down
        call    nz,KNEW
        pop     bc
        inc     hl
        ld      a,8
        add     a,e
        ld      e,a
        jr      nc,.l2
        inc     d
.l2:    ld      a,c                     ; the next line: its bit doubled, or line 0 of the next block
        and     0Fh
        cp      8
        jr      z,.l3
        add     a,c
        ld      c,a
        djnz    .l1
        jr      .l4
.l3:    ld      a,c
        and     70h
        add     a,a
        or      1
        ld      c,a
        djnz    .l1
.l4:
        ld      a,(RPTK)                ; the arrows and DEL repeat after 0.4 s, 13 times a second
        or      a
        ret     z
        ld      hl,(RPTP)
        ld      a,(RPTM)
        and     (hl)
        jr      nz,.r1
        ld      (RPTK),a
        ret
.r1:    ld      hl,RPTC
        inc     (hl)
        ld      a,(hl)
        cp      26
        ret     c
        ld      (hl),21
        ld      a,(RPTK)
        jp      KPUT

; KNEW: A = the keys of this line newly down, HL = its byte in K1, DE = its codes. Clobbers AF, BC.
KNEW:   push    de
        ld      bc,0801h                ; B = the bits left, C = the bit
.n1:    rrca
        jr      nc,.n2
        push    af
        ld      a,(de)
        or      a
        call    nz,.key
        pop     af
.n2:    inc     de
        rlc     c
        djnz    .n1
        pop     de
        ret
.key:   cp      'a'                     ; a letter with SHIFT: upper case
        jr      c,.k1
        cp      'z' + 1
        jr      nc,.k1
        push    af
        ld      a,(SPK)                 ; SHIFT: line 0, bit 1, read now, for the two keys may have gone down after this
        or      11h                     ; scan had passed line 0 (the next line's OUT follows in any case)
        out     (PIO_A),a
        push    hl
        pop     hl
        in      a,(PIO_B)
        and     2                       ; low = down
        jr      nz,.k0
        pop     af
        sub     20h
        jr      .k1
.k0:    pop     af
.k1:    cp      K_DEL + 1               ; the arrows and DEL: to be repeated while this bit stays down
        jr      nc,KPUT
        ld      (RPTK),a
        ld      (RPTP),hl
        push    af
        ld      a,c
        ld      (RPTM),a
        xor     a
        ld      (RPTC),a
        pop     af
; KPUT: A = a key into the queue (lost when fifteen wait). Clobbers AF.
KPUT:   push    hl
        push    de
        ld      e,a
        ld      a,(KQT)
        ld      d,a
        inc     a
        and     0Fh
        ld      hl,KQH
        cp      (hl)
        jr      z,.q1
        ld      (KQT),a
        ld      hl,KQ
        ld      a,d
        call    ADDA
        ld      (hl),e
.q1:    pop     de
        pop     hl
        ret

; KEYQ: NZ and A = a queued key, or Z. Clobbers AF, HL.
KEYQ:   ld      a,(KQH)
        ld      hl,KQT
        cp      (hl)
        ret     z
        push    af
        ld      hl,KQ
        call    ADDA
        pop     af
        inc     a
        and     0Fh
        ld      (KQH),a
        ld      a,(hl)
        or      a                       ; (no key is 0)
        ret
; GETKEY: A = the next key, waited for. Clobbers AF, HL.
GETKEY: call    KEYQ
        ret     nz
        halt
        jr      GETKEY
; KFLUSH: the queue emptied. Clobbers AF.
KFLUSH: ld      a,(KQT)
        ld      (KQH),a
        ret
; WAITT: B ticks. Clobbers B.
WAITT:  halt
        djnz    WAITT
        ret
; ADDA: HL += A. Clobbers AF.
ADDA:   add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

        INCLUDE "video.asm"
        INCLUDE "board.asm"
        INCLUDE "game.asm"
        INCLUDE "level.asm"
        INCLUDE "pages.asm"
        INCLUDE "disk.asm"
        INCLUDE "gen/pieces.inc"
        INCLUDE "vars.asm"
