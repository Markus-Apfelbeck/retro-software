;==============================================================================
; main.asm - CalcSim Chess for the Jupiter Ace (48K pack), the program around the Xaver engine
;
; The engine is the ZX Spectrum 48K's, Xaver V with its network of 16 sums, address for address (../../../xaver/engine, MACH 1); only its hash keys
; are made by its own generator instead of being read from the Spectrum's ROM (KTRAM). The rules of play around it, levels, record, commands and
; set-up are the Spectrum program's (game.asm, taken from ../../../zx/calcsim-chess-zx/src/game.asm); the screen (screen.asm), the start from Forth, the
; interrupt, the keyboard and the way back are the Ace's.
;
; The pack is 4000h-FFFFh, never waits, and Forth keeps nothing there but its return stack, at the very top:
;   4000h-4BFFh  the start and what the Ace needs besides (this file, screen.asm, the shapes and letters)
;   4C00h-4CFFh  the other half of the top page: while the game runs, what Forth had at FF00h; while Forth runs, what the engine had there
;   4D00h-4D9Fh  words that travel in the page before it; 4DA0h-4DFFh the set-up a game began from
;   4E00h-4E4Dh  the program's stack
;   4E4Eh        the interrupt's jump; behind it Forth's lowest rows of the screen
;   4F00h-5000h  the vector table, 257 bytes 4Eh
;   5020h-57FFh  the game record and the variables, as on the Spectrum
;   5800h-5AFFh  the hash keys (the Spectrum's colours)
;   5B00h-61FFh  the table of positions; 6200h-68FFh weights
;   6900h-7DFFh  the program: game.asm, the words
;   7E00h-FFFFh  the engine, as on the Spectrum
;
; What the program asks of the machine: CALL jumps here with HL = 4000h, JP (IY) goes back; IX, IY and SP are Forth's, interrupts on
; in mode 1 with I = 0. Nothing of the ROM is in this file; Quit reads the letters' shapes from it to put them back.
;
; Copyright 2026 Markus Apfelbeck. MIT License. The engine descends from Peter Jennings' MicroChess (1976; NOTICE).
;==============================================================================
        DEVICE  NOSLOT64K
        INCLUDE "gen/engine.inc"        ; API_TAB, TIMER, EPCN, ONCE, ONCEE (from the engine's symbols)
        INCLUDE "gen/version.inc"
        DEFINE  CAPK 21                 ; ticks a move costs beside its search (the Spectrum's)

A_INIT    EQU API_TAB + 00h             ; the engine's jump table (xaver/engine/src/core.asm)
A_NEW     EQU API_TAB + 03h
A_SETFEN  EQU API_TAB + 06h
A_LEGAL   EQU API_TAB + 09h
A_PLAY    EQU API_TAB + 0Ch
A_TAKEBK  EQU API_TAB + 0Fh
A_THINK   EQU API_TAB + 12h
A_STATE   EQU API_TAB + 15h
A_ABORT   EQU API_TAB + 1Bh
A_SETCB   EQU API_TAB + 1Eh
A_BOARD   EQU API_TAB + 24h
        ASSERT  API_TAB = 8100h

R_BEST    EQU 0                 ; the result block: from, to, flag (0x88)
R_SCORE   EQU 3
R_DEPTH   EQU 5
R_KIND    EQU 6
R_NODES   EQU 7
R_TICKS   EQU 11
R_PVN     EQU 13
R_PV      EQU 14
ST_CHECK  EQU 01h               ; ENG_STATE's bits
ST_MATE   EQU 02h
ST_STALE  EQU 04h
ST_FIFTY  EQU 08h
ST_REP3   EQU 10h
ST_INSUF  EQU 20h
E_MATE    EQU 1                 ; OVER
E_STALE   EQU 2
E_REP     EQU 3
E_FIFTY   EQU 4
E_INSUF   EQU 5
E_TIME    EQU 6
E_LIMIT   EQU 7
FPS       EQU 50                ; the level's seconds; the machine has 50.08 pictures a second
MAXPL     EQU 400               ; plies in the record (the engine's MAXNP)

SCREEN    EQU 2400h             ; the picture's side of screen and characters: the processor waits, no dots
CHARS     EQU 2C00h
RAMTOP    EQU 3C18h             ; 15384: 0 with a full pack
FORTHTOP  EQU 0FF00h            ; Forth's return stack lies in this page
KEEP      EQU 4C00h
STKTOP    EQU 4E4Eh
IMJP      EQU 4E4Eh
FROWS     EQU 4E51h             ; Forth's lowest rows of the screen
IMTAB     EQU 4F00h
TEXT2     EQU 4D00h
STFEN     EQU 4DA0h             ; the FEN the game began from; 0 first: the first position
SPARE     EQU 3C3Bh             ; 15419: the first address behind Forth's data stack, which lies behind its newest word
ROOM      EQU 16320             ; it must end here at most
GOAT      EQU 7DFDh             ; 32253: the word GO calls this place (src/word.orders)
SUMV      EQU GOAT - 2          ; the sum of 4000h-7DFAh when Forth took over
LEN2      EQU 0C000h - 6200h
LEN3      EQU 0F900h - 0C700h
PACKED2   EQU 4D00h
PACKED3   EQU PACKED2 + LEN2

;------------------------------------------------------------------------------
; the variables, where the Spectrum program has them (the engine reads the record at 5020h)
;------------------------------------------------------------------------------
        ORG     5620h
BSS:
UBUF:     DS 102                ; ENG_BOARD's copy: 64 squares (a1 = 0), PLIST, STM, castling, e.p., HMC, score
UBRD      EQU UBUF
USTM      EQU UBUF + 96
KQ:       DS 8                  ; the key queue (IRQ writes KQT, the main loop KQH)
KQH:      DS 1
KQT:      DS 1
KDOWN:    DS 1                  ; the last key taken: its bit in its half-row (0 none yet),
KHELD:    DS 1                  ;   the pictures it has been held (auto-repeat), and
KLAST:    DS 1                  ;   its code
FRAMES:   DS 1                  ; picture count (the spinner, the blinking king)
THINKF:   DS 1                  ; 1 while ENG_THINK runs (SPACE aborts it)
CLKON:    DS 1                  ; 1 = the clocks run (C stops and starts them)
RUNSIDE:  DS 1                  ; whose clock runs: 0 white, 8 black, 0FFh none
CLKW:     DS 2                  ; seconds: elapsed, or left in a countdown control
CLKB:     DS 2
FRW:      DS 1                  ; pictures into the current second
FRB:      DS 1
CLKVIS:   DS 1                  ; 1: the game screen shows (the IRQ may draw the clocks)
FLAGF:    DS 1                  ; 0FFh, or the side (0, 8) whose time ran out
COUNTD:   DS 1                  ; 1: the clocks count down (40/x, G/x)
LEVEL:    DS 1                  ; index into LEVTAB
ENGSIDE:  DS 1                  ; the engine's colour (0 white, 8 black)
TWOPL:    DS 1                  ; 1: two players, the engine off
FLIP:     DS 1                  ; 1: Black at the bottom
OVER:     DS 1                  ; 0 playing; else the end (E_*)
STARTST:  DS 1                  ; the side to move at the record's start (0, 8)
NPL:      DS 2                  ; plies played since the start
NMAX:     DS 2                  ; plies the record holds (R replays up to here)
LASTFR:   DS 1                  ; the last move's squares (0-63; 0FFh none)
LASTTO:   DS 1
SELSQ:    DS 1                  ; the square taken by ENTER (0FFh none)
CURSQ:    DS 1                  ; the cursor's square (0-63), 0FFh hidden
CHKSQ:    DS 1                  ; the king in check (0-63; 0FFh none)
HIDESQ:   DS 1                  ; the king while he blinks: his square shown empty (0FFh none)
DSQ:      DS 1
DCELL:    DS 2
NUMLZ:    DS 1
MVF:      DS 1                  ; PLAYMV's from and to (0x88)
MVT:      DS 1
MVP:      DS 1
MVI:      DS 1
MVPC:     DS 1
MVCAP:    DS 1
MVREC:    DS 2
MVSTATE:  DS 1
REPLAY:   DS 1
EDSTM:    DS 1
EDTMP:    DS 1
LINELEN:  DS 1
RESB:     DS R_PV + 6
AVT:      DS 2                  ; the AVG level's A (ticks)
        ASSERT  $ <= 5700h
        ORG     5720h
BANK:     DS 2                  ; the average manager: the time saved (ticks, signed)
ASLK:     DS 2                  ;   the slack (signed)
STATE:    DS 2                  ;   and the state of the game (JUDGE)
INLEN:    DS 1
INBUF:    DS 12                 ; the typed line
EDITF:    DS 1                  ; 1 in the set-up mode (E)
HINTMV:   DS 2                  ; the hint (from, to 0x88; from 0FFh none)
MSGBUF:   DS 33                 ; a line being composed
CLKBUF:   DS 16                 ; the clock line (IRQ)
FENBUF:   DS 96
ENAME:    DS 2                  ; the engine's name string (in the engine)
KROWS:    DS 8                  ; the half-rows as the last picture read them (1 = down), SHIFT's first
KROW:     DS 2                  ; where the last key taken is in KROWS
BRK:      DS 1                  ; what stops the search: SPACE, or q or n with ENTER; 0 nothing
TLEN:     DS 1                  ; characters typed since the search began, or since ENTER
TCH:      DS 1                  ; the first of them
PEND:     DS 1                  ; a key that waits for its shift; 0 none
PCNT:     DS 1                  ; so many pictures more
BSSEND:
        ASSERT  BSSEND <= HIDB          ; from there to 57FFh the engine has code of its own (xnet48.asm, "hidden rows"), and at 55C0h-55FFh
        ASSERT  MREC + 256 * (MAXPL / RECPP) + 3 * (MAXPL % RECPP) <= HIDA
MREC      EQU 5020h             ; the game record: 74 plies of 3 bytes in each of the pages 50h-55h (RECAD)
RECPP     EQU 74

        ORG     FROWS
SVROWS:   DS 128                ; Forth's four lowest lines, its input among them
        ASSERT  $ <= IMTAB

;==============================================================================
; 4000h: the start from Forth
;==============================================================================
        ORG     4000h
        jp      START
READY:  DB      0                       ; 1: the engine is set up and a game stands; START goes on with it
WHY:    DB      0                       ; why START refused: 1 no 48K, 2 a pack that answers twice, 3 Forth's stack too deep
MOVED:  DB      0                       ; 1: the tape's block lies where it belongs
SVSP:   DW      0                       ; Forth's
SVIX:   DW      0
SVIY:   DW      0
; shapes, not code, stand first: words of Forth that grow beyond 3FFFh meet them before anything that runs, and ENTRY lies far above
        INCLUDE "gen/tiles.inc"

START:  di                              ; the ROM's interrupt would write typed keys into the picture
START1: ld      (SVSP),sp
        ld      (SVIX),ix
        ld      (SVIY),iy
        ld      hl,(RAMTOP)             ; the Ace's own word on its memory
        ld      a,h
        or      l
        ld      a,1
        jp      nz,REFUSE
        call    PACK                    ; and each 16K answers for itself alone
        ld      a,2
        jp      nz,REFUSE
        ld      a,(SVSP + 1)            ; Forth's return stack within the top page
        inc     a
        ld      a,3
        jp      nz,REFUSE
; The tape brings one block, 4000h-DCFFh, without the empty ranges between: BLOAD wants a name for every file, and one is enough to type. What belongs
; at C700h-F8FFh lies at its end, what belongs at 6200h-BFFFh before it (tools/lay.py). Each goes up, its last byte first; nothing uses a stack meanwhile
        ld      hl,MOVED
        ld      a,(hl)
        or      a
        jr      nz,.stands
        inc     (hl)
        ld      hl,ENTRY                ; from now on 16384 CALL asks first whether all stands as it was left (game.asm; ENTRY goes on at START1)
        ld      (4001h),hl
        ld      hl,PACKED3 + LEN3 - 1
        ld      de,0F8FFh
        ld      bc,LEN3
        lddr
        ld      hl,PACKED2 + LEN2 - 1
        ld      de,0BFFFh
        ld      bc,LEN2
        lddr
        ld      hl,KEEP
        ld      de,TEXT2
        ld      bc,STFEN - TEXT2
        ldir
.stands:
        ld      sp,STKTOP
        call    SWAPTOP                 ; Forth's page away, the engine's in
        ld      hl,SCREEN + 20 * 32
        ld      de,SVROWS
        ld      bc,128
        ldir
        ld      hl,IMTAB                ; whatever stands on the bus, the vector is 4E4Eh
        ld      de,IMTAB + 1
        ld      bc,256
        ld      (hl),HIGH IMJP
        ldir
        ld      a,0C3h
        ld      (IMJP),a
        ld      hl,IRQ
        ld      (IMJP + 1),hl
        ld      a,HIGH IMTAB
        ld      i,a
        im      2
        call    CLS
        call    SETCHARS
        ld      a,(READY)
        or      a
        jr      nz,.again
        ld      hl,BSS                  ; the first start: the variables zeroed, then the engine
        ld      de,BSS + 1
        ld      bc,BSSEND - BSS - 1
        ld      (hl),0
        ldir
        call    TITLEP                  ; the title page while the engine starts
        ld      a,FPS
        ld      b,2                     ; keep page 2: no segment (MACH 1)
        call    A_INIT
        di
        ld      (ENAME),hl
        ld      hl,CBTHINK
        call    A_SETCB
        ld      a,0FFh
        ld      (RUNSIDE),a
        ld      (FLAGF),a
        ld      (HIDESQ),a
        ld      a,1
        ld      (CLKON),a
        ei
        call    TITLEN                  ; the engine's name on it, then a key
        ld      a,1
        ld      (READY),a
        call    NEWGAME
        jp      MAINLP
.again: ld      hl,KROWS                ; back from Forth: the game stands as it was left. A key that is down is no new one
        ld      b,8
.held:  ld      (hl),1Fh
        inc     hl
        djnz    .held
        call    KFLUSH                  ; (interrupts on)
        call    REDRAW
        jp      MAINLP

REFUSE: ld      (WHY),a                 ; nothing has been changed
        ld      hl,T_NO48
        jp      SAY

; Q: back to Forth. The letters as the ROM has them, its lines at the bottom, its page at the top, its registers
CMD_Q:  halt                            ; first all keys up, or Forth would read the ENTER of this command
        ld      hl,KROWS
        ld      b,8
        xor     a
.keys:  or      (hl)
        inc     hl
        djnz    .keys
        jr      nz,CMD_Q
        di
        call    CLS
        call    ROMCHARS
        ld      hl,SVROWS
        ld      de,SCREEN + 20 * 32
        ld      bc,128
        ldir
        call    SWAPTOP                 ; (this stack is not in that page)
        call    SUM                     ; so that ENTRY knows whether Forth's words have reached into the program meanwhile
        ld      (SUMV),de
        im      1
        xor     a
        ld      i,a
        ld      ix,(SVIX)
        ld      iy,(SVIY)
        ld      sp,(SVSP)
        ei
        jp      (iy)

; the page at the top and the one at KEEP change places. Clobbers AF, BC, DE, HL
SWAPTOP:
        ld      hl,FORTHTOP
        ld      de,KEEP
.byte:  ld      a,(de)
        ld      c,(hl)
        ld      (hl),a
        ld      a,c
        ld      (de),a
        inc     e
        inc     l
        jr      nz,.byte
        ret

; Z: what is written in one 16K doesn't show up in another. The three bytes are put back. Clobbers all
PACK:   ld      hl,WHY
        ld      de,WHY + 4000h
        ld      bc,WHY + 8000h
        ld      a,(de)
        push    af
        ld      a,(bc)
        push    af
        ld      (hl),5Ah
        ld      a,0A5h
        ld      (de),a
        ld      a,3Ch
        ld      (bc),a
        ld      a,(hl)
        cp      5Ah
        jr      nz,.end
        ld      a,(de)
        cp      0A5h
        jr      nz,.end
        ld      a,(bc)
        cp      3Ch
.end:   ld      (hl),0
        jr      z,.good
        ld      (hl),1
.good:  pop     af
        ld      (bc),a
        pop     af
        ld      (de),a
        ld      a,(hl)
        ld      (hl),0
        or      a
        ret

;==============================================================================
; IRQ - 50 times a second, on whatever stack is in use, the engine's during ENG_THINK (its contract allows 256 bytes there). Uses AF, BC, DE, HL only.
; The line stays low for 1,664 T, eight picture lines, and it is outside the picture then. A routine that allowed interrupts sooner would be called
; again: so the shortest way through this one lasts longer (build/orders2.txt measures it).
;==============================================================================
IRQ:    push    af
        push    bc
        push    de
        push    hl
        ld      hl,TIMER                ; the engine's clock
        inc     (hl)
        jr      nz,.i1
        inc     hl
        inc     (hl)
.i1:    ld      hl,FRAMES
        inc     (hl)
        call    CLKTICK
        call    KPTICK
        call    KSCAN
        ld      a,(THINKF)
        or      a
        call    nz,THTICK
        ld      b,IRQW
.wait:  djnz    .wait
        pop     hl
        pop     de
        pop     bc
        pop     af
IRQEI:  ei
        ret
IRQW    EQU 52

; SPIN: the thinking indicator, a bar that turns every eight pictures
SPIN:   ld      a,(FRAMES)
        ld      c,a
        and     7
        ret     nz
        ld      a,c
        rrca
        rrca
        rrca
        and     3
        ld      hl,SPINCH
        call    ADDA
        ld      a,(hl)
        ld      (SCREEN + (STATROW + 1) * 32 + 31),a
        ret
SPINCH: DB      "I/-", 5Ch

; CLKTICK: the running clock advances one picture; at a whole second it is drawn
CLKTICK:
        ld      a,(CLKON)
        or      a
        ret     z
        ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(RUNSIDE)
        cp      0FFh
        ret     z
        ld      hl,FRW
        ld      de,CLKW
        or      a
        jr      z,.t1
        ld      hl,FRB
        ld      de,CLKB
.t1:    inc     (hl)
        ld      a,(hl)
        cp      FPS
        ret     c
        ld      (hl),0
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
        jr      nz,.draw
.flag:  ld      a,(FLAGF)               ; the flag falls (once)
        cp      0FFh
        jr      nz,.draw
        ld      a,(RUNSIDE)
        ld      (FLAGF),a
        ld      a,(THINKF)
        or      a
        call    nz,A_ABORT              ; the engine's own flag: it stops at once
        jr      .draw
.up:    inc     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
.draw:  ld      a,(CLKVIS)              ; drawn only on the game's screen
        or      a
        ret     z
        jp      DRAWCLKS

;==============================================================================
; The keyboard. KSCAN reads the eight half-rows every picture and queues a key when its own contact closes: a key that stays down while a shift or
; another key goes up is not taken again. A key that SHIFT or SYMBOL SHIFT changes waits two pictures for a shift that comes a hair later (KEYNEW). The cursor keys and DELETE repeat after half a second, ten times a second. The codes: the ASCII character
; (lower case; with SHIFT upper case), 0Dh ENTER, 20h SPACE, 08h-0Bh the cursor keys (SHIFT 5-8: left, up, down, right), 0Ch DELETE (SHIFT 0), '?'
; (SYMBOL SHIFT C). While the engine thinks SPACE stops it, and q or n with ENTER do so, too (THKEY). Reading the port moves the speaker once; nothing here pushes it back.
;==============================================================================
K_LEFT    EQU 08h
K_RIGHT   EQU 09h
K_DOWN    EQU 0Ah
K_UP      EQU 0Bh
K_DEL     EQU 0Ch
K_ENTER   EQU 0Dh

; the matrix: half-row by half-row (ports FEFEh .. 7FFEh), bits 0-4. SYMBOL SHIFT lies beside SHIFT, unlike the Spectrum's
KMAP:   DB      0, 1, "zxc"             ; FEFE: SHIFT, SYMBOL SHIFT, Z, X, C
        DB      "asdfg"
        DB      "qwert"
        DB      "12345"
        DB      "09876"
        DB      "poiuy"
        DB      0Dh, "lkjh"             ; BFFE: ENTER, L, K, J, H
        DB      " mnbv"                 ; 7FFE: SPACE, M, N, B, V
KSCAN:  ld      hl,KROWS
        ld      de,KMAP
        ld      bc,0FEFEh
.row:   in      a,(c)
        cpl
        and     1Fh
        cp      (hl)
        jr      z,.next                 ; as a picture ago
        push    bc
        push    de
        ld      c,a
        xor     (hl)
        ld      (hl),c
        and     c
        ld      c,a                     ; the keys newly down
        ld      b,1                     ; the key's bit
.key:   srl     c
        jr      nc,.up
        ld      a,(de)
        cp      2
        jr      c,.up                   ; a shift by itself is no key
        push    hl
        push    bc
        ld      (KROW),hl
        ld      hl,KDOWN
        ld      (hl),b
        inc     hl
        ld      (hl),0                  ; KHELD
        inc     hl
        ld      (hl),a                  ; KLAST
        call    KEYNEW                  ; (game.asm)
        pop     bc
        pop     hl
.up:    inc     de
        rlc     b
        bit     5,b
        jr      z,.key
        pop     de
        pop     bc
.next:  ld      a,5
        add     a,e
        ld      e,a
        jr      nc,.n1
        inc     d
.n1:    inc     hl
        rlc     b
        jr      c,.row

        ld      hl,(KROW)               ; the last key taken, if it is an arrow or DELETE and still down
        ld      a,(KDOWN)
        and     (hl)
        ret     z
        ld      a,(KROWS)               ; and SHIFT with it
        rra
        ret     nc
        ld      hl,KHELD
        inc     (hl)
        ld      a,(hl)
        cp      25
        ret     c
        ld      (hl),20
        ld      a,(KLAST)
        cp      K_DEL + 1
        ret     nc
; KPUT: A = a key -> the queue; in a search THKEY sees it first. Keeps DE.
KPUT:   ld      hl,THINKF
        bit     0,(hl)
        jp      nz,THKEY                ; (game.asm)
KPUTQ:  ld      b,a
        ld      a,(KQT)
        ld      c,a
        inc     a
        and     7
        ld      hl,KQH
        cp      (hl)
        ret     z                       ; full: the key is lost
        ld      (KQT),a
        ASSERT  HIGH KQ = HIGH (KQ + 7) && HIGH KQ = HIGH KQH
        ld      a,c
        add     a,LOW KQ
        ld      l,a
        ld      (hl),b
        ret
; GETKEY: A = the next key (waits). Clobbers AF, HL.
GETKEY: call    KEYQ
        ret     nz
        halt
        jr      GETKEY
; KEYQ: NZ and A = a queued key, or Z (none). Clobbers AF, HL.
KEYQ:   ld      a,(KQH)
        ld      hl,KQT
        cp      (hl)
        ret     z
        ld      l,a
        inc     a
        and     7
        ld      (KQH),a
        ld      a,l
        ld      hl,KQ
        call    ADDA
        ld      a,(hl)
        or      a                       ; (no key is 0)
        ret
; KFLUSH: the queue emptied
KFLUSH: di
        ld      a,(KQT)
        ld      (KQH),a
        xor     a
        ld      (PEND),a
        ei
        ret

        INCLUDE "screen.asm"
LOWEND:
        DISPLAY "4000h: ", /D, LOWEND - 4000h, " bytes, ", /D, KEEP - LOWEND, " to spare"
        ASSERT  LOWEND <= KEEP
        ORG     KEEP                    ; what is needed at TEXT2 travels here: the engine's top page is empty before A_INIT
        DISP    TEXT2
        INCLUDE "text2.asm"
        ASSERT  $ <= STFEN
        DISPLAY "4D00h: ", /D, $ - TEXT2, " bytes, ", /D, STFEN - $, " to spare"
        ENT
        SAVEBIN "../build/low.bin", 4000h, 4D00h - 4000h

        ORG     6900h
        INCLUDE "game.asm"
        INCLUDE "fen.asm"
        INCLUDE "text.asm"
        INCLUDE "gen/letters.inc"
PROGEND:
        DISPLAY "6900h: ", /D, PROGEND - 6900h, " bytes, ", /D, SUMV - PROGEND, " to spare"
        ASSERT  PROGEND <= SUMV
        ORG     GOAT
        jp      ENTRY
        SAVEBIN "../build/program.bin", 6900h, 7E00h - 6900h
