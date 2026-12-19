;==============================================================================
; textcold.asm - the title page and the key page: text read only between moves, kept in the room the engine leaves
; between its code's end and its key tables (CODEEND .. ZB2, 8100h-BFFFh's free bytes; the engine never writes
; there, xaver/engine/src/vars.asm ZXGAP), so that the program fits 6900h-7EFFh beside the transposition table
;==============================================================================

; the title page, one line a row from row 1 (FFh ends it); the engine's name on row 3
TITLET:   DB "CalcSim Chess ZX Spectrum", 0
          DB 0
          DB 0
          DB VERSION, 0
          DB 0
          DB 0
          DB 7Fh, " 2026 Markus Apfelbeck, MIT", 0
          DB "MicroChess ", 7Fh, " 1976 Peter Jennings", 0
          DB 0
          DB "Keys as in Quirkafleeg 48K", 0
          DB "(Anders Strange, 2026)", 0
          DB 0
          DB 0
          DB "Press a key", 0
          DB 0FFh

; the key page (I or ?), one line a row from row 0 (the shown rows 0-16); FFh ends it
HELPT:    DB "Keys: a move or a letter, ENTER", 0
          DB "e2e4 moves; castling: e1g1", 0
          DB "e7e8 queens; e7e8n, r, b: others", 0
          DB "0 deletes; SPACE: engine moves", 0
          DB "CAPS 5-8 cursor; ENTER takes,", 0
          DB "  ENTER again puts down", 0
          DB 0
          DB "N new game      B a move back", 0
          DB "R a move ahead  S swap sides", 0
          DB "T time control  H hint", 0
          DB "M two players   C clocks", 0
          DB "F flip board    I or ? keys", 0
          DB "P pondering: not in Xaver", 0
          DB "E set up: e4wn, e4, c, i; w/b", 0
          DB "Keys as in Quirkafleeg 48K", 0
          DB 0
          DB "Any key: back to the game", 0
          DB 0FFh
