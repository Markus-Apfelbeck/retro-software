* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 65-GLUE: 8008 Basic's side of the floating point package.
*
* The report's interpreter used Datapoint's package (p. 20).  8008
* Basic links that package itself, ported to the 8008 (the five
* 5?-FPAK-* files): one accumulator FAC, the second operand in memory
* at H:L, stored values of 4 bytes, exponent first, mantissa in two's
* complement.  The interpreter calls its entries FLOAD FSTO4 FADD FSUB
* FMUL FDIV FIX FLOAT FIN FOUT and the functions directly.  What the
* package does not have, 8008 Basic adds (here and in the package's
* free ranges, 05-LOW, 50H-HOLE, 51-GAP and 52M-HOLE2):
*   FCMPS  the comparison (the package has none: the replica's own),
*   FTEST FNEGM FSZERO FMOVE  stored values in memory,
*   FINIT  the constant 1 and the error branches.
* Call depth: the package's arithmetic needs six of the 8008's seven
* call levels, its functions all seven (DESIGN-CHOICES.MD).
*
*** FINIT: the constant 1 (FONE), and the package's error branches.
* Overflow, underflow, division by zero and a bad number are the errors
* 18, 37, 19 and 21; the functions' range and domain errors are 36,
* EXP's overflow is 18.  While INPUT reads a number they only set BADF
* and return, so that the package finishes its operation.
FINIT  RST 1
       LLI FONE
       LMI 1
       INL
       LMI 100B
       INL
       LMI 0
       INL
       LMI 0
       SHL HOVF
       CAL HSET
       CAL VSOVF
       SHL HUNF
       CAL HSET
       CAL VSUNF
       SHL HDV0
       CAL HSET
       CAL VSDV0
       SHL HSYN
       CAL HSET
       CAL VSSYN
       SHL HARG
       CAL HSET
       CAL VEATN
       SHL HARG
       CAL HSET
       CAL VESC
       SHL HARG
       CAL HSET
       CAL VESC2
       SHL HARG
       CAL HSET
       CAL VELOG
       SHL HARG
       CAL HSET
       CAL VESQR
       SHL HOVF
       CAL HSET
       JMP VEEXP
* The handlers: entered by a jump from inside the package.
HOVF   LAI ERROVF
       JMP HERR
HUNF   LAI ERRUNF
       JMP HERR
HDV0   LAI ERRDV0
       JMP HERR
HSYN   LAI ERRNUM
HERR   LBA
       LHI WPG
       LLI INPF
       LAM
       NDA
       LAB
       JTZ ERROR
       LLI BADF           INPUT: noted; the package goes on
       LMI 1
       RET
HARG   LAI ERRARG
       JMP ERROR
*
*
*** NFAST: if OBUF holds an integer of up to 4 digits, then a blank,
* FIXT := its value (high byte first), INSB := the blank's offset, H :=
* the work page, carry clear; else carry set.  For such a number the
* package's FLOAT gives exactly what its ASCII conversion gives (checked
* for 0-32767), much faster: every statement's sequence number is one.
NFAST  RST 1
       LLI OBUF
       LBI 0
       LCI 0
NF3    LAM
       CPI 32
       JTZ NF4
       SUI 48
       CPI 10
       JFC NFNO
       LAC                B:C := 10 B:C + the digit
       ADA
       LEA
       LAB
       ACA
       LDA
       LAE
       ADA
       LCA
       LAD
       ACA
       LBA
       LAC
       ADA
       LCA
       LAB
       ACA
       LBA
       LAC
       ADE
       LCA
       LAB
       ACD
       LBA
       LAM
       SUI 48
       ADC
       LCA
       LAB
       ACI 0
       LBA
       INL
       JMP NF3
NF4    LAL
       LLI INSB
       LMA
       SUI OBUF+5
       JFC NFNO
       LLI FIXT
       LMB
       INL
       LMC
       XRA
       RET
NFNO   LAI 1
       RAR
       RET
