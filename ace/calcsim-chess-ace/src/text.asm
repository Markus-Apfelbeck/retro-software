;==============================================================================
; text.asm - every word the program shows, in capitals: the small letters' characters hold the men. A panel line has 12 characters.
;==============================================================================
T_NAME:   DB "CALCSIM CHESS ACE", 0
T_WHITE:  DB "WHITE"                    ; (5 characters, no 0)
T_BLACK:  DB "BLACK"
T_LEVEL:  DB "LEVEL ", 0
T_TWOPL:  DB "TWO PLAYERS"
T_NONE:   DB 0
T_KEYS1:  DB "I = KEYS", 0
T_DOTS:   DB "...", 0
T_MOVE:   DB "MOVE: ", 0
T_PLET:   DB " PNK?BRQ"                 ; the letters by piece type
T_THINK:  DB "THINKING", 0
T_BEST:   DB "|BEST ", 0
T_YOURMV: DB "YOUR MOVE", 0
T_WMOVE:  DB "WHITE MOVES", 0
T_BMOVE:  DB "BLACK MOVES", 0
T_CHECK:  DB "CHECK!|", 0
T_DRAW:   DB "1/2  N = NEW", 0
T_10:     DB "1-0  N = NEW", 0
T_01:     DB "0-1  N = NEW", 0
ENDTXT:   DW T_E1, T_E2, T_E3, T_E4, T_E5, T_E6, T_E7
T_E1:     DB "CHECKMATE", 0
T_E2:     DB "STALEMATE", 0
T_E3:     DB "REPETITION", 0
T_E4:     DB "FIFTY MOVES", 0
T_E5:     DB "NO MATERIAL", 0
T_E6:     DB "TIME", 0
T_E7:     DB "400 PLIES", 0
T_OVERNO: DB "GAME OVER|N = NEW GAME", 0
T_ILLEG:  DB "ILLEGAL MOVE", 0
T_NOBACK: DB "NO MOVE BACK", 0
T_NOHINT: DB "NO HINT", 0
T_HINT:   DB "HINT: ", 0
T_CLKON:  DB "CLOCKS ON", 0
T_CLKOFF: DB "CLOCKS OFF", 0
T_BADPOS: DB "ILLEGAL|POSITION", 0
T_EDITST: DB "SET UP|OR N, OR Q", 0
T_PROMO:  DB "nbrq"
T_PTYPE:  DB 2, 5, 6, 7
T_PCHARS: DB "pnk-brq"                  ; the set-up's pieces, type = index + 1
T_FENW:   DB " PNK-BRQ"
T_FENB:   DB " pnk-brq"
T_FENEND: DB " - 0 1", 0
T_ENGINE: DB "ENGINE: ", 0
T_NET:    DB " NNUE 16", 0
T_ANYKEY: DB "PRESS A KEY", 0
T_NO48:   DB 13, "NEEDS A 48K PACK", 13, 0
T_ROOM:   DB 13, "NOT ENOUGH ROOM", 13, 0
T_AGAIN:  DB 13, "LOAD IT AGAIN", 13, 0
T_BACK:   DB 6, 2, 5, 7, 3, 5, 2, 6     ; the men of the first rank

TITLET:   DB 0, 0
          DB "CALCSIM CHESS JUPITER ACE", 0
          DB 0
          DB VERSION, 0
          DB 0, 0, 0
          DB "(C) 2026 MARKUS APFELBECK, MIT", 0
          DB "MICROCHESS (C) 1976", 0
          DB "PETER JENNINGS", 0
          DB 0
          DB "KEYS AS IN QUIRKAFLEEG 48K", 0
          DB "(ANDERS STRANGE, 2026)", 0
          DB 0FFh

HELPT:    DB "KEYS. PRESS ENTER AFTER EVERY", 0
          DB "MOVE AND AFTER EVERY LETTER:", 0
          DB "E2E4 MOVES; CASTLING: E1G1", 0
          DB "E7E8 QUEENS; E7E8N,R,B: OTHERS", 0
          DB "0 DELETES THE LAST SIGN", 0
          DB "SHIFT 5-8 CURSOR; ENTER TAKES,", 0
          DB "  ENTER AGAIN PUTS DOWN", 0
          DB "WHILE THE ACE THINKS: SPACE LETS", 0
          DB "  IT MOVE, N AND Q ACT AT ONCE", 0
          DB 0
          DB "N NEW GAME      B A MOVE BACK", 0
          DB "R A MOVE AHEAD  S SWAP SIDES", 0
          DB "T TIME CONTROL  H HINT", 0
          DB "M TWO PLAYERS   C CLOCKS", 0
          DB "F FLIP BOARD    I OR ? KEYS", 0
          DB 0
          DB "E SETS UP: E4WN PUTS A WHITE", 0
          DB "  KNIGHT ON E4, E4 EMPTIES IT,", 0
          DB "  C CLEARS, I FIRST POSITION,", 0
          DB "  W OR B MOVES, E OLD GAME", 0
          DB "Q BACK TO FORTH; THERE GO GOES", 0
          DB "  ON WITH THE GAME", 0
          DB "KEYS AS IN QUIRKAFLEEG 48K", 0
          DB "ANY KEY: BACK TO THE GAME", 0
          DB 0FFh
