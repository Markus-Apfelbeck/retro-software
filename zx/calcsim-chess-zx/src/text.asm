;==============================================================================
; text.asm - every word the program shows (English; the ROM's character set,
; in which 7Fh is the copyright sign)
;==============================================================================

T_NAME:   DB "CalcSim Chess ZX Spectrum", 0
T_START:  DB "Starting the engine", 0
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
T_THINK:  DB "Thinking", 0
T_DEPTH:  DB "  depth", 0
T_YOURMV: DB "Your move", 0
T_WMOVE:  DB "White to move", 0
T_BMOVE:  DB "Black to move", 0
T_CHECK:  DB ", check", 0
T_DRAW:   DB "  1/2-1/2", 0
T_10:     DB "  1-0", 0
T_01:     DB "  0-1", 0
ENDTXT:   DW T_E1, T_E2, T_E3, T_E4, T_E5, T_E6, T_E7
T_E1:     DB "Checkmate", 0
T_E2:     DB "Stalemate", 0
T_E3:     DB "Threefold repetition", 0
T_E4:     DB "Fifty moves", 0
T_E5:     DB "No mating material", 0
T_E6:     DB "Time", 0
T_E7:     DB "Move limit, 400 plies", 0
T_EDITST: DB "Set up: e4wn e4 c i; w/b ends", 0
T_OVERNO: DB "The game is over (N: new game)", 0
T_ILLEG:  DB "Illegal move", 0
T_WHAT:   DB "Not a move or a command", 0
T_NOBACK: DB "No move to take back", 0
T_NOFWD:  DB "No move to replay", 0
T_NOHINT: DB "No hint", 0
T_HINT:   DB "Hint: ", 0
T_HINTING: DB "Looking for a hint", 0
T_CLKOFF: DB "Clocks stopped", 0
T_CLKON:  DB "Clocks running", 0
T_NOPOND: DB "Xaver does not ponder", 0
T_TAKE:   DB "Take one of your pieces", 0
T_BADPOS: DB "Illegal position", 0
T_PROMO:  DB "nbrq"
T_PTYPE:  DB 2, 5, 6, 7
T_PCHARS: DB "pnk-brq"                  ; the set-up's pieces, type = index + 1
T_FENW:   DB " PNK-BRQ"
T_FENB:   DB " pnk-brq"
T_FENEND: DB " - 0 1", 0
T_ENGINE: DB "Engine: ", 0
T_KEYS1:  DB "Type a move (e2e4) or a letter,", 0
T_KEYS2:  DB "then ENTER.  I ENTER: the keys", 0

; the title page, from row 4, every second row (FFh ends it); the engine's name on row 6
TITLET:   DB "CalcSim Chess ZX Spectrum", 0
          DB 0
          DB VERSION, 0
          DB 0
          DB 7Fh, " 2026 Markus Apfelbeck, MIT", 0
          DB "MicroChess ", 7Fh, " 1976 Peter Jennings", 0
          DB "Keys as in Quirkafleeg 48K", 0
          DB "(Anders Strange, 2026)", 0
          DB 0
          DB "Press a key", 0
          DB 0FFh

; the key page (I or ?), one line a row from row 0; FFh ends it
HELPT:    DB "Keys", 0
          DB 0
          DB "A move: from and to square,", 0
          DB "then ENTER: e2e4. Castling is", 0
          DB "the king's move: e1g1.", 0
          DB "Promotion: e7e8 (a queen), or", 0
          DB "e7e8n, e7e8r, e7e8b. 0 deletes.", 0
          DB "CAPS SHIFT 5-8 move a marker;", 0
          DB "ENTER takes the piece under it,", 0
          DB "ENTER again puts it down.", 0
          DB "SPACE: the engine moves now.", 0
          DB 0
          DB "Commands: a letter, then ENTER", 0
          DB "N new game     B a move back", 0
          DB "R a move fwd   S swap sides", 0
          DB "T time control E set up", 0
          DB "H hint         M two players", 0
          DB "C clocks       F flip board", 0
          DB "P (pondering: not in Xaver)", 0
          DB "I or ? this page", 0
          DB 0
          DB "The keys are Quirkafleeg 48K's.", 0
          DB 0
          DB "Any key: back to the game", 0
          DB 0FFh
