; titletext.asm - the title page's text (texttitle.asm)
; the title page, one line a row from row 1 (FFh ends it); the engine's name on row 3
        IF MODEL128
TITLET:   DB "CalcSim Chess ZX Spectrum 128K", 0
        ELSE
TITLET:   DB "CalcSim Chess ZX Spectrum", 0
        ENDIF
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
