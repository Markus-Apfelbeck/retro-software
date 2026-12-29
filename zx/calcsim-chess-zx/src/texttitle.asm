; texttitle.asm - the title page's code: on the 48K with the network in the engine's room ZXGAP, else at the end of textcold.asm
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
