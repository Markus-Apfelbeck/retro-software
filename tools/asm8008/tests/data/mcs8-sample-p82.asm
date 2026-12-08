* MUL - SIGNED INTEGER MULTIPLY
* CALL: ARGUMENTS IN C & D
* EXIT: HI ORDER PRODUCT IN B
*       LO ORDER PRODUCT IN C
* REGS: A,B,C,D,E, AND FLAGS ALTERED
* TIME: 1074 TO 1490 MICROSECONDS (8008)
MUL      XRA                1) COUNT AND NEGATE
         LEA                   NEGATIVE ARGUMENTS
         SUC
         JTS      MUL000
         JTZ      MUL000
         LCA
         INE
MUL000   XRA
         SUD
         JTS      MUL001
         JTZ      MUL001
         LDA
         INE
MUL001   LAE                2) MOVE COUNT MOD 2
         RAR                   TO CARRY
         CAL      UMUL      3) CALL 'UNSIGNED
         CTC      DNEG         MULTIPLY'. IF CARRY
         RET                   NEGATE RESULT; EXIT
* UMUL - UNSIGNED INTEGER MULTIPLY
* CALL: ARGUMENTS IN C & D
* EXIT: HI ORDER PRODUCT IN B
*       LO ORDER PRODUCT IN C
* REGS: A,B,0L, AND FLAGS EXCEPT CARRY ALTERED
* TIME: 890 TO 1130 MICROSECONDS (8008)
* UMULS - MULTI-PRECISION MULTIPLY ENTRY
*       (B&C := C * D + B)
UMUL     LBI      0
UMULS    LEI      9
UMUL00   LAC                1) ROTATE CARRY INTO
         RAR                   PRODUCT - MULTIPLIER
         LCA                   SHARED REGISTER,
         DCE                   FORCING NEXT LSB
         RTZ                   TO CARRY
         LAB                2) EXIT IF 8TH ITERATION
         JFC      UMUL01    3) IF STEP (1) SET CARRY
         ADD                   ADD MULTIPLICAND TO
UMUL01   RAR                   PRODUCT
         LBA                4) ROTATE MOST SIGNIFICA
         JMP      UMUL00       PRODUCT AND GO TO (1)
* DIV - SIGNED INTEGER DIVIDE
* CALL: HI ORDER DIVIDEND IN B
*       LO ORDER DIVIDEND IN C
*       DIVISOR IN D
* EXIT: QUOTIENT IN C
*       REMAINDER IN B
*       OVERFLOW FLAG IN CARRY (CY=0=>OV)
* REGS: A,B,C,D,E, AND FLAGS ARE ALTERED
* TIME: 922 TO 1416 MICROSECONDS (8008)
DIV      XRA                1) COUNT AND NEGATE
         LEA                   NEGATIVE ARGUMENTS
         SUB
         JTS      DIV000
         JTZ      DIV000
         INE
         CAL      DNEG
DIV000   XRA
         SUD
         JTS      DIV001
         JTZ      DIV001
         LDA
         INE
DIV001   LAE                2) MOVE COUNT MOD 2
         RAR                   TO CARRY
         CAL      UDIV      3) CALL 'UDIV'
         RAR                   EXIT WITH CARRY
         LEA                   = 0 IF OVERFLOW
         XRA                   OCCURRED
         ORC
         RTS
         LAB
         SUD
         RFC
         XRA                4) IF CARRY WAS
         ORE                   SET IN STEP (2)
         JFS      DIV002       NEGATE QUOTIENT
         XRA                   AND REMAINDER
         SUC
         LCA
         XRA
         SUB
         LBA
DIV002   LAI      200B      5) SET CARRY AND
         RAL                   EXIT
         RET
* UDIV - UNSIGNED INTEGER DIVIDE
* CALL: HI ORDER DIVIDEND IN B
*       LO ORDER DIVIDEND IN C
*       DIVISOR IN D
* EXIT: QUOTIENT IN C
*       REMAINDER IN B
*       NOTE: OVERFLOW IF B >= D
* REGS: A,B,C,E, AND FLAGS EXCEPT CARRY ALTERED
* TIME: 724 TO 1298 MICROSECONDS (8008)
* UDIVS - SINGLE PRECISION DIVIDEND ENTRY
UDIVS    LBI      0
UDIV     LEI      9
         LAB
UDIV00   LBA
         LAC                1) ROTATE CARRY INTO
         RAL                   DIVIDEND - QUOTIENT
         LCA                   SHARED REGISTER,
         DCE                   FORCING NEXT MSB
         JTZ      UDIV01       TO CARRY
         LAB                2) ROTATE MSB INTO
         RAL                   HI ORDER QUOTIENT
         SUD                3) SUBTRACT DIVISOR; IF
         JFC      UDIV00       LESS THAN HI ORDER QU
         ADD                   GO TO (1)
         JMP      UDIV00       ELSE ADD IT BACK
UDIV01   RAL                   AND GO TO (1)
         LEA                4) COMPLEMENT QUOTIENT
         LAI      377B         AND EXIT
         XRC
         LCA
         LAE
         RAR
         RET
* DNEG - DOUBLE PRECISION NEGATE
* CALL: HI ORDER IN B
*       LO ORDER IN C
* EXIT: HI ORDER IN B
*       LO ORDER IN C
* REGS: A,B,C, AND FLAGS ARE ALTERED
* TIME: 76 MICROSECONDS (8008)
* NOTE: -32768 CANNOT BE NEGATED
DNEG     XRA
         SUC
         LCA
         LAI      0
         SBB
         LBA
         RET
         END
