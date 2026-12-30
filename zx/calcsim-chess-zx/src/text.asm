;==============================================================================
; text.asm - every word the program shows (English; the ROM's character set,
; in which 7Fh is the copyright sign)
;==============================================================================

        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_NAME1:  DB "CalcSim Chess", 0
T_NAME2:  DB "ZX Spectrum", 0
T_WHITE:  DB "White  "                  ; (7 characters, no 0: DRAWCLKS copies 7)
T_BLACK:  DB "Black  "
T_LEVEL:  DB "Level ", 0
T_YOUW:   DB "You play White", 0
T_YOUB:   DB "You play Black", 0
T_TWOPL:  DB "Two players", 0
T_DOTW:   DB ". ", 0
T_DOTB:   DB "...", 0
T_OO:     DB "O-O", 0
T_OOO:    DB "O-O-O", 0
T_PLET:   DB " PNK?BRQ"                 ; the letters by piece type
        ENDIF
T_THINK:  DB "Thinking", 0
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_DEPTH:  DB " d", 0
T_BEST:   DB "|best ", 0
        ENDIF
T_YOURMV: DB "Your move", 0
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_WMOVE:  DB "White to move", 0
T_BMOVE:  DB "Black to move", 0
T_CHECK:  DB "|Check!", 0
T_DRAW:   DB "1/2-1/2 N:new", 0
T_10:     DB "1-0  N: new", 0
T_01:     DB "0-1  N: new", 0
        ENDIF
ENDTXT:   DW T_E1, T_E2, T_E3, T_E4, T_E5, T_E6, T_E7
T_E1:     DB "Checkmate", 0
T_E2:     DB "Stalemate", 0
T_E3:     DB "Repetition", 0
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_E4:     DB "Fifty moves", 0
        ENDIF
T_E5:     DB "No material", 0
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_E6:     DB "Time", 0
        ENDIF
T_E7:     DB "400 plies", 0
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_OVERNO: DB "Game over|N: new game", 0
T_ILLEG:  DB "Illegal move", 0
        ENDIF
T_WHAT:   DB "Not a move|or a command", 0
        IF !NET48
T_NOBACK: DB "No move back", 0
T_NOFWD:  DB "No move ahead", 0
T_NOHINT: DB "No hint", 0
T_HINT:   DB "Hint: ", 0
T_HINTING: DB "Finding|a hint", 0
        ENDIF
T_CLKON:  DB "Clocks on", 0
        IF NET48
T_CLKOFF: DB "Clocks off", 0
        ENDIF
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_NOPOND: DB "No pondering|in Xaver", 0
        ENDIF
T_TAKE:   DB "Take one of|your pieces", 0
T_BADPOS: DB "Illegal|position", 0
        IF !NET48                       ; (NET48: textholes.asm, main.asm)
T_PROMO:  DB "nbrq"
T_PTYPE:  DB 2, 5, 6, 7
T_PCHARS: DB "pnk-brq"                  ; the set-up's pieces, type = index + 1
T_FENW:   DB " PNK-BRQ"
T_FENB:   DB " pnk-brq"
T_FENEND: DB " - 0 1", 0
T_ENGINE: DB "Engine: ", 0
T_KEYS1:  DB "I ENTER: keys", 0
        ENDIF

        IF MODEL128
T_NO128A: DB "This tape needs a 128K Spectrum", 0      ; (no paging: a 48K, or a 128K in its "48 BASIC")
T_NO128B: DB "and its Tape Loader. On a 48K,", 0
T_NO128C: DB "load the 48K tape instead.", 0
T_LOADN:  DB "Loading the network ...", 0             ; (NETLD)
T_SDEPTH: DB "depth ", 0
T_SNODES: DB "  nodes ", 0
T_SSEC:   DB " s", 0
T_SBOOK:  DB "book move", 0
T_SONLY:  DB "only move", 0
        ENDIF
        IF MODEL128
T_EDITST: DB "Set up: e4wn|e4 c i, w/b", 0
T_CLKOFF: DB "Clocks off", 0
        ENDIF
