;==============================================================================
; textwarm.asm - the title page's text and the set-up's FEN writer: on the 48K in the program (2026.3: the engine's
; free bytes, ZXGAP .. ZXGAPE, shrank by 224 bytes with Xaver III.1's FSPD2 and FSEEO, and textcold.asm keeps only
; what fits there), on the 128K with the rest of the cold block in bank 0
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


