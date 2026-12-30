;==============================================================================
; textcold.asm - the key page and the title page's code, which run only between moves: kept in room the engine leaves.
;
; On the 48K that room is in two places inside the engine's file (8100h-BFFFh); the engine neither reads nor writes
; either (xaver/engine/src/vars.asm, ovl.asm):
;   ZXPAGE, 256 bytes, the page of the book walker, which Xaver IV's Spectrum builds do not have: this file;
;   ZXGAP .. ZXGAPE, between the code's end and the key tables: the rest of the key page, textkeys.asm.
; With the network (NET48) the book walker's page holds weights, and there are three places: main.asm, at COLDORG.
; So the program fits 6900h-7FAFh beside the transposition table. On the 128K both files are one block (main.asm).
;==============================================================================

; status lines used rarely: here on the 48K (2026.3: the program's room), in text.asm on the 128K
        IF !MODEL128 && !NET48
T_EDITST: DB "Set up: e4wn|e4 c i, w/b", 0
T_CLKOFF: DB "Clocks off", 0
        ENDIF

; the key page (I or ?), one line a row from row 0 (the shown rows 0-16); FFh ends it
        IF !NET48
HELPT:
        ENDIF
          DB "Keys: a move or a letter, ENTER", 0
          DB "e2e4 moves; castling: e1g1", 0
        IF NET48 || NET3
          DB "e7e8 queens; e7e8n,r,b: others", 0 ; (two bytes shorter: the page is full, on the 128K with the network of two zones too)
        ELSE
          DB "e7e8 queens; e7e8n, r, b: others", 0
        ENDIF
        IF MODEL128 || NET48
        INCLUDE "textkeys.asm"
        ELSE
          DB 0FEh                       ; on at HELPT2 (textkeys.asm), in the engine's other free room
        ENDIF

        IF !NET48
        INCLUDE "texttitle.asm"
        INCLUDE "textname.asm"
        ENDIF
