; textname.asm - the title page's second half (texttitle.asm): TITLEN, the engine's line and the wait for a key, after ENG_INIT
TITLEN: ld      de,MSGBUF               ; the engine's name
        ld      hl,T_ENGINE
        call    STRCPY
        ld      hl,(ENAME)
        call    STRCPY
        IF MODEL128 || NET48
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
          IF NET3
T_NET:    DB " NNUE 32", 0              ; a network of 32 sums for each side
          ELSE
T_NET:    DB " NN32", 0                 ; the same, as 2026.6 writes it
          ENDIF
        ELSEIF NET48
          DS 6                          ; (free: T_NET is behind the title's text, start48n.asm)
        ENDIF
