; roottab.asm: the root's piece tables. (c/roottab.c)
;
; Pawns and kings change little during one search. What they leave to knights, bishops, rooks and queens is worked out once, at
; the root, and written into the pieces' records: the squares reached past the pawns, the nearness of the enemy king, the
; outposts. A node pays nothing for it. The addends are bytes from tables that mkdata.py rounds; they are summed in 16 bits.
; Each side is worked in its own view, Black's squares upside down.

RVIEW   EQU $6E00       ; the board in the side's view, with margins of 40 cells: V_ bits, $80 off the board
RHIGH   EQU $6F00       ; 10: by file + 1, the rank of the enemy pawn furthest from the side
V_COUNT EQU $01         ; the square counts when a piece reaches it: no own pawn on it, no enemy pawn attacks it
V_PAWN  EQU $02         ; a pawn of either side: a line ends here
V_DEF   EQU $04         ; an own pawn defends it
RTFLIP  EQU SGAIN       ; 1: 0 White, $70 Black
RTKING  EQU SGAIN+1     ; 1: the enemy king
RTSQ    EQU SGAIN+2     ; 1: the square, 0x88
RTI     EQU SGAIN+3     ; 1: the same, 0 to 63
RTDIST  EQU SGAIN+4     ; 1
RTPOST  EQU SGAIN+5     ; 1: an outpost
RTRANK  EQU SGAIN+6     ; 1: squares reached along the rank,
RTFILE  EQU SGAIN+7     ; 1: the file,
RTDIAG  EQU SGAIN+8     ; 1: the diagonals
RTOFF   EQU SGAIN+10    ; 2: the square's place in a piece's records
RTSUM   EQU SGAIN+12    ; 2

; ROOTAB: the records for the position of ply 0. In the end game they are the plain ones. Clobbers all.
ROOTAB  LDA >ENDGAME
        BEQ RT0
        LDA >RTON
        LBNE RECS
        RTS
RT0     LDA #1
        STA >RTON
        CLRA
        BSR RTSIDE
        LDA #$70
RTSIDE  STA <RTFLIP
        LDX #RVIEW-40
        LDA #$80
RT1     STA ,X+
        CMPX #RVIEW+168
        BNE RT1
        LDA #V_COUNT
        CLRB
RT2     LDX #RVIEW
        ABX
        STA ,X
        INCB
        BITB #8
        BEQ RT2
        ADDB #8
        BPL RT2
        LDX #RHIGH
RT3     CLR ,X+
        CMPX #RHIGH+10
        BNE RT3
        LDX #PL
        LDB #$20
        TST <RTFLIP
        BEQ RT4
        LDB #$10
RT4     LDA B,X
        EORA <RTFLIP
        STA <RTKING
; the pawns
        LDB #$10
RT5     STB <RTSQ               ; the slot
        LDX #PL
        LDA B,X
        BMI RT9
        LDX #CODES
        LDB B,X
        ANDB #7
        CMPB #1
        BNE RT9
        EORA <RTFLIP
        TFR A,B
        LDX #RVIEW
        ABX
        LDA <RTSQ               ; the owner: slot bit 4 White, bit 5 Black
        TST <RTFLIP
        BEQ RT6
        LSRA
RT6     BITA #$10
        BEQ RT7
        LDA #V_PAWN+V_DEF       ; its own (V_DEF stays if it was set: a second pawn may defend this one)
        ANDA ,X
        ORA #V_PAWN
        STA ,X
        LDA 15,X
        BMI RT6A
        ORA #V_DEF
        STA 15,X
RT6A    LDA 17,X
        BMI RT9
        ORA #V_DEF
        STA 17,X
        BRA RT9
RT7     LDA ,X                  ; the enemy's
        ORA #V_PAWN
        STA ,X
        LDA -15,X
        ANDA #255-V_COUNT
        STA -15,X
        LDA -17,X
        ANDA #255-V_COUNT
        STA -17,X
        TFR B,A
        ANDB #7
        LDX #RHIGH+1
        ABX
        LSRA
        LSRA
        LSRA
        LSRA
        CMPA ,X
        BLS RT9
        STA ,X
RT9     LDB <RTSQ
        INCB
        CMPB #$30
        BNE RT5
; the squares
        CLR <RTI
        CLRB
RT10    STB <RTSQ
        LDX #DIST
        LDA <RTKING
        SUBA <RTSQ
        LDA A,X
        STA <RTDIST
        LDA <RTSQ               ; the record: 4 * square + 32, Black's pages behind White's
        EORA <RTFLIP
        LDB #4
        MUL
        ADDD #RMG
        TST <RTFLIP
        BEQ RT11
        ADDA #2
RT11    STD <RTOFF
        CLR <RTPOST
        LDX #RVIEW
        LDB <RTSQ
        ABX
        LDA ,X
        BITA #V_DEF
        BEQ RT12
        TFR B,A
        LSRA
        LSRA
        LSRA
        LSRA                    ; the rank
        CMPA #3
        BLO RT12
        CMPA #5
        BHI RT12
        ANDB #7
        LDY #RHIGH
        LEAY B,Y
        CMPA ,Y
        BLO RT12
        CMPA 2,Y
        BLO RT12
        INC <RTPOST
RT12    EQU *
RTRAY   MACRO                   ; step: A += the squares that count along a line from RTSQ, up to the first pawn
        LDX #RVIEW
        LDB <RTSQ
        ABX
.l\@    LEAX \1,X
        LDB ,X
        BMI .n\@
        LSRB
        ADCA #0
        LSRB
        BCC .l\@
.n\@
        ENDM
        CLRA
        RTRAY 1
        RTRAY -1
        STA <RTRANK
        CLRA
        RTRAY 16
        RTRAY -16
        STA <RTFILE
        CLRA
        RTRAY 17
        RTRAY 15
        RTRAY -17
        RTRAY -15
        STA <RTDIAG
RTHOP   MACRO
        LDB \1,X
        LSRB
        ADCA #0
        ENDM
        LDX #RVIEW
        LDB <RTSQ
        ABX
        CLRA
        RTHOP 33
        RTHOP 31
        RTHOP 18
        RTHOP 14
        RTHOP -14
        RTHOP -18
        RTHOP -31
        RTHOP -33
        LDX #RTN
        LDB A,X
        LDY #RTKN
        BSR RTPUT
        LDX #RTB
        LDA <RTDIAG
        LDB A,X
        LDY #RTKB
        BSR RTPUT
        LDX #RTRR
        LDA <RTRANK
        LDB A,X
        SEX
        PSHS D
        LDX #RTRF
        LDA <RTFILE
        LDB A,X
        SEX
        ADDD ,S++
        LDY #RTKR
        BSR RTPUT1
        LDX #RTQ
        LDA <RTDIAG
        ADDA <RTRANK
        ADDA <RTFILE
        LDB A,X
        LDY #RTKQ
        BSR RTPUT
        INC <RTI
        LDB <RTSQ
        INCB
        BITB #8
        LBEQ RT10
        ADDB #8
        LBPL RT10
        RTS

; RTPUT: the piece of the entry Y on this square: B (RTPUT1: D) and the rest of its addends into its record.
RTPUT   SEX
RTPUT1  ADDD ,Y                 ; the piece's own worth
        STD <RTSUM
        LDX 2,Y                 ; its table
        LDB <RTI
        ABX
        LDB ,X
        SEX
        ADDD <RTSUM
        STD <RTSUM
        LDX 6,Y                 ; the enemy king's nearness
        LDB <RTDIST
        ABX
        LDB ,X
        SEX
        ADDD <RTSUM
        TST <RTPOST
        BEQ RTP1
        ADDD 8,Y
RTP1    TST <RTFLIP
        BEQ RTP2
        NEGATE
RTP2    STD <RTSUM
        LDD 4,Y
        ADDD <RTOFF
        TFR D,X
        LDD <RTSUM
        STD ,X
        RTS
; by piece: worth, table, records, nearness, outpost
RTKN    FDB 357,PST_MG_KNIGHT,REC+$800,RTNEARN,RTPOSTN
RTKB    FDB 384,PST_MG_BISHOP,REC+$C00,RTNEARB,RTPOSTB
RTKR    FDB 479,PST_MG_ROOK,REC+$1000,RTNEARR,RTPOSTR
RTKQ    FDB 919,PST_MG_QUEEN,REC+$1400,RTNEARQ,RTPOSTQ
