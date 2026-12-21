; gen.asm: the pseudo-legal moves of the side to move, any kind of generation, one piece or all.
;
; The general generator, for the stages that run seldom (all moves, the quiet ones, the quiet checks) and for the captures of a
; position with an e.p. square. It writes the moves in the order of the C reference (movegen.c), which decides between
; equals. Common code for both processors; the captures' stage has a generator of its own.

; GEN: A = G_ALL, G_CAPT, G_QUIET or G_CHECK. The list grows at LEND and SEND. Clobbers all.
GEN     STA <GMODE
        LDU <LEND
        LDB <KSLOT
        STB <GSLOT
        LDA #16
        STA <GCNT
G1      BSR GPIECE
        INC <GSLOT
        DEC <GCNT
        BNE G1
        STU <LEND
        RTS
; GENONE: all moves of the piece in slot B.
GENONE  STB <GSLOT
        CLR <GMODE
        LDU <LEND
        BSR GPIECE
        STU <LEND
        RTS

GPIECE  LDB <GSLOT
        LDX #PL
        LDA B,X
        BMI GRET
        STA <GFROM
        LDX #CODES
        LDA B,X
        LDB #128                ; the piece's history
        MUL
        ADDD #HIST
        STD <GHIST
        LDB <GSLOT
        LDA B,X
        ANDA #7
        STA <GKIND
        CLR <GFLAG
        LDX #BRD
        LDB <GFROM
        ABX
        STX <GPTR
        LSLA
        LDY #GTAB
        JMP [A,Y]
GRET    RTS
GTAB    FDB GRET,GPAWN,GKNIGHT,GKING,GRET,GBISHOP,GROOK,GQUEEN

GKNIGHT LDY #KNOFF
        BRA GLEAP
GKING   LDY #KSTEP
        BSR GLEAP
        LDA <GMODE
        CMPA #G_CAPT
        BNE GCASTLE
        RTS
GLEAP   LDA #8
GL1     PSHS A
        LDX <GPTR
        LDA ,Y+
        LDB A,X
        BMI GL3                 ; off the board
        BEQ GL2
        BITB <EMASK
        BNE GL4
        BRA GL3
GL2     LDB <GMODE
        CMPB #G_CAPT
        BEQ GL3
GL4     ADDA <GFROM
        JSR PUT
GL3     PULS A
        DECA
        BNE GL1
        RTS

GBISHOP LDY #KSTEP+4
        LDA #4
        BRA GSLIDE
GROOK   LDY #KSTEP
        LDA #4
        BRA GSLIDE
GQUEEN  LDY #KSTEP
        LDA #8
GSLIDE  PSHS A
GS1     LDX <GPTR
        LDA ,Y+
        STA <GSTEP
GS2     LDB <GSTEP
        LEAX B,X
        LDB ,X
        BMI GS4
        BNE GS3
        LDB <GMODE
        CMPB #G_CAPT
        BEQ GS2
        TFR X,D
        SUBB #BRD&255           ; the board lies within one page
        TFR B,A
        PSHS X
        JSR PUT
        PULS X
        BRA GS2
GS3     BITB <EMASK
        BEQ GS4
        TFR X,D
        SUBB #BRD&255
        TFR B,A
        JSR PUT
GS4     DEC ,S
        BNE GS1
        PULS A,PC

; Castling: the king not in check, the squares between empty, the rook there, the square passed not attacked.
GCASTLE LDA <CASTL
        LDB <KSLOT
        CMPB #$10
        BEQ GC1
        LSRA
        LSRA
GC1     ANDA #3
        BEQ GCR
        PSHS A
        LDX <GPTR               ; the king stands on its own square while a right is left
        LDB <GFROM
        LDY <ATTV
        JSR ,Y
        BNE GC9
        LDX <GPTR
        LDA ,S
        BITA #1
        BEQ GC3
        LDD 1,X                 ; f and g
        BNE GC3
        LDB 3,X
        BSR GCROOK
        BNE GC3
        LDB <GFROM
        INCB
        LEAX 1,X
        LDY <ATTV
        JSR ,Y
        BNE GC3
        LDA <GFROM
        ADDA #2
        LDB #4
        STB <GFLAG
        BSR PUT
GC3     LDX <GPTR
        LDA ,S
        BITA #2
        BEQ GC9
        LDD -2,X                ; c and d
        BNE GC9
        LDA -3,X
        BNE GC9
        LDB -4,X
        BSR GCROOK
        BNE GC9
        LDB <GFROM
        DECB
        LEAX -1,X
        LDY <ATTV
        JSR ,Y
        BNE GC9
        LDA <GFROM
        SUBA #2
        LDB #4
        STB <GFLAG
        BSR PUT
GC9     PULS A,PC
GCR     RTS
; Z set if the slot B is a rook of the side to move
GCROOK  BITB <EMASK
        BNE GCRN
        TSTB
        BLE GCRN                ; empty or off the board
        LDY #CODES
        LDA B,Y
        ANDA #7
        CMPA #6
        RTS
GCRN    LDA #1
        RTS

; PUT: the move of the piece in hand to the square A, GFLAG = k of a special move, 0 for none, $80 for e.p. Keeps Y, U grows.
; Clobbers A, B, X. GFLAG is 0 again afterwards.
PUT     STA <GTO
        LDX #BRD
        LDB A,X                 ; the victim
        LDA <GMODE
        CMPA #G_QUIET
        BLO PU2
        LDA <GFLAG              ; the captures' stage has had captures, e.p. and queenings
        LBMI PU9
        CMPA #7
        LBEQ PU9
        TSTA
        BEQ PU1
        CMPA #4
        BEQ PU1
        LDA <GMODE              ; another promotion: not among the checks
        CMPA #G_CHECK
        BEQ PU9
        BRA PU2
PU1     TSTB
        BNE PU9
        LDA <GMODE
        CMPA #G_CHECK
        BNE PU2
        LDA <GFLAG
        BNE PU9                 ; castling is not among the checks
        PSHS B
        JSR CHECKS
        PULS B
        BEQ PU9
PU2     LDA <GFLAG
        BPL PU3
        LDA #$48                ; e.p.: a pawn for a pawn
        BRA PU4
PU3     TSTB
        BEQ PU5
        LDX #MVV
        LDA B,X
PU4     SUBA <GKIND
        BRA PU7
PU5     LDA <GFROM              ; quiet: the killers, else the history
        LDB <GTO
        CMPD <KIL1
        BNE PU6
        LDA #$38
        BRA PU7
PU6     CMPD <KIL2
        BNE PU6A
        LDA #$37
        BRA PU7
PU6A    LDX <GHIST
        LDA B,X
PU7     LDB <GFLAG
        BLE PU8                 ; none, or e.p.
        CMPB #4
        BEQ PU8
        CMPB #7
        BEQ PU7A
        LDA #1                  ; a promotion to less than a queen
        BRA PU8
PU7A    ADDA #$60
        INC >QUEENED
PU8     LDX <SEND
        STA ,-X
        STX <SEND
        LDA <GFROM
        LDB <GFLAG
        BEQ PU8A
        LDX #SPWORD
        ANDB #7
        LSLB
        ABX
        ORA ,X
        LDB 1,X
PU8A    ORB <GTO
        STD ,U++
PU9     CLR <GFLAG
        RTS
; the code of a special move, by k
SPWORD  FDB $8000,$8008,$8080,$8088,$8800,$8808,$8880,$8888

; Pawns: the captures towards the a-file and the h-file, then the steps.
GPAWN   LDA #$10
        LDB <KSLOT
        CMPB #$10
        BEQ GP1
        LDA #$F0
GP1     STA <GSTEP
        DECA
        BSR GPCAP
        LDA <GSTEP
        INCA
        BSR GPCAP
        LDX <GPTR
        LDA <GSTEP
        LEAX A,X
        LDB ,X
        BNE GPR
        ADDA <GFROM
        BSR GPLAST
        BEQ GPPRO
        LDB <GMODE
        CMPB #G_CAPT
        BEQ GPR
        PSHS X
        JSR PUT
        PULS X
        LDA <GSTEP              ; from its first rank two squares
        LEAX A,X
        LDB ,X
        BNE GPR
        LDA <GFROM
        ANDA #$70
        LDB <GSTEP
        BMI GP2
        CMPA #$10
        BNE GPR
        LDA #$20
        BRA GP3
GP2     CMPA #$60
        BNE GPR
        LDA #$E0
GP3     ADDA <GFROM
        JMP PUT
GPR     RTS
; one capture: A = the step
GPCAP   LDX <GPTR
        LDB A,X
        BMI GPR
        BEQ GPC1
        BITB <EMASK
        BEQ GPR
        ADDA <GFROM
        BSR GPLAST
        BEQ GPPRO
        JMP PUT
GPC1    ADDA <GFROM
        CMPA <EPSQ
        BNE GPR
        LDB #$80
        STB <GFLAG
        JMP PUT
; Z set if the square A lies on the side's last rank. Keeps A.
GPLAST  TFR A,B
        ANDB #$70
        TST <GSTEP
        BMI GPL1
        CMPB #$70
        RTS
GPL1    TSTB
        RTS
; the four promotions to A, the queen first; in the captures' stage the queen alone
GPPRO   LDB #7
        STB <GFLAG
        JSR PUT
        LDB <GMODE
        CMPB #G_CAPT
        BEQ GPR
        LDB #6
        BSR GPP1
        LDB #5
        BSR GPP1
        LDB #2
GPP1    STB <GFLAG
        LDA <GTO
        JMP PUT

; CHECKS: does the piece in hand, standing on GTO, attack the enemy king directly? Z clear: yes. Clobbers A, B, X.
CHECKS  LDX #PL
        LDB <EMASK              ; the enemy's king: slot $20 or $10, the colour bit itself
        LDA B,X
        SUBA <GTO
        STA <TMP
        LDX #KMASK
        LDB <GSLOT
        LDB B,X
        ANDB #255-A_K           ; a king never gives check
        LDX #SATK
        ANDB A,X
        BEQ CHR
        BITB #A_FAR
        BEQ CH2
        LDX #DIRT
        LDA A,X                 ; walk from the target to the king
        LDX #BRD
        LDB <GTO
        ABX
CH1     LEAX A,X
        LDB ,X
        BEQ CH1
        CMPB <EMASK             ; the first piece on the way is the king?
        BEQ CH2
        CLRB
        RTS
CH2     LDB #1
CHR     RTS
KSTEP   FCB $01,$FF,$10,$F0,$11,$0F,$EF,$F1
