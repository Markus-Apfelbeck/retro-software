; init.asm: the tables that never change, and the set-up of a position. Not timed: common code for both processors.

; INIT: once at the start. Clobbers everything.
INIT    EQU *
        IF H6309
        LDMD #$01               ; native mode, FIRQ as on the MC6809
        ENDIF
        LDX #PL                 ; slot 0 is "no piece": its entries in the tables stay 0
I0      CLR ,X+
        CMPX #PL+$100
        BNE I0
        LDX #KMASK
I0A     CLR ,X+
        CMPX #SATK-128          ; and the zeros below SATK for captured pieces (see.asm)
        BNE I0A
        LDX #RATK-256
I0B     CLR ,X+                 ; and below RATK
        CMPX #RATK-128
        BNE I0B
        LDX #RPGSRC
        LDY #RPG
        LDB #64
I1      LDA ,X+
        STA ,Y+
        DECB
        BNE I1
; lines: DIRT, and the sliders' bits of SATK
        LDX #SATK-128
I2      CLR 256,X
        CLR ,X+
        CMPX #SATK+128
        BNE I2
        LDY #STEPS
I3      LDA ,Y                  ; the step
        LDB #7
        PSHS B
        CLRB
I4      ADDB ,Y                 ; B = the difference
        LDX #DIRT
        STA B,X
        LDX #SATK
        PSHS A
        LDA 1,Y                 ; the bits of a far square on this kind of line
        PSHS A
        LDA 2,S
        CMPA #7
        PULS A
        BNE I5
        LSRA                    ; the first square: the near bits, and the king
        LSRA
        ORA #A_K
I5      STA B,X
        PULS A
        DEC ,S
        BNE I4
        PULS B
        LEAY 2,Y
        CMPY #STEPS+16
        BNE I3
        LDY #KNOFF
        LDB #8
        PSHS B
I6      LDB ,Y+
        LDA #A_N
        STA B,X
        DEC ,S
        BNE I6
        LEAS 1,S
        LDY #PNOFF
        LDB #4
        PSHS B
I7      LDB ,Y+
        LDA B,X
        ORA ,Y+
        STA B,X
        DEC ,S
        BNE I7
        LEAS 1,S
        LDB #$80                ; RATK is SATK turned round
I7A     LDX #SATK
        LDA B,X
        PSHS B
        NEGB
        LDX #RATK
        STA B,X
        PULS B
        INCB
        CMPB #$80
        BNE I7A
        LDA #-7                 ; DIST: files A, ranks B
I7B     LDB #-7
I7C     PSHS D
        LSLB
        LSLB
        LSLB
        LSLB
        ADDB ,S
        LDX #DIST
        LEAX B,X
        LDD ,S
        TSTA
        BPL I7D
        NEGA
I7D     TSTB
        BPL I7E
        NEGB
I7E     PSHS B
        CMPA ,S+
        BHS I7F
        TFR B,A
I7F     STA ,X
        PULS D
        INCB
        CMPB #8
        BNE I7C
        INCA
        CMPA #8
        BNE I7B
        LDA #LINEALL            ; the king's own square: not 0, a king's move needs a look
        STA >DIRT
        LDX #ALLINE
I7G     STA ,X+
        CMPX #ALLINE+128
        BNE I7G
; castling masks
        LDX #CRM
        LDA #$FF
I8      STA ,X+
        CMPX #CRM+128
        BNE I8
        LDY #CRSRC
        LDX #CRM
I9      LDB ,Y+
        BMI INITK
        LDA ,Y+
        STA B,X
        BRA I9
; The keys. The generator's bytes are dealt out as position.c's init_keys does: plane by plane, sixteen half-pages of two
; pieces' 0x88 squares a plane.
INITK   LDD #$5AC3
        STD >RNG
        LDD #$1DE7
        STD >RNG+2
        CLR <TMP                ; plane
KY1      CLR <TMP+1              ; page
KY2      CLR <TMP+2              ; index
KY3      JSR RANDOM              ; A = the byte
        STA <TMP+3
        LDA <TMP+1              ; piece = page * 4 + bit 7 * 2 + bit 3
        LDB <TMP+2
        LSLB
        ROLA
        LSLA
        LDB <TMP+2
        BITB #8
        BEQ KY4
        INCA
KY4      LDX #RPG
        LDA A,X                 ; the records' page, 0 for a code that does not exist
        BEQ KY5
        LDB <TMP+2
        ANDB #$77
        PSHS A
        LDA #4
        MUL
        ADDA ,S+
        TFR D,X
        LDB <TMP
        ABX
        LDA <TMP+3
        STA ,X
KY5      LDB <TMP+2
        INCB
        STB <TMP+2
        BNE KY3
        INC <TMP+1
        LDA <TMP+1
        CMPA #4
        BNE KY2
        INC <TMP
        LDA <TMP
        CMPA #4
        BNE KY1
; the other keys: 64 a plane: 16 castling rights, 16 e.p. (12 is "none"), the side
        LDU #$6900              ; 256 bytes of scratch
        LDX #0
KY6      PSHS X
        JSR RANDOM
        PULS X
        STA ,U+
        LEAX 1,X
        CMPX #256
        BNE KY6
        LDX #$6900
        LDY #CKEY
        LDB #16
        BSR KY7
        LDX #$6910
        LDY #EPK
        LDB #8
        BSR KY7
        LDY #EPK                ; the key of "none" is in every position's key without an e.p. square
        LDX #$691C
        LDB #8
KY9      LDA ,X
        EORA ,Y
        STA ,Y+
        LDA 64,X
        EORA ,Y
        STA ,Y+
        LDA 128,X
        EORA ,Y
        STA ,Y+
        LDA 192,X
        EORA ,Y
        STA ,Y+
        DECB
        BNE KY9
        RTS
KY7      LDA 64,X                ; B keys from the planes at X to Y
        STA 1,Y
        LDA 128,X
        STA 2,Y
        LDA 192,X
        STA 3,Y
        LDA ,X+
        STA ,Y
        LEAY 4,Y
        DECB
        BNE KY7
        RTS

; RANDOM: A = the next byte of the 8-bit xorshift generator. Clobbers B.
RANDOM  LDB >RNG
        LSLB
        LSLB
        LSLB
        EORB >RNG
        PSHS B
        LSRB
        LSRB
        EORB ,S
        STB ,S
        LDD >RNG+1
        STD >RNG
        LDB >RNG+3
        STB >RNG+2
        TFR B,A
        LSRA
        LSRA
        LSRA
        LSRA
        LSRA
        EORA >RNG+3
        EORA ,S+
        STA >RNG+3
        ADDA >RNG+1
        RTS

; RECS: the scores of all twelve pieces' records from the tables of data.inc, White's view.
RECS    LDY #RECSRC
R1      LDX ,Y                  ; middle-game table, 0 at the end
        BEQ R9
        LDU 2,Y                 ; end-game table
        CLRB                    ; square
R2      PSHS B
        CLRA                    ; A:B = 4 * square + 32
        LSLB
        ROLA
        LSLB
        ROLA
        ADDD #RMG
        ADDD 8,Y                ; White's records
        STD <TMP
        LDB ,S
        EORB #$70
        CLRA
        LSLB
        ROLA
        LSLB
        ROLA
        ADDD #RMG
        ADDD 8,Y
        ADDD #$200              ; Black's: the square upside down
        STD <TMP+2
        LDB ,U+                 ; the end-game value
        SEX
        ADDD 6,Y
        STD <TMP+4
        LDB ,X+                 ; the middle-game value
        SEX
        ADDD 4,Y
        STD [TMP+FRAMES]
        PSHS D
        COMA
        NEGB
        SBCA #255
        STD [TMP+2+FRAMES]
        LDD <TMP+4
        SUBD ,S++               ; the difference, kept as a signed byte
        SEX
        PSHS X
        LDX <TMP
        STD 2,X
        LDX <TMP+2
        COMA
        NEGB
        SBCA #255
        STD 2,X
        PULS X
        PULS B
        INCB
        BITB #8
        BEQ R2
        ADDB #8
        BPL R2
        LEAY 10,Y
        BRA R1
R9      CLR >RTON
        RTS
RMG     EQU 32
REG     EQU 34

; SETSLOT: the slot B holds the piece A (its code): every table by slot. Keeps A, B, U, Y.
SETSLOT PSHS D
        LDX #RPG
        LDA A,X
        LDX #PPAGE
        STA B,X
        LDA ,S
        LDX #CODES
        STA B,X
        LDX #CPH
        LDA A,X
        LDX #PHS
        STA B,X
        LDA ,S
        LDX #CMASK
        LDA A,X
        LDX #KMASK
        STA B,X
        LDA ,S
        LDX #CSEE
        LDA A,X
        LDX #SEEV
        STA B,X
        LDA ,S
        ANDA #7
        LSLA
        LSLA
        LSLA
        ADDA #$40
        LDX #MVV
        STA B,X
        LDA ,S
        JSR PATCHG              ; the generators' jumps for this slot
        BSR HEADSP
        PULS D,PC

; The first word of a slot's copy in a loop over the pieces: LDB >PL + slot, or a branch to the next copy. A slot that is empty at the
; root stays so in the whole search and is passed over in every loop; a pawn in those of LEASTL, which looks for pawns on the
; board, and of THREATS, which does not count them. In GENC the slots that are not empty have their word from PATCHG.
; HEADS: for the root; the slot in B, its square on the stack. HEADSP: after a change of the piece, LEASTL and THREATS only. Both keep D and Y.
HEADSP  PSHS D,Y
        BSR ISPAWN
        LDY #HTAB+6
        BRA HD2
HEADS   PSHS D,Y
        LDY #HTAB
        LDA 6,S
        BMI HD1
        LEAY 3,Y
        BSR ISPAWN
        LSRA                    ; GENQUI: no branch
        BRA HD2
HD1     LDA #$F0
HD2     BITB #$10
        BNE HD3
        LEAY HTABB-HTAB,Y
HD3     ANDB #$0F
        BEQ HD9                 ; a king
        PSHS D                  ; a bit for each loop, 1: the branch; the copy's number
HD4     LDA 1,S
        LDB ,Y                  ; the size of a copy
        BEQ HD8
        MUL
        ADDD 1,Y
        TFR D,X
        LDA #$20
        LDB ,Y
        SUBB #2
        LSL ,S
        BCS HD5
        LDD #$F600+PL/256
HD5     STD ,X
        LEAY 3,Y
        BRA HD4
HD8     LEAS 2,S
HD9     PULS D,Y,PC
ISPAWN  LDX #CODES              ; A = $C0 for a pawn, else 0. Clobbers X.
        LDA B,X
        ANDA #7
        CMPA #1
        BEQ IP1
        CLRA
        RTS
IP1     LDA #$C0
        RTS
HEAD    MACRO                   ; the size of a copy, the first copy
        FCB \1
        FDB \2
        ENDM
HTAB    HEAD W_CSIZE,W_CJ0
        HEAD QSIZE,QJ0
        HEAD LSIZE,LEASTW
        HEAD TSIZE,THRW-TSIZE
        FCB 0
HTABB   HEAD B_CSIZE,B_CJ0
        HEAD QSIZE,QJ16
        HEAD LSIZE,LEASTB
        HEAD TSIZE,THRB-TSIZE
        FCB 0

; SETUP: the position of SETB into the board, the lists and ply 0's page. DP = FRAMES' page.
SETUP   LDX #BRD-64
        LDA #$80
S1      STA ,X+
        CMPX #BRD+192
        BNE S1
        LDX #BRD
S2      CLR ,X+
        CMPX #BRD+8
        BNE S2
        LDX #BRD+16             ; the other seven ranks
S3      LDB #8
S4      CLR ,X+
        DECB
        BNE S4
        LEAX 8,X
        CMPX #BRD+128
        BNE S3
        LDU #SETB
        LDB #$10
S5      LDA ,U                  ; the square
        PSHS A
        LDX #PL
        STA B,X
        BMI S6
        LDX #BRD
        STB A,X
        LDA 32,U
        JSR SETSLOT
S6      JSR HEADS
        PULS A
        LEAU 1,U
        INCB
        CMPB #$30
        BNE S5
        LDX #FRAMES
        LDA >SETB+64
        JSR SIDES
        LDD #MVW
        STD <LCUR
        STD <LEND
        LDD #MVS
        STD <SEND
        LDD >SETB+65
        STA <CASTL
        STB <EPSQ
        LDA >SETB+67
        STA <HMC
; CALC: key, scores and phase of ply 0's page from the lists.
CALC    LDX #CKEY
        LDB <CASTL
        LSLB
        LSLB
        ABX
        LDD ,X
        STD <KEY
        LDD 2,X
        STD <KEY+2
        LDA <EPSQ
        BMI C1
        JSR EPKEY
        LDD <KEY
        EORA ,X
        EORB 1,X
        STD <KEY
        LDD <KEY+2
        EORA 2,X
        EORB 3,X
        STD <KEY+2
C1      LDA <BLACKTM
        BEQ C2
        LDD <KEY
        EORA #ZSIDE0>>8
        EORB #ZSIDE0&255
        STD <KEY
        LDD <KEY+2
        EORA #ZSIDE2>>8
        EORB #ZSIDE2&255
        STD <KEY+2
C2      CLRA
        CLRB
        STD <MG
        STD <EG
        STA <PHASE
        LDB #$10
C3      STB <TMP
        LDX #PL
        LDA B,X
        BMI C4
        STA <TMP+1
        LDX #PHS
        LDA B,X
        ADDA <PHASE
        STA <PHASE
        LDX #PPAGE
        LDA B,X
        CLRB
        TFR D,X
        LDB <TMP+1
        ABX
        ABX
        ABX
        ABX
        LDD <KEY
        EORA ,X
        EORB 1,X
        STD <KEY
        LDD <KEY+2
        EORA 2,X
        EORB 3,X
        STD <KEY+2
        LDD <MG
        ADDD RMG,X
        STD <MG
        LDD <EG
        ADDD REG,X
        STD <EG
C4      LDB <TMP
        INCB
        CMPB #$30
        BNE C3
        RTS

; SIDES: the cells of all plies that depend on who is to move at the root: A = 0 White, 8 Black; X = FRAMES.
SIDES   EQU *
S7      LEAY 256,X
        STY CHILD,X
        LEAY -512,Y
        STY PARENT,X
        PSHS A
        TSTA
        BNE S8
        LDD #$1020
        LDY #B_ATTACK           ; White to move: does Black attack?
        BRA S9
S8      LDD #$2010
        LDY #W_ATTACK
S9      STD KSLOT,X
        ANDA #$20
        STA BLACKTM,X
        STY ATTV,X
        LDA #DIRT>>8
        STA KLINE,X
        STA ELINE,X
        LDA #RATK>>8
        STA EATK,X
        PULS A
        EORA #8
        LEAX 256,X
        CMPX #FRAMES+41*256
        BNE S7
        RTS

; EPKEY: X = the key of the e.p. square A.
EPKEY   ANDA #7
        LSLA
        LSLA
        LDX #EPK
        LEAX A,X
        RTS

RPGSRC  FCB 0,$20,$28,$24,0,$2C,$30,$34,0,$22,$2A,$26,0,$2E,$32,$36
        FCB 0,0,1,0,0,1,2,4,0,0,1,0,0,1,2,4
        FCB 0,A_WP,A_N,A_K,0,A_DIAG,A_ORTH,A_DIAG+A_ORTH,0,A_BP,A_N,A_K,0,A_DIAG,A_ORTH,A_DIAG+A_ORTH
        FCB 0,1,3,40,0,3,5,9,0,1,3,40,0,3,5,9
STEPS   FCB $01,A_OF,$FF,A_OF,$10,A_OF,$F0,A_OF,$11,A_DF,$0F,A_DF,$EF,A_DF,$F1,A_DF
KNOFF   FCB $21,$1F,$12,$0E,$F2,$EE,$E1,$DF
PNOFF   FCB $0F,A_WP,$11,A_WP,$F1,A_BP,$EF,A_BP
CRSRC   FCB $00,$FD,$04,$FC,$07,$FE,$70,$F7,$74,$F3,$77,$FB,$FF
RECSRC  FDB PST_MG_PAWN,PST_EG_PAWN,100,100,REC
        FDB PST_MG_KING,PST_EG_KING,0,0,REC+$400
        FDB PST_MG_KNIGHT,PST_EG_KNIGHT,357,285,REC+$800
        FDB PST_MG_BISHOP,PST_EG_BISHOP,384,294,REC+$C00
        FDB PST_MG_ROOK,PST_EG_ROOK,479,498,REC+$1000
        FDB PST_MG_QUEEN,PST_EG_QUEEN,919,941,REC+$1400
        FDB 0
