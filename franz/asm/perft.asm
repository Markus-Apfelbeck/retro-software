; perft.asm: the leaf count, for the tests. PERFT: DP = the node's page, DEPTH from 1. The count is added to NODES.
; STAGED <> 0 generates each node's moves as the search does, captures first and then the rest, or the evasions.
STAGED  EQU VARS+8
PERFT   LDD <LEND
        STD <LCUR
        LDA >STAGED
        BNE PF0
        LDA #G_ALL
        JSR GEN
        BRA PF1
PF0     JSR INCHKR
        BEQ PF0A
        JSR GENEVA
        BRA PF1
PF0A    JSR GENCAPT
        JSR GENQUI
PF1     LDX <LCUR
        CMPX <LEND
        BEQ PF9
        LDD ,X++
        STX <LCUR
        JSR MAKE
        LDX #PL                 ; the mover's king attacked: not legal
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
        LDY <ATTV
        JSR ,Y
        BNE PF3
        LDA <DEPTH
        DECA
        BEQ PF2
        LDY <CHILD
        STA DEPTH,Y
        LDD <LEND
        STD LEND,Y
        LDD <SEND
        STD SEND,Y
        LDA <CHILD
        PSHS DP
        TFR A,DP
        JSR PERFT
        PULS DP
        BRA PF3
PF2     LDX >NODES+2
        LEAX 1,X
        STX >NODES+2
        BNE PF3
        LDX >NODES
        LEAX 1,X
        STX >NODES
PF3     JSR UNMAKE
        BRA PF1
PF9     RTS
