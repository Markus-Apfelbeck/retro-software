;==============================================================================
; textcold.asm - the key page and the title page's code, which run only between moves: kept in room the engine leaves.
;
; On the 48K that room is in two places inside the engine's file (8100h-BFFFh); the engine neither reads nor writes
; either (xaver/engine/src/vars.asm, ovl.asm):
;   ZXPAGE, 256 bytes, the page of the book walker, which Xaver IV's Spectrum builds do not have: this file;
;   ZXGAP .. ZXGAPE, between the code's end and the key tables: the rest of the key page, textkeys.asm.
; So the program fits 6900h-7FAFh beside the transposition table. On the 128K both files are one block (main.asm).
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
        IF MODEL128
        INCLUDE "textkeys.asm"
        ELSE
          DB 0FEh                       ; on at HELPT2 (textkeys.asm), in the engine's other free room
        ENDIF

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
        IF MODEL128
        ld      hl,T_NET                ; the network's size, which the engine's own name leaves out
        call    STRCPY
        ENDIF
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
        IF MODEL128
T_NET:    DB " NN32", 0                 ; a network of 32 sums for each side
        ENDIF

