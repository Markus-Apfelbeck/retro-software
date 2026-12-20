;==============================================================================
; textcold.asm - the key page and the title page's code, which run only between moves: kept in the room the engine
; leaves
; between its code's end and its key tables (CODEEND .. ZB2, 8100h-BFFFh's free bytes; the engine never writes
; there, xaver/engine/src/vars.asm ZXGAP), so that the program fits 6900h-7EFFh beside the transposition table
;==============================================================================

; status lines used rarely: here on the 48K (2026.3: the program's room), in text.asm on the 128K
        IF !MODEL128
T_EDITST: DB "Set up: e4wn|e4 c i, w/b", 0
T_CLKOFF: DB "Clocks off", 0
        ENDIF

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

;------------------------------------------------------------------------------
; TITLEP - the title page without the engine's line, drawn before ENG_INIT (about 0.8 s on the 48K: the
; page shows while the engine builds its tables); TITLEN - the engine's line (row 3), then a key
;------------------------------------------------------------------------------
TITLEP: xor     a
        ld      (CLKVIS),a
        call    CLS
        ld      hl,TITLET
        ld      b,1
.t1:    ld      a,(hl)
        cp      0FFh
        ret     z
        push    hl
        call    STRLEN                  ; centred
        ld      c,a
        ld      a,32
        sub     c
        srl     a
        ld      c,a
        pop     hl
        push    hl
        ld      e,C_TEXT
        ld      a,b
        cp      1
        jr      nz,.t2
        ld      e,C_TITLE
.t2:    call    PRATA
        pop     hl
        call    STRLEN
        inc     a
        call    ADDA
        inc     b
        jr      .t1
TITLEN: ld      de,MSGBUF               ; the engine's name
        ld      hl,T_ENGINE
        call    STRCPY
        ld      hl,(ENAME)
        call    STRCPY
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        call    STRLEN
        ld      c,a
        ld      a,32
        sub     c
        srl     a
        ld      c,a
        ld      b,3
        ld      hl,MSGBUF
        ld      e,C_TEXT
        call    PRATA
        call    KFLUSH
        jp      GETKEY

