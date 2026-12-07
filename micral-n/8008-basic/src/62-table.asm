* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 21-TABLE: the syntax table, from the state diagrams of appendix C
* (pp. 31-36), in the entry format of appendix B (pp. 27-30).  The
* state numbers and the routine numbers (e1-e44, with their u, p and e
* mode letters) are the report's.  State 48 is the replica's: the
* second test of ST1's two-condition branch "SYMB = rswd, SEM = ...".
* DESIGN-CHOICES.MD gives the reading of every branch.
*
* State numbers.
SSTMT  EQU 1              STMNT
SST1   EQU 2
SL1    EQU 3
SL2    EQU 4
SL3    EQU 5
SG1    EQU 6
SG2    EQU 7
SIF1   EQU 8
SSTP1  EQU 9
SFOR1  EQU 10
SFOR2  EQU 11
SFOR3  EQU 12
SFOR4  EQU 13
SFOR5  EQU 14
SFOR6  EQU 15
SNXT1  EQU 16
SGS1   EQU 17
SGS2   EQU 18
SARR1  EQU 19
SARR2  EQU 20
SIN1   EQU 21
SIN2   EQU 22
SIN3   EQU 23
SPR1   EQU 24
SPR2   EQU 25
SPR3   EQU 26
SPR4   EQU 27
SDIM1  EQU 28
SDIM2  EQU 29
SDIM3  EQU 30
SDEF   EQU 31
SDEF1  EQU 32
SDEF2  EQU 33
SDEF3  EQU 34
SDEF4  EQU 35
SDEF5  EQU 36
SEXPR  EQU 37
SEX1   EQU 38
SBIF1  EQU 39
SARG1  EQU 40
SARG2  EQU 41
SFCN1  EQU 42
SFCN2  EQU 43
SXFCN  EQU 44             EXPRFCN
SOPER  EQU 45
SSTND  EQU 46             STEND
SL4    EQU 47
SST1K  EQU 48             ST1, second condition
*
* Field values.  HEADER: TYPE + QUAN + FAIL.
T0     EQU 0
T1     EQU 64
T2     EQU 128
T3     EQU 192
Q1     EQU 4
Q2     EQU 8
Q3     EQU 12
Q4     EQU 16
Q8     EQU 32
Q14    EQU 56
F0     EQU 0
F1     EQU 1
F2     EQU 2
* CONTROL byte 1: unparse bit, POP, push state.
XU     EQU 128
XPO    EQU 64
* CONTROL byte 2: routine * 4, parse bit, execute bit.
XP     EQU 2
XE     EQU 1
RT1     EQU 4
RT2     EQU 8
RT3     EQU 12
RT4     EQU 16
RT5     EQU 20
RT6     EQU 24
RT7     EQU 28
RT8     EQU 32
RT9     EQU 36
RT10    EQU 40
RT11    EQU 44
RT12    EQU 48
RT13    EQU 52
RT14    EQU 56
RT16    EQU 64
RT17    EQU 68
RT18    EQU 72
RT19    EQU 76
RT20    EQU 80
RT21    EQU 84
RT22    EQU 88
RT23    EQU 92
RT24    EQU 96
RT25    EQU 100
RT26    EQU 104
RT27    EQU 108
RT28    EQU 112
RT29    EQU 116
RT30    EQU 120
RT31    EQU 124
RT32    EQU 128
RT33    EQU 132
RT34    EQU 136
RT35    EQU 140
RT36    EQU 144
RT37    EQU 148
RT38    EQU 152
RT39    EQU 156
RT40    EQU 160
RT41    EQU 164
RT42    EQU 168
RT43    EQU 172
RT44    EQU 176
* CONTROL byte 3: end of branch, epsilon (reparse), next state.
XB     EQU 128
XEP    EQU 64
*
* The address of each state's entries.
STATAB DAD P01,P02,P03,P04,P05,P06,P07,P08,P09,P10,P11,P12
       DAD P13,P14,P15,P16,P17,P18,P19,P20,P21,P22,P23,P24
       DAD P25,P26,P27,P28,P29,P30,P31,P32,P33,P34,P35,P36
       DAD P37,P38,P39,P40,P41,P42,P43,P44,P45,P46,P47,P48
*
* STMNT (1): a sequence number, then ST1 with STEND to follow.
P01    DEF T1+Q1+F1,CCON
       DEF SSTND,0,XB+SST1
       DEF 1
* ST1 (2): a reserved word, else err 2.
P02    DEF T1+Q1+F1,CRSW
       DEF 0,0,XB+XEP+SST1K
       DEF 2
* ST1, second condition (48): which reserved word, else err 3.
P48    DEF T2+Q14+F1
       DEF TLET,0,0,XB+SL1
       DEF TGOTO,0,RT1+XE,XB+SG1
       DEF TIF,SIF1,0,XB+SEXPR
       DEF TSTOP,0,0,XB+SSTP1
       DEF TEND,0,0,XB+SSTP1
       DEF TFOR,0,0,XB+SFOR1
       DEF TNEXT,0,0,XB+SNXT1
       DEF TREM,XPO,RT14+XP+XE,XB+XEP
       DEF TGOSB,0,RT1+XE,XB+SGS1
       DEF TRET,0,RT17+XE,XB+SG2
       DEF TINP,0,0,XB+SIN1
       DEF TPRT,0,RT23+XE,XB+SPR1
       DEF TDIM,0,0,XB+SDIM1
       DEF TDEF,0,0,XB+SDEF
       DEF 3
* L1 (3): LET's variable.
P03    DEF T1+Q2+F1
       DEF CID,0,RT2+XE,XB+SL2
       DEF CARR,SL4,0,XB+SARR1
       DEF 4
* L2 (4): =, then the formula.
P04    DEF T2+Q1+F1
       DEF TEQ,SL3,0,XB+SEXPR
       DEF 5
* L3 (5): end of line.
P05    DEF T2+Q1+F1
       DEF TEOL,XPO,RT3+XE,XB+XEP
       DEF 6
* G1 (6): a sequence number.
P06    DEF T1+Q1+F1
       DEF CCON,0,RT4+XE,XB+SG2
       DEF 7
* G2 (7): end of line.
P07    DEF T2+Q1+F1
       DEF TEOL,XPO,RT5+XE,XB+XEP
       DEF 8
* IF1 (8): THEN.
P08    DEF T2+Q1+F1
       DEF TTHEN,0,RT6+XE,XB+SG1
       DEF 6
* STOP1 (9): end of line.
P09    DEF T2+Q1+F1
       DEF TEOL,XPO,RT7+XE,XB+XEP
       DEF 8
* FOR1 (10): the control variable.
P10    DEF T1+Q1+F1
       DEF CID,XU,RT8+XP+XE,XB+SFOR2
       DEF 4
* FOR2 (11): =.
P11    DEF T2+Q1+F1
       DEF TEQ,SFOR3,0,XB+SEXPR
       DEF 5
* FOR3 (12): TO.
P12    DEF T2+Q1+F1
       DEF TTO,SFOR4,RT9+XE,XB+SEXPR
       DEF 9
* FOR4 (13): STEP or end of line.
P13    DEF T2+Q2+F1
       DEF TSTEP,SFOR5,RT10+XE,XB+SEXPR
       DEF TEOL,0,RT10+XE,XB+XEP+SFOR6
       DEF 6
* FOR5 (14): end of line.
P14    DEF T2+Q1+F1
       DEF TEOL,0,RT11+XE,XB+XEP+SFOR6
       DEF 8
* FOR6 (15).
P15    DEF T0
       DEF XPO,RT12+XE,XB+XEP
* NEXT1 (16): the control variable.
P16    DEF T1+Q1+F1
       DEF CID,XU,RT13+XP+XE,XB+SG2
       DEF 4
* GOSUB1 (17): a sequence number.
P17    DEF T1+Q1+F1
       DEF CCON,0,RT4+XE,XB+SGS2
       DEF 7
* GOSUB2 (18): end of line.
P18    DEF T2+Q1+F1
       DEF TEOL,XPO,RT16+XE,XB+XEP
       DEF 8
* ARR1 (19): the first subscript.
P19    DEF T0
       DEF SARR2,RT18+XP+XE,XB+XEP+SEXPR
* ARR2 (20): a comma and the next subscript, or the right parenthesis.
P20    DEF T2+Q2+F1
       DEF CCOMA,SARR2,RT19+XP+XE,XB+SEXPR
       DEF CRPAR,XPO,RT20+XP+XE,XB
       DEF 6
* IN1 (21): INPUT's variable.
P21    DEF T1+Q2+F1
       DEF CID,0,RT21+XE,XB+SIN3
       DEF CARR,SIN2,0,XB+SARR1
       DEF 11
* IN2 (22).
P22    DEF T0
       DEF 0,RT22+XE,XB+XEP+SIN3
* IN3 (23): a comma or end of line.
P23    DEF T2+Q2+F1
       DEF CCOMA,0,0,XB+SIN1
       DEF TEOL,XPO,0,XB+XEP
       DEF 11
* PR1 (24): end of line, else the print list.
P24    DEF T2+Q1+F2
       DEF TEOL,XPO,0,XB+XEP
       DEF 0,0,XB+XEP+SPR2
* PR2 (25): a string, else a formula.
P25    DEF T2+Q1+F2
       DEF CQUOT,0,RT24+XP+XE,XB+SPR4
       DEF SPR3,0,XB+XEP+SEXPR
* PR3 (26).
P26    DEF T0
       DEF 0,RT25+XE,XB+XEP+SPR4
* PR4 (27): a comma or end of line.
P27    DEF T2+Q2+F1
       DEF CCOMA,0,0,XB+SPR2
       DEF TEOL,XPO,0,XB+XEP
       DEF 6
* DIM1 (28): an array.
P28    DEF T1+Q1+F1
       DEF CARR,XU+SDIM2,RT26+XP+XE,XB+SEXPR
       DEF 12
* DIM2 (29): a comma and a bound, or the right parenthesis.
P29    DEF T2+Q2+F1
       DEF CCOMA,SDIM2,RT27+XP+XE,XB+SEXPR
       DEF CRPAR,0,RT28+XP+XE,XB+SDIM3
       DEF 6
* DIM3 (30): a comma or end of line.
P30    DEF T2+Q2+F1
       DEF CCOMA,0,0,XB+SDIM1
       DEF TEOL,XPO,0,XB+XEP
       DEF 13
* DEF (31): FN and its letter.
P31    DEF T1+Q1+F1
       DEF CFN,XU,RT29+XP+XE,XB+SDEF1
       DEF 14
* DEF1 (32): (.
P32    DEF T2+Q1+F1
       DEF CLPAR,0,0,XB+SDEF2
       DEF 15
* DEF2 (33): the dummy parameter.
P33    DEF T1+Q1+F1
       DEF CID,0,RT30+XP+XE,XB+SDEF3
       DEF 16
* DEF3 (34): ).
P34    DEF T2+Q1+F1
       DEF CRPAR,0,0,XB+SDEF4
       DEF 17
* DEF4 (35): =, then the formula.
P35    DEF T2+Q1+F1
       DEF TEQ,SDEF5,RT31+XP+XE,XB+SEXPR
       DEF 5
* DEF5 (36): end of line.
P36    DEF T2+Q1+F1
       DEF TEOL,XPO,0,XB+XEP
       DEF 6
* EXPR (37): an operand or a unary operator.
P37    DEF T1+Q8+F1
       DEF CLP,SOPER,RT34+XE,XB+SEXPR
       DEF CID,0,RT32+XE,XB+SOPER
       DEF CARR,SEX1,0,XB+SARR1
       DEF CCON,0,RT36+XE,XB+SOPER
       DEF CADD,0,RT35+XE,XB+SEXPR
       DEF CNOT,0,RT35+XE,XB+SEXPR
       DEF CBIF,SBIF1,RT37+XE,XB+SARG1
       DEF CFN,SFCN1,RT38+XP+XE,XB+SARG1
       DEF 6
* EX1 (38): an array element's value.
P38    DEF T0
       DEF 0,RT33+XP+XE,XB+XEP+SOPER
* BIF1 (39): a built-in function's value.
P39    DEF T0
       DEF 0,RT39+XE,XB+XEP+SOPER
* ARG1 (40): ( and the argument.
P40    DEF T2+Q1+F1
       DEF CLPAR,SARG2,0,XB+SEXPR
       DEF 15
* ARG2 (41): ).
P41    DEF T2+Q1+F1
       DEF CRPAR,XPO,0,XB
       DEF 17
* FCN1 (42): call the function's formula.
P42    DEF T0
       DEF SFCN2,RT40+XE,XB+XEP+SXFCN
* FCN2 (43): back from it.
P43    DEF T0
       DEF 0,RT41+XE,XB+XEP+SOPER
* EXPRFCN (44): in EXECUTE mode the formula, else nothing.
P44    DEF T3+Q1+F2
       DEF 0,0,XB+XEP+SEXPR
       DEF XPO,0,XB+XEP
* OPER (45): an operator, a right parenthesis, or the end.
P45    DEF T1+Q4+F0
       DEF CADD,0,RT42+XE,XB+SEXPR
       DEF CMUL,0,RT42+XE,XB+SEXPR
       DEF CREL,0,RT42+XE,XB+SEXPR
       DEF CCND,0,RT42+XE,XB+SEXPR
       DEF T3+Q2+F0
       DEF XPO,RT42+XE,XB
       DEF T3+Q3+F1
       DEF XPO,0,XB+XEP
       DEF 15
* STEND (46): the end of every statement.
P46    DEF T0
       DEF XU,RT44+XP+XE,XB
* L4 (47): after LET's array element.
P47    DEF T0
       DEF 0,RT43+XP+XE,XB+XEP+SL2
*
* The semantic routines by number (e15 is not in the diagrams).
RTAB   DAD E1,E2,E3,E4,E5,E6,E7,E8,E9,E10,E11
       DAD E12,E13,E14,ENONE,E16,E17,E18,E19,E20,E21,E22
       DAD E23,E24,E25,E26,E27,E28,E29,E30,E31,E32,E33
       DAD E34,E35,E36,E37,E38,E39,E40,E41,E42,E43,E44
