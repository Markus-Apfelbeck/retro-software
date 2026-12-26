; quick.asm: check and legality by what the last move can have changed, instead of the full attack test.
;
; Before a legal move neither king stands to be taken. So a move gives check only from its target or along the line that it
; leaves, and it leaves its own king attacked only along such a line. Kings' moves, castling, en passant and promotions take
; the full test.

; INCHECK: is the side to move in check? Z clear: yes. The parent's page holds the last move. Clobbers all but U.
INCHECK LDA <CHKKNOW            ; the parent has asked already?
        BEQ IC1
        LSRA                    ; 1 no, 3 yes
        RTS
IC1     LDX #PL                 ; most moves neither leave a line to this king nor attack him from their target
        LDB <KSLOT
        LDB B,X
        STB <TMP
        LDX <PARENT
        LDB MFROM,X
        BMI IC2
        SUBB <TMP
        LDY #DIRT
        LDA B,Y
        BNE IC2
        LDB MTO,X
        SUBB <TMP
        LDY #RATK
        LDA B,Y
        BEQ IC3
        LDB MSLOT,X
        LDY #KMASK
        ANDA B,Y
        BNE IC2
IC3     LDA #1
        STA <CHKKNOW
        CLRA
        RTS
IC2     LDX <PARENT
        LDB <KSLOT
        BSR DIRECT
        BNE IC8
        LDA #1
        STA <CHKKNOW
        CLRA
        RTS
IC8     LDA #3
        STA <CHKKNOW
        RTS
; GAVECHK: does the move just made from this node give check? The answer is left for the child.
GAVECHK TFR DP,A
        CLRB
        TFR D,X
        LDB <EMASK              ; the enemy king's slot
        BSR DIRECT
        BNE GA2
        LDY <CHILD
        LDD #$0100              ; and PKNOWN 0
        STD CHKKNOW,Y
        CLRA
        RTS
GA2     LDY <CHILD
        LDD #$0300
        STD CHKKNOW,Y
        RTS

; DIRECT: does the move in the page X attack the king in slot B? Z clear: yes.
DIRECT  LDY #PL
        LDA B,Y                 ; the king's square
        STA <TMP
        LDA MFROM,X
        LBMI DIFULL
        STA <TMP+2
        LDB MSLOT,X
        LDY #KMASK
        LDA B,Y
        LDB <TMP
        SUBB MTO,X
        LDY #SATK
        ANDA B,Y
        BEQ DI3
        BITA #A_FAR
        BEQ DIYES
        LDY #DIRT               ; from the target to the king
        LDA B,Y
        LDB MTO,X
        LDY #BRD
        LEAY B,Y
DI1     LEAY A,Y
        LDB ,Y
        BEQ DI1
        LDX #PL                 ; the first piece on the way is the king?
        LDB B,X
        CMPB <TMP
        BEQ DIYES
; the line from the king through the square left
DI3     LDB <TMP+2
        SUBB <TMP
        LDY #DIRT
        LDA B,Y
        BNE DI4
        RTS                     ; (Z set)
DIYES   LDA #1
        RTS
DI4     LDX #BRD
        LDB <TMP
        ABX
DI5     LEAX A,X
        LDB ,X
        BEQ DI5
        BMI DINO
DI5A    STB <TMP+1
        LDY #KMASK
        LDB B,Y
        TSTA
        BMI DI6
        CMPA #1                 ; a file or a rank: 1, 16
        BEQ DI7
        CMPA #16
        BEQ DI7
        BRA DI8
DI6     CMPA #-1
        BEQ DI7
        CMPA #-16
        BNE DI8
DI7     BITB #A_OF
        BEQ DINO
        BRA DI9
DI8     BITB #A_DF
        BEQ DINO
DI9     LDB <TMP                ; a slider of the line's kind: the enemy of this king?
        LDX #BRD
        ABX
        LDB ,X                  ; the king's slot
        EORB <TMP+1
        ANDB #$30               ; the colours differ: both bits
        CMPB #$30
        BNE DINO
        LDA #1
        RTS
DINO    CLRA
        RTS
DIFULL  LDB <TMP                ; a special move: the full test of the side to move after it
        LDX #BRD
        ABX
        LDA ,X                  ; whose king?
        CMPA #$10
        BEQ DIF1
        JMP W_ATTACK
DIF1    JMP B_ATTACK

; ONLINE: the same for a move off a line through the own king, whose step KLINE has given in A: not the king's own, node not in check.
; Most such lines end at an own piece or at the edge.
ONLINE  LDX #PL
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
ON1     LEAX A,X
        LDB ,X
        BEQ ON1
        BITB <EMASK
        BNE ON2
        RTS                     ; (Z set)
ON2     PSHS B
        LDX #PL
        LDB <KSLOT
        LDB B,X
        STB <TMP
        PULS B
        BRA DI5A

; LEGAL1: does the move just made from this node leave its own king attacked? Z clear: yes, not legal.
LEGAL1  LDX #PL
        LDB <KSLOT
        LDB B,X
        STB <TMP
        LDA <KLINE              ; the captures of a node in check, a special move, a king's move: the full test
        CMPA #ALLINE>>8
        BEQ LG1F
        LDA <MFROM
        BMI LG1F
        CMPB <MTO
        BEQ LG1F
        SUBA <TMP
        LDY #DIRT
        LDA A,Y
        LBNE DI4
        RTS
LG1F    LDX #BRD
        ABX
        LDY <ATTV
        JMP ,Y

; INCHKR: the same by the full test, for ply 0 and perft: Z clear, the side to move is in check.
INCHKR  LDX #PL
        LDB <KSLOT
        LDB B,X
        LDX #BRD
        ABX
        LDY <ATTV
        JMP ,Y
