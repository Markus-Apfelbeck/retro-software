; think.asm: the root: iterative deepening. (c/search.c, think)

; RESET: forgets what searches leave behind.
RESET   JSR TCLEAR
        LDX #HIST
        LDD #0
RE1     STD ,X++
        CMPX #HIST+2048
        BNE RE1
        LDX #FRAMES
RE2     LDD #0
        STD SPLIT,X             ; and QPLY
        LDD #$FFFF
        STD KIL1,X
        STD KIL2,X
        LEAX 256,X
        CMPX #FRAMES+41*256
        BNE RE2
        CLR >GAMELEN
        RTS

; THINK: the position of ply 0 to MAXDEP plies. Out: BESTMOV ($FFFF: no legal move), BESTSC, BESTDEP, NODES.
THINK   LDD #0
        STD >NODES
        STD >NODES+2
        STD >BESTSC
        STA >BESTDEP
        STA >NULLPLY
        STD <SPLIT
        STA <PKNOWN
        LDA #$7F                ; the root's moves need their keys (make.asm, MKNOKEY)
        STA <DEPTH
        LDA >AGE
        EORA #$80
        STA >AGE
        LDX #HIST
TH1     LSR ,X+
        CMPX #HIST+2048
        BNE TH1
        LDX #FRAMES
        LDD #$FFFF
TH2     STD K1,X
        STD K2,X
        LEAX 256,X
        CMPX #FRAMES+41*256
        BNE TH2
        JSR ISEND
        JSR CALC
        JSR NOKILL
        LDD #MVW                ; the legal moves
        STD <LCUR
        STD <LEND
        LDD #MVS
        STD <SCUR
        STD <SEND
        LDA #G_ALL
        JSR GEN
        JSR LEGALS
        LDD #MVW
        STD <LCUR
        LDD #MVS
        STD <SCUR
        LDA >RCOUNT
        BNE TH3
        LDD #$FFFF
        STD >BESTMOV
        RTS
TH3     LDX <LCUR               ; by falling score
        CMPX <LEND
        BEQ TH4
        JSR PICK
        BEQ TH4
        LDX <LCUR
        LEAX 2,X
        STX <LCUR
        LDX <SCUR
        LEAX -1,X
        STX <SCUR
        BRA TH3
TH4     LDD >MVW
        STD >BESTMOV
        LDA >RCOUNT
        CMPA #1
        LBEQ TH99
        LDA #1
        STA >RDEPTH
; one iteration
TH5     CLR >RNARROW
        LDD #-INFIN
        STD >RALPHA
        LDD #INFIN
        STD >RBETA
        LDA >RDEPTH
        CMPA #3
        BLO TH6
        STA >RNARROW
        LDD >BESTSC
        SUBD #50
        STD >RALPHA
        ADDD #100
        STD >RBETA
TH6     CLR >RBESTI
TH7     CLR >RRAISED
        CLR >RI
TH8     LDB >RI
        LDX #MVW
        ABX
        ABX
        LDD ,X
        JSR MAKE
        LDY <CHILD
        CLR CHKKNOW,Y
        LDD >RALPHA
        STD <ALPHA
        LDD >RBETA
        STD <BETA
        LDA >RDEPTH
        DECA
        JSR CALL
        STD <SCORE
        JSR UNMAKE
        LDD <SCORE
        CMPD >RALPHA
        BLE TH10
        STD >RALPHA
        LDB >RI
        STB >RBESTI
        LDA #1
        STA >RRAISED
        LDD >RALPHA
        CMPD >RBETA
        BLT TH10
        LDD #INFIN              ; the window was too low: the same move again, open above
        STD >RBETA
        BRA TH8
TH10    INC >RI
        LDA >RI
        CMPA >RCOUNT
        BNE TH8
        LDA >RRAISED
        BNE TH11
        LDA >RNARROW
        BEQ TH11
        CLR >RNARROW            ; no move reached the window: all of them again, open
        LDD #-INFIN
        STD >RALPHA
        LDD #INFIN
        STD >RBETA
        BRA TH7
TH11    LDB >RBESTI             ; the best move to the front
        LDX #MVW
        ABX
        ABX
        LDU ,X
        TSTB
        BEQ TH13
TH12    LDY ,--X
        STY 2,X
        DECB
        BNE TH12
TH13    STU ,X
        STU >BESTMOV
        LDD >RALPHA
        STD >BESTSC
        LDA >RDEPTH
        STA >BESTDEP
        LDD >BESTSC
        CMPD #MATEB
        BGE TH99
        CMPD #-MATEB
        BLE TH99
        LDA >RDEPTH
        INCA
        STA >RDEPTH
        CMPA >MAXDEP
        LBLS TH5
TH99    RTS

; LEGALS: the root's list without the moves that leave the king attacked; RCOUNT.
LEGALS  CLR >RCOUNT
        LDX #MVW                ; from X, U to Y; the scores alike
        LDY #MVW
        LDU #MVS
        PSHS X,Y,U
        LDX #MVS
        PSHS X                  ; S: score to, word from, word to, score from
LG1     LDX 2,S
        CMPX <LEND
        BEQ LG9
        LDD ,X
        JSR MAKE
        LDX #PL
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
        LDY <ATTV
        JSR ,Y
        PSHS CC
        JSR UNMAKE
        PULS CC
        BNE LG2
        LDX 2,S
        LDD ,X
        LDY 4,S
        STD ,Y++
        STY 4,S
        LDX 6,S
        LDA -1,X
        LDY ,S
        STA ,-Y
        STY ,S
        INC >RCOUNT
LG2     LDX 2,S
        LEAX 2,X
        STX 2,S
        LDX 6,S
        LEAX -1,X
        STX 6,S
        BRA LG1
LG9     LDX 4,S
        STX <LEND
        LDX ,S
        STX <SEND
        LEAS 8,S
        RTS

; ISEND: ENDGAME = 1 unless a side has a queen with a rook or two minor pieces beside it.
ISEND   CLR >ENDGAME
        LDB #$10
        BSR IE1
        BNE IE9
        LDB #$20
        BSR IE1
        BNE IE9
        INC >ENDGAME
IE9     RTS
IE1     LDU #PL
        LEAU B,U
        CLRA                    ; queens
        CLRB                    ; what stands beside
        LDX #16
IE2     TST ,U+
        BMI IE4
        PSHS D
        LDA CODES-PL-1,U
        ANDA #7
        CMPA #7
        BNE IE3
        INC ,S
        BRA IE3A
IE3     CMPA #6
        BEQ IE3R
        CMPA #5
        BEQ IE3M
        CMPA #2
        BNE IE3A
IE3M    LDA #3
        BRA IE3S
IE3R    LDA #5
IE3S    ADDA 1,S
        STA 1,S
IE3A    PULS D
IE4     LEAX -1,X
        BNE IE2
        TSTA
        BEQ IE5
        CMPB #4
        BHS IE6
IE5     CLRA
        RTS
IE6     LDA #1
        RTS
