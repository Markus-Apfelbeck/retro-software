; search.asm: the search below the root. (c/search.c; the names of its parts are the same.)

; ONWARD: LCUR and SCUR to the next entry: a word on, a score down
ONWARD  MACRO
        IF H6309
        LDQ <LCUR
        ADDD #2
        DECW
        STQ <LCUR
        ELSE
        LDX <LCUR
        LEAX 2,X
        STX <LCUR
        LDX <SCUR
        LEAX -1,X
        STX <SCUR
        ENDIF
        ENDM

; ==== a child =========================================================================================================
; CALL: searches the node after MOVE to the depth A with the window turned round. Out: D = its score from here.
CHILDOF MACRO
        LDY <CHILD
        STA DEPTH,Y             ; (keeps CHKKNOW)
        BNE .ca1\@
        LDB <SPLIT              ; the quiescence's plies: 0 below a full-width node
        BNE .ca0\@
        LDB <QPLY
        INCB
        BRA .ca0a\@
.ca0\@     CLRB
.ca0a\@    STB QPLY,Y
        LDD <ALPHA              ; the rest is fetched by QFETCH, if the static score does not end the node
        NEGATE
        STD BETA,Y
        LDA <CHILD
        PSHS DP
        TFR A,DP
        JSR QSEA
        PULS DP
        NEGATE
        BRA .e\@
        IF H6309
.ca1\@     LDD <BETA
        NEGD
        STD ALPHA,Y
        LDD <ALPHA
        NEGD
        STD BETA,Y
        ELSE
.ca1\@     LDD <BETA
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
        IF H6309
        LDQ <LEND               ; and SEND
        STQ LEND,Y
        ELSE
        LDD <LEND
        LDX <SEND
        STD LEND,Y
        STX SEND,Y
        ENDIF
        LDA <CHILD
        PSHS DP
        TFR A,DP
        JSR SEARCH
        PULS DP
        IF H6309
        NEGD
        ELSE
        COMA
        NEGB
        SBCA #255
        ENDIF
.e\@
        ENDM
CALL    CHILDOF
        RTS

; QFETCH: the lists' ends and alpha from the parent's page. X = that page, D = alpha. (Clobbers W.)
QFETCH  MACRO
        LDX <PARENT
        IF H6309
        LDQ LEND,X              ; and SEND
        STQ <LEND
        ELSE
        LDD LEND,X
        STD <LEND
        LDD SEND,X
        STD <SEND
        ENDIF
        LDD BETA,X
        NEGATE
        STD <ALPHA
        ENDM

; QSEA: the quiescence node in DP, below a full-width node or one in check. BETA is set, LEND, SEND and ALPHA are not.
QA5     CMPA #100
        BLO QA5A
        JSR INCHECK
        BEQ QADRAW
QA5A    JSR REPEAT
        BEQ QA1
QADRAW  CLRA
        CLRB
QA9     RTS
QA6     QFETCH                  ; the reply to a check: every answer, no standing pat
        JSR NODESET
        LBNE EVAL
        LDA #F_CHECK
        STA <NFLAGS
        JSR NOKILL
        JSR GENEVA
        JMP LOOP
QSEA    DEC >NLEFT              ; (whoever made the child has cleared PKNOWN)
        BNE QA0
        JSR CLOCK
QA0     LDA <HMC
        CMPA #4
        BHS QA5
QA1     LDA <QPLY
        BNE QA2
        LDA <CHKKNOW            ; the parent knows it, but for the root
        BNE QA1A
        JSR INCHECK
        BRA QA1B
QA1A    LSRA
QA1B    BNE QA6
QA2     EQU *
        IF QUIETT
        QFETCH
        JSR PROBE               ; every entry is deep enough here
        BEQ QA2A
        LDD <SCORE
        RTS
QA2A    EQU *
        ENDIF
        JSR EVAL
        CMPD <BETA
        BLT QA2B
        RTS
QA2B    STD <STAND
        QFETCH
        CMPD <STAND
        BGE QA3
        LDD <STAND
        STD <ALPHA
QA3     LDA <QPLY
        LBEQ QN3
        JSR INCHECK
        LBEQ QN3
        LBRA QNCHK

; ==== SEARCH ==========================================================================================================
; The full-width node in DP: its state (make), ALPHA, BETA, DEPTH, LEND, SEND. Out: D = the score, within the window or at its
; edge; a quiescence node's static score may lie above BETA.
SEARCH  DEC >NLEFT              ; nodes are counted in sixteens; each time the clock is read
        BNE SE0
        JSR CLOCK
SE0     LDA <HMC
        CMPA #4
        BLO SE2
        CMPA #100
        BLO SE1
        JSR INCHECK
        BEQ SEDRAW
SE1     JSR REPEAT
        BNE SEDRAW
SE2     JMP FULL0
SEDRAW  CLRA
        CLRB
        RTS
QS9     JMP EVAL

        IF QUIETT==0
; ---- quiescence below quiescence ------------------------------------------------------------------------------------------
QNODE   DEC >NLEFT
        BNE QN1
        JSR CLOCK
QN1     EQU *
        PREFIX QN
        INCLUDE "blend.asm"     ; (EVAL)
        PREFIX
        CMPD <BETA
        LBGE QN9
        STD <STAND
        QFETCH
        CMPD <STAND
        BGE QN2
        LDD <STAND
        STD <ALPHA
QN2     LDB QPLY,X
        INCB
        STB <QPLY
        CLR <DEPTH
        JSR INCHECK
        BEQ QN3
        ENDIF
QNCHK   JSR NODESET             ; in check: the captures by the general loop
        LBNE QN8
        LDA #F_CHECK
        STA <NFLAGS
        LDX #ALLINE
        STX <KLINE
        JSR CAPTS
        IF QUIETT
        JSR FIRST
        ENDIF
        JMP LOOP
; the quiescence node, not in check: its captures
        IF QUIETT
QN3     JSR NODESET             ; the general loop takes this node, too
        LBNE QN8
        JSR CAPTS
        JSR FIRST
        JMP LOOP
        ELSE
QN3     TFR DP,A
        CMPA #(FRAMES>>8)+40
        LBHS QN8
        LDD <LEND
        CMPD #MVWLIM
        LBHS QN8
        STD <LCUR
        LDD <SEND
        STD <SCUR
        CLR <NFLAGS
        LDX #PL                 ; the lines through the own king
        LDB <KSLOT
        LDB B,X
        NEGB
        ADDB #$80
        LDA #DIRT>>8
        STD <KLINE
        CLR >QUEENED            ; (CAPTS in place)
        LDA <BLACKTM
        BNE QN4
        JSR W_GENC
        BRA QN5
QN4     JSR B_GENC
QN5     LDA >QUEENED
        BEQ QL1
        LDA #F_QUEEN
        STA <NFLAGS
QL1     LDD <LEND
        SUBD <LCUR
        LBEQ QL8
        CMPD #2
        BEQ QL2
        LDX <SEND               ; (PICK in place: no table's move here, fewer than 128 captures)
        LDA #$FF
        STA -1,X
        LDX <SCUR
        LDA ,-X
        LEAY ,X
QP1     CMPA ,-X
        BHS QP1
        CMPX <SEND
        BLO QP2
        LDA ,X
        LEAY ,X
        BRA QP1
QP2     LDX <SCUR
        LEAX -1,X
        STY <TMP
        CMPX <TMP
        BEQ QL2                 ; it stands in front already
        LDB ,X
        STB ,Y
        STA ,X
        TFR X,D                 ; how many entries on
        SUBB <TMP+1
        LSLB
        LDX <LCUR
        LDU ,X
        ABX
        LDD ,X
        STU ,X
        LDX <LCUR
        STD ,X
        BRA QL2A
QL2     LDX <LCUR
        LDD ,X
QL2A    BPL QL3
        ANDA #$88
        ANDB #$88
        CMPD #$8000
        BNE QL4                 ; a queening
QL3     LDX <SCUR
        LDB -1,X                ; $39 + 8 * victim + 7 - attacker
        SUBB #$39
        STB <TMP
        LSRB
        LSRB
        ANDB #$0E
        LDX #DELTA
        ABX
        LDD ,X                  ; the victim's value and the margin
        ADDD <STAND
        CMPD <ALPHA
        LBLE QL7
        LDX #QRISK
        LDB <TMP
        LDA B,X
        BEQ QL4
        JSR LOSSBY
        LBNE QL6
QL4     LDX <LCUR
        LDD ,X
        LBMI QL4S
        STD <MOVE               ; (MAKE in place: a capture, and no key is needed)
        MKBOARD
        MKRECS
        MKSCORE QL4C
QL4C    LDB <MFROM
        LDX <KLINE
        LDA B,X
        BEQ QL5
        CMPA #LINEALL
        BEQ QL4A
        JSR ONLINE
        BEQ QL5
        BRA QL4B
QL4S    JSR MAKE
QL4A    JSR LEGAL1
        BEQ QL5
QL4B    JSR UNMAKE
        BRA QL6
; The child: a quiescence node below one that is not in check and has made a capture or a queening: no repetition, no table, no
; late moves. It gets its beta and nothing else; what it needs beyond the static score it fetches from the parent's page itself.
QL5     CLR <SPLIT
        LDY <CHILD
        LDD #0
        STD CHKKNOW,Y           ; and PKNOWN
        LDD <ALPHA
        NEGATE
        STD BETA,Y
        LDA <CHILD
        PSHS DP
        TFR A,DP
        JSR QNODE
        PULS DP
        NEGATE
        STD <SCORE
        TAKEBAK
        LDD <SCORE
        CMPD <ALPHA
        BLE QL6
        CMPD <BETA
        BGE QL9
        STD <ALPHA
QL6     ONWARD
        JMP QL1
QL7     LDA <NFLAGS             ; alpha is out of reach, and so for the captures behind it, except a queening
        BITA #F_QUEEN
        BNE QL6
QL8     LDD <ALPHA
        RTS
QL9     LDD <BETA
        RTS
        ENDIF
QN8     LDD <STAND
QN9     RTS

; NODESET: the cells of a node that will look at moves. Z clear: no room on the move stack, or 40 plies from the root: the node
; is evaluated.
NODESET TFR DP,A
        CMPA #(FRAMES>>8)+40
        BHS NS9
        LDD <LEND
        CMPD #MVWLIM
        BHS NS9
        STD <LCUR
        LDX #PL                 ; the kings' lines
        LDB <KSLOT
        LDA #$80
        SUBA B,X
        STA <KLINE+1
        LDA #DIRT>>8
        STA <KLINE
        LDB <EMASK
        LDA #$80
        SUBA B,X
        STA <ELINE+1
        STA <EATK+1
        LDD <SEND
        STD <SCUR
        LDD #$FFFF
        STD <TRIED
        STD <BESTM
        CLRB
        STB <NFLAGS
        STB <LEGAL
        STB <FUTON
        STB <PUTOFF
        RTS
NS9     LDA #1
        RTS

FULL0   BSR NODESET
        LBNE QS9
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
        LDA <NFLAGS             ; (0 or F_CHECK)
        ORA #F_CAPTS+F_QUIET
        BITA #F_CHECK
        BEQ TT2
        ANDA #255-F_CAPTS       ; in check there is one stage
TT2     STA <NFLAGS
        BRA LOOP
; the rarer ways on from the loop
LOOPST  JMP STAGE
LOOPCH  JMP CHECKED
LOOPQ   JSR QVERD
        LBEQ PLAY
        CMPA #1
        LBEQ NEXT
        LDD <ALPHA              ; nothing further on can lift alpha
        RTS
TT8     LDX <LCUR
        STX <LEND
        LDX <SCUR
        STX <SEND
TT9     LDA <NFLAGS
        BEQ TT10
        JSR GENEVA
        BRA LOOP
TT10    LDA #F_QUIET
        STA <NFLAGS
        JSR CAPTS
        JSR FIRST

; ==== the moves ========================================================================================================
LOOP    LDD <LEND
        SUBD <LCUR
        BEQ LOOPST
        CMPD #2                 ; the last one needs no picking
        BEQ LP1
        LDA <NFLAGS
        BMI LP1
        JSR PICK
        BNE LP1
        LDA <NFLAGS
        ORA #F_SORTD
        STA <NFLAGS
LP1     LDA <NFLAGS
        BITA #F_CHECK
        BNE LOOPCH
        LDB <DEPTH
        BEQ LOOPQ
LP2     ANDA #F_QUIET           ; a losing capture waits
        BEQ LP3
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
        LDB <MFROM
        BMI PLYL
        LDX <KLINE              ; off every line through the own king: legal
        LDA B,X
        BEQ PLY1
        CMPA #LINEALL
        BEQ PLYL
        JSR ONLINE
        BEQ PLY1
        BRA PLYU
PLYL    JSR LEGAL1
        BEQ PLY1
PLYU    JSR UNMAKE
        JMP NEXT
PLY1    LDA <LEGAL
        BNE PLY2
        LDB <DEPTH
        STB <SPLIT
PLY2    INCA
        STA <LEGAL
        LDB <MFROM              ; does it give check? Few moves can; the child knows then as well
        BMI PLYC
        LDX <ELINE
        LDA B,X
        BNE PLYC
        LDX <EATK
        LDB <MTO
        LDA B,X
        BEQ PLYN
        LDX #KMASK
        LDB <MSLOT
        ANDA B,X
        BEQ PLYN
PLYC    JSR GAVECHK
        BNE PLY8
        BRA PLYD
        IF QUIETT==0
PLYDJ   JMP PLYO
        ENDIF
PLYN    LDY <CHILD
        LDD #$0100              ; no check; PKNOWN 0
        STD CHKKNOW,Y
PLYD    LDA <DEPTH
        IF QUIETT==0
        CMPA #1
        BEQ PLYDJ
        BLO PLY8A
        ELSE
        CMPA #2
        BLO PLY8B
        ENDIF
        LDA <LEGAL              ; late quiet moves less deep
        CMPA #4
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
        JMP THREATS             ; it goes on at LATE, or at PLY8 when the piece threatens something
LATE    LDB #1                  ; the plies the move is searched less deep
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
LT6     EQU *
        NEGA
        DECA
        ADDA <DEPTH
        IF QUIETT==0
        BEQ PLYDJ               ; no depth left: started in place, too
        ENDIF
        JSR CALL
        CMPD <ALPHA
        BLE PLY9
PLY8    LDA <DEPTH
PLY8B   TSTA
        BEQ PLY8A
        DECA
PLY8A   CHILDOF
PLY9    STD <SCORE
PLY9A   TAKEBAK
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
NEXT    ONWARD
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
SG4     LDA <NFLAGS             ; (0 or F_CHECK)
        BNE SG4A
        JSR GENQUI
        BRA SG5A
SG4A    JSR GENEVA
        BRA SG5A
SG5     JSR GEN
SG5A    EQU *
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
; A score of $FF put behind the last one ends the scan, so an entry costs one comparison.
PICK    LDX <SEND
        LDA #$FF
        STA -1,X
        LDX <SCUR
        LDA ,-X                 ; the best so far
        CMPA #$FF
        BEQ PK9                 ; the table's move, first already
        LEAY ,X                 ; and where
PK1     CMPA ,-X
        BHS PK1
        CMPX <SEND
        BLO PK3
        LDA ,X
        LEAY ,X
        CMPA #$FF
        BNE PK1
        IF H6309
PK3     LDX <SCUR
        LEAX -1,X
        CMPR X,Y
        BEQ PK9
        LDB ,X                  ; swap the scores
        STB ,Y
        STA ,X
        TFR X,D
        SUBR Y,D                ; how many entries on: two bytes each
        LDX <LCUR
        ADDR D,D
        ADDR X,D
        TFR D,Y
        LDD ,X
        LDW ,Y
        STW ,X
        STD ,Y
        LDX <SCUR
        LDA -1,X
        RTS
        ELSE
PK3     LDX <SCUR
        LEAX -1,X
        PSHS Y                  ; swap the scores
        CMPX ,S
        BEQ PK8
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
PK8     LEAS 2,S
        ENDIF
PK9     TSTA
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
        BHS RP6
        TST >LONGGAM            ; the ring holds the last 256
        BEQ RP4
RP6     EQU *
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

        IF QUIETT==0
; Depth 1, or a late move with no depth left, together more than half of all moves here: the child is a quiescence node, and it is known whether it
; stands in check. Its start (QSEA) is done in place, in its page. Most children stand pat: the move has not lifted alpha, and nobody needs its score.
PO5     JSR QA5
        JMP PO7
PO6     JSR QA6
        JMP PO7
PLYO    LDY <CHILD
        CLRA
        STA DEPTH,Y
        STA QPLY,Y
        LDD <ALPHA
        NEGATE
        STD BETA,Y
        LDA <CHILD
        TFR A,DP
        DEC >NLEFT
        BNE PO1
        JSR CLOCK
PO1     LDA <HMC
        CMPA #4
        BHS PO5
        LDA <CHKKNOW
        LSRA
        BNE PO6
        PREFIX PO
        INCLUDE "blend.asm"     ; (EVAL)
        PREFIX
        CMPD <BETA
        BLT PO4
        LDA <PARENT
        TFR A,DP
        TAKEBAK
        JMP NEXT
PO4     JSR QA2B
PO7     NEGATE
        LDX <PARENT
        STD SCORE,X
        TFR X,D
        TFR A,DP
        LDA <DEPTH
        CMPA #1
        BEQ PO8
        LDD <SCORE              ; a late move that was searched less deep has lifted alpha: again, in full
        CMPD <ALPHA
        BLE PO8
        JMP PLY8
PO8     JMP PLY9A
        ENDIF

; By depth from 3: the legal moves from which a late move loses two plies, and three.
LATE2   FCB 18,10,7,6,5
        FCB 255,255,255,24,19

; QVERD: what the quiescence does with the move at LCUR: A = 0 search it, 1 leave it out, 2 end the node; and the flags.
; A capture's order score tells both kinds: $39 + 8 * victim + 7 - attacker.
QVERD   EQU *                   ; (never in check)
        LDX <LCUR
        LDD ,X
        BPL QV1
        ANDA #$88
        ANDB #$88
        CMPD #$8000
        BNE QV0                 ; a promotion
QV1     LDX <SCUR
        LDB -1,X
        IF QUIETT
        CLR <TMP+1
        CMPB #$FF               ; the table's move: its score does not tell, the board does
        BNE QV1A
        INC <TMP+1
        LDX <LCUR
        LDD ,X
        ANDA #$77
        ANDB #$77
        LDX #BRD
        LDY #CODES
        LDB B,X
        BNE QV1B
        LDB #1                  ; e.p.
        BRA QV1C
QV1B    LDB B,Y
        ANDB #7
QV1C    LSLB
        LSLB
        LSLB
        STB <TMP
        LDB A,X
        LDA B,Y
        ANDA #7
        EORA #7
        ORA <TMP
        TFR A,B
        BRA QV1D
QV1A    EQU *
        ENDIF
        SUBB #$39
QV1D    STB <TMP
        LSRB
        LSRB
        ANDB #$0E
        LDX #DELTA
        ABX
        LDD ,X                  ; the victim's value and the margin
        ADDD <STAND
        CMPD <ALPHA
        BLE QV5
        LDX #QRISK
        LDB <TMP
        LDA B,X
        BEQ QV0
        JSR LOSSBY
        BNE QV7
QV0     CLRA
        RTS
QV5     EQU *
        IF QUIETT
        LDA <TMP+1              ; the table's move stands first whatever it takes
        BNE QV7
        ENDIF
        LDA <NFLAGS             ; alpha is out of reach, and so for the captures behind it, except a queening
        BITA #F_QUEEN
        BNE QV7
        LDA #2
        RTS
QV7     LDA #1
        RTS
; The captures of a node in check: a king's move, a capture of a knight or a move onto the line to the king may help, no other.
CHECKED LDA <KLINE
        CMPA #ALLINE>>8
        LBNE PLAY               ; (the evasions' list)
        LDX <LCUR
        LDD ,X
        LBMI PLAY
        LDX #PL
        PSHS B
        LDB <KSLOT
        LDB B,X
        STB <TMP
        PULS B
        CMPA <TMP
        LBEQ PLAY
        PSHS B
        SUBB <TMP
        LDX #DIRT
        LDA B,X
        PULS B
        BNE CKD2
        LDX #BRD                ; not on a line: a knight taken?
        ABX
        LDB ,X
        LDX #KMASK
        LDA B,X
        BITA #A_N
        LBNE PLAY
        JMP NEXT
CKD2    LDX #BRD                ; the squares from the king to the target must be empty
        STB <TMP+3
        LDB <TMP
        ABX
        LDB #BRD&255
        ADDB <TMP+3
        STB <TMP+4
        STA <TMP+5
CKD3    LDA <TMP+5
        LEAX A,X
        TFR X,D
        CMPB <TMP+4
        BEQ CKD4
        LDB ,X
        BEQ CKD3
        JMP NEXT
CKD4    LDB ,X
        LBNE PLAY                ; a capture on the line
        LDA <TMP+5              ; else the checking piece must stand behind
        JSR DI5
        LBNE PLAY
        JMP NEXT


; What a capture risks, by 8 * victim + 7 - attacker: the attacker's exchange value less the victim's; 0: nothing, the victim is worth as
; much or more, or a king takes.
QRISK   FCB 0,0,0,0,0,0,0,0
        FCB 8,4,2,0,0,2,0,0     ; a pawn: nothing for a king (it cannot be retaken) or a pawn
        FCB 6,2,0,0,0,0,0,0     ; a knight
        FCB 0,0,0,0,0,0,0,0     ; (a king)
        FCB 0,0,0,0,0,0,0,0
        FCB 6,2,0,0,0,0,0,0     ; a bishop
        FCB 4,0,0,0,0,0,0,0     ; a rook
        FCB 0,0,0,0,0,0,0,0     ; a queen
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
        JMP LOSS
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
        CLRA                    ; no move was made (eval.asm asks)
        CLRB
        STD <MOVE
        STD <MSLOT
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
        LDD #$0100              ; passing the move gives no check; PKNOWN 0
        STD CHKKNOW,Y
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
