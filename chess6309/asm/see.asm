; see.asm: exchanges on one square, and what the search asks about them. (c/see.c)

; LEAST: the least valuable piece of the side whose first slot is A that can capture on SQT, the first in the list among
; equals. Out: SBEST its value ($FF: none), SFROM its square. Pieces taken off the board are passed over. Clobbers all.
LEAST   LDU #PL
        LEAU A,U
        LEAX 16,U
        STX <GSAVE              ; the end of its sixteen slots
        LDA #$FF
        STA <SBEST
        LDY #RATK               ; Y + from: who can attack over (target - from)
        LDB <SQT
        NEGB
        LEAY B,Y
LE1     LDB ,U+
        BMI LE2
        LDA B,Y
        BNE LE4
LE2     CMPU <GSAVE
        BNE LE1
        RTS
LE4     ANDA KMASK-PL-1,U       ; a piece of a kind that reaches?
        BEQ LE2
        LDX #BRD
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
        CMPA #1
        BNE LE2
        RTS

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
        JSR INCHECK
        PULS A,X
        STA ,X
        LDB <TMP+7
        RTS
SOYES   LDB #1
        RTS

; INCHECK: is the side to move in check? TMP+7 and the flags: Z clear, yes.
INCHECK LDX #PL
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
        LDY <ATTV
        JSR ,Y
        BNE IC1
        CLR <TMP+7
        RTS
IC1     LDA #1
        STA <TMP+7
        RTS
; GAVECHK: the same for the enemy: does the move just made from this node give check?
GAVECHK LDX #PL
        LDB <EMASK
        LDB B,X
        LDX #BRD
        ABX
        LDY <CHILD
        JSR [ATTV,Y]
        RTS

; THREATS: Z clear: the piece that has just moved from this node attacks one of more worth, or one (pawns apart) that
; nothing defends.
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
        LDU #PL
        LDB <EMASK
        LEAU B,U
        LEAU 1,U                ; not the king
        LEAX 15,U
        STX <GSAVE
        LDY #SATK
        LDB <SQT
        NEGB
        LEAY B,Y                ; Y + square: attacks over (square - from)
TR1     LDB ,U+
        BMI TR2
        LDA B,Y
        ANDA <SDEPTH
        BNE TR3
TR2     CMPU <GSAVE
        BNE TR1
        CLRA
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
        BHI TRYES
        LDX #BRD                ; defended?
        LDB <SFROM
        ABX
        PSHS U,Y
        LDY <ATTV
        JSR ,Y
        PULS U,Y
        BNE TR2
TRYES   LDA #1
        RTS
