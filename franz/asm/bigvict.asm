; bigvict.asm: the captures of a side far below alpha. (c/movegen.c, generate_big_captures: the same moves in the same order)
;
; Only a bishop, a rook or a queen can still lift alpha. Instead of all captures those of the few such pieces are looked for, each
; from its own square, by the evasions' way of finding who reaches a square (evade.asm).
; GENBIG: D = alpha less the static score, at least 557. Z set: not done, a piece of the side stands on its seventh rank and a queening
; may be near.
GENBIG  LDY #$7840              ; order scores: a queen,
        CMPD #679
        BGE BV0
        LDY #$7040              ; also a rook,
        CMPD #584
        BGE BV0
        LDY #$6840              ; also a bishop
BV0     STY <EVDIR
        CMPD #1119              ; what the queen brings, with the margin
        BLT BV0A
        LDA #$FF                ; nothing is enough
        STA <EVDIR
BV0A    LDX #BRD+$60
        LDA <BLACKTM
        BEQ BV1
        LDX #BRD+$10
BV1     LDA ,X                  ; a slot has its colour in a bit: all eight squares at once
        ORA 1,X
        ORA 2,X
        ORA 3,X
        ORA 4,X
        ORA 5,X
        ORA 6,X
        ORA 7,X
        ANDA <KSLOT             ; (the king's slot is the colour bit)
        BNE BVNO
        LDA #G_CAPT
        STA <GMODE
        CLR <GFLAG
        CLR <EVUP
        LDU <LEND
        LDX #MVV+1
        LDB <EMASK
        ABX
        LDA #15
BV2     LDB ,X+
        CMPB <EVDIR
        BHS BV4
BV3     DECA
        BNE BV2
        STU <LEND
        LDA #1
        RTS
BV4     LDB PL-MVV-1,X
        BMI BV3
        PSHS A,X
        STB <EVCHK
        LDX #RATK               ; the king first, as the first slot
        NEGB
        LEAY B,X
        LDX #PL
        LDB <KSLOT
        LDB B,X
        LDA B,Y
        BITA #A_K
        BEQ BV5
        PSHS B
        LDB <EVCHK
        JSR EVAIM
        PULS B
        JSR EVH1
BV5     LDB <EVCHK
        JSR EVON
        PULS A,X
        BRA BV3
BVNO    CLRA
        RTS
