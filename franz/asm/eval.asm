; eval.asm: the static score of the node in DP, from the side to move: D. (c/eval.c)
;
; Material and squares come ready from make. The opening and the middle game need only the blend by phase and the sign;
; the terms of the end game are on when the root was one (ENDGAME). Clobbers all.

; The blend: mg + (eg - mg) * k / 8, rounded down, k = 8 - phase / 3; one path for each k.
        IF H6309
SHIFT1  MACRO
        ASRD
        ENDM
TIMES2  MACRO
        LSLD
        ENDM
        ELSE
SHIFT1  MACRO
        ASRA
        RORB
        ENDM
TIMES2  MACRO
        LSLB
        ROLA
        ENDM
        ENDIF

EVAL    LDB <PHASE
        CMPB #24
        BHS EV0
        IF EXACT
        CMPB #3
        LBLO EVDEAD
        LDX #EVWT-6             ; over 24 phases: 2 * (eg - mg) * weight, the product's high word
        ABX
        ABX
        LDD <EG
        LSLD
        MULD ,X
        BRA EV8
        ELSE
        LDX #EVTAB
        LSLB
        ABX
        LDD <EG
        JMP [,X]
        ENDIF
EV0     LDD <MG
        BRA EVDONE
EV6     STD <TMP                ; 6/8
        TIMES2
        ADDD <TMP
        BRA EV2
EV7     TIMES2                  ; 7/8 = (8 - 1)/8
        TIMES2
        TIMES2
        SUBD <EG
        BRA EV1
EV5     TIMES2
        TIMES2
        ADDD <EG
        BRA EV1
EV3     TIMES2
        ADDD <EG
EV1     SHIFT1
EV2     SHIFT1
EV4     SHIFT1
EV8     ADDD <MG
EVDONE  CMPX #EVEND             ; ISEND writes the opcode: JMP when the end game's terms are on, CMPX, which does nothing, when not
EVCLOCK CMPD #150               ; ahead or behind by 150: the clock's pressure
        BGE EVP
        CMPD #-150
        BLE EVM
EVSIDE  TST <BLACKTM
        BNE EVNEG
        RTS
EVNEG   NEGATE
        RTS
EVP     SUBB <HMC
        SBCA #0
        SUBB <HMC
        SBCA #0
        CMPD #150
        BGE EVSIDE
        LDD #150
        BRA EVSIDE
EVM     ADDB <HMC
        ADCA #0
        ADDB <HMC
        ADCA #0
        CMPD #-150
        BLE EVSIDE
        LDD #-150
        BRA EVSIDE
        IF EXACT                ; 32768 * (24 - phase) / 24, phase 3 to 23
EVWT    FDB 28672,27306,25941,24576,23210,21845,20480,19114,17749,16384,15018
        FDB 13653,12288,10922,9557,8192,6826,5461,4096,2730,1365
        ENDIF
EVTAB   FDB EVDEAD,EVDEAD,EVDEAD,EV7,EV7,EV7,EV6,EV6,EV6,EV5,EV5,EV5
        FDB EV4,EV4,EV4,EV3,EV3,EV3,EV2,EV2,EV2,EV1,EV1,EV1

; Almost no pieces: with no pawn either and at most a minor piece, or two knights, nobody wins.
EVDEAD  JSR MATERIAL
        LDA >MPAWNS
        ORA >MPAWNS+1
        BNE EVD9
        LDA <PHASE
        CMPA #2
        BLO EVDRAW
        BNE EVD9
        LDA >MKNIGH
        ORA >MKNIGH+1
        CMPA #2
        BLO EVD9
EVDRAW  CLRA
        CLRB
        RTS
EVD9    LDD <EG
        JMP EV8

; ---- the end game ------------------------------------------------------------------------------------------------------
; The pieces counted, White then Black: pawns, knights, bishops, rooks and queens, value in pawns without pawns and king.
MPAWNS  EQU $3C20
MKNIGH  EQU $3C22
MBISH   EQU $3C24
MHEAVY  EQU $3C26
MVALUE  EQU $3C28
PASSN   EQU $3C2A       ; 2
PASSL   EQU $3C30       ; 16: the pawns' squares, White's eight then Black's

MATERIAL LDX #MPAWNS
        CLRA
MT1     CLR ,X+
        INCA
        CMPA #10
        BNE MT1
        LDU #PL+$10
        LDX #0                  ; the side
MT2     LDB ,U+
        BMI MT4
        LDA CODES-PL-1,U
        ANDA #7
        CMPA #3
        BEQ MT4
        BHI MT3
        CMPA #1
        BEQ MT5
        INC MKNIGH,X
        LDA #3
        BRA MT6
MT5     LDY #PASSL              ; a pawn: its square is kept
        CMPX #0
        BEQ MT5A
        LEAY 8,Y
MT5A    LDA MPAWNS,X
        STB A,Y
        INC MPAWNS,X
        BRA MT4
MT3     CMPA #5
        BNE MT3A
        INC MBISH,X
        LDA #3
        BRA MT6
MT3A    INC MHEAVY,X
        CMPA #6
        BEQ MT3B
        LDA #9
        BRA MT6
MT3B    LDA #5
MT6     ADDA MVALUE,X
        STA MVALUE,X
MT4     CMPU #PL+$20
        BNE MT7
        LDX #1
MT7     CMPU #PL+$30
        BNE MT2
        RTS

EVEND   STD <SCORE
        LDA <PKNOWN
        BNE EE0
        JSR PSOURCE
EE0     LDY <PINFO              ; the page with the pawns' analysis
        LDA PNW,Y
        ORA PNB,Y
        BEQ EE1
        JSR PAWNS
EE1     LDY <PINFO              ; driving a bare king to the edge, unless both sides have pawns
        LDA PNW,Y
        BEQ EE2
        LDA PNB,Y
        BNE EE9
EE2     JSR MATERIAL
        JSR MOPUP
EE9     LDD <SCORE
        JMP EVCLOCK

; The pawns change with few moves. Which of them are passed, and how many there are, is worked out once for a structure and kept in
; the page of the first node that has it; the nodes below find that page by going back over the moves that touched no pawn.
; PSOURCE: PINFO = that page, analysed; PKNOWN = 1.
PSOURCE TFR DP,A
        CLRB
        TFR D,Y
PSO1    LDA PKNOWN,Y            ; known here?
        BNE PSO4
        CMPY #FRAMES
        BEQ PSO3
        LEAX -256,Y             ; the move that led to Y
        LDA MFROM,X
        BPL PSO2
        ANDA #$88
        LDB MTO,X
        ANDB #$88
        CMPD #$8800             ; castling leaves the pawns alone, e.p. and promotions do not
        BNE PSO3
PSO2    LDU #KMASK
        LDB MSLOT,X
        LDA B,U
        LDB MCAP,X
        ORA B,U
        BITA #A_WP+A_BP
        BNE PSO3
        LEAY ,X
        BRA PSO1
PSO3    STY PINFO,Y             ; the structure begins here
        LDA #1
        STA PKNOWN,Y
        BSR PANALYS
        BRA PSO5
PSO4    LDY PINFO,Y
PSO5    STY <PINFO
        LDA #1
        STA <PKNOWN
        RTS

; PANALYS: the pawns counted and the passed ones listed in the page Y: PNW, PNB pawns, PPW, PPB passed ones, PPL their
; squares, White's eight and Black's. Keeps Y.
PANALYS STY <TMP+6
        LDD #0
        STD PNW,Y
        STD PPW,Y
        LDX #RANKW
PAN1    STD ,X++
        CMPX #RANKW+10
        BNE PAN1
        LDX #RANKB
PAN2    STD ,X++
        CMPX #RANKB+10
        BNE PAN2
        LDU #PL+$10             ; every pawn: its square on the list, its rank in its file's mask
PAN3    LDB ,U+
        BMI PAN5
        LDA KMASK-PL-1,U
        BITA #A_WP+A_BP
        BEQ PAN5
        STB <TMP
        LDX #PASSL
        LDY #RANKW+1
        CMPU #PL+$21
        BLO PAN4
        LEAX 8,X
        LEAY RANKB-RANKW,Y
PAN4    PSHS Y
        LDY <TMP+6
        LEAY PNW,Y
        CMPU #PL+$21
        BLO PAN4A
        LEAY 1,Y
PAN4A   LDA ,Y
        STB A,X
        INC ,Y
        PULS Y
        TFR B,A
        ANDA #7
        LEAY A,Y
        LSRB
        LSRB
        LSRB
        LSRB
        LDX #PBIT
        LDA B,X
        ORA ,Y
        STA ,Y
PAN5    CMPU #PL+$30
        BNE PAN3
        LDY <TMP+6
        LDU #PASSL              ; White's: no black pawn ahead on its file or beside
        LDA PNW,Y
        BEQ PAN8
PAN6    STA <TMP+1
        LDB ,U+
        STB <TMP
        ANDB #7
        LDX #RANKB
        ABX
        LDA ,X
        ORA 1,X
        ORA 2,X
        LDB <TMP
        LSRB
        LSRB
        LSRB
        LSRB
        LDX #PAHEAD
        ANDA B,X
        BNE PAN7
        LEAX PPL,Y
        LDA PPW,Y
        INC PPW,Y
        LDB <TMP
        STB A,X
PAN7    LDA <TMP+1
        DECA
        BNE PAN6
PAN8    LDU #PASSL+8            ; Black's
        LDA PNB,Y
        BEQ PAN11
PAN9    STA <TMP+1
        LDB ,U+
        STB <TMP
        ANDB #7
        LDX #RANKW
        ABX
        LDA ,X
        ORA 1,X
        ORA 2,X
        LDB <TMP
        LSRB
        LSRB
        LSRB
        LSRB
        LDX #PBEHIND
        ANDA B,X
        BNE PAN10
        LEAX PPL+8,Y
        LDA PPB,Y
        INC PPB,Y
        LDB <TMP
        STB A,X
PAN10   LDA <TMP+1
        DECA
        BNE PAN9
PAN11   RTS
PBIT    FCB 1,2,4,8,16,32,64,128
PAHEAD  FCB $FE,$FC,$F8,$F0,$E0,$C0,$80,$00
PBEHIND FCB $00,$01,$03,$07,$0F,$1F,$3F,$7F

; PAWNS: SCORE += the pawn endings' and the passed pawns' terms, from the page Y.
PAWNS   LDA <PHASE
        BNE PW1
        LDB PNW,Y               ; only pawns: 64 for each more
        SUBB PNB,Y
        SEX
        PSHS A
        TSTB
        BPL PW0
        NEGB
PW0     LDA #64
        MUL
        TST ,S+
        BPL PW0A
        COMA
        NEGB
        SBCA #255
PW0A    ADDD <SCORE
        STD <SCORE
PW1     LEAU PPL,Y
        LDA PPW,Y
        BEQ PW5
PW3     STA <PCOUNT
        LDB ,U+
        STB <TMP
        CLRA
        BSR PASSER
        ADDD <SCORE
        STD <SCORE
        LDA <PCOUNT
        DECA
        BNE PW3
PW5     LDY <PINFO
        LEAU PPL+8,Y
        LDA PPB,Y
        BEQ PW9
PW6     STA <PCOUNT
        LDB ,U+
        STB <TMP
        LDA #8
        BSR PASSER
        PSHS D
        LDD <SCORE
        SUBD ,S++
        STD <SCORE
        LDA <PCOUNT
        DECA
        BNE PW6
PW9     RTS

; PASSER: D = the worth of the passed pawn on TMP of the side A (0, 8), its own view. Keeps U.
PASSER  STA <TMP+2
        LDB <TMP
        TSTA
        BNE PS1
        TFR B,A
        ADDA #$10               ; the square before it
        BRA PS2
PS1     TFR B,A
        SUBA #$10
        EORB #$70
PS2     STA <TMP+3
        LSRB
        LSRB
        LSRB
        LSRB
        STB <TMP+4              ; its rank, 0 to 7
        LDX #PVALUE
        LDA B,X
        STA <TMP+5
        CMPB #3
        BLO PS9
        LDA >PL+$10             ; the kings: own in TMP+6, the enemy's in TMP+7
        LDB >PL+$20
        TST <TMP+2
        BEQ PS3
        EXG A,B
PS3     STD <TMP+6
        CLR <TMP+1              ; the high byte of the worth
        LDA <PHASE
        BNE PS5
        LDA <TMP+3              ; the rule of the square: where the pawn queens
        ANDA #7
        TST <TMP+2
        BNE PS4
        ORA #$70
PS4     PSHS A
        LDB <TMP+7
        SUBB ,S+
        LDX #DIST
        LDB B,X                 ; the enemy king's way there
        SUBB #8
        ADDB <TMP+4             ; less the pawn's steps (7 - rank) less 1
        LDA <KSLOT              ; plus 1 if the pawn's side is to move
        LSRA
        ANDA #8                 ; White $10 -> 8, Black $20 -> 0 (bit 4 of $20 >> 1)
        EORA #8
        CMPA <TMP+2
        BNE PS4A
        INCB
PS4A    TSTB
        BLE PS5
        LDA #2                  ; 512
        STA <TMP+1
PS5     LDX #DIST               ; the kings' distances to the square before it
        LDB <TMP+7
        SUBB <TMP+3
        LDA B,X
        LSLA
        LDB <TMP+6
        SUBB <TMP+3
        LDB B,X
        PSHS B
        SUBA ,S+
        TFR A,B
        SEX                     ; doubled for each rank from the fifth on
        PSHS D
        LDA <TMP+4
        SUBA #2
PS6     LSL 1,S
        ROL ,S
        DECA
        BNE PS6
        PULS D
        ADDB <TMP+5
        ADCA <TMP+1
        RTS
PS9     LDB <TMP+5
        CLRA
        RTS
PVALUE  FCB 0,0,10,15,25,40,60,0

; MOPUP: SCORE +- the terms that drive the king of a side without pawns to the edge.
MOPUP   LDA >MPAWNS+1
        BNE MU2
        LDX #0
        BSR CANMATE
        BEQ MU2
        LDA >MVALUE
        SUBA >MVALUE+1
        CMPA #5
        BLT MU2
        LDA >PL+$20
        LDB >PL+$10
        BSR DRIVE
        ADDD <SCORE
        STD <SCORE
        RTS
MU2     LDA >MPAWNS
        BNE MU9
        LDX #1
        BSR CANMATE
        BEQ MU9
        LDA >MVALUE+1
        SUBA >MVALUE
        CMPA #5
        BLT MU9
        LDA >PL+$10
        LDB >PL+$20
        BSR DRIVE
        PSHS D
        LDD <SCORE
        SUBD ,S++
        STD <SCORE
MU9     RTS
; Z clear if the side X can mate: a rook or queen, two bishops, bishop and knight
CANMATE LDA MHEAVY,X
        BNE CMR
        LDA MBISH,X
        BEQ CMR
        CMPA #2
        BHS CM1
        LDA MKNIGH,X
        RTS
CM1     TSTA
CMR     RTS
; D = 16 * (the weak king A's distances from the centre) + 8 * (14 - the kings' distance in files and ranks)
DRIVE   PSHS D
        TFR A,B
        ANDB #7
        LDX #FROMC
        LDB B,X
        LSRA
        LSRA
        LSRA
        LSRA
        ADDB A,X
        LSLB
        LSLB
        LSLB
        LSLB
        STB <TMP
        LDD ,S
        ANDA #7
        ANDB #7
        PSHS B
        SUBA ,S+
        BPL DR1
        NEGA
DR1     STA <TMP+1
        LDD ,S++
        LSRA
        LSRA
        LSRA
        LSRA
        LSRB
        LSRB
        LSRB
        LSRB
        PSHS B
        SUBA ,S+
        BPL DR2
        NEGA
DR2     ADDA <TMP+1
        NEGA
        ADDA #14
        LSLA
        LSLA
        LSLA
        ADDA <TMP
        TFR A,B
        CLRA
        RTS
FROMC   FCB 3,2,1,0,0,1,2,3
