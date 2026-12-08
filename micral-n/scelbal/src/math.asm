* labels of the SCELBAL main program (S ch. 12) used here
ABSX     EQU 03746B           07 346
CFALSE   EQU 03247B           06 247
ERROR    EQU 01226B           02 226
FACXOP   EQU 11277B           22 277
FAERR    EQU 03572B           07 172
FLOAD    EQU 11244B           22 244
FPADD    EQU 10211B           20 211
FPCOMP   EQU 10202B           20 202
FPDIV    EQU 10722B           21 322
FPFIX    EQU 10000B           20 000
FPFLT    EQU 10064B           20 064
FPMULT   EQU 10446B           21 046
FPSUB    EQU 10432B           21 032
FSTORE   EQU 11255B           22 255
INTX     EQU 03643B           07 243
OPLOAD   EQU 11266B           22 266
* MS 16
         ORG MSORG+0330B       50 330 as printed
ATNX     LLI 001B
         LHI 001B          **
         LMI 000B
         LLI 126B
         LAM
         LLI 013B
         LMA
         CAL ABSX
         LLI 014B
         CAL FSTORE
* MS ?
         LLI 024B
         CAL OPLOAD
* MS 16
         CAL FPADD
         LLI 126B
         LAM
         NDA
         JTZ ATN1
         JTS ATN1
         LLI 014B
         CAL FLOAD
         LLI 004B
         CAL OPLOAD
         CAL FPDIV
         LLI 014B
         CAL FSTORE
         LLI 001B
         LMI 001B
* MS 17
ATN1     LLI 014B
         CAL FLOAD
         LLI 014B
         CAL OPLOAD
         CAL FPMULT
         LLI 034B
         CAL FSTORE
         LLI 150B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPADD
         LLI 154B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPDIV
         LLI 160B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPADD
         LLI 034B
         CAL OPLOAD
         CAL FPADD
         LLI 164B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPDIV
         LLI 170B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPADD
         LLI 034B
         CAL OPLOAD
         CAL FPADD
         LLI 174B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPDIV
         LLI 200B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPADD
         LLI 014B
         CAL OPLOAD
         CAL FPMULT
         LLI 001B
         LAM
         NDA
         JTZ ATN2
         LLI 070B
         CAL OPLOAD
         LLI 137B
         LBM
         DCB
         LMB
         CAL FPSUB
ATN2     LLI 013B
         LAM
         NDA
* MS 18
         JTS FPCOMP
         RET
EXPX     LLI 170B
         LHI 001B          **
         CAL OPLOAD
         CAL FPMULT
         LLI 034B
         CAL FSTORE
         CAL FPFIX
         LLI 124B
         LAM
         LLI 123B
         LMI 000B
         LLI 013B
         LMA
         CAL FPFLT
         LLI 034B
         CAL OPLOAD
         CAL FPSUB
         LLI 114B
         CAL OPLOAD
         LLI 137B
         LBM
         DCB
         LMB
         CAL FPMULT
         LLI 034B
         CAL FSTORE
         LLI 034B
         CAL OPLOAD
         CAL FPMULT
         LLI 144B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPADD
         LLI 140B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPDIV
         LLI 034B
         CAL FACXOP
         CAL FPSUB
         LLI 134B
         LHI MSPAGE+4      **
         CAL OPLOAD
         CAL FPADD
         LLI 034B
         CAL OPLOAD
         CAL FPDIV
         LLI 127B
         LBM
         INB
         LMB
         LLI 004B
         CAL OPLOAD
         CAL FPADD
         LLI 124B
         CAL OPLOAD
* MS 19
         CAL FPMULT
         LLI 013B
         LAM
         LLI 127B
         ADM
         LMA
         RET
         ORG MSORG+1060B       52 060 as printed
LOGX     LLI 126B
         LHI 001B          **
         LAM
         NDA
         JTZ LOGERR
         JFS LOG1
LOGERR   LAI 314B
         LCI 307B
         JMP ERROR
LOG1     INL
         LAM
         LMI 000B
         LLI 013B
         LMA
         INL
         CAL FSTORE
         LLI 204B
         CAL FACXOP
         CAL FPSUB
         LLI 034B
         CAL FSTORE
         LLI 014B
         CAL FLOAD
         LLI 204B
         CAL OPLOAD
         CAL FPADD
         LLI 034B
         CAL OPLOAD
         CAL FPDIV
         LLI 014B
         CAL FSTORE
         LLI 000B
         LMI 200B
         INL
         LMI 214B
         CAL TAYLOR
         LLI 024B
         CAL OPLOAD
         LLI 137B
         LBM
         DCB
         LMB
         CAL FPADD
         LLI 044B
         CAL FSTORE
         CAL CFALSE
         LLI 013B
         LAM
         LLI 124B
* MS 20
         LMA
         NDA
         JFS LOG2
* MS 22
         XRI 377B
* MS 20
         ADI 001B
         LMA
         CAL FPCOMP
LOG2     CAL FPFLT
         LLI 044B
         CAL OPLOAD
         CAL FPADD
         LLI 114B
         CAL OPLOAD
         JMP FPMULT
COSX     LLI 070B
         LHI 001B          **
         CAL OPLOAD
         LLI 137B
         LBM
         DCB
         LMB
         CAL FPADD
         JMP SINX
         ORG MSORG+1320B       52 320 as printed
NEWFNS   CPI 010B
         JTZ SINX
         CPI 011B
         JTZ COSX
         CPI 012B
         JTZ LOGX
         CPI 013B
         JTZ EXPX
         CPI 014B
         JTZ ATNX
         CPI 015B
         JTZ UDF1          tt
         CPI 016B
         JTZ UDF2          tt
         CPI 017B
         JTZ UDF3          tt
         CPI 020B
         JTZ UDF4          tt
         JMP FAERR
SINX     LLI 034B
         LHI 001B          **
         CAL FSTORE
         LLI 070B
         CAL FACXOP
         LLI 127B
         LBM
         INB
         LMB
         CAL FPDIV
         CAL INTX
         LLI 127B
         LBM
* MS 21
         INB
         LMB
         LLI 070B
         CAL OPLOAD
         CAL FPMULT
         LLI 034B
         CAL OPLOAD
         CAL FPSUB
         LLI 034B
         CAL FSTORE
         LLI 074B
         CAL FACXOP
         CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTS SIN1
         LLI 070B
         CAL FLOAD
         LLI 127B
         LBM
         INB
         LMB
         LLI 034B
         CAL OPLOAD
         CAL FPSUB
         LLI 034B
         CAL FSTORE
         JMP SIN2
SIN1     LLI 070B
         CAL FLOAD
         LLI 127B
         LBM
         DCB
         LMB
         LLI 034B
         CAL OPLOAD
         CAL FPSUB
         LLI 126B
         LAM
         NDA
         JTS SIN2
         LLI 034B
         CAL FLOAD
         LLI 070B
         CAL OPLOAD
         CAL FPSUB
         LLI 034B
         CAL FSTORE
SIN2     LLI 034B
         CAL OPLOAD
         LLI 070B
         CAL FLOAD
         CAL FPDIV
         LLI 127B
         LBM
         INB
* MS 22
         LMB
         LLI 000B
         LMI 074B
         INL
         LMI 120B
* MS ?
TAYLOR   LLI 014B
* MS 22
         CAL FSTORE
         LLI 014B
         CAL OPLOAD
         CAL FPMULT
         LLI 034B
         CAL FSTORE
         CAL CFALSE
         LLI 044B
         CAL FSTORE
TAYLOP   LLI 000B
         LAM
         ADI 004B
         LMA
         LLA
         LHI MSPAGE+4      **
         CAL FLOAD
         LHI 001B          **
         LLI 014B
         CAL OPLOAD
         CAL FPMULT
         LLI 044B
         CAL OPLOAD
         CAL FPADD
         LLI 044B
         CAL FSTORE
         LLI 014B
         CAL OPLOAD
         LLI 034B
         CAL FLOAD
         CAL FPMULT
         LLI 014B
         CAL FSTORE
         LLI 000B
         LAM
         INL
         CPM
         JFZ TAYLOP
         LLI 044B
         JMP FLOAD
         ORG MSORG+2000B       54 000 as printed
         DEF 003B          /INT
         DEF 311B
         DEF 316B
         DEF 324B
         DEF 003B          /SGN
         DEF 323B
         DEF 307B
         DEF 316B
         DEF 003B          /ABS
         DEF 301B
         DEF 302B
* MS 23
         DEF 323B
         DEF 003B          /SQR
         DEF 323B
         DEF 321B
         DEF 322B
         DEF 003B          /TAB
         DEF 324B
         DEF 301B
         DEF 302B
         DEF 003B          /RND
         DEF 322B
         DEF 316B
         DEF 304B
         DEF 003B          /CHR
         DEF 303B
         DEF 310B
         DEF 322B
         DEF 003B          /SIN
         DEF 323B
         DEF 311B
         DEF 316B
         DEF 003B          /COS
         DEF 303B
         DEF 317B
         DEF 323B
         DEF 003B          /LOG
         DEF 314B
         DEF 317B
         DEF 307B
         DEF 003B          /EXP
         DEF 305B
         DEF 330B
         DEF 320B
         DEF 003B          /ATN
         DEF 301B
         DEF 324B
         DEF 316B
         ORG MSORG+2100B       54 100 as printed
         DEF 361B          /A1
         DEF 207B
         DEF 144B
         DEF 001B
         DEF 023B          /A3
         DEF 121B
         DEF 255B
         DEF 000B
         DEF 052B          /A5
         DEF 232B
         DEF 121B
         DEF 375B
         DEF 314B          /A7
         DEF 154B
         DEF 263B
         DEF 371B
         DEF 340B          /A9
         DEF 153B
         DEF 117B
         DEF 364B
* MS 24
         ORG MSORG+2134B       54 134 as printed
         DEF 301B          /A0
         DEF 036B
         DEF 140B
         DEF 004B
         DEF 104B          /A1
         DEF 306B
         DEF 264B
         DEF 012B
         DEF 046B          /B1
         DEF 056B
         DEF 170B
         DEF 006B
         DEF 142B          /B3
         DEF 266B
         DEF 134B
         DEF 001B
         DEF 034B          /A3
         DEF 070B
         DEF 274B
         DEF 377B
         DEF 156B          /B2
         DEF 037B
         DEF 152B
         DEF 002B
         DEF 262B          /A2
         DEF 112B
         DEF 216B
         DEF 003B
         DEF 264B          /B1
         DEF 061B
         DEF 154B
         DEF 003B
         DEF 076B          /A1
         DEF 262B
         DEF 166B
         DEF 002B
         DEF 164B          /B0
         DEF 154B
         DEF 131B
         DEF 376B
         DEF 042B          /C1
         DEF 125B
         DEF 134B
         DEF 002B
         DEF 170B          /C3
         DEF 021B
         DEF 173B
         DEF 000B
* MS 25
         DEF 123B          /C5
         DEF 253B
         DEF 114B
         DEF 000B
         END
