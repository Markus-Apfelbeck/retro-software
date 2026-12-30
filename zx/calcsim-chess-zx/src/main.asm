;==============================================================================
; main.asm - CalcSim Chess ZX Spectrum, the program around the Xaver engine
;
; What this is. A chess program for the Sinclair ZX Spectrum 48K (and any 128K
; in its 48K memory map), built on the Xaver engine of CalcSim Chess MSX: the
; engine is ../../../xaver/engine, assembled for this machine (core.asm MACH 1:
; the MSX engine moved up by 8000h, node for node the MSX engine with the same
; table). This file is only the platform layer: the screen, the
; keyboard, the 50 Hz clock, the game record and the commands. The engine is
; reached only through its jump table (API_TAB, 8100h); no engine cell is read.
;
; Memory map (since 2026.2; the uncontended 32 KB is the engine's, the program lives in the contended RAM, where the
; ULA's screen fetches slow it, which it can afford):
;   4000h-4FFFh  the screen's rows 0-15; row 16 is the bytes 00h-1Fh of the pages 50h-57h
;   5020h-55FFh  the game record (rows 17-23, never shown: their colours are blue on blue), 74 plies a page
;   5620h-57FFh  the program's variables (rows 17-23 too, the bytes 20h-FFh of the pages 56h and 57h)
;   5B00h-68FFh  the engine's transposition table (ZXTT); with the network (NET48) the table ends at 61FFh, and weights follow
;   6900h-7FAFh  the program: code, text, the piece bitmaps (to 7EFFh in 2026.2)
;   7FB0h-7FFFh  the program's stack (ENG_THINK moves to the engine's own)
;   8000h-80FFh  the IM 2 vector table: 256 bytes of C3h; 8100h is the jump
;                table's first JP (C3h), so every vector is C3C3h, ZXIM2
;   8100h-BFFFh  the engine (16,128 bytes, its file); its free bytes ZXGAP .. ZXGAPE hold the cold block
;                (textcold.asm: the title and key pages, the set-up's FEN writer), loaded after it
;   C000h-FFFFh  the engine's RAM; ZXIM2 (C3C3h) holds the program's JP IRQ
; (2026.1: variables 5B00h-5FFFh, the program and its record 6000h-7EFFh, no table, the whole screen.)
;
; The keys are Quirkafleeg ZX 48K's (Anders Strange, 2026), by the owner's
; decision of 19 Dec 2026, taken from its author's page and from its own
; screen as a black box: a move is typed as from and to square and ENTER, a
; command is one letter and ENTER (README, "Keys").
;
; Copyright 2026 Markus Apfelbeck. MIT License (LICENSE). The engine descends
; from Peter Jennings' MicroChess (1976; NOTICE).
;==============================================================================

        DEVICE  ZXSPECTRUM48
        IFNDEF  MODEL128                ; build.sh -DMODEL128=1: the 128K tape (its own memory map, below)
        DEFINE  MODEL128 0
        ENDIF
        IFNDEF  STCLK                   ; build.sh -DSTCLK=1: the average-time manager knows a decided game (game.asm JUDGE)
        DEFINE  STCLK 0
        ENDIF
        IFNDEF STQ                      ; the part of the average, in percent, that a move of a decided game takes: 25 or 100
        DEFINE STQ 25
        ENDIF
        IF STCLK                        ; and the bytes for it: a jump in reach is a JR, the pictures have no gap (game.asm)
        DEFINE  JNEAR jr
        ELSE
        DEFINE  JNEAR jp
        ENDIF
        IFNDEF  NET3                    ; -DNET3=1 (with MODEL128): an engine whose network fills three RAM banks and whose mates count 20,000; 0: 2026.6
        DEFINE  NET3 0
        ENDIF
        IFNDEF  NET48                   ; build.sh -DNET48=1: the 48K tape on the engine with a network (zx48n; below, at COLDORG)
        DEFINE  NET48 0
        ENDIF
        IF MODEL128
        INCLUDE "gen/engine128.inc"     ; API_TAB, ZXIM2, ZXIM2J, ZXRAM, BANKSH, ENGSTK, ENGEND (from the engine's zx128ive.sym)
        ELSEIF NET48
        INCLUDE "gen/engine48n.inc"     ; the same names from zx48n.sym, and OVLFREE, OVLLIM, TEXTTO, TEXTLIM (the rooms for the cold text)
        ELSE
        INCLUDE "gen/engine.inc"        ; API_TAB, ZXIM2, ENGEND (from the engine's zx48iv.sym)
        ENDIF
        INCLUDE "gen/version.inc"       ; VERSION (the release name)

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
        IF MODEL128
        ASSERT  API_TAB = 8102h, "the vector table at 8000h-80FFh assumes the engine's FEh, FEh at 8100h"
        ELSE
        ASSERT  API_TAB = 8100h, "the vector table at 8000h-80FFh assumes the engine at 8100h"
        ENDIF

; the result block (ENG_RESULT)
R_BEST    EQU 0                 ; from, to, flag (0x88)
R_SCORE   EQU 3
R_DEPTH   EQU 5
R_KIND    EQU 6
R_NODES   EQU 7
R_TICKS   EQU 11
R_PVN     EQU 13
R_PV      EQU 14

; ENG_STATE's bits
ST_CHECK  EQU 01h
ST_MATE   EQU 02h
ST_STALE  EQU 04h
ST_FIFTY  EQU 08h
ST_REP3   EQU 10h
ST_INSUF  EQU 20h

FPS       EQU 50                ; frames a second (PAL)
MAXPL     EQU 400               ; plies in the record (the engine's MAXNP)
        IF NET48
STKTOP    EQU 7E00h                ; (weights in 7E00h-80FFh)
        ELSE
STKTOP    EQU 8000h
        ENDIF
IM2TAB    EQU 8000h
ROMFONT   EQU 3C00h             ; the ROM's character set, char 32 at 3D00h

; screen layout (character rows and columns)
BRDROW    EQU 0                 ; the board: rows 0-15, columns 1-16 (squares of 2 x 2 cells), files on row 16
BRDCOL    EQU 1
PANCOL    EQU 18                ; the panel: columns 18-31 (14 characters)
LISTROW   EQU 8                 ; the move list: panel rows 8-13 (6 plies)
LISTN     EQU 6
STATROW   EQU 14                ; the status: panel rows 14-15
INROW     EQU 16                ; the typed line: panel row 16
KEYROW    EQU 7                 ; "I ENTER: keys": panel row 7, above the move list
VISROWS   EQU 17                ; rows 0-16 are shown; 17-23 are black on black and hold the variables (below)

; colours: paper x 8 + ink (+ 40h bright)
C_LIGHT   EQU 38h + 40h         ; white paper (bright), black ink
C_DARK    EQU 28h               ; cyan paper, black ink
C_LAST    EQU 30h               ; yellow paper: the last move's squares
C_CURS    EQU 20h + 40h         ; green paper (bright): the cursor
C_SEL     EQU 18h + 40h         ; magenta paper (bright): the square taken
C_CHECK   EQU 10h + 40h         ; red paper (bright): a king in check
C_TEXT    EQU 07h               ; white on black
C_TITLE   EQU 46h               ; bright yellow on black
C_LABEL   EQU 05h               ; cyan on black: the coordinates
C_MOVER   EQU 0Fh + 40h         ; bright white on blue: the clock of the side to move
C_STAT    EQU 46h               ; the status line
C_FRAME   EQU 01h               ; the border: blue
C_HIDDEN  EQU 09h               ; rows 17-23: blue ink on blue paper, the border's colour
C_STRIP   EQU 0Fh               ; the 128K's rows 17-23, the analysis strip: white on blue
C_BAR     EQU 47h               ; its evaluation bar: White's share bright white, Black's black
C_INPUT   EQU 47h               ; the input line

;------------------------------------------------------------------------------
; the variables, in the screen rows nobody sees (17-23: their attributes are black on black). A row's eight
; pixel lines lie 256 bytes apart, so rows 17-23 are the bytes 20h-FFh of the pages 50h-57h: eight pieces of
; 224 bytes. The variables take the pages 56h and 57h, the game record the pages 50h-55h (RECAD).
;------------------------------------------------------------------------------
HIDDEN    EQU 5000h                ; the bottom third's bitmap (rows 16-23); row 16 is bytes 00h-1Fh of each page
        IFNDEF KEYONE
        DEFINE KEYONE 0
        ENDIF
        IFNDEF FAST                     ; build.sh -DFAST=1 (128K, KEYONE): less time beside the search (fast.asm), and the banks as
        DEFINE FAST 0                   ; the engine's FFSTK, FVKP and FBNK want them
        ENDIF
        IFNDEF FAST48                   ; build.sh -DFAST48=1 (NET48): the same for the 48K, in few bytes: a frame of a search that has
        DEFINE FAST48 0                 ;   nothing to do but count, one digit a second, only the squares that have changed
        ENDIF
        IF MODEL128
        ORG     5B00h                   ; the 128K: 5B00h-5FFFh, BASIC's until START takes the machine over
        ELSE
        ORG     5620h
        ENDIF
BSS:
UBUF:     DS 102                ; ENG_BOARD's copy: 64 squares (a1 = 0), PLIST, STM, castling, e.p., HMC, score
UBRD      EQU UBUF
USTM      EQU UBUF + 96
KQ:       DS 8                  ; the key queue (IRQ writes KQT, the main loop KQH)
KQH:      DS 1
KQT:      DS 1
KDOWN:    DS 1                  ; the last key taken: its bit in its half-row (0 none yet),
KHELD:    DS 1                  ;   the frames it has been held (auto-repeat), and
KLAST:    DS 1                  ;   its code
FRAMES:   DS 1                  ; frame count (the spinner)
        IF FAST48
FRP:      DS 2                  ; the running side's FRW or FRB, or FRDUM: what a short interrupt counts
        ELSE
TIMERP:   DS 2                  ; the engine's tick counter (ENG_TIMER)
        ENDIF
THINKF:   DS 1                  ; 1 while ENG_THINK runs (SPACE aborts it)
CLKON:    DS 1                  ; 1 = the clocks run (C stops and starts them)
RUNSIDE:  DS 1                  ; whose clock runs: 0 white, 8 black, 0FFh none
CLKW:     DS 2                  ; seconds: elapsed, or left in a countdown control
CLKB:     DS 2
FRW:      DS 1                  ; frames into the current second
FRB:      DS 1
CLKVIS:   DS 1                  ; 1: the game screen shows (the IRQ may draw the clocks)
FLAGF:    DS 1                  ; 0FFh, or the side (0, 8) whose time ran out
COUNTD:   DS 1                  ; 1: the clocks count down (40/x, G/x)
LEVEL:    DS 1                  ; index into LEVTAB
ENGSIDE:  DS 1                  ; the engine's colour (0 white, 8 black)
TWOPL:    DS 1                  ; 1: two players, the engine off
FLIP:     DS 1                  ; 1: Black at the bottom
OVER:     DS 1                  ; 0 playing; else the end (E_* below)
STARTST:  DS 1                  ; the side to move at the record's start (0, 8)
NPL:      DS 2                  ; plies played since the start
NMAX:     DS 2                  ; plies the record holds (R replays up to here)
LASTFR:   DS 1                  ; the last move's squares (0-63; 0FFh none)
LASTTO:   DS 1
CURSQ:    DS 1                  ; the cursor's square (0-63), 0FFh hidden
SELSQ:    DS 1                  ; the square taken by ENTER (0FFh none)
CHKSQ:    DS 1                  ; the king in check (0-63; 0FFh none)
; game.asm's working cells (in the program's image until 2026.3)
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
EMPTY:    DS 32
BSS1END:
        IF !MODEL128
        ASSERT  BSS1END <= 5700h, "the variables outgrow their first hidden piece"
        ORG     5720h
        ENDIF
BSS2:
BANK:     DS 2                  ; the average manager: the time saved (ticks, signed)
ASLK:     DS 2                  ;   and the slack (signed)
        IF STCLK
STATE:    DS 2                  ;   and the state of the game (JUDGE; one byte)
        ENDIF
INLEN:    DS 1
INBUF:    DS 12                 ; the typed line
EDITF:    DS 1                  ; 1 in the set-up mode (E)
HINTMV:   DS 2                  ; the hint (from, to 0x88; from 0FFh none)
ENGMV:    DS 3                  ; the engine's last move, kept for the hint's check
MSGBUF:   DS 33                 ; a status message being composed
CLKBUF:   DS 16                 ; the clock line (IRQ)
NUMBUF:   DS 8
FENBUF:   DS 96
ENAME:    DS 2                  ; the engine's name string (in the engine)
        IF KEYONE
KANY:     DS 1                  ; not 0: a key was down a frame ago (KROWS follows it)
        ENDIF
KROWS:    DS 8                  ; the half-rows as the last frame read them (1 = down), CAPS SHIFT's first
KROW:     DS 2                  ; where the last key taken is in KROWS
        IF MODEL128
RECBUF:   DS 3                  ; RECAD's copy of one ply of the record (the record itself is in bank 7)
SNDV:     DS 1                  ; the AY tone's volume, 0-15 (the IRQ takes one off a frame)
T32:      DS 4                  ; NUM32's dividend
STBUF:    DS 34                 ; a strip line being composed
STLAST:   DS 2                  ; the search's ticks at the strip's last drawing (STRIPCB)
        ENDIF
        IF FAST
FRP:      DS 2                  ; the running side's FRW or FRB, or FRDUM: what a short interrupt counts
FRDUM:    DS 1
SHOWN:    DS 64                 ; what stands on each square's place: the colour x 2 + the piece; 0: not known
COORDS:   DS 1                  ; 1: the coordinates stand
        ENDIF
BSSEND:
        IF MODEL128
        ASSERT  BSSEND <= PROGORG, "the variables reach the program"
PROGORG   EQU 6000h             ; the program, to the engine's cells in bank 5 (ZX2BLK = TIMER, 7AF0h)
PROGLIM   EQU TIMER
REC7      EQU 0C000h            ; the game record: 3 bytes a ply from C000h in bank 7 (RECAD, RECPUT)
RECBANK   EQU ZXRAM + 7 - 3 * FAST ; 7FFDh's value with the record's bank, 7 (FAST: 4), at C000h; the value cache is there too
        ELSE
        ASSERT  BSSEND <= 5800h, "the variables outgrow their second hidden piece"
        IF FAST48
SHOWN     EQU 5580h             ; what stands on each square's place: the colour x 2 + the piece; 0: not known. Behind the record, a page before
COORDS    EQU SHOWN - 1         ;   UBRD's and 60h further (DRAWSQ); 40h: the coordinates stand
        ASSERT  UBRD = SHOWN + 0A0h && LOW SHOWN = 80h && LOW COORDS + 65 < 256
        ASSERT  5520h + 3 * (MAXPL - 5 * 74) <= COORDS, "the record reaches SHOWN"
        ENDIF
TTAREA    EQU 5B00h             ; 5B00h-68FFh: the engine's transposition table (ZXTT; the engine owns it)
PROGORG   EQU 6900h
PROGLIM   EQU STKTOP - 50h             ; the program's stack above: 80 bytes (2026.3; 256 before). Its deepest use over every
                                ;   gate run of 2026.4 is 58 bytes (SP 7FC6h, in PRCH; 20 Dec 2026); the bound from the code,
                                ;   the IRQ on top of the deepest call chain, is 62 (SP 7FC2h), 18 bytes above the program
        ENDIF

E_MATE    EQU 1
E_STALE   EQU 2
E_REP     EQU 3
E_FIFTY   EQU 4
E_INSUF   EQU 5
E_TIME    EQU 6
E_LIMIT   EQU 7

;------------------------------------------------------------------------------
; the program
;------------------------------------------------------------------------------
        ORG     PROGORG
        IF MODEL128
;------------------------------------------------------------------------------
; START (the 128K): the paging tested, the network loaded, the variables and the strip cleared, the
; IM 2 entry written into every bank that can be at C000h, then the engine
; with banks 4 and 6 for its table (1 and 3 hold the network; NET3: 6 too).
;------------------------------------------------------------------------------
START:  di
        ld      sp,STKTOP
        ld      bc,1FFDh                ; a +2A/+3: ROM 3 (48 BASIC) with 7FFDh's bit 4, the disc motor off.
        ld      a,04h                   ; A 128K/+2 decodes this as 7FFDh (A15 = 0, A1 = 0): bank 4, ROM 0,
        out     (c),a                   ; until the next line
        ld      a,ZXRAM                 ; the 48 BASIC ROM (its character set), bank 0 at C000h, the normal screen
        call    BANKA
        ld      a,C_FRAME & 7
        out     (0FEh),a                ; the frame's blue border, no sound
        ld      hl,0C000h               ; paging or not: a 48K, or a 128K that the menu's "48 BASIC" has locked,
        ld      (hl),55h                ; shows one RAM at C000h whatever 7FFDh says
        ld      a,ZXRAM + 1
        call    BANKA
        ld      (hl),0AAh
        ld      a,ZXRAM
        call    BANKA
        ld      a,(hl)
        cp      55h
        jr      z,.paged
        call    CLSRAW                  ; no paging: say so and stop
        ld      bc,0700h
        ld      hl,T_NO128A
        ld      e,C_TEXT
        call    PRATA
        ld      bc,0800h
        ld      hl,T_NO128B
        call    PRATA
        ld      bc,0900h
        ld      hl,T_NO128C
        call    PRATA
        halt                            ; (interrupts off: for good)
.paged: call    NETLD                   ; the tape's last three blocks (NET3: four)
        xor     a
        ld      hl,BSS                  ; the variables zeroed (5B00h-5FFFh)
        ld      de,BSS + 1
        ld      bc,PROGORG - BSS - 1
        ld      (hl),a
        ldir
        IF FAST
        ld      hl,REC7                 ; fast.asm to its place: the last block loaded, its bank still in
        ld      de,FASTORG
        ld      bc,FASTEND - FASTORG
        ldir
        ENDIF
        ld      hl,HIDDEN               ; the bottom third's bitmap zeroed: row 16 and the strip
        ld      de,HIDDEN + 1
        ld      bc,800h - 1
        ld      (hl),a
        ldir
        ld      hl,IM2TAB               ; the vector table: 256 x FEh (with 8100h's FEh: always FEFEh)
        ld      de,IM2TAB + 1
        ld      bc,255
        ld      (hl),0FEh
        ldir
        ld      hl,VBANKS               ; at FEFEh a JR to FE80h, there a JP IRQ, in every bank that is ever at
.v1:    ld      a,(hl)                  ; C000h with interrupts on: 0 (the engine's RAM), 4, 6 (the table), 1, 3
        or      a                       ; (the network; NET3: 6 too), 7 (the game record)
        jr      z,.v2
        call    BANKA
        ld      a,18h                   ; JR
        ld      (ZXIM2),a
        ld      a,ZXIM2J - (ZXIM2 + 2)
        ld      (ZXIM2 + 1),a
        ld      a,0C3h                  ; JP IRQ
        ld      (ZXIM2J),a
        ld      de,IRQ
        ld      (ZXIM2J + 1),de
        inc     hl
        jr      .v1
.v2:    ld      a,ZXRAM
        call    BANKA
        ld      a,7                     ; the AY: tone A only (the I/O ports left as inputs), silent
        ld      e,3Eh
        call    AYW
        ld      a,8
        ld      e,0
        call    AYW
        call    A_TIMER                 ; the engine's tick counter (ZX2BLK, bank 5); the IRQ may run from here
        ld      (TIMERP),hl
        ld      a,IM2TAB >> 8
        ld      i,a
        im      2
        call    STRIPCLR
        call    TITLEP                  ; the title page while the engine starts
        ld      a,FPS
        ld      b,4                     ; the caller's segment list: 7FFDh values (banks 4, 6, 1, 3)
        ld      c,4
        ld      hl,SEGL
        ld      d,ZXRAM                 ; the program's: bank 0
        call    A_INIT                  ; (returns with interrupts on)
        ld      (ENAME),hl
        ld      hl,CBTHINK
        call    A_SETCB
        jp      START2
        ASSERT  ZXIM2J - (ZXIM2 + 2) >= -128
SEGL:   DB      ZXRAM + 4 + 3 * FAST, ZXRAM + 6, ZXRAM + 1, ZXRAM + 3
VBANKS: DB      ZXRAM + 0, ZXRAM + 4, ZXRAM + 6, ZXRAM + 1, ZXRAM + 3, ZXRAM + 7, 0

; NETLD: the network to banks 1 and 3 (NET3: 6 too) and the value cache's code to bank 7, whose other bytes are zeroed, by the ROM's LD-BYTES [1] straight
; from the tape. The blocks have no headers; a block's flag byte is its bank, so after a tape error, or with the tape at the wrong place, the
; ROM passes over every other block, and winding back is enough. BASIC's variables must still stand: LD-BYTES returns through SA/LD-RET, which
; restores the border from BORDCR, ends with EI, and with SPACE held stops in BASIC as LOAD does.
; [1] Logan and O'Hara, The Complete Spectrum ROM Disassembly, Melbourne House, 1983, 0556h and 053Fh.
LDBYTES EQU     0556h
NETLD:  ld      a,RECBANK
        call    BANKA
        ld      hl,0C000h
        ld      de,0C001h
        ld      bc,3FFFh
        ld      (hl),l
        ldir
        call    CLSRAW                  ; (CLS calls UNSHOW, which FAST has in the tape's last block: not loaded yet)
        ld      bc,0800h
        ld      hl,T_LOADN
        ld      e,C_TEXT
        call    PRATA
        ld      hl,NETBLK
.block: ld      a,(hl)
        or      a
        ret     z
        push    hl
        add     a,ZXRAM
        call    BANKA
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ; DE = the length
        inc     hl
        ld      b,(hl)
        ld      c,0                     ; BC = the address
.again: push    bc
        push    de
        push    bc
        pop     ix
        ld      a,(BANKSH)
        sub     ZXRAM                   ; the flag byte
        scf
        call    LDBYTES
        di
        pop     de
        pop     bc
        jr      nc,.again
        pop     hl
        ld      de,4
        add     hl,de
        jr      .block
NETBLK: DB      1, 00h, 40h, 0C0h       ; bank, length (2), the address's high byte
        IF FAST
        DB      6, 00h, 40h, 0C0h
        DB      3, 00h, 40h, 0C0h
        DB      4, LOW B7LEN, HIGH B7LEN, 0C5h
        DB      4, LOW B7KLEN, HIGH B7KLEN, 0F8h
        DB      4, LOW (FASTEND - FASTORG), HIGH (FASTEND - FASTORG), HIGH REC7
        ELSE
        DB      3, 00h, 40h, 0C0h
        IF NET3
        DB      6, 00h, 40h, 0C0h
        ENDIF
        DB      7, LOW B7LEN, HIGH B7LEN, 0C5h
        ENDIF
        DB      0

; BANKA: A = 7FFDh's value (ZXRAM + bank), BANKSH first (the IRQ's ABORTX restores the bank from it). Keeps all
; but nothing: A and the flags as they were.
BANKA:  ld      (BANKSH),a
        out     (0FDh),a                ; A on the address bus's high byte: 5xFDh, decoded as 7FFDh (A15 = 0, A1 = 0;
        ret                             ; the +2A/+3 also want A14 = 1)

; AYW: the AY's register A = E (ports FFFDh, BFFDh). Clobbers BC.
AYW:    ld      bc,0FFFDh
        out     (c),a
        ld      b,0BFh
        out     (c),e
        ret

; ABORTX: ENG_ABORT from the IRQ: its flag is in the engine's RAM (bank 0), and a table or record bank may be at
; C000h, so bank 0 goes in for the write and BANKSH's bank back after it. (A bank switch interrupted between its
; BANKSH write and its OUT gets its new bank one instruction early: the same bank.) Clobbers A.
ABORTX: ld      a,ZXRAM
        out     (0FDh),a
        call    A_ABORT
        ld      a,(BANKSH)
        out     (0FDh),a
        ret

        ELSEIF !NET48                   ; (NET48: start48n.asm)
START:  di
        ld      sp,STKTOP
        ld      bc,7FFDh                ; a 128K: the 48 BASIC ROM (its character set), RAM bank 0 at C000h,
        ld      a,10h                   ; the normal screen. A 48K decodes no port 7FFDh (A0 = 1: not the ULA)
        out     (c),a
        ld      a,C_FRAME & 7
        out     (0FEh),a                ; the frame's blue border, no sound
        xor     a
        ld      hl,HIDDEN               ; the bottom third's bitmap zeroed: the variables, the record, row 16
        ld      de,HIDDEN + 1
        ld      bc,800h - 1
        ld      (hl),a
        ldir
        ld      hl,5A00h + 32 * (VISROWS - 16)   ; rows 17-23 blue on blue, for good: with the border they frame
        ld      de,5A00h + 32 * (VISROWS - 16) + 1  ; the 17 shown rows, and their bytes (the variables) never show
        ld      bc,32 * (24 - VISROWS) - 1
        ld      (hl),C_HIDDEN
        ldir
        ld      hl,IM2TAB               ; the vector table: 256 x C3h (with 8100h's C3h: always C3C3h)
        ld      de,IM2TAB + 1
        ld      bc,255
        ld      (hl),0C3h
        ldir
        call    TITLEP                  ; the title page while the engine starts
        ld      a,FPS
        ld      b,2                     ; keep page 2: no segment (MACH 1)
        call    A_INIT                  ; about 0.8 s
        ld      (ENAME),hl
        ld      a,0C3h                  ; JP IRQ at ZXIM2
        ld      (ZXIM2),a
        ld      hl,IRQ
        ld      (ZXIM2 + 1),hl
        call    A_TIMER
        ld      (TIMERP),hl
        ld      hl,CBTHINK
        call    A_SETCB
        ld      a,IM2TAB >> 8
        ld      i,a
        im      2
        ENDIF
        IF !NET48
START2:                                 ; QSTG, the generator's stage flag, is cleared by ENG_INIT on both machines (Xaver
        ld      a,0FFh                  ; IV, xaver core.asm FQS0); 2026.2 revision 2 cleared it here, for Xaver III (#4557)
        ld      (RUNSIDE),a
        ld      (FLAGF),a
        ld      a,1
        ld      (CLKON),a
        ei
        call    TITLEN                  ; the engine's name on it, then a key
        call    NEWGAME
        jp      MAINLP
        ENDIF

;==============================================================================
; IRQ - the frame interrupt (50 Hz, IM 2 through ZXIM2)
;
; Runs on whatever stack is in use, the engine's during ENG_THINK (its contract
; allows the handler and the callback 256 bytes there; this one takes 12 plus
; the calls below, under 40). Uses AF, BC, DE, HL only: the engine's search
; keeps state in IX, IY and the alternate registers. Every drawing routine it
; calls works in registers alone, so it may interrupt the main loop's drawing.
;==============================================================================
        IF FAST48
; The 48K's short form (FAST48). THINKF is 0 with no search, 1 in a search and 0FFh in a search in which no key was down at the
; last whole pass (bit 0 says "a search" to KPUT and CLKTICK in both). Then seven frames of eight count the engine's tick, the
; frame and the running side's part of its second and are done; the eighth turns the spinner. A key, or the side's whole second,
; takes the whole pass at once.
FRDUM     EQU 2                 ; no clock runs: a byte of the ROM (11h, below FPS), which no count changes
IRQ:    push    af
        push    hl
        ld      hl,TIMER                ; the engine's clock
        inc     (hl)
        jr      nz,.i1
        inc     hl
        inc     (hl)
.i1:    ld      hl,FRAMES
        inc     (hl)
        ld      a,(THINKF)
        inc     a
        jr      nz,.long
        ld      a,(hl)
        and     7
        jr      z,.long
        xor     a                       ; all half-rows in one read: is any key down?
        in      a,(0FEh)
        or      0E0h
        inc     a
        jr      nz,.long
        ld      hl,(FRP)
        inc     (hl)
        ld      a,(hl)
        cp      FPS
        jr      c,.out
        dec     (hl)                    ; the second is whole: CLKTICK counts this frame itself
.long:  push    bc
        push    de
        ld      hl,FRDUM                ; no clock runs, unless CLKTICK comes to one
        ld      (FRP),hl
        call    CLKTICK
        call    KSCAN
        ld      a,(THINKF)
        or      a
        jr      z,.end
        call    SPIN
        ld      hl,KROWS
        ld      b,8
        xor     a
.keys:  or      (hl)
        inc     hl
        djnz    .keys
        cp      1                       ; carry: no key is down
        sbc     a,a
        or      1
        ld      (THINKF),a
.end:   pop     de
        pop     bc
.out:   pop     hl
        pop     af
        ei
        ret
        ELSEIF !FAST
IRQ:    push    af
        push    bc
        push    de
        push    hl
        ld      hl,(TIMERP)             ; the engine's clock (ENG_TIMER)
        inc     (hl)
        jr      nz,.i1
        inc     hl
        inc     (hl)
.i1:    ld      hl,FRAMES
        inc     (hl)
        IF MODEL128
        ld      a,(SNDV)                ; the AY tone dies away, one step (about 3 dB) a frame
        or      a
        jr      z,.i2
        dec     a
        ld      (SNDV),a
        ld      e,a
        ld      a,8
        call    AYW
.i2:
        ENDIF
        call    CLKTICK
        call    KSCAN
        ld      a,(THINKF)
        or      a
        call    nz,SPIN
        pop     hl
        pop     de
        pop     bc
        pop     af
        ei
        ret
        ENDIF

; SPIN: the thinking indicator, a bar that turns every eight frames
SPIN:   ld      a,(FRAMES)
        IF FAST48
        ld      c,a
        and     7
        ret     nz
        ld      a,c
        ELSE
        and     7
        ret     nz
        ld      a,(FRAMES)
        ENDIF
        rrca
        rrca
        rrca
        and     3
        ld      hl,SPINCH
        add     a,l
        ld      l,a
        IF FAST48
        ASSERT  HIGH SPINCH = HIGH (SPINCH + 3)
        ELSE
        jr      nc,.s1
        inc     h
        ENDIF
.s1:    ld      a,(hl)
        ld      bc,STATROW * 256 + 31
        jp      PRCHAT
SPINCH: DB      "|/-\\"

; CLKTICK: the running clock advances one frame; at a whole second it is drawn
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
.t1:
        IF FAST || FAST48
        ld      (FRP),hl
        ENDIF
        inc     (hl)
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
        jr      nz,DRAWCLKS
        ld      a,(RUNSIDE)
        ld      (FLAGF),a
        ld      a,(THINKF)
        or      a
        IF MODEL128
        call    nz,ABORTX               ; the engine's own flag: it stops at once
        ELSE
        call    nz,A_ABORT              ; the engine's own flag: it stops at once
        ENDIF
        jr      .draw
.up:    inc     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
.draw:  ld      a,(CLKVIS)              ; drawn only on the game's screen
        or      a
        ret     z
        IF FAST
        jp      TICKDR
        ENDIF
        IF FAST48                       ; DE = the seconds. Only the last digit is drawn; both clocks when the next one may turn
        ex      de,hl                   ;   (at 0, and at 9 for a clock that counts down)
        ld      de,CLKBUF + 7
        call    HMS                     ; C = the last digit
        ld      a,(RUNSIDE)             ; 0 or 8
        rrca
        rrca
        rrca
        add     a,3
        ld      b,a                     ; the side's row
        ld      a,c
        ld      c,PANCOL + 13
        cp      '0'
        jr      z,DRAWCLKS
        cp      '9'
        jp      nz,PRCHAT
        ENDIF
        ; fall through

;------------------------------------------------------------------------------
; DRAWCLKS - both clocks (panel rows 2 and 3), the side to move's highlighted.
; Called from the IRQ and, under DI, from the main loop (CLKBUF is shared).
; Clobbers AF, BC, DE, HL.
;------------------------------------------------------------------------------
DRAWCLKS:
        ld      hl,(CLKW)
        ld      de,T_WHITE
        ld      b,3
        call    .one
        ld      hl,(CLKB)
        ld      de,T_BLACK
        ld      b,4
.one:   push    bc
        push    hl
        ld      hl,CLKBUF               ; "White  h:mm:ss" (14)
        ex      de,hl
        ld      bc,7
        ldir                            ; DE = CLKBUF + 7
        pop     hl
        call    HMS                     ; HL seconds -> DE: "h:mm:ss", 0
        pop     bc
        push    bc
        ld      c,PANCOL
        ld      hl,CLKBUF
        call    PRAT
        pop     bc
        ld      a,(USTM)                ; the side to move's line highlighted
        rrca
        rrca
        rrca                            ; 0 white, 1 black
        add     a,3
        cp      b
        ld      e,C_MOVER
        jr      z,.c1
        ld      e,C_TEXT
.c1:    ld      a,(RUNSIDE)             ; no clock running (game over, before the first move): plain
        cp      0FFh
        jr      nz,.c2
        ld      e,C_TEXT
.c2:    ld      c,PANCOL
        ld      d,14
        jp      ATTR

; HMS: HL seconds -> DE "h:mm:ss" and a 0 (hours up to 18). Clobbers AF, BC, HL; DE after the 0.
HMS:    ld      bc,3600
        call    .div                    ; A = hours
        add     a,'0'
        ld      (de),a
        inc     de
        ld      a,':'
        ld      (de),a
        inc     de
        ld      bc,60
        call    .div                    ; A = minutes, HL = seconds
        call    .two
        ld      a,':'
        ld      (de),a
        inc     de
        ld      a,l
        call    .two
        xor     a
        ld      (de),a
        ret
.div:   xor     a                       ; A = HL / BC, HL = HL mod BC (A < 256)
.d1:    or      a
        sbc     hl,bc
        jr      c,.d2
        inc     a
        jr      .d1
.d2:    add     hl,bc
        ret
.two:   ld      b,'0' - 1               ; A (0-99) as two digits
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

;==============================================================================
; The keyboard. KSCAN reads the eight half-rows every frame and queues a key when its own contact closes: a key that
; stays down while a shift or another key goes up is not taken again, and keys may overlap as in fast typing (calcsim
; #4611). The cursor keys and DELETE repeat after half a second, ten times a second, while the key and CAPS SHIFT are
; down. The codes: the ASCII character (lower case; with CAPS SHIFT upper case), 0Dh ENTER, 20h SPACE, 08h-0Bh the
; cursor keys (CAPS SHIFT 5-8: left, down, up, right), 0Ch DELETE (CAPS SHIFT 0), '?' (SYMBOL SHIFT C).
; SPACE while the engine thinks stops it (ENG_ABORT) instead of being queued.
; KEYONE (the 128K): a frame without a key, the usual one in a search, costs one read of all half-rows, not eight.
;==============================================================================
K_LEFT    EQU 08h
K_RIGHT   EQU 09h
K_DOWN    EQU 0Ah
K_UP      EQU 0Bh
K_DEL     EQU 0Ch
K_ENTER   EQU 0Dh

; the matrix: half-row by half-row (ports FEFEh .. 7FFEh), bits 0-4
KMAP:   DB      0, "zxcv"               ; FEFE: CAPS SHIFT, Z, X, C, V
        DB      "asdfg"                 ; FDFE
        DB      "qwert"                 ; FBFE
        DB      "12345"                 ; F7FE
        DB      "09876"                 ; EFFE
        DB      "poiuy"                 ; DFFE
        DB      0Dh, "lkjh"             ; BFFE: ENTER, L, K, J, H
        DB      " ", 1, "mnb"           ; 7FFE: SPACE, SYMBOL SHIFT, M, N, B

        ASSERT  HIGH KMAP = HIGH (KMAP + 40)
KSCAN:
        IF KEYONE
        xor     a                       ; all half-rows in one read: is any key down at all?
        in      a,(0FEh)
        or      0E0h
        inc     a
        ld      hl,KANY
        jr      nz,.any
        or      (hl)
        ret     z                       ; none, and none a frame ago: most frames of a search
        ld      b,9                     ; the last one has gone up: KANY and KROWS as a whole scan would leave them
.none:  ld      (hl),0
        inc     hl
        djnz    .none
        ret
.any:   ld      (hl),a
        inc     hl                      ; KROWS
        ELSE
        ld      hl,KROWS
        ENDIF
        ld      de,KMAP
        ld      bc,0FEFEh
.row:   in      a,(c)
        cpl
        and     1Fh
        cp      (hl)
        jr      z,.next                 ; as a frame ago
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
        ld      c,a
        ld      a,7Fh                   ; the shifts as they are now, whichever half-row has been read
        in      a,(0FEh)
        bit     1,a
        ld      a,c
        jr      nz,.caps
        cp      'c'                     ; SYMBOL SHIFT: only C (?) means something here
        ld      a,'?'
        jr      z,.take
        jr      .taken
.caps:  ld      a,0FEh
        in      a,(0FEh)
        rra
        ld      a,c
        jr      c,.take
        sub     '0'                     ; CAPS SHIFT: 0 DELETE, 5-8 the arrows, letters upper case
        cp      9
        jr      nc,.upper
        add     a,LOW CAPSAR
        ld      l,a
        ld      h,HIGH CAPSAR
        ld      a,(hl)
        jr      .take
.upper: ld      a,c
        cp      'a'
        jr      c,.take
        sub     20h
.take:  ld      (KLAST),a
        call    KPUT
.taken: pop     bc
        pop     hl
.up:    inc     de
        rlc     b
        bit     5,b
        jr      z,.key
        pop     de
        pop     bc
.next:  ld      a,e
        add     a,5
        ld      e,a
        inc     hl
        rlc     b
        jr      c,.row

        ld      hl,(KROW)               ; the last key taken, if it is an arrow or DELETE and still down
        ld      a,(KDOWN)
        and     (hl)
        ret     z
        ld      a,(KROWS)               ; and CAPS SHIFT with it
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
; KPUT: A = a key -> the queue; SPACE in the search stops it at once. Keeps DE.
KPUT:   cp      ' '
        jr      nz,.q1
        ld      hl,THINKF
        bit     0,(hl)
        IF MODEL128
        jp      nz,ABORTX
        ELSE
        jp      nz,A_ABORT
        ENDIF
.q1:    ld      b,a
        ld      a,(KQT)
        ld      c,a
        inc     a
        and     7
        ld      hl,KQH
        cp      (hl)
        ret     z                       ; full: the key is lost
        ld      (KQT),a
        ASSERT  HIGH KQ = HIGH (KQ + 7)
        ld      a,c
        add     a,LOW KQ
        ld      l,a
        ld      (hl),b
        ret
        ASSERT  HIGH KQ = HIGH KQH
        ASSERT  HIGH CAPSAR = HIGH (CAPSAR + 8)
; CAPS SHIFT with 0-8: DELETE and the arrows printed on the keys
CAPSAR: DB      K_DEL, "1234", K_LEFT, K_DOWN, K_UP, K_RIGHT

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
        ld      h,0
        push    de
        ld      de,KQ
        add     hl,de
        pop     de
        ld      a,(hl)
        or      a
        ret     nz
        inc     a                       ; (no key is 0; NZ anyway)
        ret
; KFLUSH: the queue emptied
KFLUSH: di
        ld      a,(KQT)
        ld      (KQH),a
        ei
        ret

;==============================================================================
; The screen: text in the ROM's character set, attributes, the board
;==============================================================================

; SCRAD: B = row (0-23), C = column -> HL = the cell's top pixel line. Clobbers AF.
SCRAD:  ld      a,b
        and     18h
        or      40h
        ld      h,a
        ld      a,b
        and     7
        rrca
        rrca
        rrca
        or      c
        ld      l,a
        ret

; ATTAD: B = row, C = column -> HL = the attribute byte. Clobbers AF.
ATTAD:  ld      a,b
        rrca
        rrca
        rrca
        ld      l,a
        and     3
        or      58h
        ld      h,a
        ld      a,l
        and     0E0h
        or      c
        ld      l,a
        ret

; ATTR: B = row, C = column, D = cells, E = attribute. Clobbers AF, D, HL.
ATTR:   call    ATTAD
.a1:    ld      (hl),e
        inc     l
        dec     d
        jr      nz,.a1
        ret

; PRCHAT: A = character at B = row, C = column. Clobbers AF, DE, HL.
PRCHAT: push    bc
        push    af
        call    SCRAD
        pop     af
        call    PRCH
        pop     bc
        ret
; PRCH: A = character at the cell whose top line is HL; L + 1 after. Clobbers AF, B, DE.
; (No alternate register: the IRQ calls it in the middle of the engine's search.)
PRCH:   push    hl
        ld      e,a
        ld      d,0
        ex      de,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      a,h
        add     a,HIGH ROMFONT
        ld      h,a                     ; HL = the glyph, DE = the cell
        ld      b,8
.p1:    ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     d
        djnz    .p1
        pop     hl
        inc     l
        ret

; PRAT: B = row, C = column, HL = a 0-terminated string. Clobbers AF, DE, HL; BC kept.
PRAT:   push    bc
        ex      de,hl
        call    SCRAD                   ; HL = the cell, DE = the string
.p1:    ld      a,(de)
        or      a
        jr      z,.p2
        inc     de
        push    de
        call    PRCH
        pop     de
        jr      .p1
.p2:    pop     bc
        ret

; PRATA: PRAT, then the string's cells coloured E. Clobbers AF, D, HL.
PRATA:  push    hl
        push    de
        call    PRAT
        pop     de
        pop     hl
        call    STRLEN
        or      a
        ret     z
        ld      d,a
        JNEAR   ATTR

; PRLINE: PRATA padded with spaces to column 31 (the rest of the row cleared, coloured E too).
; Clobbers AF, D, HL.
PRLINE: push    hl
        push    de
        call    PRAT
        pop     de
        pop     hl
        call    STRLEN                  ; A = length
        add     a,c
        push    bc
        ld      c,a
.l1:    ld      a,c
        cp      32
        jr      nc,.l2
        push    de
        ld      a,' '
        call    PRCHAT
        pop     de
        inc     c
        jr      .l1
.l2:    pop     bc
        ld      a,32
        sub     c
        ld      d,a
        JNEAR   ATTR

; STRLEN: HL = a 0-terminated string -> A = its length. Clobbers F.
STRLEN: push    bc
        push    hl
        ld      b,0
.s1:    ld      a,(hl)
        or      a
        jr      z,.s2
        inc     hl
        inc     b
        jr      .s1
.s2:    ld      a,b
        pop     hl
        pop     bc
        ret

; CLS: the shown rows 0-16 cleared, white on black (rows 17-23 hold the variables). Clobbers AF, BC, DE, HL.
CLS:
        IF FAST || FAST48
        call    UNSHOW
        ENDIF
CLSRAW: ld      hl,4000h                ; rows 0-15: the top two thirds
        ld      de,4001h
        ld      bc,1000h - 1
        ld      (hl),0
        ldir
        ld      hl,HIDDEN               ; row 16: bytes 00h-1Fh of each of its eight pixel lines
.c1:    ld      b,32
.c2:    ld      (hl),0
        inc     l
        djnz    .c2
        ld      l,0
        inc     h
        ld      a,h
        cp      HIGH HIDDEN + 8
        jr      c,.c1
        ld      hl,5800h                ; their colours
        ld      de,5801h
        ld      bc,32 * VISROWS - 1
        ld      (hl),C_TEXT
        ldir
        ret

; CLRPAN: panel row B cleared (columns PANCOL-31, colour C_TEXT). Clobbers AF, C, DE, HL.
CLRPAN: ld      c,PANCOL
        call    SCRAD
        ld      e,8
.c1:    push    hl
        ld      d,32 - PANCOL
.c2:    ld      (hl),0
        inc     l
        dec     d
        jr      nz,.c2
        pop     hl
        inc     h
        dec     e
        jr      nz,.c1
        ld      c,PANCOL
        ld      d,32 - PANCOL
        ld      e,C_TEXT
        jp      ATTR

        INCLUDE "game.asm"
        INCLUDE "text.asm"
        IF MODEL128
        INCLUDE "strip.asm"
        ELSE
        INCLUDE "textwarm.asm"          ; the title's text and the FEN writer (the 128K keeps them in its cold block)
        ENDIF
        INCLUDE "gen/pieces.inc"
        IF NET48
T_OVERNO: DB "Game over|N: new game", 0
T_NOPOND: DB "No pondering|in Xaver", 0
T_EDITST: DB "Set up: e4wn|e4 c i, w/b", 0
        ENDIF

PROGEND:
        IF MODEL128
        DISPLAY "program ", /H, PROGORG, "-", /H, PROGEND - 1, " (", /D, PROGLIM - PROGEND, " bytes to the engine's cells)"
        ASSERT  PROGEND <= PROGLIM, "the program reaches the engine's cells in bank 5"
        ASSERT  REC7 + 3 * MAXPL <= ZXIM2J, "the record reaches the IM 2 entry in bank 7"
        SAVEBIN "../build/CHESSZX128.BIN", PROGORG, PROGEND - PROGORG
        IF FAST
        ORG     BSSEND
FASTORG:
        INCLUDE "fast.asm"
FASTEND:
        DISPLAY "fast.asm ", /H, FASTORG, "-", /H, FASTEND - 1, " (", /D, PROGORG - FASTEND, " bytes spare)"
        ASSERT  FASTEND <= PROGORG, "fast.asm reaches the program"
        SAVEBIN "../build/CHESSZX128F.BIN", FASTORG, FASTEND - FASTORG
        ENDIF
        ELSE
        DISPLAY "program ", /H, PROGORG, "-", /H, PROGEND - 1, " (", /D, PROGLIM - PROGEND, " bytes to the stack)"
        ASSERT  PROGEND <= PROGLIM, "the program reaches its stack"
MREC    EQU     HIDDEN + 20h            ; the game record: 74 plies of 3 bytes in each of the pages 50h-55h (RECAD)
RECPP   EQU     74
        ASSERT  6 * RECPP >= MAXPL

        IF NET48
        SAVEBIN "../build/CHESSZXN.BIN", PROGORG, PROGEND - PROGORG
        ELSE
        SAVEBIN "../build/CHESSZX.BIN", PROGORG, PROGEND - PROGORG
        ENDIF
        ENDIF

        IF MODEL128
; the cold text, a block of its own in bank 0's free bytes FB00h-FE7Fh (above the engine's ZGK, below its IM 2 JP;
; the engine never writes there: xaver/engine/src/vars.asm, ZXIM2J), loaded with bank 0 at C000h as BASIC has it
        IF ENGSTK >= 0C000h
; Xaver IV has its stack there (bank 0 is not contended, bank 5 is): the text takes the stack's old place in bank 5,
; between the engine's cells (ZX2BLK, 7AF0h) and the small stack it uses while a table bank is in (7E80h-7EFFh)
COLDORG   EQU 7B00h
COLDLIM   EQU 7E80h
        ELSE
COLDORG   EQU 0FB00h
COLDLIM   EQU ZXIM2J
        ENDIF
        ELSE
; the cold text's second piece, in the engine's free bytes (gen/engine.inc: ZXGAP .. ZXGAPE); the first is at ZXPAGE below
COLDORG   EQU ZXGAP
COLDLIM   EQU ZXGAPE
        ENDIF
        IF NET48
; The engine with a network of 16 sums fills the 48K. The words lie in what is left, and build.sh lays them into the engine's blocks:
;   KEYPAGE  the key page, whole here; build.sh spreads it over the own king's unread places (game.asm CMD_I), from HELPT on
;   the short words in the pawns' unread places (textholes.asm)
;   three longer ones at the program's own end (the fitted search numbers took their places behind the engine's code)
;   the start and the title page in the move stack (ONCE), until the first move is made (start48n.asm)
        ORG     ONCE
        INCLUDE "start48n.asm"
        DISPLAY "start and title: ", /D, ONCEE - $, " bytes spare"
        ASSERT  $ <= ONCEE, "the start outgrows the move stack"
        INCLUDE "textholes.asm"
        SAVEBIN "../build/WORDS48N.BIN", 6200h, 9700h   ; 6200h-F8FFh, but for the program: zeros where nothing of the above lies
        ORG     0
        DISP    0
KEYPAGE:
        INCLUDE "textcold.asm"
KEYEND:
        ENT
        SAVEBIN "../build/KEYS48N.BIN", 0, KEYEND
        ELSE
        ORG     COLDORG
COLD:
        IF MODEL128
        INCLUDE "textcold.asm"
        INCLUDE "textwarm.asm"
        ELSE
HELPT2:
        INCLUDE "textkeys.asm"
        ENDIF
COLDEND:
        DISPLAY "cold text ", /H, COLD, "-", /H, COLDEND - 1, " (", /D, COLDLIM - COLDEND, " bytes spare)"
        IF MODEL128
        ASSERT  COLDEND <= COLDLIM, "the cold text outgrows its free bytes"
        SAVEBIN "../build/CHESSZX128C.BIN", COLD, COLDEND - COLD
        ELSE
        ASSERT  COLDEND <= ZXGAPE, "the cold text outgrows the engine's free bytes"
        SAVEBIN "../build/CHESSZX2.BIN", COLD, COLDEND - COLD
        ORG     ZXPAGE
        INCLUDE "textcold.asm"
PAGEEND:
        DISPLAY "page text ", /H, ZXPAGE, "-", /H, PAGEEND - 1, " (", /D, ZXPAGE + 100h - PAGEEND, " bytes spare)"
        ASSERT  PAGEEND <= ZXPAGE + 100h, "the cold text outgrows the book walker's page"
        SAVEBIN "../build/CHESSZX3.BIN", ZXPAGE, PAGEEND - ZXPAGE
        ENDIF
        ENDIF
