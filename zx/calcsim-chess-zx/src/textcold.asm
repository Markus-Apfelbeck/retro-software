;==============================================================================
; textcold.asm - the title page and the key page, and code that runs only between moves (the set-up's FEN, the
; title page): kept, kept in the room the engine leaves
; between its code's end and its key tables (CODEEND .. ZB2, 8100h-BFFFh's free bytes; the engine never writes
; there, xaver/engine/src/vars.asm ZXGAP), so that the program fits 6900h-7EFFh beside the transposition table
;==============================================================================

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

; MKFEN: the program's board and A = the side to move -> FENBUF (castling rights from the home
; squares, no e.p., clocks 0 1). Clobbers all registers.
MKFEN:  ld      (EDTMP),a
        ld      de,FENBUF
        ld      c,56                    ; rank 8 first: squares 56-63, then 48-55 ...
.r1:    ld      b,8
        ld      l,0                     ; L = empty squares in a row
.f1:    push    hl
        ld      a,c
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        pop     hl
        or      a
        jr      nz,.f2
        inc     l
        jr      .f4
.f2:    push    af
        ld      a,l
        or      a
        jr      z,.f3
        add     a,'0'
        ld      (de),a
        inc     de
        ld      l,0
.f3:    pop     af
        push    hl
        ld      hl,T_FENW               ; " PNK-BRQ" and " pnk-brq"
        bit     3,a
        jr      z,.f31
        ld      hl,T_FENB
.f31:   and     7
        call    ADDA
        ld      a,(hl)
        pop     hl
        ld      (de),a
        inc     de
.f4:    inc     c
        djnz    .f1
        ld      a,l
        or      a
        jr      z,.f5
        add     a,'0'
        ld      (de),a
        inc     de
.f5:    ld      a,c
        sub     16                      ; the next rank down
        ld      c,a
        jr      c,.r2
        ld      a,'/'
        ld      (de),a
        inc     de
        jr      .r1
.r2:    dec     de                      ; (no '/' after rank 1: none was written)
        inc     de
        ld      a,' '
        ld      (de),a
        inc     de
        ld      a,(EDTMP)
        or      a
        ld      a,'w'
        jr      z,.s1
        ld      a,'b'
.s1:    ld      (de),a
        inc     de
        ld      a,' '
        ld      (de),a
        inc     de
        push    de                      ; castling: K on e1 with R on h1 / a1; k on e8 with r on h8 / a8
        ld      b,0
        ld      hl,UBRD + 4
        ld      a,(hl)
        cp      3
        jr      nz,.c2
        ld      a,(UBRD + 7)
        cp      6
        jr      nz,.c1
        ld      a,'K'
        ld      (de),a
        inc     de
        inc     b
.c1:    ld      a,(UBRD + 0)
        cp      6
        jr      nz,.c2
        ld      a,'Q'
        ld      (de),a
        inc     de
        inc     b
.c2:    ld      a,(UBRD + 60)
        cp      11
        jr      nz,.c4
        ld      a,(UBRD + 63)
        cp      14
        jr      nz,.c3
        ld      a,'k'
        ld      (de),a
        inc     de
        inc     b
.c3:    ld      a,(UBRD + 56)
        cp      14
        jr      nz,.c4
        ld      a,'q'
        ld      (de),a
        inc     de
        inc     b
.c4:    pop     hl
        ld      a,b
        or      a
        jr      nz,.c5
        ld      a,'-'
        ld      (de),a
        inc     de
.c5:    ld      hl,T_FENEND             ; " - 0 1"
        call    STRCPY
        xor     a
        ld      (de),a
        ret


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

