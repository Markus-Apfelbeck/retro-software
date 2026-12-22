; see.asm: exchanges on one square, and what the search asks about them. (c/see.c)

; LEAST: the least valuable piece of the side whose first slot is A that can capture on SQT, the first in the list among
; equals. Out: SBEST its value ($FF: none), SFROM its square. Pieces taken off the board are passed over. Clobbers all.
; Each slot has its own copy of the loop's body. A captured piece's square, $80, indexes the zeros below the table's page, so the
; one test of the table's byte passes it over too.
LEAST   LDB #1                  ; a pawn: nothing is cheaper
        STB <SLIM
; LEASTL: the same, but the first one found that is worth SLIM or less will do.
LEASTL  LDB #$FF
        STB <SBEST
        LDY #RATK               ; Y + from: who can attack over (target - from)
        LDB <SQT
        NEGB
        LEAY B,Y
        CMPA #$10
        LBNE LEASTB
LESLOT  MACRO                   ; slot
        LDB >PL+\1
        LDA B,Y
        BEQ .n\@
        ANDA >KMASK+\1          ; a piece of a kind that reaches?
        BEQ .n\@
        LDU #PL+\1+1
        JSR LE4
        LBEQ LERET
.n\@
        ENDM
        IF H6309
; Four slots with their squares in A, B, E and F by one load: 8 clocks where four loads take 16. A is used up first.
LEQUAD  MACRO                   ; first slot of four
        LDQ >PL+\1
        LDA A,Y
        BEQ .n0\@
        ANDA >KMASK+\1+0
        BEQ .n0\@
        LDB >PL+\1+0
        LDU #PL+\1+1
        JSR LE4
        LBEQ LERET
        LDB >PL+\1+1
.n0\@
        LDA B,Y
        BEQ .n1\@
        ANDA >KMASK+\1+1
        BEQ .n1\@
        LDU #PL+\1+2
        JSR LE4
        LBEQ LERET
.n1\@
        LDA E,Y
        BEQ .n2\@
        ANDA >KMASK+\1+2
        BEQ .n2\@
        LDB >PL+\1+2
        LDU #PL+\1+3
        JSR LE4
        LBEQ LERET
.n2\@
        LDA F,Y
        BEQ .n3\@
        ANDA >KMASK+\1+3
        BEQ .n3\@
        LDB >PL+\1+3
        LDU #PL+\1+4
        JSR LE4
        LBEQ LERET
.n3\@
        ENDM
LESIDE  MACRO                   ; first slot
        LEQUAD \1
        LEQUAD \1+4
        LEQUAD \1+8
        LEQUAD \1+12
        RTS
        ENDM
        ELSE
LESIDE  MACRO                   ; first slot
        LESLOT \1
        LESLOT \1+1
        LESLOT \1+2
        LESLOT \1+3
        LESLOT \1+4
        LESLOT \1+5
        LESLOT \1+6
        LESLOT \1+7
        LESLOT \1+8
        LESLOT \1+9
        LESLOT \1+10
        LESLOT \1+11
        LESLOT \1+12
        LESLOT \1+13
        LESLOT \1+14
        LESLOT \1+15
        RTS
        ENDM
        ENDIF
LEASTW  LESIDE $10
LSIZE   EQU (*-1-LEASTW)/16      ; a slot's copy (HEADS, init.asm)
LERET   RTS
LE2     LDA #1                  ; Z clear: go on
        RTS
LE4     LDX #BRD
        ABX
        TST ,X
        BEQ LE2                 ; taken off earlier in this exchange
        STA <TMP+6
        LDA SEEV-PL-1,U
        CMPA <SBEST
        BHS LE2
        STA <TMP+7
        LDA <TMP+6
        BITA #A_FAR
        BEQ LE6
        STB <TMP+5              ; the way there must be empty
        LDA <SQT
        SUBA <TMP+5
        LDY #DIRT
        LDA A,Y
        STA <TMP+4
        LDY #RATK
        LDB <SQT
        NEGB
        LEAY B,Y
        LDB #BRD&255            ; the target's low address: the board lies within one page
        ADDB <SQT
        STB <TMP+6
LE5     LDA <TMP+4
        LEAX A,X
        TFR X,D
        CMPB <TMP+6
        BEQ LE5B
        LDB ,X
        BEQ LE5
        BRA LE2
LE5B    LDB <TMP+5
LE6     LDA <TMP+7
        STA <SBEST
        STB <SFROM
        CMPA <SLIM              ; Z set: good enough
        BHI LE2
        CLRA
        RTS
LEASTB  LESIDE $20

; EXCHNG: what the capture from A to B wins or loses, in pawns: A, and the flags. Keeps MOVE; clobbers the rest.
EXCHNG  STB <SQT
        PSHS A
        LDX #BRD
        LDB B,X
        LDX #SEEV
        LDA B,X
        STA <SGAIN              ; the victim (0 on an empty square)
        LDX #BRD
        LDA ,S
        LDB A,X
        LDX #SEEV
        LDA B,X
        STA <SNEXT
        CLR <SDEPTH
        TFR DP,A
        LDB #SOFFS
        TFR D,X
        STX <SOFF
        LDA <EMASK              ; the enemy answers: its first slot is its colour bit
        STA <SSIDE
        PULS A
EX1     LDX #BRD                ; the capturer comes off, square and slot are kept
        LDB A,X
        CLR A,X
        LDX <SOFF
        STD ,X++
        STX <SOFF
        LDA <SSIDE
        JSR LEAST
        LDB <SBEST
        CMPB #$FF
        BEQ EX5
        LDB <SDEPTH
        INCB
        STB <SDEPTH
        TFR DP,A
        PSHS B
        ADDB #SGAIN
        TFR D,X
        PULS B
        LDA <SNEXT
        SUBA -1,X
        STA ,X
        BPL EX2
        LDB -1,X
        BGT EX5                 ; the capture before was already too good to answer
EX2     LDA <SBEST
        STA <SNEXT
        LDA <SSIDE
        EORA #$30
        STA <SSIDE
        LDA <SFROM
        BRA EX1
EX5     LDU <SOFF               ; everything back
        TFR DP,A
        LDB #SOFFS
        PSHS D
EX6     LDD ,--U
        LDX #BRD
        STB A,X
        CMPU ,S
        BNE EX6
        LEAS 2,S
        LDB <SDEPTH             ; back up: each side may stop when going on loses
        BEQ EX9
        TFR DP,A
        ADDB #SGAIN
        TFR D,X
EX7     LDA -1,X                ; stop = -gain[d - 1]; gain[d - 1] = -max(stop, gain[d])
        NEGA
        CMPA ,X
        BGE EX8
        LDA ,X
EX8     NEGA
        STA ,-X
        DEC <SDEPTH
        BNE EX7
EX9     LDA <SGAIN
        RTS

; LOSS: does the capture at LCUR (no special move) lose material, and does an enemy piece stand ready to retake at all? Z clear: yes.
; The sign of the exchange is known at the first retaker worth less than the capturer costs beyond its victim, so most
; captures are settled by one pass that stops there, and by none if the victim is worth as much as the capturer.
LOSS    LDX <LCUR
        LDD ,X
        STB <SQT
        STA <SFIRST
        LDX #BRD
        LDB B,X
        LDX #SEEV
        LDA B,X
        STA <SSWAP
        LDX #BRD
        LDB <SFIRST
        ABX
        LDB ,X
        STB <SFIRST+1
        CLR ,X                  ; the capturer has left its square
        LDX #SEEV
        LDA B,X
        SUBA <SSWAP
        LBLS LOFINE
        STA <SSWAP              ; what the retaker must be worth less than
        DECA
        BNE LO1
        INCA
LO1     STA <SLIM
        LDA <SSWAP              ; a pawn retakes: settled, if the capturer costs two pawns more than its victim
        CMPA #1
        BEQ LO1C
        LDX #BRD
        LDB <SQT
        ABX
        LDA <BLACKTM
        BEQ LO1A
        LEAX -32,X
LO1A    LDY #KMASK
        LDB 15,X
        BITB <EMASK
        BEQ LO1B
        LDA B,Y
        BITA #A_WP+A_BP
        LBNE LOFOUL
LO1B    LDB 17,X
        BITB <EMASK
        BEQ LO1C
        LDA B,Y
        BITA #A_WP+A_BP
        LBNE LOFOUL
LO1C    EQU *
        LDA <EMASK
        JSR LEASTL
        JSR LOBACK
        LDA <SBEST
        CMPA #$FF
        LBEQ LO9
        LDX #DIRT               ; a retaker behind the capturer does not count until another has taken: (c/search.c, loses)
        LDB <SQT
        SUBB <SFIRST
        LDA B,X
        BEQ LO2
        LDB <SQT
        SUBB <SFROM
        CMPA B,X
        BEQ LO3
LO2     LDA <SBEST
        CMPA <SSWAP
        BLO LOYES
        BRA LO4
LO3     LDX #BRD
        LDB <SQT
        ABX
        LDY <ATTV
        JSR ,Y
        BEQ LO9
        BRA LO2
; On by turns: SSWAP is what the side to take has to win back, SDEPTH 1 while the first capturer's side stands well.
LO4     SUBA <SSWAP
        STA <SSWAP
        CLR <SDEPTH
        LDA <EMASK
        STA <SSIDE
        STS <SOFF
        LDX #BRD
        LDB <SFIRST
        CLR B,X
LO5     LDX #BRD                ; the last one to take leaves its square
        LDB <SFROM
        ABX
        LDA ,X
        CLR ,X
        PSHS A,X
        LDA <SDEPTH
        EORA #1
        STA <SDEPTH
        ADDA <SSWAP
        DECA
        BNE LO6
        INCA
LO6     STA <SLIM
        LDA <SSIDE
        EORA #$30
        STA <SSIDE
        JSR LEASTL
        LDA <SBEST
        CMPA #$FF
        BEQ LO7
        SUBA <SSWAP
        STA <SSWAP
        CMPA <SDEPTH
        BGE LO5
        BRA LO8
LO7     LDA <SDEPTH             ; nobody takes: it stays as it was
        EORA #1
        STA <SDEPTH
LO8     PULS A,X
        STA ,X
        CMPS <SOFF
        BNE LO8
        BSR LOBACK
        LDA <SDEPTH
        BEQ LOYES
        CLRA
LO9     RTS
LOYES   LDA #1
        RTS
LOFOUL  BSR LOBACK
        LDA #1
        RTS
LOFINE  BSR LOBACK
        CLRA
        RTS
LOBACK  LDX #BRD
        LDB <SFIRST
        ABX
        LDA <SFIRST+1
        STA ,X
        RTS

; SOUND: the side to move is in check by the move just made (in the parent's page). Z clear: the check is worth a ply
; more: the checking piece cannot simply be taken, or another piece gives check as well.
SOUND   TFR DP,A                ; the parent's move
        DECA
        CLRB
        TFR D,X
        LDA MTO,X
        ANDA #$77
        STA <SQT
        LDB MCAP,X
        LDX #SEEV
        LDA B,X
        STA <SCORE              ; the value of what it took
        LDA <KSLOT
        JSR LEAST
        LDA <SBEST
        CMPA #$FF
        BEQ SOYES
        LDA <SFROM
        LDB <SQT
        JSR EXCHNG
        BLE SOYES
        CMPA <SCORE
        BLS SOYES
        LDX #BRD
        LDB <SQT
        ABX
        LDA ,X
        PSHS A,X
        CLR ,X
        LDX #PL                 ; without it: still in check?
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
        LDY <ATTV
        JSR ,Y
        PSHS CC
        LDA 1,S
        LDX 2,S
        STA ,X
        PULS CC
        LEAS 3,S
        RTS
SOYES   LDB #1
        RTS

; THREATS: does the piece that has just moved from this node attack one of more worth, or one (pawns apart) that nothing
; defends? A part of the loop of the moves: it goes on at PLY8 if so, else at LATE (search.asm).
THREATS LDA <MTO
        ANDA #$77
        STA <SQT                ; here the square it attacks from
        LDB <MSLOT
        LDX #SEEV
        LDA B,X
        STA <SNEXT
        LDX #KMASK
        LDA B,X
        STA <SDEPTH
        BITA #A_WP+A_BP+A_N     ; a pawn or a knight: its few squares are looked at, not fifteen pieces
        LBNE TRNEAR
        LDY #SATK
        LDB <SQT
        NEGB
        LEAY B,Y                ; Y + square: attacks over (square - from); zeros below the page for captured pieces
        LDA <BLACKTM
        LBNE THRW
TRSLOT  MACRO                   ; slot
        LDB >PL+\1
        LDA B,Y
        BEQ .n\@
        ANDA <SDEPTH
        BEQ .n\@
        LDU #PL+\1+1
        JSR TR3
        LBNE TRYES
.n\@
        ENDM
        IF H6309
TRQUAD  MACRO                   ; first slot of four
        LDQ >PL+\1
        LDA A,Y
        BEQ .n0\@
        ANDA <SDEPTH
        BEQ .n0\@
        LDB >PL+\1+0
        LDU #PL+\1+1
        JSR TR3
        LBNE TRYES
        LDB >PL+\1+1
.n0\@
        LDA B,Y
        BEQ .n1\@
        ANDA <SDEPTH
        BEQ .n1\@
        LDU #PL+\1+2
        JSR TR3
        LBNE TRYES
.n1\@
        LDA E,Y
        BEQ .n2\@
        ANDA <SDEPTH
        BEQ .n2\@
        LDB >PL+\1+2
        LDU #PL+\1+3
        JSR TR3
        LBNE TRYES
.n2\@
        LDA F,Y
        BEQ .n3\@
        ANDA <SDEPTH
        BEQ .n3\@
        LDB >PL+\1+3
        LDU #PL+\1+4
        JSR TR3
        LBNE TRYES
.n3\@
        ENDM
TRSIDE  MACRO                   ; first slot; the king is left out
        TRQUAD \1+1
        TRQUAD \1+5
        TRQUAD \1+9
        TRSLOT \1+13
        TRSLOT \1+14
        TRSLOT \1+15
        JMP LATE
        ENDM
        ELSE
TRSIDE  MACRO                   ; first slot; the king is left out
        TRSLOT \1+1
        TRSLOT \1+2
        TRSLOT \1+3
        TRSLOT \1+4
        TRSLOT \1+5
        TRSLOT \1+6
        TRSLOT \1+7
        TRSLOT \1+8
        TRSLOT \1+9
        TRSLOT \1+10
        TRSLOT \1+11
        TRSLOT \1+12
        TRSLOT \1+13
        TRSLOT \1+14
        TRSLOT \1+15
        JMP LATE
        ENDM
        ENDIF
THRB    TRSIDE $20
TSIZE   EQU (*-3-THRB)/15
TRYES   JMP PLY8
; TRCELL step: an enemy piece there? TR3 judges it. X = BRD + the piece's square, kept on the stack for the way back.
TRCELL  MACRO
        LDB \1,X
        BITB <EMASK
        BEQ .n\@
        JSR TRONE
        LBNE TRYES
        LDX <SOFF
.n\@
        ENDM
TRNEAR  LDX #BRD
        LDB <SQT
        ABX
        STX <SOFF
        BITA #A_N
        BNE TRN1
        BITA #A_WP
        BEQ TRN2
        TRCELL 15
        TRCELL 17
        JMP LATE
TRN2    TRCELL -15
        TRCELL -17
        JMP LATE
TRN1    TRCELL 33
        TRCELL 31
        TRCELL 18
        TRCELL 14
        TRCELL -14
        TRCELL -18
        TRCELL -31
        TRCELL -33
        JMP LATE
TRONE   LDU #PL+1               ; B = the slot: its square, U = the entry behind its own
        CLRA
        LEAU D,U
        LDB -1,U
        BRA TR3                 ; (A = 0: no way to walk)
TR2     CLRA                    ; not this one
        RTS
TR3     STB <SFROM
        PSHS A
        LDA SEEV-PL-1,U
        STA <SBEST
        CMPA #2
        PULS A
        BLO TR2
        BITA #A_FAR
        BEQ TR5
        SUBB <SQT               ; the way there
        LDX #DIRT
        LDA B,X
        LDX #BRD
        LDB <SQT
        ABX
        LDB <SFROM
        ADDB #BRD&255
        STB <TMP+6
        STA <TMP+5
TR4     LDA <TMP+5
        LEAX A,X
        TFR X,D
        CMPB <TMP+6
        BEQ TR5
        LDB ,X
        BEQ TR4
        BRA TR2
TR5     LDA <SBEST
        CMPA <SNEXT
        BHI TR6
        LDX #BRD                ; defended?
        LDB <SFROM
        ABX
        PSHS U,Y
        LDY <ATTV
        JSR ,Y
        PULS U,Y
        BNE TR2
TR6     LDA #1
        RTS
THRW    TRSIDE $10
