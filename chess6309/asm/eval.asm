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
        LDX #EVTAB
        LSLB
        ABX
        LDD <EG
        JMP [,X]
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
EVDONE  TST >ENDGAME
        LBNE EVEND
EVCLOCK CMPD #150               ; ahead or behind by 150: the clock's pressure
        BGE EVP
        CMPD #-150
        BLE EVM
EVSIDE  TST <BLACKTM
        BNE EVNEG
        RTS
EVNEG   COMA
        NEGB
        SBCA #255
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
        JSR MATERIAL
        LDA >MPAWNS
        ORA >MPAWNS+1
        BEQ EE1
        JSR PAWNS
EE1     LDA >MPAWNS             ; driving a bare king to the edge, unless both sides have pawns
        BEQ EE2
        LDA >MPAWNS+1
        BNE EE9
EE2     JSR MOPUP
EE9     LDD <SCORE
        JMP EVCLOCK

; Pawns: SCORE += the pawn endings' and the passed pawns' terms.
PAWNS   LDA <PHASE
        BNE PW1
        LDB >MPAWNS             ; only pawns: 64 for each more
        SUBB >MPAWNS+1
        SEX
        LDA #64
        PSHS B
        TSTB
        BPL PW0
        NEGB
PW0     MUL
        TST ,S+
        BPL PW0A
        COMA
        NEGB
        SBCA #255
PW0A    ADDD <SCORE
        STD <SCORE
PW1     LDX #RANKW              ; the ranks of the pawns by file
        LDD #0
PW2     STD ,X++
        CMPX #RANKW+32
        BNE PW2
        LDU #PASSL
        LDY #RANKW+1
        LDA >MPAWNS
        JSR PWMASK
        LDU #PASSL+8
        LDY #RANKB+1
        LDA >MPAWNS+1
        BSR PWMASK
        LDU #PASSL              ; White's passed pawns
        LDA >MPAWNS
        BEQ PW5
PW3     PSHS A
        LDB ,U+
        STB <TMP
        ANDB #7
        LDX #RANKB
        ABX
        LDA ,X
        ORA 1,X
        ORA 2,X
        STA <TMP+1
        LDB <TMP
        LSRB
        LSRB
        LSRB
        LSRB
        LDX #PAHEAD
        LDA <TMP+1
        ANDA B,X
        BNE PW4
        CLRA
        JSR PASSER
        ADDD <SCORE
        STD <SCORE
PW4     PULS A
        DECA
        BNE PW3
PW5     LDU #PASSL+8            ; Black's
        LDA >MPAWNS+1
        BEQ PW9
PW6     PSHS A
        LDB ,U+
        STB <TMP
        ANDB #7
        LDX #RANKW
        ABX
        LDA ,X
        ORA 1,X
        ORA 2,X
        STA <TMP+1
        LDB <TMP
        LSRB
        LSRB
        LSRB
        LSRB
        LDX #PBEHIND
        LDA <TMP+1
        ANDA B,X
        BNE PW7
        LDA #8
        BSR PASSER
        PSHS D
        LDD <SCORE
        SUBD ,S++
        STD <SCORE
PW7     PULS A
        DECA
        BNE PW6
PW9     RTS
; A pawns' squares at U into the masks at Y
PWMASK  STA <TMP
        BEQ PWM9
PWM1    LDB ,U+
        TFR B,A
        ANDA #7
        LEAX A,Y
        LSRB
        LSRB
        LSRB
        LSRB
        PSHS X
        LDX #PBIT
        LDA B,X
        PULS X
        ORA ,X
        STA ,X
        DEC <TMP
        BNE PWM1
PWM9    RTS
PBIT    FCB 1,2,4,8,16,32,64,128
PAHEAD  FCB $FE,$FC,$F8,$F0,$E0,$C0,$80,$00
PBEHIND FCB $00,$01,$03,$07,$0F,$1F,$3F,$7F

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
