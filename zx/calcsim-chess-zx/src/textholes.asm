;==============================================================================
; textholes.asm - the 48K with the network: the program's short words, in the weights' unused places
;
; A pawn never stands on its first or last rank. So the page of each of the 16 sums that has the pawns' rows (xaver xnet48.asm; tools/net48.py ORDER16:
; the sum's base + 3) has 32 bytes nobody reads: 16 from B8h on, 8 from 80h on and 8 from F8h on. build.sh lays these pieces into the engine's blocks
; and stops when a byte there is taken.
;==============================================================================
        MACRO   LONGW page              ; the place of up to 16 bytes in a sum's page
        ORG     (page << 8) + 0B8h
        ENDM
        MACRO   SHORTW page, at         ; a place of 8 bytes: at 80h or 0F8h
        ORG     (page << 8) + at
        ENDM
        MACRO   ENDW size
        ASSERT  $ - 1 <= ($ - 1 & 0FF00h) + size, "a word outgrows its place"
        ENDM

        LONGW   0E3h
T_YOUW:   DB "You play White", 0
        ENDW    0C7h
        LONGW   0E7h
T_YOUB:   DB "You play Black", 0
        ENDW    0C7h
        LONGW   0EFh
T_HINTING: DB "Finding|a hint", 0
        ENDW    0C7h
        LONGW   0EBh
T_NAME1:  DB "CalcSim Chess", 0
        ENDW    0C7h
        LONGW   0BBh
T_WMOVE:  DB "White to move", 0
        ENDW    0C7h
        LONGW   0BFh
T_BMOVE:  DB "Black to move", 0
        ENDW    0C7h
        LONGW   0B7h
T_DRAW:   DB "1/2-1/2 N:new", 0
        ENDW    0C7h
        LONGW   0B3h
T_NOFWD:  DB "No move ahead", 0
        ENDW    0C7h
        LONGW   0C9h
T_KEYS1:  DB "I ENTER: keys", 0
        ENDW    0C7h
        LONGW   0CCh
T_ILLEG:  DB "Illegal move", 0
        ENDW    0C7h
        LONGW   0DFh
T_NOBACK: DB "No move back", 0
        ENDW    0C7h
        LONGW   0F2h
T_NAME2:  DB "ZX Spectrum", 0
        ENDW    0C7h
        LONGW   0F5h
T_TWOPL:  DB "Two players", 0
        ENDW    0C7h
        LONGW   64h
T_10:     DB "1-0  N: new", 0
        ENDW    0C7h
        LONGW   67h
T_01:     DB "0-1  N: new", 0
        ENDW    0C7h
        LONGW   80h
T_E4:     DB "Fifty moves", 0
        ENDW    0C7h

        SHORTW  0E3h, 80h
T_LEVEL:  DB "Level ", 0
        ENDW    87h
        SHORTW  0E3h, 0F8h
T_BEST:   DB "|best ", 0
        ENDW    0FFh
        SHORTW  0E7h, 80h
T_CHECK:  DB "|Check!", 0
        ENDW    87h
        SHORTW  0E7h, 0F8h
T_OOO:    DB "O-O-O", 0
        ENDW    0FFh
        SHORTW  0EFh, 80h
T_OO:     DB "O-O", 0
T_DEPTH:  DB " d", 0
        ENDW    87h
        SHORTW  0EFh, 0F8h
T_HINT:   DB "Hint: ", 0
        ENDW    0FFh
        SHORTW  0EBh, 80h
T_NOHINT: DB "No hint", 0
        ENDW    87h
        SHORTW  0EBh, 0F8h
T_FENEND: DB " - 0 1", 0
        ENDW    0FFh
        SHORTW  0BBh, 80h
T_PLET:   DB " PNK?BRQ"                 ; the letters by piece type
        ENDW    87h
        SHORTW  0BBh, 0F8h
T_FENW:   DB " PNK-BRQ"
        ENDW    0FFh
        SHORTW  0BFh, 80h
T_FENB:   DB " pnk-brq"
        ENDW    87h
        SHORTW  0BFh, 0F8h
T_PCHARS: DB "pnk-brq"                  ; the set-up's pieces, type = index + 1
        ENDW    0FFh
        SHORTW  0B7h, 80h
T_PROMO:  DB "nbrq"
T_PTYPE:  DB 2, 5, 6, 7
        ENDW    87h
        SHORTW  0B7h, 0F8h
T_WHITE:  DB "White  "                  ; (7 characters, no 0: DRAWCLKS copies 7)
        ENDW    0FFh
        SHORTW  0B3h, 80h
T_BLACK:  DB "Black  "
        ENDW    87h
        SHORTW  0B3h, 0F8h
T_DOTW:   DB ". ", 0
T_DOTB:   DB "...", 0
        ENDW    0FFh
        SHORTW  0DFh, 80h
T_E6:     DB "Time", 0
        ENDW    87h

; The levels' records (game.asm LEVTAB: name, type, seconds), 8 bytes each: LEVREC finds them by LEVPG
        SHORTW  0C9h, 80h
LEVTAB: DB "AVG10", L_SECS
          DW 10
        ENDW    87h
        SHORTW  0C9h, 0F8h
        DB "AVG30", L_SECS
          DW 30
        ENDW    0FFh
        SHORTW  0CCh, 80h
        DB "AVG60", L_SECS
          DW 60
        ENDW    87h
        SHORTW  0CCh, 0F8h
        DB "AVG3M", L_SECS
          DW 180
        ENDW    0FFh
        SHORTW  0F2h, 80h
        DB "INFIN", L_INF
          DW 0
        ENDW    87h
        SHORTW  0F2h, 0F8h
        DB "40/2H", L_TOURN
          DW 7200
        ENDW    0FFh
        SHORTW  0F5h, 80h
        DB "40/1H", L_TOURN
          DW 3600
        ENDW    87h
        SHORTW  0F5h, 0F8h
        DB "G/60 ", L_GAME
          DW 3600
        ENDW    0FFh
        SHORTW  64h, 80h
        DB "G/10 ", L_GAME
          DW 600
        ENDW    87h
        SHORTW  64h, 0F8h
        DB "G/5  ", L_GAME
          DW 300
        ENDW    0FFh
        SHORTW  67h, 80h
        DB "AVG5S", L_SECS
          DW 5
        ENDW    87h
