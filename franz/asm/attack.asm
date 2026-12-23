; attack.asm: included once for each colour (PREFIX W, B): does this colour attack a square?
; Before the include: ATK = the colour's bit in a slot, KINGS = its king's slot, PAWNA, PAWNB = the steps from the square to
; where its pawns attack from, PAWNBIT = its pawns' A_ bit.

; ATTACK: is the square B (X = BRD + B) attacked? Z clear: yes. Clobbers A, B, Y.
RAY     MACRO
        LDB (\1),X
        BNE .h\@
        LDB 2*(\1),X
        BNE .h\@
        LDB 3*(\1),X
        BNE .h\@
        LDB 4*(\1),X
        BNE .h\@
        LDB 5*(\1),X
        BNE .h\@
        LDB 6*(\1),X
        BNE .h\@
        LDB 7*(\1),X
        BEQ .n\@
.h\@    BITB #ATK
        BEQ .n\@
        LDA B,Y
        BITA #\2
        BEQ .n\@
        RTS                     ; (Z clear)
.n\@
        ENDM

ATTACK  SUBB >PL+KINGS
        LDY #SATK
        LDA B,Y
        BITA #A_K
        BNE YES1
        LDY #KMASK
        LDB PAWNA,X
        BITB #ATK
        BEQ A1
        LDA B,Y
        BITA #PAWNBIT
        BNE YES1
A1      LDB PAWNB,X
        BITB #ATK
        BEQ A2
        LDA B,Y
        BITA #PAWNBIT
        BNE YES1
A2      LDB 33,X
        BITB #ATK
        BNE N1
A3      LDB 31,X
        BITB #ATK
        BNE N2
A4      LDB 18,X
        BITB #ATK
        BNE N3
A5      LDB 14,X
        BITB #ATK
        BNE N4
A6      LDB -14,X
        BITB #ATK
        BNE N5
A7      LDB -18,X
        BITB #ATK
        BNE N6
A8      LDB -31,X
        BITB #ATK
        BNE N7
A9      LDB -33,X
        BITB #ATK
        BNE N8
        BRA A10
YES1    LDA #1
        RTS
N1      LDA B,Y
        BITA #A_N
        BEQ A3
        RTS
N2      LDA B,Y
        BITA #A_N
        BEQ A4
        RTS
N3      LDA B,Y
        BITA #A_N
        BEQ A5
        RTS
N4      LDA B,Y
        BITA #A_N
        BEQ A6
        RTS
N5      LDA B,Y
        BITA #A_N
        BEQ A7
        RTS
N6      LDA B,Y
        BITA #A_N
        BEQ A8
        RTS
N7      LDA B,Y
        BITA #A_N
        BEQ A9
        RTS
N8      LDA B,Y
        BITA #A_N
        BEQ A10
        RTS
A10     RAY 16,A_ORTH
        RAY -16,A_ORTH
        RAY 1,A_ORTH
        RAY -1,A_ORTH
        RAY 17,A_DIAG
        RAY 15,A_DIAG
        RAY -17,A_DIAG
        RAY -15,A_DIAG
        CLRA
        RTS
