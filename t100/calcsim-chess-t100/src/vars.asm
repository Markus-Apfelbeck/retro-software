;==============================================================================
; vars.asm - the program's variables and the texts, at the end of its memory. The loader reads this area from the disk
; as zeros, so nothing here is random at the start; the record, the stack and the table are, and nothing relies on them.
;==============================================================================
T_NONE:  DB 0
T_XAVER: DB "Xaver", 0
        ALIGN   32, 0                   ; (SQNIB and SQPAL in one page)
SQNIB:  DS      16                      ; DRAWSQ: SQPIECE's dot pairs
SQPAL:  DS      4
        ASSERT  (SQNIB >> 8) == ((SQPAL + 3) >> 8)
VARS0:
PASOPIA: DS 1                   ; 1 on a Pasopia (katakana in the character set)
ENAME:  DS 2                    ; the engine's name
LANG:   DS 1                    ; 0 English, 1 German, 2 Japanese: the texts in STRTAB
SOUND:  DS 1
SNDT:   DS 1                    ; the tone's ticks left
SPK:    DS 1                    ; SPEAKER while a tone sounds (port A carries it beside the scan lines)
TIMERP: DS 2                    ; the engine's tick counter (ENG_TIMER)
TICK:   DS 1
THINKF: DS 1                    ; 1 while ENG_THINK runs
; the video memory
VLOCK:  DS 1                    ; not 0: the program is writing to it, the tick keeps away
VMODE:  DS 1
VBLK:   DS 1
VSTEP:  DS 1
VPREF:  DS 1                    ; the picture mode chosen for the board
NUML:   DS 1
; the keyboard
K1:     DS 12                   ; the keys down in the last tick, 1 = down; and the tick before
        DS 12
KQ:     DS 16
KQH:    DS 1
KQT:    DS 1
RPTK:   DS 1                    ; the key that repeats, its byte in K1, its bit, its ticks
RPTP:   DS 2
RPTM:   DS 1
RPTC:   DS 1
; the clocks
CLKW:   DS 2                    ; seconds, used or left
CLKB:   DS 2
FRW:    DS 1
FRB:    DS 1
RUNSIDE: DS 1                   ; whose clock runs: 0, 8, or 0FFh none
COUNTD: DS 1                    ; 1: they count down
FLAGF:  DS 1                    ; 0FFh, or the side whose time is up
CLKVIS: DS 1                    ; 1: the panel shows the game
CLKDRT: DS 1                    ; the clocks to draw: bit 0 White's, 1 Black's
CLKS:   DS 1
CLKBUF: DS 24
; the game
UBUF:   DS 102                  ; ENG_BOARD's copy: 64 squares (a1 = 0), then the position's block
UBRD    EQU UBUF
USTM    EQU UBUF + 96
LEVEL:  DS 1
ENGSIDE: DS 1                   ; the engine's colour, 0 or 8
TWOPL:  DS 1
FLIP:   DS 1
OVER:   DS 1                    ; 0 playing, else E_...
STARTST: DS 1                   ; the side to move at the record's start
NPL:    DS 2                    ; plies played
NMAX:   DS 2                    ; plies the record holds
LASTFR: DS 1                    ; squares 0-63, 0FFh none
LASTTO: DS 1
CURSQ:  DS 1
SELSQ:  DS 1
CHKSQ:  DS 1
HINTFR: DS 1
HINTTO: DS 1
INLEN:  DS 1
INBUF:  DS 5
STFEN:  DS 96                   ; the position the record starts from; empty: the start position
MVF:    DS 1                    ; PLAYMV's move and what it needs to record it
MVT:    DS 1
MVP:    DS 1
MVI:    DS 1
MVPC:   DS 1
MVCAP:  DS 1
MVSTATE: DS 1                   ; ENG_STATE's bits, SYNC's
REPLAY: DS 1
RESB:   DS R_SIZE               ; the last search's result
RESSTM: DS 1                    ; the side that was to move in it
INFON:  DS 1                    ; 1: RESB belongs to the position shown
; the average times (level.asm) and the statistics
BANK:   DS 2
ASLK:   DS 2
AVT:    DS 2
STN:    DS 2                    ; searches, the sum of their depths, nodes, ticks, the longest
STDEP:  DS 2
STNOD:  DS 4
STTIK:  DS 4
STLONG: DS 2
STEND:
D32:    DS 4                    ; DIV32
E32:    DS 4
; the board's drawing
DSQ:    DS 1
SQBG:   DS 1
SQAD:   DS 2
SQSKIP: DS 1
SQBYTES EQU 24 * 7
SQBUF:  DS SQBYTES
SHOWN:  DS 64                   ; DRAWCHG: what each square shows
MSGBUF: DS 40
FENBUF: DS 96
EDSTM:  DS 1                    ; the set-up's side to move
LEVSEL: DS 1                    ; the level page's choice
PSH:    DS PANROWS * (PANW + 1)         ; what the panel shows
; the disk
DTRK:   DS 1
DREC:   DS 1
DCMD:   DS 9
DRES:   DS 7
DTRIES: DS 1
DSLOT:  DS 1
DBUF:   DS 2
DSP:    DS 2
DDIR:   DS 1
DCHG:   DS 1                    ; not 0: the drive's READY changed since PLACE cleared it
PREC:   DS 1                    ; PUTGAME: the record being written, 1-7
PTRY:   DS 1                    ;   and its tries left
VARS1:
        ALIGN   256, 0
STRTAB: INCBIN  "gen/lang-en.bin"
PROGEND:
        DISPLAY "program C600h-", /H, VARS0 - 1, ", variables to ", /H, VARS1 - 1, ", texts to ", /H, PROGEND - 1, " (", /D, 10000h - PROGEND, " bytes free)"
        ASSERT  PROGEND <= 10000h
        DS      10000h - PROGEND, 0
        SAVEBIN "../build/program.bin", BOOK, 4000h
