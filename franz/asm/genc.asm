; genc.asm: the captures and queenings of one colour, the generator that runs in every second node. Included once for each
; colour (PREFIX W, B). Before the include: ENEMY = the enemy's colour bit, FIRST = the side's first slot, UP = its pawns'
; step, SEVENTH = the comparison that finds a pawn before its last rank.
;
; Every slot has its own copy of the loop's body, ending in a jump to its piece's routine; the jump's operand is written when a
; slot gets its piece (PATCHG). The order scores are pushed: the system stack pointer is the pointer of the score plane, which
; grows downwards, so an interrupt overwrites nothing. X = BRD + from throughout.
;   MC6809: U = the move words' pointer, Y = the way back to the loop.
;   HD6309: W = the move words' pointer, U = the way back, Y = PL, so a capture needs no pointer reloaded.

; STORE kind: the capture of the slot B.
STORE   MACRO
        IF H6309
        LDA B,Y                 ; its square
        ADDB #MVV-PL
        LDB B,Y
        SUBB \1
        PSHS B
        TFR A,B
        LDA <GFROM
        STD ,W++
        ELSE
        LDX #PL
        LDA B,X
        ADDB #MVV-PL
        LDB B,X
        SUBB \1
        PSHS B
        TFR A,B
        LDA <GPTR+1             ; from: the board lies within one page
        SUBA #BRD&255
        STD ,U++
        LDX <GPTR
        ENDIF
        ENDM

BACK    MACRO
        IF H6309
        JMP ,U
        ELSE
        JMP ,Y
        ENDIF
        ENDM

; PROBE1 step,kind: one square
PROBE1  MACRO
        LDB \1,X
        BITB #ENEMY
        BEQ .p\@
        STORE \2
.p\@
        ENDM

; CRAY step: a line of squares up to the first piece
CRAY    MACRO
        LDB (\1),X
        BNE .h\@
        LDB 2*(\1),X
        BNE .h\@
        LDB 3*(\1),X
        BNE .h\@
        LDB 4*(\1),X
        BNE .h\@
        LDB 5*(\1),X
        BNE .h\@
        LDB 6*(\1),X
        BNE .h\@
        LDB 7*(\1),X
.h\@    BITB #ENEMY
        BEQ .n\@
        STORE <GKIND
.n\@
        ENDM

GENC    LDA <EPSQ               ; an e.p. square: the general generator
        BMI GC0
        LDA <DEPTH              ; the quiescence has no killers; only a quiet queening would be compared with them
        BNE GC1
        JSR NOKILL
GC1     LDA #G_CAPT
        JMP GEN
GC0     STS >SAVES
        LDS <SEND
        IF H6309
        LDW <LEND
        LDY #PL
        ELSE
        LDU <LEND
        ENDIF
COPYSLOT MACRO
CJ\1    LDB >PL+FIRST+\1        ; (a pawn's copy: BRA to its own part instead)
        BMI .n\@
        IF H6309
        STB <GFROM
        ENDIF
        LDX #BRD
        ABX
        IF H6309
        LDU #.n\@
        ELSE
        STX <GPTR
        LDY #.n\@
        ENDIF
        JMP >GRET               ; (operand written by PATCHG)
.p\@    LDB >PL+FIRST+\1        ; a pawn: its two captures are looked at in place
        LDX #BRD
        ABX
        CMPB #RANK7
        IF UP>0
        BHS .c\@                ; before its last rank it may queen; a captured one, $80, goes the same way
        ELSE
        BLT .c\@
        ENDIF
        LDA UP-1,X              ; both in one test: their colour bits together
        ORA UP+1,X
        BITA #ENEMY
        BEQ .n\@
.c\@    STB <GFROM
        IF H6309
        LDU #.n\@
        ELSE
        STX <GPTR
        LDY #.n\@
        ENDIF
        JMP CPAWN
.n\@
        ENDM
        COPYSLOT 0
        COPYSLOT 1
        COPYSLOT 2
        COPYSLOT 3
        COPYSLOT 4
        COPYSLOT 5
        COPYSLOT 6
        COPYSLOT 7
        COPYSLOT 8
        COPYSLOT 9
        COPYSLOT 10
        COPYSLOT 11
        COPYSLOT 12
        COPYSLOT 13
        COPYSLOT 14
        COPYSLOT 15
CJ16    IF H6309
        STW <LEND
        ELSE
        STU <LEND
        ENDIF
        STS <SEND
        LDS >SAVES
        RTS
CSIZE   EQU CJ1-CJ0
        IF H6309                ; where the copy's jump lies
CJMP    EQU 3+2+2+3+1+3
        ELSE
CJMP    EQU 3+2+3+1+2+4
        ENDIF
COPER   EQU CJ0+CJMP+1          ; the first copy's operand

CPAWN   LDB <GFROM
        CMPB #RANK7
        IF UP>0
        BHS CPROMO
        ELSE
        BLT CPROMO
        ENDIF
        PROBE1 UP-1,#1
        PROBE1 UP+1,#1
        BACK
; a pawn before its last rank: the general generator, with the real stack
CPROMO  TSTB
        BMI CPR2                ; captured
        STS <SEND
        LDS >SAVES
        LDB ,X
        STB <GSLOT
        LDA <DEPTH
        BNE CPR1
        JSR NOKILL
CPR1    EQU *
        LDA #G_CAPT
        STA <GMODE
        IF H6309
        STW <LEND
        PSHS U
        LDU <LEND
        JSR GPIECE
        STU <LEND
        PULS U
        LDW <LEND
        LDY #PL
        ELSE
        PSHS Y
        JSR GPIECE
        PULS Y
        ENDIF
        STS >SAVES
        LDS <SEND
CPR2    BACK

; A knight's or a king's squares seldom hold an enemy: four or eight are asked at once, by their colour bits together.
CKNIGHT LDB 33,X
        ORB 31,X
        ORB 18,X
        ORB 14,X
        BITB #ENEMY
        BEQ CKN1
        PROBE1 33,#2
        PROBE1 31,#2
        PROBE1 18,#2
        PROBE1 14,#2
CKN1    LDB -14,X
        ORB -18,X
        ORB -31,X
        ORB -33,X
        BITB #ENEMY
        BEQ CKN2
        PROBE1 -14,#2
        PROBE1 -18,#2
        PROBE1 -31,#2
        PROBE1 -33,#2
CKN2    BACK
CKING   LDB 1,X
        ORB -1,X
        ORB 16,X
        ORB -16,X
        ORB 17,X
        ORB 15,X
        ORB -17,X
        ORB -15,X
        BITB #ENEMY
        BEQ CKN2
        PROBE1 1,#3
        PROBE1 -1,#3
        PROBE1 16,#3
        PROBE1 -16,#3
        PROBE1 17,#3
        PROBE1 15,#3
        PROBE1 -17,#3
        PROBE1 -15,#3
        BACK
CROOK   LDA #6
        BRA CORTH
CQUEEN  LDA #7
CORTH   STA <GKIND
        CRAY 1
        CRAY -1
        CRAY 16
        CRAY -16
        LDA <GKIND
        CMPA #7
        BEQ CDIAG
        BACK
CBISHOP LDA #5
        STA <GKIND
CDIAG   CRAY 17
        CRAY 15
        CRAY -17
        CRAY -15
        BACK
CTAB    FDB GRET,CPAWN,CKNIGHT,CKING,GRET,CBISHOP,CROOK,CQUEEN
