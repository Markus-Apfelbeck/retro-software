; search.asm: the search below the root. (c/search.c; the names of its parts are the same.)

; ==== a child =========================================================================================================
; CALL: searches the node after MOVE to the depth A with the window turned round. Out: D = its score from here.
CALL    LDY <CHILD
        STA DEPTH,Y
        BNE CA1
        LDB <SPLIT              ; the quiescence's plies: 0 below a full-width node
        BNE CA0
        LDB <QPLY
        INCB
        BRA CA0A
CA0     CLRB
CA0A    STB QPLY,Y
        IF H6309
CA1     LDD <BETA
        NEGD
        STD ALPHA,Y
        LDD <ALPHA
        NEGD
        STD BETA,Y
        ELSE
CA1     LDD <BETA
        COMA
        NEGB
        SBCA #255
        STD ALPHA,Y
        LDD <ALPHA
        COMA
        NEGB
        SBCA #255
        STD BETA,Y
        ENDIF
        LDD <LEND
        LDX <SEND
        STD LEND,Y
        STX SEND,Y
        LDA <CHILD
        PSHS DP
        TFR A,DP
        BSR SEARCH
        PULS DP
        IF H6309
        NEGD
        ELSE
        COMA
        NEGB
        SBCA #255
        ENDIF
        RTS

; ==== SEARCH ==========================================================================================================
; The node in DP: its state (make), ALPHA, BETA, DEPTH, LEND, SEND, QPLY. Out: D = the score, within the window or at its
; edge; a quiescence node's static score may lie above BETA.
SEARCH  LDX >NODES+2
        LEAX 1,X
        STX >NODES+2
        BNE SE0
        LDX >NODES
        LEAX 1,X
        STX >NODES
SE0     LDA <HMC
        CMPA #4
        BLO SE2
        CMPA #100
        BLO SE1
        JSR INCHECK
        BEQ SEDRAW
SE1     JSR REPEAT
        BNE SEDRAW
SE2     TFR DP,A
        CMPA #(FRAMES>>8)+40
        LBHS EVAL
        LDD <LEND
        CMPD #MVWLIM
        LBHS EVAL
        STD <LCUR
        LDD <SEND
        STD <SCUR
        CLRA
        STA <NFLAGS
        STA <LEGAL
        STA <FUTON
        STA <PUTOFF
        LDD #$FFFF
        STD <TRIED
        STD <BESTM
        LDA <DEPTH
        BNE FULL
        LDA <QPLY               ; the quiescence
        BNE QS1
        JSR INCHECK
        BEQ QS1
        LDA #F_CHECK            ; the reply to a check: every move, no standing pat
        STA <NFLAGS
        JSR NOKILL
        LDA #G_ALL
        JSR GEN
        JMP LOOP
SEDRAW  CLRA
        CLRB
        RTS
QS1     JSR EVAL
        CMPD <BETA
        BLT QS2
        RTS
QS2     STD <STAND
        CMPD <ALPHA
        BLE QS3
        STD <ALPHA
QS3     LDA <QPLY
        BEQ QS4
        JSR INCHECK
        BEQ QS4
        LDA #F_CHECK
        STA <NFLAGS
QS4     JSR NOKILL
        JSR CAPTS
        JMP LOOP

FULL    JSR INCHECK
        BEQ FU1
        LDA #F_CHECK
        STA <NFLAGS
        JSR SOUND
        BEQ FU1
        INC <DEPTH
FU1     JSR PROBE
        BEQ FU2
        LDD <SCORE
        RTS
FU2     LDA <NFLAGS
        LBNE FU8
        LDA <DEPTH              ; reverse futility
        CMPA #3
        BHI FU4
        LDD <BETA
        CMPD #MATEB
        BGE FU4
        CMPD #-MATEB
        BLE FU4
        JSR EVAL
        STD <SCORE
        LDA <DEPTH
        LDB #100
        MUL
        PSHS D
        LDD <SCORE
        SUBD ,S++
        CMPD <BETA
        BLT FU4
FUBETA  LDD <BETA
        RTS
FU4     JSR NULLMV
        BNE FUBETA
        LDA <DEPTH
        CMPA #1
        BNE FU8
        STA <FUTON
        JSR EVAL
        ADDD #150
        STD <FUTB
FU8     JSR SETKIL
; the table's move, looked for among its own piece's moves
        LDA <TTMOVE
        CMPA #$FF
        BEQ TT9
        LDX #BRD
        LDB A,X
        BLE TT9
        BITB <EMASK
        BNE TT9
        JSR GENONE
        LDX <LCUR
TT1     CMPX <LEND
        BEQ TT8
        LDD ,X++
        ANDA #$77
        ANDB #$77
        CMPD <TTMOVE
        BNE TT1
        LDD -2,X
        LDX <LCUR
        STD ,X++
        STX <LEND
        LDX <SCUR
        LDA #$FF
        STA ,-X
        STX <SEND
        LDD <TTMOVE
        STD <TRIED
        LDA <NFLAGS
        ORA #F_CAPTS+F_QUIET
        STA <NFLAGS
        BRA LOOP
TT8     LDX <LCUR
        STX <LEND
        LDX <SCUR
        STX <SEND
TT9     LDA <NFLAGS
        ORA #F_QUIET
        STA <NFLAGS
        JSR CAPTS
        JSR FIRST

; ==== the moves ========================================================================================================
LOOP    LDX <LCUR
        CMPX <LEND
        LBEQ STAGE
        LDA <NFLAGS
        BMI LP1
        JSR PICK
        BNE LP1
        LDA <NFLAGS
        ORA #F_SORTD
        STA <NFLAGS
LP1     LDA <DEPTH
        BNE LP2
        JSR QVERD
        BEQ PLAY
        CMPA #1
        LBEQ NEXT
        LDD <ALPHA              ; nothing further on can lift alpha
        RTS
LP2     LDA <NFLAGS             ; a losing capture waits
        ANDA #F_QUIET+F_CHECK
        CMPA #F_QUIET
        BNE LP3
        LDA <PUTOFF
        CMPA #7
        BHS LP3
        JSR LOSES
        BEQ LP3
        INC <PUTOFF
        LDX <SCUR
        CLR -1,X
        JMP NEXT
LP3     LDA <FUTON              ; futility
        BEQ PLAY
        LDA <LEGAL
        BEQ PLAY
        LDX <LCUR
        LDA ,X
        BPL LP4
        ANDA #$88               ; special: only castling counts as quiet
        LDB 1,X
        ANDB #$88
        CMPD #$8800
        BNE PLAY
LP4     LDX <SCUR
        LDB -1,X
        CMPB #$40
        BHS PLAY
        LDD <ALPHA
        CMPD <FUTB
        BLT PLAY
        LDX <SCUR
        LDB -1,X
        LBEQ DONE               ; only scores of 0 are left, all of them quiet
        JMP NEXT

PLAY    LDX <LCUR
        LDD ,X
        JSR MAKE
        LDX #PL                 ; the mover's king
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
        LDY <ATTV
        JSR ,Y
        BEQ PLY1
        JSR UNMAKE
        JMP NEXT
PLY1    LDA <LEGAL
        BNE PLY2
        LDB <DEPTH
        STB <SPLIT
PLY2    INCA
        STA <LEGAL
        CMPA #4                 ; late quiet moves less deep
        BLO PLY8
        LDA <DEPTH
        CMPA #2
        BLO PLY8
        LDA <NFLAGS
        BITA #F_CHECK
        BNE PLY8
        LDA <MCAP
        BNE PLY8
        LDD <MOVE
        BPL PLY3
        ANDA #$88
        ANDB #$88
        CMPD #$8800
        BNE PLY8
PLY3    LDX <SCUR
        LDA -1,X
        CMPA #$37
        BHS PLY8
        JSR GAVECHK
        BNE PLY8
        JSR LATE
        BEQ PLY8
        NEGA
        DECA
        ADDA <DEPTH
        JSR CALL
        CMPD <ALPHA
        BLE PLY9
PLY8    LDA <DEPTH
        BEQ PLY8A
        DECA
PLY8A   JSR CALL
PLY9    STD <SCORE
        JSR UNMAKE
        LDD <SCORE
        CMPD <ALPHA
        BLE NEXT
        CMPD <BETA
        BGE CUT
        STD <ALPHA
        LDD <MOVE
        ANDA #$77
        ANDB #$77
        STD <BESTM
NEXT    LDX <LCUR
        LEAX 2,X
        STX <LCUR
        LDX <SCUR
        LEAX -1,X
        STX <SCUR
        JMP LOOP

CUT     JSR REMEMB
        LDD <BETA
        STD <SCORE
        LDD <MOVE
        ANDA #$77
        ANDB #$77
        TFR D,X
        LDB #BOUNDL
        JSR TSTORE
        LDD <BETA
        RTS

; ==== the stage is done ===============================================================================================
STAGE   LDA <NFLAGS
        BITA #F_CAPTS
        BEQ SG1
        ANDA #F_CHECK+F_QUIET
        STA <NFLAGS
        JSR SETKIL
        JSR CAPTS
        JSR DROP
        JMP LOOP
SG1     BITA #F_QUIET
        BEQ DONE
        ANDA #F_CHECK
        STA <NFLAGS
        JSR SETKIL
        LDX <LCUR               ; where the captures end
        LDY <SCUR
        PSHS X,Y
        LDA <FUTON
        BEQ SG4
        LDA <LEGAL
        BEQ SG4
        LDD <ALPHA
        CMPD <FUTB
        BLT SG4
        JSR SEVENTH
        BNE SG4
        CLR <FUTON
        CLR <PUTOFF
        LDA #G_CHECK
        BRA SG5
SG4     LDA #G_QUIET
SG5     JSR GEN
        JSR DROP
        PULS X,Y
        LDA <PUTOFF
        LBEQ LOOP
        LDU <LEND               ; the captures put off, the last first, behind the quiet moves
SG6     LEAX -2,X
        LDA ,Y+
        BNE SG6
        LDD ,X
        STD ,U++
        STU <LEND
        LDU <SEND
        CLR ,-U
        STU <SEND
        LDU <LEND
        DEC <PUTOFF
        BNE SG6
        JMP LOOP

DONE    LDA <LEGAL
        BNE DN3
        LDA <DEPTH
        BNE DN1
        LDA <QPLY
        BNE DN3
        LDA <NFLAGS
        BITA #F_CHECK
        BEQ DN3
DN1     LDA <NFLAGS
        BITA #F_CHECK
        LBEQ SEDRAW
        JSR PLYNO
        ADDD #-MATE
        RTS
DN3     LDX <BESTM
        LDB #BOUNDX
        CMPX #$FFFF
        BNE DN4
        LDB #BOUNDU
DN4     LDY <ALPHA
        STY <SCORE
        JSR TSTORE
        LDD <ALPHA
        RTS

; ==== parts ============================================================================================================

; CAPTS: the captures and queenings. NFLAGS learns of a queening.
CAPTS   CLR >QUEENED
        JSR GENCAPT
        LDA >QUEENED
        BEQ CPT1
        LDA <NFLAGS
        ORA #F_QUEEN
        STA <NFLAGS
CPT1    RTS

SETKIL  LDD <K1
        STD <KIL1
        LDD <K2
        STD <KIL2
        RTS
NOKILL  LDD #$FFFF
        STD <KIL1
        STD <KIL2
        RTS

; SEVENTH: Z clear: a pawn of the side to move stands on its seventh rank.
SEVENTH LDX #BRD+$60
        LDA <BLACKTM
        BEQ SV1
        LDX #BRD+$10
SV1     LDY #KMASK
        LDA #8
SV2     LDB ,X+
        BEQ SV3
        BITB <EMASK
        BNE SV3
        LDB B,Y
        BITB #A_WP+A_BP
        BNE SV9
SV3     DECA
        BNE SV2
SV9     RTS

; FIRST: the table's move, if it is in the list, gets the highest score.
FIRST   LDA <TTMOVE
        CMPA #$FF
        BEQ FI9
        LDX <LCUR
        LDY <SCUR
FI1     CMPX <LEND
        BEQ FI9
        LEAY -1,Y
        LDD ,X++
        ANDA #$77
        ANDB #$77
        CMPD <TTMOVE
        BNE FI1
        LDA #$FF
        STA ,Y
FI9     RTS

; DROP: the table's move, searched already, leaves the new list; the last entry takes its place.
DROP    LDA <TRIED
        CMPA #$FF
        BEQ DR9
        LDX <LCUR
        LDY <SCUR
DRP1    CMPX <LEND
        BEQ DR9
        LEAY -1,Y
        LDD ,X++
        ANDA #$77
        ANDB #$77
        CMPD <TRIED
        BNE DRP1
        LDD -2,X                ; not a promotion to less than a queen
        BPL DRP2
        ANDA #$88
        ANDB #$88
        CMPD #$8000
        BEQ DRP2
        CMPD #$8800
        BEQ DRP2
        CMPD #$8888
        BNE DRP1
DRP2    LDU <LEND
        LDD ,--U
        STU <LEND
        STD -2,X
        LDU <SEND
        LDA ,U+
        STU <SEND
        STA ,Y
DR9     RTS

; PICK: the best of the rest to the front, the first among equals. Out: A = its score, and the flags.
PICK    LDX <SCUR
        LDA ,-X                 ; the best so far
        LEAY ,X                 ; and where
PK1     CMPX <SEND
        BEQ PK3
        CMPA ,-X
        BHS PK1
        LDA ,X
        LEAY ,X
        BRA PK1
PK3     LDX <SCUR
        LEAX -1,X
        PSHS Y                  ; swap the scores
        CMPX ,S
        BEQ PK9
        LDB ,X
        STB ,Y
        STA ,X
        TFR X,D
        SUBD ,S                 ; how many entries on: two bytes each
        LSLB
        ROLA
        LDX <LCUR
        LEAU D,X
        LDY ,X
        LDD ,U
        STD ,X
        STY ,U
        LDX <SCUR
        LDA -1,X
PK9     LEAS 2,S
        TSTA
        RTS

; REPEAT: Z clear: the position has occurred since the last irreversible move.
REPEAT  LDA #4
        STA <TMP
RP1     TFR DP,A
        SUBA <TMP
        CMPA #FRAMES>>8
        BLO RP5
        CLRB
        TFR D,X
        LDD ,X
        CMPD <KEY
        BNE RP3
        LDD 2,X
        CMPD <KEY+2
        BNE RP3
        LDA #1
        RTS
RP3     LDA <TMP
        ADDA #2
        STA <TMP
        CMPA <HMC
        BLS RP1
RP4     CLRA
        RTS
RP5     NEGA                    ; positions of the game before the root
        ADDA #FRAMES>>8
        PSHS A
        LDA >GAMELEN
        SUBA ,S+
        BLO RP4
        LDB #4
        MUL
        ADDD #GKEYS
        TFR D,X
        LDD ,X
        CMPD <KEY
        BNE RP3
        LDD 2,X
        CMPD <KEY+2
        BNE RP3
        LDA #1
        RTS

; REMEMB: a quiet move has cut the node off: its history, the killers. The move is back.
REMEMB  LDA <MCAP
        BNE RM9
        LDD <MOVE
        BPL RM1
        ANDA #$88
        ANDB #$88
        CMPD #$8800
        BNE RM9
        LDD <MOVE
        ANDA #$77
        ANDB #$77
RM1     STD <TMP
        LDX #CODES
        LDB <MSLOT
        LDA B,X
        LDB #128
        MUL
        ADDD #HIST
        TFR D,X
        LDB <TMP+1
        ABX
        LDB <DEPTH
        CMPB #8
        BLO RM2
        LDB #8
RM2     LDY #SQUARES
        LDA B,Y
        ADDA ,X
        CMPA #$36
        BLS RM3
        LDA #$36
RM3     STA ,X
        LDD <TMP
        CMPD <K1
        BEQ RM9
        LDX <K1
        STX <K2
        STD <K1
RM9     RTS
SQUARES FCB 0,1,4,9,16,25,36,49,54

; LATE: A = the plies the late move just made is searched less deep, and the flags.
LATE    JSR THREATS
        BNE LT0
        LDB #1
        LDA <DEPTH
        SUBA #3
        BLO LT5
        CMPA #4
        BLS LT1
        LDA #4
LT1     LDX #LATE2
        LEAX A,X
        LDA <LEGAL
        CMPA ,X
        BLO LT5
        INCB
        CMPA 5,X
        BLO LT5
        INCB
LT5     LDA <DEPTH
        DECA
        PSHS B
        CMPA ,S+
        BLO LT6
        TFR B,A
LT6     TSTA
        RTS
LT0     CLRA
        RTS
LATE2   FCB 18,10,7,6,5
        FCB 255,255,255,24,19

; VICTIM: B = the kind captured by the word at LCUR, 0 for none; X = LCUR.
; QVERD: what the quiescence does with the move at LCUR: A = 0 search it, 1 leave it out, 2 end the node; and the flags.
QVERD   LDA <NFLAGS
        BITA #F_CHECK
        BNE QV0
        LDX <LCUR
        LDD ,X
        BPL QV1
        ANDA #$88
        ANDB #$88
        CMPD #$8000
        BNE QV0                 ; a promotion
        LDB #1                  ; e.p.
        BRA QV2
QV0     CLRA
        RTS
QV1     LDY #BRD
        LDB B,Y
        BEQ QV0
        LDY #CODES
        LDB B,Y
        ANDB #7
QV2     LDY #DELTA
        LSLB
        LEAY B,Y
        LDD ,Y                  ; its value and the margin
        ADDD <STAND
        STD <TMP
        LDD <ALPHA
        CMPD <TMP
        BGE QV5
        LDA ,X                  ; the capturing piece
        ANDA #$77
        LDX #BRD
        LDB A,X
        LDX #CODES
        LDB B,X
        ANDB #7
        LSLB
        LDX #DELTA
        ABX
        LDD ,Y
        CMPD ,X
        BGE QV0
        BSR DEFEND
        BEQ QV0
        BSR LOSS
        BMI QV7
        BRA QV0
QV5     LDA <NFLAGS             ; alpha is out of reach, and so for the captures behind it, except a queening
        BITA #F_QUEEN
        BNE QV7
        LDX <SCUR
        LDA -1,X
        CMPA #$FF
        BEQ QV7
        LDA #2
        RTS
QV7     LDA #1
        RTS
; DEFEND: Z clear: the target of the move at LCUR is attacked by the enemy.
DEFEND  LDX <LCUR
        LDB 1,X
        ANDB #$77
        LDX #BRD
        ABX
        LDY <ATTV
        JMP ,Y
; LOSS: A = the exchange of the capture at LCUR, and the flags.
LOSS    LDX <LCUR
        LDD ,X
        ANDA #$77
        ANDB #$77
        JMP EXCHNG
DELTA   FDB 200,300,557,200,200,584,679,1119

; LOSES: Z clear: the capture at LCUR loses material. By its order score: 8 * victim + 7 - attacker + $39.
LOSES   LDX <LCUR
        LDA ,X
        BMI LS0
        LDX <SCUR
        LDA -1,X
        SUBA #$39
        TFR A,B
        LSRB
        LSRB
        LSRB
        ANDA #7
        EORA #7
        PSHS A
        CMPB ,S+
        BHS LS0
        BSR DEFEND
        BEQ LS0
        BSR LOSS
        BPL LS0
        LDA #1
        RTS
LS0     CLRA
        RTS

; NULLMV: Z clear: passing the move still leaves the side at or above beta.
NULLMV  LDA <DEPTH
        CMPA #2
        BLO NM0
        TFR DP,A
        CMPA >NULLPLY
        BEQ NM0
        LDX #PL+1               ; a piece besides king and pawns?
        LDB <KSLOT
        ABX
        LDB #15
NM1     LDA ,X+
        BMI NM2
        LDA KMASK-PL-1,X
        BITA #255-A_WP-A_BP
        BNE NM3
NM2     DECB
        BNE NM1
NM0     CLRA
        RTS
NM3     JSR EVAL
        CMPD <BETA
        BLT NM0
        LDY <CHILD
        LDD <KEY
        EORA #ZSIDE0>>8
        EORB #ZSIDE0&255
        STD KEY,Y
        LDD <KEY+2
        EORA #ZSIDE2>>8
        EORB #ZSIDE2&255
        STD KEY+2,Y
        LDD <MG
        STD MG,Y
        LDD <EG
        STD EG,Y
        CLRA
        LDB <CASTL
        STD HMC,Y
        LDA #$80
        LDB <PHASE
        STD EPSQ,Y
        LDA <EPSQ
        BMI NM4
        JSR EPKEY
        JSR MKXKEY
NM4     LDA <CHILD
        STA >NULLPLY
        LDA <DEPTH
        SUBA #3
        BHS NM5
        CLRA
NM5     JSR CALL
        CLR >NULLPLY
        CMPD <BETA
        BLT NM0
        LDA #1
        RTS
