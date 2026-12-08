* S 12-2
         ORG 00404B           01 004
         DEF 000B          Stores floating
         DEF 000B          point
         DEF 100B          constant
         DEF 001B          value +1.0
         ORG 00413B           01 013
         DEF 000B          Exponent Counter
         DEF 000B          Stores floating
         DEF 000B          point
         DEF 000B          number
         DEF 000B          temporarily
         ORG 00424B           01 024
         DEF 000B          Stores floating
         DEF 000B          point
         DEF 300B          constant
         DEF 001B          value -1.0
         DEF 000B          Scratch Pad Area
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          Scratch Pad Area
         DEF 001B          Stores random
         DEF 120B          number generator
         DEF 162B          constant
         DEF 002B          value
* S 12-3
         ORG 00460B           01 060
         DEF 003B          Stores random
         DEF 150B          number generator
         DEF 157B          constant
         DEF 014B          value
         DEF 000B          Scratch Pad Area
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          Scratch Pad Area
         DEF 000B          Sign Indicator
         DEF 000B          Sign Indicator
         DEF 000B          Bits Counter
         DEF 000B          Sign Indicator
         DEF 000B          Sign Indicator
         DEF 000B          Input Digit Counter
         DEF 000B          Temp Storage
         DEF 000B          Output Digit Counter
         DEF 000B          FP Mode Indicator
         ORG 00520B           01 120
         DEF 000B          FPACC Extension
         DEF 000B          FPACC Extension
         DEF 000B          FPACC Extension
         DEF 000B          FPACC Extension
         DEF 000B          FPACC LSW
         DEF 000B          FPACC NSW
         DEF 000B          FPACC MSW
         DEF 000B          FPACC Exponent
         DEF 000B          FPOP Extension
         DEF 000B          FPOP Extension
         DEF 000B          FPOP Extension
         DEF 000B          FPOP Extension
         DEF 000B          FPOP LSW
         DEF 000B          FPOP NSW
* S ?
         DEF 000B
* S 12-3
         DEF 000B          FPOP Exponent
         DEF 000B          Floating point working area
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          Floating point working area
         ORG 00600B           01 200
         DEF 000B          Temporary
         DEF 000B          register
         DEF 000B          storage
         DEF 000B          area (D, E, H & L)
* S 12-4
         ORG 00610B           01 210
         DEF 000B          Stores floating
         DEF 000B          point
         DEF 120B          constant
         DEF 004B          value +10.0
         DEF 147B          Stores floating
         DEF 146B          point
         DEF 146B          constant
         DEF 375B          value +0.1
         DEF 000B          GETINP Counter
         ORG 00627B           01 227
         DEF 000B          Arithmetic Stack Pointer
         DEF 000B          Arithmetic Stack
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          Arithmetic Stack
         DEF 000B          FPACC
         DEF 000B          temporary
         DEF 000B          storage
         DEF 000B          location
         DEF 000B          STEP value
         DEF 000B          temporary
         DEF 000B          storage
         DEF 000B          location
         DEF 000B          FOR/NEXT Limit
         DEF 000B          temporary
         DEF 000B          storage
         DEF 000B          location
         DEF 000B          Array pointer
         DEF 000B          temporary
         DEF 000B          storage
         DEF 000B          location Executive & special messages
         DEF 004B          (cc) for THEN
         DEF 324B          T
         DEF 310B          H
         DEF 305B          E
         DEF 316B          N
* S 12-5
         DEF 002B          (cc) for TO
         DEF 324B          T
         DEF 317B          O
         DEF 004B          (cc) for STEP
         DEF 323B          S
         DEF 324B          T
         DEF 305B          E
         DEF 320B          P
         DEF 004B          (cc) for LIST
         DEF 314B          L
         DEF 311B          I
         DEF 323B          S
         DEF 324B          T
         DEF 003B          (cc) for RUN
         DEF 322B          R
         DEF 325B          U
         DEF 316B          N
         DEF 003B          (cc) for SCR
         DEF 323B          S
         DEF 303B          C
         DEF 322B          R
         DEF 013B          (cc) for READY message
         DEF 224B          Ctrl T
         DEF 215B          Carriage-return
         DEF 212B          Line-feed
         DEF 322B          R
         DEF 305B          E
         DEF 301B          A
         DEF 304B          D
         DEF 331B          Y
         DEF 215B          Carriage-return
         DEF 212B          Line-feed
         DEF 212B          Line-feed
         DEF 011B          (cc) for AT LINE message
         DEF 240B          Space
         DEF 301B          A
         DEF 324B          T
         DEF 240B          Space
         DEF 314B          L
         DEF 311B          I
         DEF 316B          N
         DEF 305B          E
         DEF 240B          Space End of page 01.
* S 12-6
SYNTAX   CAL CLESYM
         LLI 340B
         LHI 026B          **
         LMI 000B
         LLI 201B
         LMI 001B
SYNTX1   LLI 201B
         CAL GETCHR
         JTZ SYNTX2
         CPI 260B
         JTS SYNTX3
         CPI 272B
         JFS SYNTX3
         LLI 340B
         CAL CONCT1
SYNTX2   LLI 201B
         CAL LOOP
         JFZ SYNTX1
         LLI 203B
         LMI 000B
         RET
SYNTX3   LLI 201B
         LBM
         LLI 202B
         LMB
SYNTX4   LLI 202B
         CAL GETCHR
         JTZ SYNTX6
         CPI 275B
         JTZ SYNTX7
         CPI 250B
         JTZ SYNTX8
         CAL CONCTS
         LLI 203B
         LMI 001B
         LHI 027B          **
         LLI 000B
SYNTX5   LDI 026B          **
         LEI 120B
         CAL STRCP
         RTZ
         CAL SWITCH
SYNTXL   INL
         LAM
         NDI 300B
* S 12-7
         JFZ SYNTXL
         CAL SWITCH
         LLI 203B
         LHI 026B          **
         LBM
         INB
         LMB
         CAL SWITCH
         LAB
         CPI 015B
         JFZ SYNTX5
SYNTX6   LLI 202B
         LHI 026B          **
         CAL LOOP
         JFZ SYNTX4
         LLI 203B
         LMI 377B
         RET
SYNTX7   LLI 203B
         LMI 015B
         RET
SYNTX8   LLI 203B
         LMI 016B
         RET
BIGERR   LAI 302B
         LCI 307B
ERROR    CAL ECHO
         LAC
         CAL ECHO
         JMP FINERR
GETCHR   LAM
         CPI 120B
         JFS BIGERR
         LLA
         LHI 026B          **
         LAM
         CPI 240B
         RET
CLESYM   LLI 120B
         LHI 026B          **
         LMI 000B
         RET
CONCTA   CPI 301B
* S 12-8
         JTS CONCTN
         CPI 333B
         JTS CONCTS
CONCTN   CPI 260B
         JTS CONCTE
         CPI 272B
         JFS CONCTE
CONCTS   LLI 120B
         LHI 026B          **
CONCT1   LCM
         INC
         LMC
         LBA
         CAL INDEXC
         LMB
         LAI 000B
         RET
CONCTE   JMP SYNERR
STRCP    LAM
         CAL SWITCH
         LBM
         CPB
         RFZ
         CAL SWITCH
STRCPL   CAL ADV
         LAM
         CAL SWITCH
         CAL ADV
STRCPE   CPM
         RFZ
         CAL SWITCH
         DCB
         JFZ STRCPL
         RET
STRCPC   LAM
         CAL SWITCH
         JMP STRCPE
ADV      INL
         RFZ
         INH
         RET
* S 12-9
LOOP     LBM
         INB
         LMB
         LLI 000B
         LAM
         DCB
         CPB
         RET
STRIN    LCI 000B
STRIN1   CAL CINPUT
         CPI 377B
         JFZ NOTDEL
         LAI 334B
         CAL ECHO
         DCC
         JTS STRIN
         CAL DEC
         JMP STRIN1
NOTDEL   CPI 203B
         JTZ CTRLC
         CPI 215B
         JTZ STRINF
         CPI 212B
         JTZ STRIN1
         CAL ADV
         INC
         LMA
         LAC
         CPI 120B
         JFS BIGERR
         JMP STRIN1
STRINF   LBC
         CAL SUBHL
         LMC
         CAL CRLF
         RET
SUBHL    LAL
         SUB
         LLA
         RFC
         DCH
         RET
TEXTC    LCM
         LAM
         NDA
* S 12-10
         RTZ
TEXTCL   CAL ADV
         LAM
         CAL ECHO
         DCC
         JFZ TEXTCL
         RET
CRLF     LAI 215B
         CAL ECHO
         LAI 212B
         CAL ECHO
         LLI 043B
         LHI 001B          **
         LMI 001B
         LHD
         LLE
         RET
DEC      DCL
         INL
         JFZ DECNO
         DCH
DECNO    DCL
         RET
INDEXB   LAL
         ADB
         LLA
         RFC
         INH
         RET
ECHO     LDH
         LEL
         LLI 043B
         LHI 001B          **
         LBM
         INB
         LMB
         CAL USROUT        tt
         LHD
         LLE
         RET
CINPUT   JMP USRIN         tt
EVAL     LLI 227B
         LHI 001B          **
* S 12-11
         LMI 224B
         INL
         LHI 026B          **
         LMI 000B
         CAL CLESYM
         LLI 210B
         LMI 000B
         LLI 276B
         LBM
         LLI 200B
         LMB
SCAN1    LLI 200B
         CAL GETCHR
         JTZ SCAN10
         CPI 253B
         JFZ SCAN2
         LLI 176B
         LMI 001B
         JMP SCANFN
SCAN2    CPI 255B
         JFZ SCAN4
         LLI 120B
         LAM
         NDA
         JFZ SCAN3
         LLI 176B
         LAM
         CPI 007B
         JTZ SCAN3
         CPI 003B
         JTZ SYNERR
         CPI 005B
         JTZ SYNERR
         LLI 120B
         LMI 001B
         INL
         LMI 260B
SCAN3    LLI 176B
         LMI 002B
SCANFN   CAL PARSER
         JMP SCAN10
SCAN4    CPI 252B
         JFZ SCAN5
         LLI 176B
         LMI 003B
         JMP SCANFN
* S 12-12
SCAN5    CPI 257B
         JFZ SCAN6
         LLI 176B
         LMI 004B
         JMP SCANFN
SCAN6    CPI 250B
         JFZ SCAN7
         LLI 230B
         LBM
         INB
         LMB
         CAL FUNARR
         LLI 176B
         LMI 006B
         JMP SCANFN
SCAN7    CPI 251B
         JFZ SCAN8
         LLI 176B
         LMI 007B
         CAL PARSER
         CAL PRIGHT
         LLI 230B
         LHI 026B          **
         LBM
         DCB
         LMB
         JMP SCAN10
SCAN8    CPI 336B
         JFZ SCAN9
         LLI 176B
         LMI 005B
         JMP SCANFN
SCAN9    CPI 274B
         JFZ SCAN11
         LLI 200B
         LBM
         INB
         LMB
         CAL GETCHR
         CPI 275B
         JTZ SCAN13
         CPI 276B
         JTZ SCAN15
         LLI 200B
         LBM
         DCB
         LMB
* S 12-13
         LLI 176B
         LMI 011B
         JMP SCANFN
SCAN11   CPI 275B
         JFZ SCAN12
         LLI 200B
         LBM
         INB
         LMB
         CAL GETCHR
         CPI 274B
         JTZ SCAN13
         CPI 276B
         JTZ SCAN14
         LLI 200B
         LBM
         DCB
         LMB
         LLI 176B
         LMI 012B
         JMP SCANFN
SCAN12   CPI 276B
         JFZ SCAN16
         LLI 200B
         LBM
         INB
         LMB
         CAL GETCHR
         CPI 274B
         JTZ SCAN15
         CPI 275B
         JTZ SCAN14
         LLI 200B
         LBM
         DCB
         LMB
         LLI 176B
         LMI 013B
         JMP SCANFN
SCAN13   LLI 176B
         LMI 014B
         JMP SCANFN
SCAN14   LLI 176B
         LMI 015B
         JMP SCANFN
SCAN15   LLI 176B
* S 12-14
         LMI 016B
         JMP SCANFN
SCAN16   CAL CONCTS
SCAN10   LLI 200B
         LHI 026B          **
         LBM
         INB
         LMB
         LLI 277B
         LAM
         DCB
         CPB
         JFZ SCAN1
         JMP PARSEP
         HLT
PARSER   LLI 120B
         LHI 026B          **
         LAM
         NDA
         JTZ PARSE
         INL
         LAM
         CPI 256B
         JTZ PARNUM
         CPI 260B
         JTS LOOKUP
         CPI 272B
         JFS LOOKUP
PARNUM   DCL
         LAM
         CPI 001B
         JTZ NOEXPO
         ADL
         LLA
         LAM
         CPI 305B
         JFZ NOEXPO
         LLI 200B
         CAL GETCHR
         JMP CONCTS
NOEXPO   LLI 227B
         LHI 001B          **
         LAM
         ADI 004B
         LMA
         LLA
* S 12-15
         CAL FSTORE
         LLI 120B
         LHI 026B          **
         CAL DINPUT
         JMP PARSE
LOOKUP   LLI 370B
         LHI 026B          **
         LMI 000B
         LLI 120B
         LDI 027B          **
         LEI 210B
         LAM
         CPI 001B
         JFZ LOOKU1
         LLI 122B
         LMI 000B
LOOKU1   LLI 121B
         LHI 026B          **
         CAL SWITCH
         LAM
         INL
         LBM
         INL
         CAL SWITCH
         CPM
         JFZ LOOKU2
         INL
         LAB
         CPM
         JTZ LOOKU4
LOOKU2   CAL AD4DE
         LLI 370B
         LHI 026B          **
         LBM
         INB
         LMB
         LLI 077B
         LHI 027B          **
         LAB
         CPM
         JFZ LOOKU1
         LLI 077B
         LHI 027B          **
         LBM
         INB
         LMB
         LAB
         CPI 025B
* S 12-16
         JFS BIGERR
         LLI 121B
         LHI 026B          **
         LBI 002B
         CAL MOVEIT
         LLE
         LHD
         XRA
         LMA
         INL
         LMA
         INL
         LMA
         INL
         LMA
         LAL
         SUI 004B
         LEA
         LDH
LOOKU4   CAL SAVEHL
         LLI 227B
         LHI 001B          **
         LAM
         ADI 004B
         LMA
         LLA
         CAL FSTORE
         CAL RESTHL
         CAL SWITCH
         CAL FLOAD
PARSE    CAL CLESYM
         LLI 176B
         LAM
         CPI 007B
         JTZ PARSE2
         ADI 240B
         LLA
         LBM
         LLI 210B
         LCM
         CAL INDEXC
         LAM
         ADI 257B
         LLA
         LAB
         CPM
         JTZ PARSE1
         JTS PARSE1
         LLI 176B
* S 12-17
         LBM
         LLI 210B
         LCM
         INC
         LMC
         CAL INDEXC
         LMB
         RET
PARSE1   LLI 210B
         LAM
         ADL
         LLA
         LAM
         NDA
         RTZ
         LLI 210B
         LCM
         DCC
         LMC
         CAL FPOPER
         JMP PARSE
PARSE2   LLI 210B
         LHI 026B          **
         LAM
         ADL
         LLA
         LAM
         NDA
         JTZ PARNER
         LLI 210B
         LCM
         DCC
         LMC
         CPI 006B
         RTZ
         CAL FPOPER
         JMP PARSE2
FPOPER   LLI 371B
         LHI 026B          **
         LMA
         LLI 227B
         LHI 001B          **
         LAM
         LLA
         CAL OPLOAD
         LLI 227B
         LAM
         SUI 004B
* S 12-18
         LMA
         LLI 371B
         LHI 026B          **
         LAM
         CPI 001B
         JTZ FPADD
         CPI 002B
         JTZ FPSUB
         CPI 003B
         JTZ FPMULT
         CPI 004B
         JTZ FPDIV
         CPI 005B
         JTZ INTEXP
         CPI 011B
         JTZ LT
         CPI 012B
         JTZ EQ
         CPI 013B
         JTZ GT
         CPI 014B
         JTZ LE
         CPI 015B
         JTZ GE
         CPI 016B
         JTZ NE
PARNER   LLI 230B
         LHI 026B          **
         LMI 000B
         LAI 311B
         LCI 250B
         JMP ERROR
LT       CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTS CTRUE
         JMP CFALSE
EQ       CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTZ CTRUE
         JMP CFALSE
GT       CAL FPSUB
         LLI 126B
         LAM
         NDA
* S 12-19
         JTZ CFALSE
         JFS CTRUE
         JMP CFALSE
LE       CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTZ CTRUE
         JTS CTRUE
         JMP CFALSE
GE       CAL FPSUB
         LLI 126B
         LAM
         NDA
         JFS CTRUE
         JMP CFALSE
NE       CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTZ CFALSE
FPONE    EQU *
CTRUE    LLI 004B
         JMP FLOAD
CFALSE   LLI 127B
         LMI 000B
         JMP FPZERO
AD4DE    LAE
         ADI 004B
         LEA
         RET
INTEXP   LLI 126B
         LHI 001B          **
         LAM
         LLI 003B
         LMA
         NDA
         JTZ CTRUE
         CTS FPCOMP
         CAL FPFIX
         LLI 124B
         LBM
         LLI 013B
         LMB
         LLI 134B
* S 12-20
         LEI 014B
         LHI 001B          **
         LDH
         LBI 004B
         CAL MOVEIT
         CAL CTRUE
         LLI 003B
         LAM
         NDA
         JTS DVLOOP
MULOOP   LLI 014B
         CAL FACXOP
         CAL FPMULT
         LLI 013B
         LBM
         DCB
         LMB
         JFZ MULOOP
         RET
DVLOOP   LLI 014B
         CAL FACXOP
         CAL FPDIV
         LLI 013B
         LBM
         DCB
         LMB
         JFZ DVLOOP
         RET
PRIGHT   LLI 230B
         LHI 026B          **
         LAM
         ADL
         LLA
         LAM
         LMI 000B
         LLI 203B
         LHI 027B          **
         LMA
         NDA
         RTZ
         JTS PRIGH1        @@
         CPI 001B
         JTZ INTX
         CPI 002B
         JTZ SGNX
         CPI 003B
         JTZ ABSX
         CPI 004B
* S 12-21
         JTZ SQRX
         CPI 005B
         JTZ TABX
         CPI 006B
         JTZ RNDX
         CPI 007B
         JTZ CHRX
         CPI 010B
         JTZ UDEFX         tt
         HLT
FUNARR   LLI 120B
         LHI 026B          **
         LAM
         NDA
         RTZ
         LLI 202B
         LHI 027B          **
         LMI 000B
FUNAR1   LLI 202B
         LHI 027B          **
         LBM
         INB
         LMB
         LCI 002B
         LLI 274B
         LHI 026B          **
         CAL TABADR
         LDI 026B          **
         LEI 120B
         CAL STRCP
         JTZ FUNAR4
         LLI 202B
         LHI 027B          **
         LAM
         CPI 010B
         JFZ FUNAR1
         LLI 202B
         LHI 027B          **
         LMI 000B
         JMP FUNAR2        @@
FAERR    LLI 230B
         LHI 026B          **
         LMI 000B
         LAI 306B
         LCI 301B
         JMP ERROR
FUNAR4   LLI 202B
* S 12-22
         LHI 027B          **
         LBM
         LLI 230B
         LHI 026B          **
         LCM
         CAL INDEXC
         LMB
         JMP CLESYM
TABADR   LAB
TABAD1   RLC
         DCC
         JFZ TABAD1
         ADL
         LLA
         RFC
         INH
         RET
INTX     LLI 126B
         LHI 001B          **
         LAM
         NDA
         JFS INT1
         LLI 014B
         CAL FSTORE
         CAL FPFIX
         LLI 123B
         LMI 000B
         CAL FPFLT
         LLI 014B
         CAL OPLOAD
         CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTZ INT2
         LLI 014B
         CAL FLOAD
         LLI 024B
         CAL FACXOP
         CAL FPADD
INT1     CAL FPFIX
         LLI 123B
         LMI 000B
         JMP FPFLT
INT2     LLI 014B
         JMP FLOAD
* S 12-23
ABSX     LLI 126B
         LHI 001B          **
         LAM
         NDA
         JTS FPCOMP
         RET
SGNX     LLI 126B
         LHI 001B          **
         LAM
         NDA
         RTZ
         JFS CTRUE
         LLI 024B
         JMP FLOAD
CHRX     CAL FPFIX
         LLI 124B
         LAM
         CAL ECHO
         LLI 177B
         LHI 026B          **
         LMI 377B
         RET
TABX     CAL FPFIX
TAB1     LLI 124B
         LAM
         LLI 043B
         SUM
         LLI 177B
         LHI 026B          **
         LMI 377B
         JTS BACKSP
         RTZ
TABC     LCA
         LAI 240B
TABLOP   CAL ECHO
         DCC
         JFZ TABLOP
         RET
STOSYM   LLI 201B
         LHI 027B          **
         LAM
         NDA
         JTZ STOSY1
         LMI 000B
         LLI 204B
         LLM
* S 12-24
         LHI 057B          tt
         JMP FSTORE
STOSY1   LLI 370B
         LHI 026B          **
         LMI 000B
         LLI 120B
         LDI 027B          **
         LEI 210B
         LAM
         CPI 001B
         JFZ STOSY2
         LLI 122B
         LMI 000B
STOSY2   LLI 121B
         LHI 026B          **
         CAL SWITCH
         LAM
         INL
         LBM
         INL
         CAL SWITCH
         CPM
         JFZ STOSY3
         INL
         LAB
         CPM
         JTZ STOSY5
STOSY3   CAL AD4DE
         LLI 370B
         LHI 026B          **
         LBM
         INB
         LMB
         LLI 077B
         LHI 027B          **
         LAB
         CPM
         JFZ STOSY2
         LLI 077B
         LHI 027B          **
         LBM
         INB
         LMB
         LAB
         CPI 025B
         JFS BIGERR
         LLI 121B
         LHI 026B          **
* S 12-25
         LBI 002B
         CAL MOVEIT
STOSY5   CAL SWITCH
         CAL FSTORE
         JMP CLESYM
SAVESY   LLI 120B
         LHI 026B          **
         LDH
         LEI 144B
         JMP MOVECP
RESTSY   LLI 144B
         LHI 026B          **
         LDH
         LEI 120B
MOVECP   LBM
         INB
         JMP MOVEIT
EXEC     LLI 352B
         LHI 001B          **
         CAL TEXTC
EXEC1    LLI 000B
         LHI 026B          **
         CAL STRIN
         LAM
         NDA
         JTZ EXEC1
         LLI 335B
         LHI 001B          **
         LDI 026B          **
         LEI 000B
         CAL STRCP
         JFZ NOLIST
         LLI 000B
         LHI 033B          tt
LIST     LAM
         NDA
         JTZ EXEC
         CAL TEXTC
         CAL ADV
         CAL CRLF
         JMP LIST
NOLIST   LLI 342B
         LHI 001B          **
* S 12-26
         LEI 000B
         LDI 026B          **
         LEI 000B
         CAL STRCP
         JTZ RUN
         LDI 026B          **
         LEI 000B
         LLI 346B
         LHI 001B          **
         CAL STRCP
         JFZ NOSCR
         LHI 026B          **
         LLI 364B
         LMI 033B          tt
         INL
         LMI 000B
         LLI 077B
         LHI 027B          **
         LMI 001B
         LLI 075B
         LMI 000B          @@
         LLI 120B          @@
         LMI 000B          @@
         LLI 210B
         LMI 000B
         INL
         LMI 000B
         LHI 033B          tt
         LLI 000B
         LMI 000B
         LHI 057B          @@
SCRLOP   LMI 000B          @@
         INL               @@
         JFZ SCRLOP        @@
         JMP EXEC
NOSCR    LEI 272B
         LDI 001B          **
         LHI 026B          **
         LLI 000B
         CAL STRCP
         JTZ SAVE          tt
         LLI 277B
         LHI 001B          **
         LDI 026B          **
         LEI 000B
         CAL STRCP
         JTZ LOAD          tt
         LLI 360B
         LHI 026B          **
* S 12-27
         LMI 033B          tt
         INL
         LMI 000B
         CAL SYNTAX
         LLI 203B
         LHI 026B          **
         LAM
         NDA
         JFS SYNTOK
SYNERR   LAI 323B
         LCI 331B
         JMP ERROR
SYNTOK   LLI 340B
         LAM
         NDA
         JTZ DIRECT
         LLI 360B
         LMI 033B          tt
         INL
         LMI 000B
GETAUX   LLI 201B
         LHI 026B          **
         LMI 001B
         LLI 350B
         LMI 000B
GETAU0   LLI 201B
         CAL GETCHP
         JTZ GETAU1
         CPI 260B
         JTS GETAU2
         CPI 272B
         JFS GETAU2
         LLI 350B
         LHI 026B          **
         CAL CONCT1
GETAU1   LLI 201B
         LHI 026B          **
         LBM
         INB
         LMB
         LLI 360B
         LHI 026B          **
         LCM
         INL
         LLM
         LHC
* S 12-28
         LAM
         DCB
         CPB
         JFZ GETAU0
GETAU2   LLI 360B
         LHI 026B          **
         LDM
         INL
         LLM
         LHD
         LAM
         NDA
         JFZ NOTEND
         JMP NOSAME
         ORG 04736B           11 336
NOTEND   LLI 350B
         LHI 026B          **
         LDI 026B          **
         LEI 340B
         CAL STRCP
         JTS CONTIN
         JFZ NOSAME
         LLI 360B
         LHI 026B          **
         LCM
         INL
         LLM
         LHC
         LBM
         INB
         CAL REMOVE
         LLI 203B
         LHI 026B          **
         LAM
         NDA
         JTZ EXEC
NOSAME   LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
         LLI 000B
         LHI 026B          **
         LBM
         INB
* S 12-29
         CAL INSERT
         LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
         LLI 000B
         LHI 026B          **
         CAL MOVEC
         JMP EXEC1
MOVEC    LBM
         INB
MOVEPG   LAM
         CAL ADV
         CAL SWITCH
         LMA
         CAL ADV
         CAL SWITCH
         DCB
         JFZ MOVEPG
         RET
CONTIN   LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
         LHD
         LLE
         LBM
         INB
         CAL ADBDE
         LLI 360B
         LHI 026B          **
         LMD
         INL
         LME
         JMP GETAUX
GETCHP   LHI 026B          **
         LBM
         LLI 360B
         LDM
         INL
         LEM
         CAL ADBDE
         LHD
         LLE
         LAM
* S 12-30
         CPI 240B
         RET
REMOVE   CAL INDEXB
         LCM
         CAL SUBHL
         LMC
         LAC
         NDA
         JTZ REMOV1
         CAL ADV
         JMP REMOVE
REMOV1   LLI 364B
         LHI 026B          **
         LDM
         INL
         LAM
         SUB
         LMA
         RFC
         DCL
         DCD
         LMD
         RET
INSERT   LLI 364B
         LHI 026B          **
         LAM
         INL
         LLM
         LHA
         CAL INDEXB
         LAH
         CPI 054B          tt
         JFS BIGERR
         CAL SUBHL
INSER1   LCM
         CAL INDEXB
         LMC
         CAL SUBHL
         CAL CPHLDE
         JTZ INSER3
         CAL DEC
         JMP INSER1
INCLIN   EQU *
INSER3   LLI 000B
         LHI 026B          **
         LBM
         INB
* S 12-31
         LLI 364B
         LDM
         INL
         LEM
         CAL ADBDE
         LME
         DCL
         LMD
         RET
CPHLDE   LAH
         CPD
         RFZ
         LAL
         CPE
         RET
ADBDE    LAE
         ADB
         LEA
         RFC
         IND
         RET
CTRLC    LAI 336B
         LCI 303B
         JMP ERROR
FINERR   LLI 340B
         LHI 026B          **
         LAM
         NDA
         JTZ FINER1
         LLI 366B
         LHI 001B          **
         CAL TEXTC
         LLI 340B
         LHI 026B          **
         CAL TEXTC
FINER1   CAL CRLF
         JMP EXEC
DVERR    LAI 304B
         LCI 332B
         JMP ERROR
FIXERR   LAI 306B
         LCI 330B
         JMP ERROR
* S 12-32
NUMERR   LAI 311B
         LCI 316B
         LLI 220B
         LHI 001B          **
         LMI 000B
         JMP ERROR
INSTR    LDI 026B          **
         LEI 000B
INSTR1   CAL ADVDE
         CAL SAVEHL
         LBM
         CAL ADV
         CAL STRCPC
         JTZ RESTHL
         CAL RESTHL
         LLI 000B
         LHI 026B          **
         LAM
         CPE
         JTZ INSTR2
         CAL RESTHL
         JMP INSTR1
         HLT
INSTR2   LEI 000B
         RET
ADVDE    INE
         RFZ
         IND
         RET
RUN      LLI 073B
         LHI 027B          **
         LMI 000B
         LLI 205B
         LMI 000B
         LLI 360B
         LHI 026B          **
         LMI 033B          tt
         INL
         LMI 000B
         JMP SAMLIN
NXTLIN   LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
* S 12-33
         LHD
         LLE
         LBM
         INB
         CAL ADBDE
         LLI 360B
         LHI 026B          **
         LMD
         INL
         LME
         LLI 340B
         LHI 026B          **
         LAM
         NDA
         JTZ EXEC
         LAA
         LAA
SAMLIN   LLI 360B
         LHI 026B          **
         LCM
         INL
         LLM
         LHC
         LDI 026B          **
         LEI 000B
         CAL MOVEC
         LLI 000B
         LHI 026B          **
         LAM
         NDA
         JTZ EXEC
         CAL SYNTAX
DIRECT   LLI 203B
         LHI 026B          **
         LAM
         CPI 001B
         JTZ NXTLIN
         CPI 002B
         JTZ IF
         CPI 003B
         JTZ LET
         CPI 004B
         JTZ GOTO
         CPI 005B
         JTZ PRINT
         CPI 006B
         JTZ INPUT
         CPI 007B
         JTZ FOR
* S 12-34
         CPI 010B
         JTZ NEXT
         CPI 011B
         JTZ GOSUB
         CPI 012B
         JTZ RETURN
         CPI 013B
         JTZ DIM           @@
         CPI 014B
         JTZ EXEC
         CPI 015B
         JTZ LET0
         CPI 016B          @@
         JFZ SYNERR
         CAL ARRAY1        @@
         LLI 206B          @@
         LHI 026B
         LBM               @@
         LLI 202B          @@
         LMB               @@
         CAL SAVESY        @@
         JMP LET1          @@
PRINT    LLI 202B
         LHI 026B          **
         LAM
         LLI 000B
         CPM
         JTS PRINT1
         CAL CRLF
         JMP NXTLIN
PRINT1   CAL CLESYM
         LLI 202B
         LHI 026B          **
         LBM
         INB
         LLI 203B
         LMB
PRINT2   LLI 203B
         CAL GETCHR
         CPI 247B
         JTZ QUOTE
         CPI 242B
         JTZ QUOTE
         CPI 254B
         JTZ PRINT3
         CPI 273B
         JTZ PRINT3
         LLI 203B
* S 12-35
         CAL LOOP
         JFZ PRINT2
PRINT3   LLI 202B
         LBM
         INB
         LLI 276B
         LMB
         LLI 203B
         LBM
         DCB
         LLI 277B
         LMB
         LLI 367B
         LAM
         NDA
         JTZ PRINT4
         LMI 000B
         JMP PRINT6
PRINT4   CAL EVAL
         LLI 177B
         LHI 026B          **
         LAM
         NDA
         LLI 110B
         LHI 001B          **
         LMI 377B
PRINT5   CTZ PFPOUT
         LLI 177B
         LHI 026B          **
         LMI 000B
PRINT6   LLI 203B
         CAL GETCHR
         CPI 254B
         CTZ PCOMMA
         LLI 203B
         LHI 026B          **
         LBM
         LLI 202B
         LMB
         LLI 000B
         LAB
         CPM
         JTS PRINT1
         LLI 000B
         CAL GETCHR
         CPI 254B
         JTZ NXTLIN
* S 12-36
         CPI 273B
         JTZ NXTLIN
         CAL CRLF
         JMP NXTLIN
QUOTE    LLI 367B
         LMA
         CAL CLESYM
         LLI 203B
         LBM
         INB
         LLI 204B
         LMB
QUOTE1   LLI 204B
         CAL GETCHR
         LLI 367B
         CPM
         JTZ QUOTE2
         CAL ECHO
         LLI 204B
         CAL LOOP
         JFZ QUOTE1
QUOTER   LAI 311B
         LCI 321B
         LLI 367B
         LHI 026B          **
         LMI 000B
         JMP ERROR
QUOTE2   LLI 204B
         LBM
         LLI 202B
         LMB
         LAB
         LLI 000B
         CPM
         JFZ PRINT1
         CAL CRLF
         LLI 367B
         LHI 026B          **
         LMI 000B
         JMP NXTLIN
PFPOUT   LLI 126B
         LHI 001B          **
         LAM
         NDA
         JTZ ZERO
         INL
* S 12-37
         LAM
         NDA
         JTZ FRAC
         JMP FPOUT
ZERO     LAI 240B
         CAL ECHO
         LAI 260B
         JMP ECHO
FRAC     LLI 110B
         LMI 000B
         JMP FPOUT
PCOMMA   LLI 000B
         LAM
         LLI 203B
         SUM
         RTS
         LLI 043B
         LHI 001B          **
         LAM
         NDI 360B
         ADI 020B
         SUM
         LCA
         LAI 240B
PCOM1    CAL ECHO
         DCC
         JFZ PCOM1
         RET
LET0     CAL SAVESY
         LLI 202B
         LHI 026B          **
         LBM
         LLI 203B
         LMB
         JMP LET5
LET      CAL CLESYM
         LLI 144B
         LHI 026B          **
         LMI 000B
LET1     LLI 202B
         LHI 026B          **
         LBM
         INB
         LLI 203B
* S 12-38
         LMB
LET2     LLI 203B
         CAL GETCHR
         JTZ LET4
         CPI 275B
         JTZ LET5
         CPI 250B          @@
         JFZ LET3
         CAL ARRAY         @@
         LLI 206B          @@
         LHI 026B
         LBM               @@
         LLI 203B          @@
         LMB               @@
         JMP LET4          @@
LET3     LLI 144B
         LHI 026B          **
         CAL CONCT1
LET4     LLI 203B
         CAL LOOP
         JFZ LET2
LETERR   LAI 314B
         LCI 305B
         JMP ERROR
LET5     LLI 203B
         LHI 026B          **
         LBM
         INB
         LLI 276B
         LMB
         LLI 000B
         LBM
         LLI 277B
         LMB
         CAL EVAL
         CAL RESTSY
         CAL STOSYM
         JMP NXTLIN
GOTO     LLI 350B
         LHI 026B          **
         LMI 000B
         LLI 202B
         LBM
         INB
         LLI 203B
* S 12-39
         LMB
GOTO1    LLI 203B
         CAL GETCHR
         JTZ GOTO2
         CPI 260B
         JTS GOTO3
         CPI 272B
         JFS GOTO3
         LLI 350B
         CAL CONCT1
GOTO2    LLI 203B
         CAL LOOP
         JFZ GOTO1
GOTO3    LLI 360B
         LHI 026B          **
         LMI 033B          tt
         INL
         LMI 000B
GOTO4    CAL CLESYM
         LLI 204B
         LMI 001B
GOTO5    LLI 204B
         CAL GETCHP
         JTZ GOTO6
         CPI 260B
         JTS GOTO7
         CPI 272B
         JFS GOTO7
         CAL CONCTS
GOTO6    LLI 204B
         LHI 026B          **
         LBM
         INB
         LMB
         LLI 360B
         LCM
         INL
         LLM
         LHC
         LAM
         DCB
         CPB
         JFZ GOTO5
GOTO7    LLI 120B
* S 12-40
         LHI 026B          **
         LDI 026B          **
         LEI 350B
         CAL STRCP
         JTZ SAMLIN
         LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
         LHD
         LLE
         LBM
         INB
         CAL ADBDE
         LLI 360B
         LHI 026B          **
         LMD
         INL
         LME
         LLI 364B
         LAD
         CPM
         JFZ GOTO4
         INL
         LAE
         CPM
         JFZ GOTO4
GOTOER   LAI 325B
         LCI 316B
         JMP ERROR
IF       LLI 202B
         LHI 026B          **
         LBM
         INB
         LLI 276B
         LMB
         CAL CLESYM
         LLI 320B
         LHI 001B          **
         CAL INSTR
         LAE
         NDA
         JFZ IF1
         LLI 013B
         LHI 027B          **
         CAL INSTR
         LAE
         NDA
* S 12-41
         JFZ IF1
IFERR    LAI 311B
         LCI 306B
         JMP ERROR
IF1      LLI 277B
         LHI 026B          **
         DCE
         LME
         CAL EVAL
         LLI 126B
         LHI 001B          **
         LAM
         NDA
         JTZ NXTLIN
         LLI 277B
         LHI 026B          **
         LAM
         ADI 005B
         LLI 202B
         LMA
         LBA
         INB
         LLI 204B
         LMB
IF2      LLI 204B
         CAL GETCHR
         JFZ IF3
         LLI 204B
         CAL LOOP
         JFZ IF2
         JMP IFERR
IF3      CPI 260B
         JTS IF4
         CPI 272B
         JTS GOTO
IF4      LLI 000B
         LAM
         LLI 204B
         SUM
         LBA
         INB
         LCM
         LLI 000B
         LMB
         LLC
         LDI 026B          **
* S 12-42
         LEI 001B
         CAL MOVEIT
         LLI 202B
         LMI 001B
         CAL SYNTX4
         JMP DIRECT
GOSUB    LLI 340B
         LHI 026B          **
         LDM
         IND
         DCD
         JTZ GOSUB1
         LLI 360B
         LDM
         INL
         LEM
GOSUB1   LLI 073B
         LHI 027B          **
         LAM
         ADI 002B
         CPI 021B
         JFS GOSERR
         LMA
         LLI 076B
         ADL
         LLA
         LMD
         INL
         LME
         JMP GOTO
RETURN   LLI 073B
         LHI 027B          **
         LAM
         SUI 002B
         JTS RETERR
         LMA
         ADI 002B
         LLI 076B
         ADL
         LLA
         LDM
         IND
         DCD
         JTZ EXEC
         INL
         LEM
         LLI 360B
         LHI 026B          **
* S 12-43
         LMD
         INL
         LME
         JMP NXTLIN
GOSERR   LAI 307B
         LCI 323B
         JMP ERROR
RETERR   LAI 322B
         LCI 324B
         JMP ERROR
INPUT    CAL CLESYM
         LLI 202B
         LBM
         INB
         LLI 203B
         LMB
INPUT1   LLI 203B
         CAL GETCHR
         JTZ INPUT3
         CPI 254B
         JTZ INPUT4
         CPI 250B
         JFZ INPUT2
         CAL ARRAY2        @@
         LLI 206B          @@
         LHI 026B
         LBM               @@
         LLI 203B          @@
         LMB               @@
         JMP INPUT3        @@
INPUT2   CAL CONCTS
INPUT3   LLI 203B
         CAL LOOP
         JFZ INPUT1
         CAL INPUTX
         CAL STOSYM
         JMP NXTLIN
INPUT4   CAL INPUTX
         CAL STOSYM
         LHI 026B          **
         LLI 203B
         LBM
         LLI 202B
         LMB
* S 12-44
         JMP INPUT
INPUTX   LLI 120B
         LAM
         ADL
         LLA
         LAM
         CPI 244B
         JFZ INPUTN
         LLI 120B
         LBM
         DCB
         LMB
         CAL FP0
         CAL CINPUT
         LLI 124B
         LMA
         JMP FPFLT
INPUTN   LLI 144B
         LHI 026B          **
         LAI 277B
         CAL ECHO
         CAL STRIN
         JMP DINPUT
FP0      LHI 001B          **
         JMP CFALSE
FOR      LLI 144B
         LHI 026B          **
         LMI 000B
         LLI 146B
         LMI 000B
         LLI 205B
         LHI 027B          **
         LBM
         INB
         LMB
         LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
         LAB
         RLC
         RLC
         ADI 134B
         LLA
         LHI 027B          **
         LMD
* S 12-45
         INL
         LME
         LLI 325B
         LHI 001B          **
         CAL INSTR
         LAE
         NDA
         JFZ FOR1
FORERR   LAI 306B
         LCI 305B
         JMP ERROR
FOR1     LLI 202B
         LHI 026B          **
         LBM
         INB
         LLI 204B
         LMB
         LLI 203B
         LME
FOR2     LLI 204B
         CAL GETCHR
         JTZ FOR3
         CPI 275B
         JTZ FOR4
         LLI 144B
         CAL CONCT1
FOR3     LLI 204B
         CAL LOOP
         JFZ FOR2
         JMP FORERR
FOR4     LLI 204B
         LBM
         INB
         LLI 276B
         LMB
         LLI 203B
         LBM
         DCB
         LLI 277B
         LMB
         CAL EVAL
         CAL RESTSY
         LLI 144B
         LHI 026B          **
         LAM
         CPI 001B
         JFZ FOR5
         LLI 146B
* S 12-46
         LMI 000B
         JMP FOR5
         ORG 10000B           20 000
FPFIX    LLI 126B          **
         LHI 001B          **
         LAM
         LLI 100B
         LMA
         NDA
         CTS FPCOMP
         LLI 127B
         LAI 027B
         LBM
         INB
         DCB
         JTS FPZERO
         SUB
         JTS FIXERR
         LCA
FPFIXL   LLI 126B
         LBI 003B
         CAL ROTATR
         DCC
         JFZ FPFIXL
         JMP RESIGN
FPZERO   LLI 126B
         XRA
         LMA
         DCL
         LMA
         DCL
         LMA
         DCL
         LMA
         RET
FPFLT    LBI 027B
FPNORM   LAB               **
         LHI 001B          **
         LLI 127B
         NDA
         JTZ NOEXCO
         LMB
NOEXCO   DCL
         LAM
         LLI 100B
* S 12-47
         LMA
         NDA
         JFS ACZERT
         LBI 004B
         LLI 123B
         CAL COMPLM
ACZERT   LLI 126B
         LBI 004B
LOOK0    LAM
         NDA
         JFZ ACNONZ
         DCL
         DCB
         JFZ LOOK0
         LLI 127B
         XRA
         LMA
         RET
ACNONZ   LLI 123B
         LBI 004B
         CAL ROTATL
         LAM
         NDA
         JTS ACCSET
         INL
         LBM
         DCB
         LMB
         JMP ACNONZ
ACCSET   LLI 126B
         LBI 003B
         CAL ROTATR
RESIGN   LLI 100B
         LAM
         NDA
         RFS
FPCOMP   LLI 124B
         LBI 003B
         JMP COMPLM
FPADD    LLI 126B
         LHI 001B          **
         LAM
         NDA
         JFZ NONZAC
MOVOP    LLI 124B
         LDH
         LEL
         LLI 134B
         LBI 004B
         JMP MOVEIT
* S 12-48
NONZAC   LLI 136B
         LAM
         NDA
         RTZ
CKEQEX   LLI 127B
         LAM
         LLI 137B
         CPM
         JTZ SHACOP
         LBA
         LAM
         SBB
         JFS SKPNEG
         LBA
         XRA
         SBB
SKPNEG   CPI 030B
         JTS LINEUP
         LAM
         LLI 127B
         SUM
         RTS
         LLI 124B
         JMP MOVOP
LINEUP   LAM
         LLI 127B
         SUM
         JTS SHIFTO
         LCA
MORACC   LLI 127B
         CAL SHLOOP
         DCC
         JFZ MORACC
         JMP SHACOP
SHIFTO   LCA
MOROP    LLI 137B
         CAL SHLOOP
         INC
         JFZ MOROP
SHACOP   LLI 123B
         LMI 000B
         LLI 127B
         CAL SHLOOP
         LLI 137B
         CAL SHLOOP
         LDH
         LEI 123B
         LBI 004B
         CAL ADDER
         LBI 000B
         JMP FPNORM
* S 12-49
SHLOOP   LBM
         INB
         LMB
         DCL
         LBI 004B
FSHIFT   LAM
         NDA
         JFS ROTATR
BRING1   RAL
         JMP ROTR
MOVEIT   LAM
         INL
         CAL SWITCH
         LMA
         INL
         CAL SWITCH
         DCB
         RTZ
         JMP MOVEIT
FPSUB    LLI 124B
         LHI 001B          **
         LBI 003B
         CAL COMPLM
         JMP FPADD
FPMULT   CAL CKSIGN
ADDEXP   LLI 137B
         LAM
         LLI 127B
         ADM
         ADI 001B
         LMA
SETMCT   LLI 102B
         LMI 027B
MULTIP   LLI 126B
         LBI 003B
         CAL ROTATR
         CTC ADOPPP
         LLI 146B
         LBI 006B
         CAL ROTATR
         LLI 102B
         LCM
         DCC
         LMC
         JFZ MULTIP
         LLI 146B
         LBI 006B
         CAL ROTATR
         LLI 143B
* S 12-50
         LAM
         RAL
         NDA
         CTS MROUND
         LLI 123B
         LEL
         LDH
         LLI 143B
         LBI 004B
EXMLDV   CAL MOVEIT
         LBI 000B
         CAL FPNORM
         LLI 101B
         LAM
         NDA
         RFZ
         JMP FPCOMP
CKSIGN   LLI 140B
         LHI 001B          **
         LBI 010B
         XRA
CLRNEX   LMA
         INL
         DCB
         JFZ CLRNEX
CLROPL   LBI 004B
         LLI 130B
CLRNX1   LMA
         INL
         DCB
         JFZ CLRNX1
         LLI 101B
         LMI 001B
         LLI 126B
         LAM
         NDA
         JTS NEGFPA
OPSGNT   LLI 136B
         LAM
         NDA
         RFS
         LLI 101B
         LCM
         DCC
         LMC
         LLI 134B
         LBI 003B
         JMP COMPLM
NEGFPA   LLI 101B
* S 12-51
         LCM
         DCC
         LMC
         LLI 124B
         LBI 003B
         CAL COMPLM
         JMP OPSGNT
ADOPPP   LEI 141B
         LDH
         LLI 131B
         LBI 006B
         JMP ADDER
MROUND   LBI 003B
         LAI 100B
         ADM
CROUND   LMA
         INL
         LAI 000B
         ACM
         DCB
         JFZ CROUND
         LMA
         RET
FPDIV    CAL CKSIGN
         LLI 126B
         LAM
         NDA
         JTZ DVERR
SUBEXP   LLI 137B
         LAM
         LLI 127B
         SUM
         ADI 001B
         LMA
SETDCT   LLI 102B
         LMI 027B
DIVIDE   CAL SETSUB
         JTS NOGO
         LEI 134B
         LLI 131B
         LBI 003B
         CAL MOVEIT
         LAI 001B
         RAR
         JMP QUOROT
NOGO     XRA
QUOROT   LLI 144B
         LBI 003B
         CAL ROTL
         LLI 134B
* S 12-52
         LBI 003B
         CAL ROTATL
         LLI 102B
         LCM
         DCC
         LMC
         JFZ DIVIDE
         CAL SETSUB
         JTS DVEXIT
         LLI 144B
         LAM
         ADI 001B
         LMA
         LAI 000B
         INL
         ACM
         LMA
         LAI 000B
         INL
         ACM
         LMA
         JFS DVEXIT
         LBI 003B
         CAL ROTATR
         LLI 127B
         LBM
         INB
         LMB
DVEXIT   LLI 144B
         LEI 124B
         LBI 003B
         JMP EXMLDV
SETSUB   LEI 131B
         LDH
         LLI 124B
         LBI 003B
         CAL MOVEIT
         LEI 131B
         LLI 134B
         LBI 003B
         CAL SUBBER
         LAM
         NDA
         RET
ADDER    NDA
ADDMOR   LAM
         CAL SWITCH
         ACM
         LMA
         DCB
* S 12-53
         RTZ
         INL
         CAL SWITCH
         INL
         JMP ADDMOR
COMPLM   LAM
         XRI 377B
         ADI 001B
MORCOM   LMA
         RAR
         LDA
         DCB
         RTZ
         INL
         LAM
         XRI 377B
         LEA
         LAD
         RAL
         LAI 000B
         ACE
         JMP MORCOM
ROTATL   NDA
ROTL     LAM
         RAL
         LMA
         DCB
         RTZ
         INL
         JMP ROTL
ROTATR   NDA
ROTR     LAM
         RAR
         LMA
         DCB
         RTZ
         DCL
         JMP ROTR
SUBBER   NDA
SUBTRA   LAM
         CAL SWITCH
         SBM
         LMA
         DCB
         RTZ
         INL
         CAL SWITCH
* S 12-54
         INL
         JMP SUBTRA
FLOAD    LDI 001B          **
         LEI 124B
         LBI 004B
         JMP MOVEIT
FSTORE   LEL
         LDH
         LLI 124B
         LHI 001B          **
         JMP SETIT
OPLOAD   LDI 001B          **
         LEI 134B
SETIT    LBI 004B
         JMP MOVEIT
FACXOP   CAL SAVEHL
         LLI 124B
         LHI 001B          **
         CAL OPLOAD
         CAL RESTHL
         JMP FLOAD
SAVEHL   LAH
         LBL
         LLI 200B
         LHI 001B          **
         LMA
         INL
         LMB
         INL
         LMD
         INL
         LME
         LHA
         LLB
         RET
RESTHL   LLI 200B
         LHI 001B          **
         LAM
         INL
         LBM
         INL
         LDM
         INL
         LEM
         LHA
* S 12-55
         LLB
         LAM
         RET
SWITCH   LCH
         LHD
         LDC
         LCL
         LLE
         LEC
         RET
GETINP   LHI 001B          **
         LLI 220B
         LCM
         INC
         DCC
         JFZ NOT0
         LLE
         LHD
         LCM
         INC
         CAL INDEXC
         LMI 000B
NOT0     LLI 220B
         LHI 001B          **
         LCM
         INC
         LMC
         LLE
         LHD
         CAL INDEXC
         LAM
         NDA
         LHI 001B          **
         RFZ
         LLI 220B
         LMI 000B
         RET
INDEXC   LAL
         ADC
         LLA
         RFC
         INH
         RET
DINPUT   LEL
         LDH
         LHI 001B          **
* S 12-56
         LLI 150B
         XRA
         LBI 010B
CLRNX2   LMA
         INL
         DCB
         JFZ CLRNX2
         LLI 103B
         LBI 004B
CLRNX3   LMA
         INL
         DCB
         JFZ CLRNX3
         CAL GETINP
         CPI 253B
         JTZ NINPUT
         CPI 255B
         JFZ NOTPLM
         LLI 103B
         LMA
NINPUT   CAL GETINP
NOTPLM   CPI 256B
         JTZ PERIOD
         CPI 305B
         JTZ FNDEXP
         CPI 240B
         JTZ NINPUT
         NDA
         JTZ ENDINP
         CPI 260B
         JTS NUMERR
         CPI 272B
         JFS NUMERR
         LLI 156B
         LCA
         LAI 370B
         NDM
         JFZ NINPUT
         LLI 105B
         LBM
         INB
         LMB
         CAL DECBIN
         JMP NINPUT
PERIOD   LBA
         LLI 106B
         LAM
         NDA
* S 12-57
         JFZ NUMERR
         LLI 105B
         LMA
         INL
         LMB
         JMP NINPUT
FNDEXP   CAL GETINP
         CPI 253B
         JTZ EXPINP
         CPI 255B
         JFZ NOEXPS
         LLI 104B
         LMA
EXPINP   CAL GETINP
NOEXPS   NDA
         JTZ ENDINP
         CPI 260B
         JTS NUMERR
         CPI 272B
         JFS NUMERR
         NDI 017B
         LBA
         LLI 157B
         LAI 003B
         CPM
         JTS NUMERR
         LCM
         LAM
         NDA
         RAL
         RAL
         ADC
         RAL
         ADB
         LMA
         JMP EXPINP
ENDINP   LLI 103B
         LAM
         NDA
         JTZ FININP
         LLI 154B
         LBI 003B
         CAL COMPLM
FININP   LLI 153B
         XRA
         LMA
* S 12-58
         LDH
         LEI 123B
         LBI 004B
         CAL MOVEIT
         CAL FPFLT
         LLI 104B
         LAM
         NDA
         LLI 157B
         JTZ POSEXP
         LAM
         XRI 377B
         ADI 001B
         LMA
POSEXP   LLI 106B
         LAM
         NDA
         JTZ EXPOK
         LLI 105B
         XRA
         SUM
EXPOK    LLI 157B
         ADM
         LMA
         JTS FPD10
         RTZ
FPX10    LLI 210B
         LHI 001B          **
         CAL FACXOP
         CAL FPMULT
         LLI 157B
         LCM
         DCC
         LMC
         JFZ FPX10
         RET
MINEXP   EQU *
FPD10    LLI 214B
         LHI 001B          **
         CAL FACXOP
         CAL FPMULT
         LLI 157B
         LBM
         INB
         LMB
         JFZ FPD10
         RET
* S 12-59
DECBIN   CAL SAVEHL
         LLI 153B
         LAC
         NDI 017B
         LMA
         LEI 150B
         LLI 154B
         LDH
         LBI 003B
         CAL MOVEIT
         LLI 154B
         LBI 003B
         CAL ROTATL
         LLI 154B
         LBI 003B
         CAL ROTATL
         LEI 154B
         LLI 150B
         LBI 003B
         CAL ADDER
         LLI 154B
         LBI 003B
         CAL ROTATL
         LLI 152B
         XRA
         LMA
         DCL
         LMA
         LLI 153B
         LAM
         LLI 150B
         LMA
         LEI 154B
         LBI 003B
         CAL ADDER
         JMP RESTHL
FPOUT    LHI 001B          **
         LLI 157B
         LMI 000B
         LLI 126B
         LAM
         NDA
         JTS OUTNEG
         LAI 240B
         JMP AHEAD1
OUTNEG   LLI 124B
         LBI 003B
         CAL COMPLM
         LAI 255B
* S 12-60
AHEAD1   CAL ECHO
         LLI 110B
         LAM
         NDA
         JTZ OUTFLT
         LLI 127B
         LAI 027B
         LBM
         INB
         DCB
         JTS OUTFLT
         SUB
         JTS OUTFLT
         JMP OUTFIX
OUTFLT   LLI 110B
         LMI 000B
         LAI 260B
         CAL ECHO
         LAI 256B
         CAL ECHO
OUTFIX   LLI 127B
         LAI 377B
         ADM
         LMA
DECEXT   JFS DECEXD
         LAI 004B
         ADM
         JFS DECOUT
         LLI 210B
         LHI 001B          **
         CAL FACXOP
         CAL FPMULT
         LLI 157B
         LCM
         DCC
         LMC
DECREP   LLI 127B
         LAM
         NDA
         JMP DECEXT
DECEXD   LLI 214B
         LHI 001B          **
         CAL FACXOP
         CAL FPMULT
         LLI 157B
         LBM
* S 12-61
         INB
         LMB
         JMP DECREP
DECOUT   LEI 164B
         LDH
         LLI 124B
         LBI 003B
         CAL MOVEIT
         LLI 167B
         LMI 000B
         LLI 164B
         LBI 003B
         CAL ROTATL
         CAL OUTX10
COMPEN   LLI 127B
         LBM
         INB
         LMB
         JTZ OUTDIG
         LLI 167B
         LBI 004B
         CAL ROTATR
         JMP COMPEN
OUTDIG   LLI 107B
         LMI 007B
         LLI 167B
         LAM
         NDA
         JTZ ZERODG
OUTDGS   LLI 167B
         LAM
         NDA
         JFZ OUTDGX
         LLI 110B
         LAM
         NDA
         JTZ OUTZER
         LLI 157B
         LCM
         DCC
         INC
         JFS OUTZER
         LLI 166B
         LAM
         NDI 340B
         JFZ OUTZER
         RET
* S 12-62
OUTZER   XRA
OUTDGX   ADI 260B
         CAL ECHO
DECRDG   LLI 110B
         LAM
         NDA
         JFZ CKDECP
         LLI 107B
         LCM
         DCC
         LMC
         JTZ EXPOUT
PUSHIT   CAL OUTX10
         JMP OUTDGS
CKDECP   LLI 157B
         LCM
         DCC
         LMC
         JFZ NODECP
         LAI 256B
         CAL ECHO
NODECP   LLI 107B
         LCM
         DCC
         LMC
         RTZ
         JMP PUSHIT
ZERODG   LLI 157B
         LCM
         DCC
         LMC
         LLI 166B
         LAM
         NDA
         JFZ DECRDG
         DCL
         LAM
         NDA
         JFZ DECRDG
         DCL
         LAM
         NDA
         JFZ DECRDG
         LLI 157B
         LMA
         JMP DECRDG
* S 12-63
OUTX10   LLI 167B
         LMI 000B
         LLI 164B
         LDH
         LEI 160B
         LBI 004B
         CAL MOVEIT
         LLI 164B
         LBI 004B
         CAL ROTATL
         LLI 164B
         LBI 004B
         CAL ROTATL
         LLI 160B
         LEI 164B
         LBI 004B
         CAL ADDER
         LLI 164B
         LBI 004B
         CAL ROTATL
         RET
EXPOUT   LLI 157B
         LAM
         NDA
         RTZ
         LAI 305B
         CAL ECHO
         LAM
         NDA
         JTS EXOUTN
         LAI 253B
         JMP AHEAD2
EXOUTN   XRI 377B
         ADI 001B
         LMA
         LAI 255B
AHEAD2   CAL ECHO
         LBI 000B
         LAM
SUB12    SUI 012B
         JTS TOMUCH
         LMA
         INB
         JMP SUB12
TOMUCH   LAI 260B
         ADB
* S 12-64
         CAL ECHO
         LAM
         ADI 260B
         CAL ECHO
         RET
         ORG 13000B           26 000
         DEF 000B          (cc) for INPUT LINE BUFF
         ORG 13120B           26 120
         DEF 000B          These locations used as the SYMBOL BUFFER st
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          area
         DEF 000B          These locations used as the AUXILIARY SYMBOL
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          storage area
         DEF 000B          TEMP SCAN storage register
         DEF 000B          TAB FLAG
         DEF 000B          EVAL CURRENT temp. reg.
         DEF 000B          SYNTAX LINE NUMBER
         DEF 000B          SCAN temporary register
         DEF 000B          STATEMENT TOKEN
         DEF 000B          Temporary working register
         DEF 000B          Temporary working register
         DEF 000B          ARRAY pointer
         DEF 000B          ARRAY pointer
         DEF 000B          OPERATOR STACK pointer
         ORG 13230B           26 230
         DEF 000B          FUN/ARRAY STACK pointer
* S 12-65
         ORG 13240B           26 240
         DEF 000B          EOS
         DEF 003B          Plus sign
         DEF 003B          Minus sign
         DEF 004B          Multiplication sign
         DEF 004B          Division sign
         DEF 005B          Exponentiation sign
         DEF 006B          Left parenthesis
         DEF 001B          Right parenthesis
         DEF 002B          Not assigned
         DEF 002B          Less than sign
         DEF 002B          Equal sign
         DEF 002B          Greater than sign
         DEF 002B          Less than or equal combo
         DEF 002B          Equal to or greater than
         DEF 002B          Less than or greater than Hierarchy table (f
         DEF 000B          EOS
         DEF 003B          Plus sign
         DEF 003B          Minus sign
         DEF 004B          Multiplication sign
         DEF 004B          Division sign
         DEF 005B          Exponentiation sign
         DEF 001B          Left parenthesis
         DEF 001B          Right parenthesis
         DEF 002B          Not assigned
         DEF 002B          Less than sign
         DEF 002B          Equal sign
         DEF 002B          Greater than sign
         DEF 002B          Less than or equal combo
         DEF 002B          Equal to or greater than
         DEF 002B          Less than or greater than
         DEF 000B          EVAL (start) pointer
         DEF 000B          EVAL FINISH pointer ## FUNCTION NAMES TABLE
         DEF 003B          (cc) for INT
         DEF 311B          I
         DEF 316B          N
         DEF 324B          T
         DEF 003B          (cc) for SGN
         DEF 323B          S
         DEF 307B          G
         DEF 316B          N
* S 12-66
         DEF 003B          (cc) for ABS
         DEF 301B          A
         DEF 302B          B
         DEF 323B          S
         DEF 003B          (cc) for SQR
         DEF 323B          S
         DEF 321B          Q
         DEF 322B          R
         DEF 003B          (cc) for TAB
         DEF 324B          T
         DEF 301B          A
         DEF 302B          B
         DEF 003B          (cc) for RND
         DEF 322B          R
         DEF 316B          N
         DEF 304B          D
         DEF 003B          (cc) for CHR
         DEF 303B          C
         DEF 310B          H
         DEF 322B          R
         DEF 003B          (cc) for UDF
         DEF 325B          U
         DEF 304B          D
         DEF 306B          F
         DEF 000B          These locations used as the
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          area
         DEF 000B          These locations used as the
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          storage area
         DEF 000B          USER PGM LINE pointer (pg)
         DEF 000B          USER PGM LINE pntr (low)
         DEF 000B          AUX PGM LINE pointer (pg)
         DEF 000B          AUX PGM LINE pntr (low)
         DEF 000B          END of USER PGM BFR (pg)
         DEF 000B          END of USER PGM BFR pntr
         DEF 000B          Parenthesis counter
         DEF 000B          QUOTE Indicator
         DEF 000B          Table counter
* S 12-67
         ORG 13400B           27 000
         DEF 003B          (cc) for REM
         DEF 322B          R
         DEF 305B          E
         DEF 315B          M
         DEF 002B          (cc) for IF
         DEF 311B          I
         DEF 306B          F
         DEF 003B          (cc) for LET
         DEF 314B          L
         DEF 305B          E
         DEF 324B          T
         DEF 004B          (cc) for GOTO
         DEF 307B          G
         DEF 317B          O
         DEF 324B          T
         DEF 317B          O
         DEF 005B          (cc) for PRINT
         DEF 320B          P
         DEF 322B          R
         DEF 311B          I
         DEF 316B          N
         DEF 324B          T
         DEF 005B          (cc) for INPUT
         DEF 311B          I
         DEF 316B          N
         DEF 320B          P
         DEF 325B          U
         DEF 324B          T
         DEF 003B          (cc) for FOR
         DEF 306B          F
         DEF 317B          O
         DEF 322B          R
         DEF 004B          (cc) for NEXT
         DEF 316B          N
         DEF 305B          E
         DEF 330B          X
         DEF 324B          T
         DEF 005B          (cc) for GOSUB
         DEF 307B          G
         DEF 317B          O
         DEF 323B          S
         DEF 325B          U
         DEF 302B          B
         DEF 006B          (cc) for RETURN
         DEF 322B          R
         DEF 305B          E
         DEF 324B          T
         DEF 325B          U
         DEF 322B          R
* S 12-68
         DEF 316B          N
         DEF 003B          (cc) for DIM
         DEF 304B          D
         DEF 311B          I
         DEF 315B          M
         DEF 003B          (cc) for END
         DEF 305B          E
         DEF 316B          N
         DEF 304B          D
         DEF 000B          End of Table
         DEF 000B          GOSUB STACK pointer
         ORG 13475B           27 075
         DEF 000B          Number of arrays counter
         DEF 000B          ARRAY pointer
         DEF 000B          VARIABLES counter
         DEF 000B          These locations used as the
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          area
         DEF 000B          These locations used as the
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          storage area
         DEF 000B          These locations used as the
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B
         DEF 000B          area
         DEF 000B          FOR/NEXT STACK pointer
         DEF 000B          ARRAY/VARIABLE flag
         DEF 000B          STOSYM counter
         DEF 000B          FUN/ARRAY STACK pointer
         DEF 000B          ARRAY VALUES pointer
         ORG 13610B           27 210
         DEF 000B          These locations
* S 12-69
         ORG 14013B           30 013
NEXT     LLI 144B
         LHI 026B          **
         LMI 000B
         LLI 202B
         LBM
         INB
         LLI 201B
         LMB
NEXT1    LLI 201B
         CAL GETCHR
         JTZ NEXT2
         LLI 144B
         CAL CONCT1
NEXT2    LLI 201B
         CAL LOOP
         JFZ NEXT1
         LLI 144B
         LAM
         CPI 001B
         JFZ NEXT3
         LLI 146B
         LMI 000B
NEXT3    LLI 205B
         LHI 027B          **
         LAM
         RLC
         RLC
         ADI 136B
         LHI 027B          **
         LLA
         LDI 026B          **
         LEI 145B
         LBI 002B
         CAL STRCPC
         JTZ NEXT4
FORNXT   LAI 306B
         LCI 316B
         JMP ERROR
NEXT4    LLI 360B
         LHI 026B          **
         LDM
         INL
         LEM
         INL
         LMD
         INL
         LME
         LLI 205B
         LHI 027B          **
         LAM
         RLC
* S 12-70
         RLC
         ADI 134B
         LLA
         LDM
         INL
         LEM
         LLI 360B
         LHI 026B          **
         LMD
         INL
         LME
         LHD
         LLE
         LDI 026B          **
         LEI 000B
         CAL MOVEC
         LLI 325B
         LHI 001B          **
         CAL INSTR
         LAE
         NDA
         JTZ FORNXT
         ADI 002B
         LLI 276B
         LHI 026B          **
         LMA
         LLI 330B
         LHI 001B          **
         CAL INSTR
         LAE
         NDA
         JFZ NEXT5
         LLI 004B
         LHI 001B          **
         CAL FLOAD
         LLI 304B
         CAL FSTORE
         LLI 000B
         LHI 026B          **
         LBM
         LLI 277B
         LMB
         CAL EVAL
         LLI 310B
         LHI 001B          **
         CAL FSTORE
         JMP NEXT6
NEXT5    DCE
         LLI 277B
         LHI 026B          **
* S 12-71
         LME
         CAL EVAL
         LLI 310B
         LHI 001B          **
         CAL FSTORE
         LLI 277B
         LHI 026B          **
         LAM
         ADI 005B
         DCL
         LMA
         LLI 000B
         LBM
         LLI 277B
         LMB
         CAL EVAL
         LLI 304B
         LHI 001B          **
         CAL FSTORE
NEXT6    LLI 144B
         LHI 026B          **
         LMI 000B
         LLI 034B
         LHI 027B          **
         CAL INSTR
         LAE
         NDA
         LLI 202B
         LHI 026B          **
         LMA
         JTZ FORNXT
         ADI 003B
         LLI 203B
         LMA
NEXT7    LLI 203B
         CAL GETCHR
         JTZ NEXT8
         CPI 275B
         JTZ NEXT9
         LLI 144B
         CAL CONCT1
NEXT8    LLI 203B
         CAL LOOP
         JFZ NEXT7
         JMP FORNXT
NEXT9    LLI 202B
         LHI 026B          **
* S 12-72
         LAM
         ADI 003B
         LLI 276B
         LMA
         LLI 203B
         LBM
         DCB
         LLI 277B
         LMB
         CAL EVAL
         LLI 304B
         LHI 001B          **
         CAL FACXOP
         CAL FPADD
         LLI 314B
         LHI 001B          **
         CAL FSTORE
         LLI 310B
         CAL FACXOP
         CAL FPSUB
         LLI 306B
         LAM
         NDA
         LLI 126B
         LAM
         JTZ FORNXT
         JTS NEXT11
         NDA
         JTS NEXT12
         JTZ NEXT12
NEXT10   LLI 363B
         LHI 026B          **
         LEM
         DCL
         LDM
         DCL
         LME
         DCL
         LMD
         LLI 205B
         LHI 027B          **
         LBM
         DCB
         LMB
         JMP NXTLIN
NEXT11   NDA
         JFS NEXT12
         JMP NEXT10
* S 12-73
NEXT12   LLI 314B
         LHI 001B          **
         CAL FLOAD
         CAL RESTSY
         CAL STOSYM
         JMP NXTLIN
BACKSP   LAI 215B
         CAL ECHO
         CAL ECHO
         LLI 043B
         LHI 001B          **
         LMI 001B
         LLI 124B
         LAM
         NDA
         RTS
         RTZ
         JMP TAB1
FOR5     LLI 205B
         LHI 027B          **
         LAM
         RLC
         RLC
         ADI 136B
         LEA
         LDH
         LLI 145B
         LHI 026B          **
         LBI 002B
         CAL MOVEIT
         CAL STOSYM
         JMP NXTLIN
PARSEP   LLI 176B
         LMI 000B
         CAL PARSER
         LLI 227B
         LHI 001B          **
         LAM
         CPI 230B
         RTZ
         JMP SYNERR
* S 12-74
         ORG 15000B           32 000
SQRX     LLI 014B          **
         LHI 001B          **
         CAL FSTORE
         LLI 126B
         LAM
         NDA
         JTS SQRERR
         JTZ CFALSE
         LLI 017B
         LAM
         NDA
         JTS NEGEXP
         RAR
         LBA
         LAI 000B
         RAL
         LMA
         JMP SQREXP
NEGEXP   LBA
         XRA
         SUB
         NDA
         RAR
         LBA
         LAI 000B
         ACA
         LMA
         JTZ NOREMD
         INB
NOREMD   XRA
         SUB
         LBA
SQREXP   LLI 013B
         LMB
         LLI 004B
         LEI 034B
         LDH
         LBI 004B
         CAL MOVEIT
         CAL CFALSE
         LLI 044B
         CAL FSTORE
SQRLOP   LLI 034B
         CAL FLOAD
         LLI 014B
         CAL OPLOAD
         CAL FPDIV
* S 12-75
         LLI 034B
         CAL OPLOAD
         CAL FPADD
         LLI 127B
         LBM
         DCB
         LMB
         LLI 034B
         CAL FSTORE
         LLI 044B
         CAL OPLOAD
         CAL FPSUB
         LLI 127B
         LAM
         CPI 367B
         JTS SQRCNV
         LLI 034B
         LDH
         LEI 044B
         LBI 004B
         CAL MOVEIT
         JMP SQRLOP
SQRCNV   LLI 013B
         LAM
         LLI 037B
         ADM
         LMA
         LLI 034B
         JMP FLOAD
SQRERR   LAI 323B
         LCI 321B
         JMP ERROR
         ORG 15240B           32 240
RNDX     LLI 064B
         LHI 001B          **
         CAL FLOAD
         LLI 050B
         CAL OPLOAD
         CAL FPMULT
         LLI 060B
         CAL OPLOAD
         CAL FPADD
         LLI 064B
         CAL FSTORE
         LLI 127B
* S 12-76
         LAM
         SUI 020B
         LMA
         CAL FPFIX
         LLI 123B
         LMI 000B
         LLI 127B
         LMI 000B
         CAL FPFLT
         LLI 127B
         LAM
         ADI 020B
         LMA
         LLI 064B
         CAL OPLOAD
         CAL FPSUB
         LLI 064B
         CAL FSTORE
         LLI 127B
         LAM
         SUI 020B
         LMA
         RET
         ORG 26400B           55 000
PRIGH1   LLI 126B
         LHI 001B          **
         LAM
         NDA
         JTS OUTRNG
         CAL FPFIX
         LLI 124B
         LAM
         SUI 001B
         RLC
         RLC
         LCA
         LLI 203B
* S 12-77
         LHI 027B          **
         LAM
         XRI 377B
         RLC
         RLC
         ADI 120B
         LHI 027B          **
         LLA
         INL
         INL
         LAM
         ADC
         LLA
         LHI 057B          tt
         JMP FLOAD
FUNAR2   LLI 202B
         LHI 027B          **
         LBM
         INB
         LMB
         LCI 002B
         LLI 114B
         LHI 027B          **
         CAL TABADR
         LDI 026B          **
         LEI 120B
         CAL STRCP
         JTZ FUNAR3
         LLI 202B
         LHI 027B          **
         LAM
         LLI 075B
         CPM
         JFZ FUNAR2
         JMP FAERR
FUNAR3   LLI 202B
         LHI 027B          **
         XRA
         SBM
         LMA
         JMP FUNAR4
OUTRNG   LAI 317B
         LCI 322B
         JMP ERROR
ARRAY    CAL RESTSY
         JMP ARRAY2
* S 12-78
ARRAY1   LLI 202B
         JMP ARRAY3
ARRAY2   LLI 203B
ARRAY3   LHI 026B          **
         LBM
         INB
         LLI 276B
         LMB
         LLI 206B
         LMB
ARRAY4   LLI 206B
         CAL GETCHR
         CPI 251B
         JTZ ARRAY5
         LLI 206B
         CAL LOOP
         JFZ ARRAY4
         LAI 301B
         LCI 306B
         JMP ERROR
ARRAY5   LLI 206B
         LBM
         DCB
         LLI 277B
         LMB
         LLI 207B
         LMI 000B
ARRAY6   LLI 207B
         LHI 026B          **
         LBM
         INB
         LMB
         LCI 002B
         LLI 114B
         LHI 027B          **
         CAL TABADR
         LEI 120B
         LDI 026B          **
         CAL STRCP
         JTZ ARRAY7
         LLI 207B
         LHI 026B          **
         LAM
         LLI 075B
         LHI 027B          **
         CPM
* S 12-79
         JFZ ARRAY6
         JMP FAERR
ARRAY7   CAL EVAL
         CAL FPFIX
         LLI 207B
         LHI 026B          **
         LBM
         LCI 002B
         LLI 114B
         LHI 027B          **
         CAL TABADR
         INL
         INL
         LCM
         LLI 124B
         LHI 001B          **
         LAM
         SUI 001B
         RLC
         RLC
         ADC
         LLI 204B
         LHI 027B          **
         LMA
         LLI 201B
         LMI 377B
         RET
DIM      CAL CLESYM
         LLI 202B
         LBM
         INB
         LLI 203B
         LMB
DIM1     LLI 203B
         CAL GETCHR
         JTZ DIM2
         CPI 250B
         JTZ DIM3
         CAL CONCTS
DIM2     LLI 203B
         CAL LOOP
         JFZ DIM1
         JMP DIMERR
DIM3     LLI 206B
         LMI 000B
* S 12-80
DIM4     LLI 206B
         LHI 026B          **
         LAM
         RLC
         RLC
         ADI 114B
         LHI 027B          **
         LLA
         LEI 120B
         LDI 026B          **
         CAL STRCP
         JTZ DIM9
         LLI 206B
         LHI 026B          **
         LBM
         INB
         LMB
         LLI 075B
         LHI 027B          **
         LAM
         DCB
         CPB
         JFZ DIM4
         LLI 075B
         LHI 027B          **
         LBM
         INB
         LMB
         LLI 076B
         LMB
         LLI 206B
         LHI 026B          **
         LMB
         LAM
         RLC
         RLC
         ADI 114B
         LEA
         LDI 027B          **
         LLI 120B
         LHI 026B          **
         CAL MOVEC
         CAL CLESYM
         LLI 203B
         LHI 026B          **
         LBM
         INB
         LLI 204B
         LMB
DIM5     LLI 204B
* S 12-81
         CAL GETCHR
         JTZ DIM6
         CPI 251B
         JTZ DIM7
         CPI 260B
         JTS DIMERR
         CPI 272B
         JFS DIMERR
         CAL CONCTS
DIM6     LLI 204B
         CAL LOOP
         JFZ DIM5
         JMP DIMERR
DIM7     LLI 120B
         LHI 026B          **
         CAL DINPUT
         CAL FPFIX
         LLI 124B
         LAM
         RLC
         RLC
         LCA
         LLI 076B
         LHI 027B          **
         LAM
         SUI 001B
         RLC
         RLC
         ADI 122B
         LLA
         LHI 027B          **
         LBM
         ADI 004B
         LLA
         LAB
         ADC
         LMA
DIM8     LLI 204B
         LHI 026B          **
         LBM
         LLI 203B
         LMB
DIM9     LLI 203B
         CAL GETCHR
         CPI 254B
         JTZ DIM10
         LLI 203B
* S 12-82
         CAL LOOP
         JFZ DIM9
         JMP NXTLIN
DIM10    LLI 203B
         LBM
         LLI 202B
         LMB
         JMP DIM
DIMERR   LAI 304B
         LCI 305B
         JMP ERROR
         END
