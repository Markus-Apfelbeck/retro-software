* labels of the SCELBAL main program (S ch. 12) used here
ADV      EQU 01377B           02 377
ADVDE    EQU 05464B           13 064
ARRAY6   EQU 26640B           55 240
BIGERR   EQU 01222B           02 222
CLESYM   EQU 01255B           02 255
CONCT1   EQU 01314B           02 314
CONCTS   EQU 01310B           02 310
DINPUT   EQU 11444B           23 044
ECHO     EQU 01602B           03 202
EQ1      EQU 03145B           06 145
ERROR    EQU 01226B           02 226
EVAL     EQU 01624B           03 224
EXEC     EQU 04266B           10 266
FP0      EQU 07557B           17 157
FPFIX    EQU 10000B           20 000
FPFLT    EQU 10064B           20 064
FUNARR   EQU 03500B           07 100
GE1      EQU 03222B           06 222
GETCHR   EQU 01240B           02 240
GT1      EQU 03162B           06 162
LE1      EQU 03202B           06 202
LOOP     EQU 01403B           03 003
LT1      EQU 03130B           06 130
MOVEC    EQU 05046B           12 046
MOVEPG   EQU 05050B           12 050
NE1      EQU 03237B           06 237
PARNER   EQU 03104B           06 104
PFPOUT   EQU 06314B           14 314
PRINT2   EQU 06002B           14 002
PRINT3   EQU 06043B           14 043
RESTHL   EQU 11337B           22 337
SAVEHL   EQU 11317B           22 317
SCAN10   EQU 02301B           04 301
SCAN16   EQU 02276B           04 276
SCAN9    EQU 02100B           04 100
SCANFN   EQU 01751B           03 351
STRCP    EQU 01332B           02 332
STRIN    EQU 01414B           03 014
SWITCH   EQU 11356B           22 356
TEXTC    EQU 01521B           03 121
* SS 46
         ORG SSORG+1660B       45 260 as printed
         DEF SSPAGE        $$
         ORG SSORG+1760B       45 360 as printed
         DEF 003B          /LEN
         DEF 314B
         DEF 305B
         DEF 316B
         DEF 003B          /ASC
         DEF 301B
         DEF 323B
         DEF 303B
         DEF 003B          /VAL
         DEF 326B
         DEF 301B
         DEF 314B
         DEF 003B          /CHR
         DEF 303B
         DEF 310B
         DEF 322B
SEVAL    LLI 017B
         LHI SSPAGE+3      $$
         LMI 000B
         INL
         LMI 000B
         LLI 002B
* SS 47
         LMI 001B
         INL
         LMI 377B
         INL
         LMI 000B
         CAL CLESYM
         LLI 375B
         LMI 001B
         LLI 276B
         LBM
         INL
         LCM
         LLI 376B
         LMB
         INL
         LMC
         LLI 371B
         LMB
SEVAL1   LLI 371B          **
         LHI 026B          **
         CAL GETCHR
         JTZ FSEVAL
         CPI 247B
         JTZ SEVAL2
         CPI 242B
         JFZ SEVAL5
SEVAL2   LLI 367B
         LMA
         LLI 371B
         LBM
         INB
         INL
         LMB
SEVAL3   LLI 372B
         CAL GETCHR
         LLI 367B
         CPM
         JTZ SEVAL4
         LLI 020B
         LHI SSPAGE+3      **
         CAL CONCT1
         LLI 372B
         LHI 026B          **
         CAL SELOOP
         JFZ SEVAL3
         JMP IQERR
SEVAL4   LLI 372B
         LBM
         LLI 371B
         LMB
         LLI 017B
         LHI SSPAGE+3      **
         LMI 001B
         JMP FSEVAL
* SS 48
SEVAL5   CPI 244B
         JFZ SEVAL6
         LEI 374B
         LDI SSPAGE+3      $$
         LLI 120B
         CAL STRCP
         JTZ CHR
         LLI 120B
         LHI 026B          **
         LAM
         CPI 001B
         JFZ STERR
         INL
         LAM
         LLI 000B
         LHI SSPAGE+3      $$
         LMA
         INL
         LMI 001B
         CAL CLESYM
         JMP FSEVAL
CHR      LLI 371B
         LBM
         INB
         LMB
         LLB
         LAM
         CPI 250B
         JFZ CHR
         LLI 276B
         INB
         LMB
         LDB
         LLI 377B
         LEM
         CAL PARNB
         LLI 277B
         DCB
         LMB
         CAL EVALS
         CAL FPFIX
         LLI 124B
         LAM
         LLI 020B
         LHI SSPAGE+3      $$
         CAL CONCT1
         LLI 017B
         LMI 001B
         CAL CLESYM
         LLI 277B
         LBM
         INB
         LLI 371B
         LMB
         JMP FSEVAL
* SS 49
SEVAL6   CPI 250B
         JFZ SEVA13
         LLI 371B
         LDM
         IND
         LLI 377B
         LEM
         CAL PARNB
         LLI 372B
         LMB
         DCL
         LBM
         INB
         LLB
         LAM
         CPI 272B
         JFZ SEVA16
         LLI 373B
         LMB
         JMP SEVA10
SEVA16   LLI 373B
         LMB
SEVAL7   LLI 373B
         CAL GETCHR
         CPI 272B
         JFZ SEVAL8
         LLI 371B
         LBM
         INB
         LLI 276B
         LMB
         LLI 373B
         LBM
         DCB
* SS ?
         LLI 277B
* SS 49
         LMB
         CAL EVALS
         CAL FPFIX
         LLI 124B
         LAM
         LLI 001B
         LHI SSPAGE+3      $$
         LMA
         JMP SEVA10
SEVAL8   LLI 373B
         CAL S2LOOP
         JFZ SEVAL7
         LLI 371B
         LBM
         INB
         INL
         LCM
         DCC
* SS 50
         LLI 276B
         LMB
         INL
         LMC
         CAL EVALS
         CAL FPFIX
         LLI 124B
         LAM
         LLI 001B
         LHI SSPAGE+3      $$
         LMA
         LLI 372B
         LHI 026B          **
         LBM
         LLI 371B
         LMB
         JMP FSEVAL
SEVA10   LLI 373B
         LHI 026B          **
         LBM
         INB
         INL
         LMB
SEVA11   LLI 374B
         CAL GETCHR
         CPI 273B
         JFZ SEVA12
         LLI 373B
         LBM
         INB
         INL
         LCM
         DCC
         LLI 276B
         LMB
         INL
         LMC
         CAL EVALS
         CAL FPFIX
         LLI 124B
         LAM
         LLI 002B
         LHI SSPAGE+3      $$
         LMA
         LLI 374B
         LHI 026B          **
         LBM
         INB
         LLI 372B
         LCM
         DCC
         LLI 276B
         LMB
         INL
         LMC
         CAL EVALS
* SS 51
         CAL FPFIX
         LLI 124B
         LAM
         LLI 003B
         LHI SSPAGE+3      $$
         LMA
         LLI 372B
         LHI 026B          **
         LBM
         DCL
         LMB
         JMP FSEVAL
SEVA12   LLI 374B
         CAL S2LOOP
         JFZ SEVA11
         LLI 373B
         LBM
         INB
         DCL
         LCM
         DCC
         LLI 276B
         LMB
         INL
         LMC
         CAL EVALS
         CAL FPFIX
         LLI 124B
         LAM
         LLI 002B
         LHI SSPAGE+3      $$
         LMA
         INL
         LMI 377B
         LLI 372B
         LHI 026B          **
         LBM
         DCL
         LMB
         JMP FSEVAL
SEVA13   CPI 253B
         JFZ SEVA14
         LLI 017B
         LHI SSPAGE+3      $$
         LAM
         LMI 000B
         NDA
         CTZ CONCAT
         JMP FSEVAL
SEVA14   LLI 371B
         LBM
         LLI 200B
         LMB
         CAL LTEQGT
         LLI 176B
         LBM
* SS 52
         INB
         DCB
         JTZ SEVA15
         LAB
         SUI 010B
         LLI 004B
         LHI SSPAGE+3      $$
         LMA
         LLI 017B
         LAM
         LMI 000B
         NDA
         CTZ CONCAT
         LHI SSPAGE+3      $$
         LLI 020B
         LDH
         LEI 140B
         CAL MOVEC
         LLI 020B
         LMI 000B
         LLI 200B
         LHI 026B          **
         LBM
         LLI 371B
         LMB
         JMP FSEVAL
SEVA15   CAL CONCTS
FSEVAL   LLI 371B
         LHI 026B          **
         CAL SELOOP
         JFZ SEVAL1
         LLI 017B
         LHI SSPAGE+3      $$
         LAM
         NDA
         CTZ CONCAT
         LLI 376B
         LHI 026B          **
         LBM
         INL
         LCM
         LLI 276B
         LMB
         INL
         LMC
         LLI 004B
         LHI SSPAGE+3      $$
         LAM
         NDA
         RTZ
         LLI 375B
         LHI 026B          **
         LMI 000B
         LLI 140B
         LHI SSPAGE+3      $$
         LDH
* SS 53
         LEI 020B
         CPI 001B
         JFZ STC1
         CAL SSTRCP
         LHI 001B          **
         JMP LT1
STC1     CPI 002B
         JFZ STC2
         CAL SSTRCP
         LHI 001B          **
         JMP EQ1
STC2     CPI 003B
         JFZ STC3
         CAL SSTRCP
         LHI 001B          **
         JMP GT1
STC3     CPI 004B
         JFZ STC4
         CAL SSTRCP
         LHI 001B          **
         JMP LE1
STC4     CPI 005B
         JFZ STC5
         CAL SSTRCP
         LHI 001B          **
         JMP GE1
STC5     CAL SSTRCP
         LHI 001B          **
         JMP NE1
SELOOP   LBM
         INB
         LMB
         DCB
         LLI 377B
         LAM
         CPB
         RET
S2LOOP   LBM
         INB
         LMB
         DCB
         LLI 372B
         LAM
         SUI 001B
         CPB
         RET
SSTRCP   CAL SAVEHL
         LAM
         CAL SWITCH
         LBM
* SS 54
         CAL SWITCH
         CPB
         JTZ SSTRZ
         JFS SSTRCL
         LBA
SSTRCL   CAL ADV
         LAM
         CAL SWITCH
         CAL ADV
SSTRCE   CPM
         RFZ
         DCB
         JFZ SSTRCL
         CAL RESTHL
         LAM
         CAL SWITCH
         CPM
         RET
SSTRZ    NDA
         RTZ
         JMP SSTRCL
CONCAT   LHI SSPAGE+3      $$
         LLI 002B
         LAM
         NDA
         JFZ CONCTO
         LMI 001B
CONCTO   LLI 003B
         LAM
         NDA
         JTZ CONSA1
         CAL CLESYM
         CAL SLOOK
         LLI 005B
         LHI SSPAGE+3      $$
         LDM
         INL
         LEM
         LHD
         LLE
         LBM
         LHI SSPAGE+3      $$
         LLI 003B
         LAM
         CPI 377B
         JFZ CONCA1
         LLI 002B
         LAB
         SUM
         LBA
         INB
         JMP CONSAC
* SS 55
CONCA1   LLI 003B
         LBM
CONSAC   LLI 020B
         LHI SSPAGE+3      $$
         LAM
         ADB
         CPI 121B
         JFS BIGERR
         LCA
         LAM
         LMC
         ADI 021B
         LCA
         LLI 005B
         LDM
         INL
         LAM
         LLI 002B
         ADM
         LEA
         LAD
         ACI 000B
         LDA
         LHD
         LLE
         LDI SSPAGE+3      $$
         LEC
         INB
         DCB
         LAA
         CFZ MOVEPG
CONSA1   LLI 002B
         LHI SSPAGE+3      $$
         LMI 001B
         INL
         LMI 377B
         RET
SLOOK    LLI 013B
         LHI SSPAGE+3      $$
         LCM
         LLI 260B
         LDM
         LEI 000B
         INC
         DCC
         JTZ SLOOK3
SLOOK1   LLE
         LHD
         LAM
         LLI 000B
         LHI SSPAGE+3      $$
         CPM
         JFZ SLOOK2
         LLE
         LHD
* SS 56
         INL
         LAM
         LLI 001B
         LHI SSPAGE+3      $$
         CPM
         JFZ SLOOK2
         LLE
         LHD
         INL
         INL
         LDM
         INL
         LEM
         LLI 005B
         LHI SSPAGE+3      $$
         LMD
         INL
         LME
         RET
SLOOK2   LAE
         ADI 004B
         LEA
         DCC
         JFZ SLOOK1
SLOOK3   LLI 013B
         LHI SSPAGE+3      $$
         LBM
         INB
         LMB
         LAB
         CPI 101B
         JFS BIGERR
         LLI 000B
         LAM
         LHD
         LLE
         LMA
         LLI 001B
         LHI SSPAGE+3      $$
         LAM
         LHD
         LLE
         INL
         LMA
         LLI 015B
         LHI SSPAGE+3      $$
         LBM
         INL
         LCM
         LLI 005B
         LMB
         INL
         LMC
         LHD
         LLE
         INL
         INL
* SS 57
         LMB
         INL
         LMC
         LAC
         ADI 001B
         LCA
         LAB
         ACI 000B
         LBA
         LLI 015B
         LHI SSPAGE+3      $$
         LMB
* SS ?
         INL
* SS 57
         LMC
         LHB
         LLC
         LMI 000B
         LCI 000B
         RET
PARNB    LCI 001B
         LHI 026B          **
         LLD
         INE
PARNB1   LAM
         CPI 250B
         JFZ PARNB2
         INC
         JMP PARNB3
PARNB2   CPI 251B
         JFZ PARNB3
         DCC
PARNB3   INC
         DCC
         LBL
         RTZ
         INL
         LAL
         CPE
         JFZ PARNB1
         JMP PARNER
EVALPC   LLI 375B
         LHI 026B          **
         LMI 000B
EVALS    LLI 227B
         LHI 001B          **
         JMP EVALQ
SCANCP   CPI 244B
         JTZ SEVAL
         CPI 247B
         JTZ SEVAL
         CPI 242B
         JTZ SEVAL
* SS 58
         CAL LTEQGT
         LLI 176B
         LBM
         INB
         DCB
         JFZ SCANFN
         JMP SCAN16
LTEQGT   LLI 176B
         LMI 000B
         JMP SCAN9
STERR    LAI 323B
         LCI 324B
         JMP ERROR
IQERR    LAI 311B
         LCI 321B
         JMP ERROR
         ORG SSORG+4070B       52 070 as printed
STORP    LLI 375B
         LHI 026B          **
         LAM
         NDA
         LLI 201B
         LHI 027B          **
         JTZ STORP1
SSTOR    LAM
         LMI 000B
         NDA
         JFZ SSTOR1
         LLI 120B
         LHI 026B          **
         LAM
         CPI 002B
         JFZ STERR
         ADL
         LLA
         LAM
         CPI 244B
         JFZ STERR
         DCL
         LAM
         LLI 261B
         LHI SSPAGE+3      $$
         LMA
         INL
         LMI 001B
SSTOR1   LLI 261B
         LHI SSPAGE+3      $$
         LDM
         INL
         LEM
         LLI 000B
         LMD
         INL
         LME
* SS 59
         CAL SLOOK
         LAC
         NDA
         JFZ SSTOR8
         LLI 016B
         LHI SSPAGE+3      $$
         LAM
         SUI 001B
         LMA
         DCL
         LAM
         SBI 000B
         LMA
         JMP SSTOR3
SSTOR8   LLI 005B
         LHI SSPAGE+3      $$
         LDM
         INL
         LEM
         LHD
         LLE
         LCM
         LLI 007B
         LHI SSPAGE+3
         LMC
         INC
         LLI 016B
         LAM
         SUC
         LMA
         DCL
         LAM
         SBI 000B
         LMA
SSTOR2   LAE
         ADC
         LLA
         LAD
         ACI 000B
         LHA
         LBM
         LLE
         LHD
         LMB
         LLI 015B
         LHI SSPAGE+3      $$
         LAD
         CPM
         JFZ SSTOR9
         INL
         LAE
         CPM
         JTZ SSTOR0
SSTOR9   CAL ADVDE
         JMP SSTOR2
* SS 60
SSTOR0   LLI 005B
         LHI SSPAGE+3
         LDM
         INL
         LEM
         LLI 013B
         LBM
         LLI 260B
         LHM
         LLI 002B
SSTOR4   LAM
         CPD
         JTZ SSTOR5
         JTS SSTOR7
         JMP SSTOR6
SSTOR5   INL
         LAM
         DCL
         CPE
         JTC SSTOR7
         JFZ SSTOR6
         LAL
         LLI 263B
         LHI SSPAGE+3      $$
         LMB
         INL
         LMC
         LLI 015B
         LBM
         INL
         LCM
         LLI 260B
         LHM
         LLA
         LMB
         INL
         LMC
         LLI 263B
         LHI SSPAGE+3
         LBM
         INL
         LCM
         LLI 260B
         LHM
         LLA
         JMP SSTOR7
SSTOR6   INL
         LAM
         SUC
         LMA
         DCL
         LAM
         SBI 000B
         LMA
* SS 61
SSTOR7   LAL
         ADI 004B
         LLA
         DCB
         JFZ SSTOR4
SSTOR3   LLI 015B
         LHI SSPAGE+3
         LDM
         INL
         LEM
         LLI 020B
         LAM
         ADI 001B
         ADE
         LEA
         LAD
         ACI 000B
         LDA
         CPI SSPAGE+3      $$
         JTZ BIGERR
         LLI 015B
         LDM
         LMA
         INL
         LAM
         LME
         LEA
         LLI 020B
         CAL MOVEC
         LLI 015B
         LHI SSPAGE+3
         LDM
         INL
         LEM
         LHD
         LLE
         LMI 000B
         LLI 375B
         LHI 026B          **
         LMI 000B
         RET
         ORG SSORG+4524B       53 124 as printed
PPRINT   LLI 203B
         CAL LOOP
         JFZ PRINT2
         JMP PRINT3
PPRIN7   LLI 203B
         LDM
         IND
         LLI 000B
         LEM
         CAL PARNB
         LLI 203B
         LMB
         JMP PPRINT
* SS 62
POUTSF   LLI 375B
         LHI 026B          **
         LAM
         NDA
         JTZ PFPOUT
         LLI 020B
         LHI SSPAGE+3      $$
         JMP TEXTC
ARRAYP   LLI 120B
         LAM
         ADL
         LLA
         LAM
         CPI 244B
         JTZ SARRAY
         LLI 207B
         LMI 000B
         JMP ARRAY6
SARRAY   DCL
         LAM
         LLI 261B
         LHI SSPAGE+3      $$
         LMA
         CAL EVAL
         CAL FPFIX
         LLI 124B
         LHI 001B          **
         LAM
         LLI 262B
         LHI SSPAGE+3      $$
         LMA
         LLI 375B
         LHI 026B          **
         LMI 001B
         LHI 027B          **
         LLI 201B
         LMI 001B
         RET
SCRPCH   LLI 260B
         LHI SSPAGE+3
         LBM
         INB
         LLI 013B
         LMI 000B
         LLI 015B
         LMB
         INL
         LMI 000B
         LHB
         LLI 000B
         LMI 000B
         JMP EXEC
PINPUT   CAL CLESYM
         LLI 375B
* SS 63
         LMI 000B
         RET
INPUTS   LLI 375B
         LHI 026B          **
         LMI 001B
         LAI 277B
         CAL ECHO
         LLI 020B
         LHI SSPAGE+3
         JMP STRIN
INSTRP   CAL SAVEHL
         CAL SWITCH
         LAM
         CPI 247B
         JTZ INSTRQ
         CPI 242B
         JFZ SWITCH
INSTRQ   INL
         CPM
         JTZ SWITCH
         LBH
         LCL
         LLI 000B
         LHI 026B          **
         LAM
         CPE
         LHB
         LLC
         JTZ IQERR
         JMP INSTRQ
SFAPCH   LLI 012B
         LHI SSPAGE+3
         LMI 001B
         LLI 360B
SFAPC1   LDI 026B          **
         LEI 120B
         CAL STRCP
         JTZ SFAPC3
         LLE
         LHD
SFAPC2   INL
         LAM
         NDI 300B
         JFZ SFAPC2
         LDH
         LEL
         LLI 012B
         LHI SSPAGE+3
         LBM
         INB
         LMB
         LHD
* SS 64
         LLE
         LAB
         CPI 004B
         JFZ SFAPC1
         CAL FUNARR
         JMP SCAN61
SFAPC3   LLI 276B          **
         LHI 026B          **
         LBM
         INL
         LCM
         LLI 010B
         LHI SSPAGE+3      $$
         LMB
         INL
         LMC
         LLI 200B
         LHI 026B          **
         LBM
         INB
         LLI 276B
         LMB
         INL
         LDB
         LEM
         CAL PARNB
         LLI 277B
         DCB
         LMB
         CAL EVAL
         LLI 375B
         LHI 026B          **
         LAM
         NDA
         JTZ STERR
         LLI 010B
         LHI SSPAGE+3      $$
         LDM
         INL
         LEM
         LLI 277B
         LHI 026B          **
         LBM
         INB
         LLI 200B
         LMB
         LLI 276B
         LMD
         INL
         LME
         LLI 012B
         LHI SSPAGE+3      $$
         LAM
         CPI 003B
         JFZ SFAPC7
         LLI 020B
* SS 65
         CAL DINPUT
         JMP SFAPC8
SFAPC7   CAL FP0
         LLI 012B
         LHI SSPAGE+3      $$
         LAM
         CPI 001B
         LLI 020B
         LHI SSPAGE+3      $$
         JFZ SFAPC4
         LBM
         JMP SFAPC5
SFAPC4   INL
         LBM
SFAPC5   LLI 124B
         LHI 001B          **
         LMB
         CAL FPFLT
SFAPC8   LLI 375B
         LHI 026B          **
         LMI 000B
         LLI 227B
         LHI 001B          **
         LMI 230B
         JMP SCAN10
         END
