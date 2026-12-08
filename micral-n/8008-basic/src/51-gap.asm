* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 51-GAP: code in the free bytes inside the floating point package
* (0C1F-0D01 hex; in the original the place of BASCAL's own code).
       ORG 3103
*
*** FCMPS: compare the stored value at D:E with the one at H:L.
* A := 0 equal, 1 greater, 377B less.  The package has no comparison
* (only its tolerance setting survives), so this is the replica's own:
* exact, on the values.
FCMPS  LBH
       LCL
       RST 1
       LLI CMPB
       LMC
       INL
       LMB
       LLI CMPA           a, then b, to the work page
       RST 3
       RST 1
       LLI CMPB
       LEM
       INL
       LDM
       LLI CMPBV
       RST 3
       RST 1
       LLI CMPA           the classes: zero, positive, negative
       CAL FTEST
       LDA
       LLI CMPBV
       CAL FTEST
       LBA
       LAD
       SUB
       JTZ FCS2
       LAI 1              the classes differ: they decide
       RFS
       LAI 377B
       RET
FCS2   LAD
       NDA
       RTZ                both zero
       LLI CMPBV          the exponents, as signed bytes
       LAM
       XRI 200B
       LEA
       LLI CMPA
       LAM
       XRI 200B
       CPE
       JTZ FCS4
       LAI 1
       JFC FCS3
       LAI 377B
FCS3   LEA                negative values: the larger exponent is less
       LAD
       NDA
       LAE
       RFS
       XRI 377B
       ADI 1
       RET
FCS4   LCI 3              the mantissas (two's complement, same sign):
       LBI CMPBV+1        as unsigned bytes, from the high one
       LLI CMPA+1
FCS5   LAM
       LEL
       LLB
       CPM
       JFZ FCS6
       LLE
       INL
       INB
       DCC
       JFZ FCS5
       XRA
       RET
FCS6   LAI 1
       RFC
       LAI 377B
       RET
*
*** FMOVE: copy the 4 bytes at D:E to H:L.
FMOVE  CAL FMV1
       CAL FMV1
       CAL FMV1
FMV1   LBH
       LCL
       LHD
       LLE
       LAM
       INE
       LHB
       LLC
       LMA
       INL
       RET
*
*** FNEGM: negate the stored value at H:L, with the package's NEG.
FNEGM  LDH
       LEL
       RST 1
       LLI FIXT
       LME
       INL
       LMD
       LHD
       LLE
       CAL FLOAD
       CAL FNEG
       RST 1
       LLI FIXT
       LAM
       INL
       LHM
       LLA
       JMP FSTO4
*
*
*** CLRST: empty stacks, no arrays, the free user area cleared.
CLRST  RST 1
       LLI ASP
       LMI ADBASE
       LLI FSP
       LMI FSBASE
       LLI USP
       LMI FNBASE
       LLI ESP
       LMI EXBASE
       LLI OSP
       LMI OPBASE
       LLI HEAPL          no arrays: they start at 16K
       LMI 0
       INL
       LMI UTOP
       CAL LDEOM          the free user area holds ends of line, so
CLR1   INL                that the display shows it as empty rows
       JFZ CLR2
       INH
CLR2   LAH
       CPI UTOP
       RTZ
       LMI TEOL
       JMP CLR1
*
*
*
* OPUT: store A at offset E of the work page; E := E + 1.
OPUT   LLE
       LMA
       INE
       RET
*
* NXMSG: H:L := the start of the line after the one at H:L, past the
* cursor if it stands there; Z set if that is a message line.
NXMSG  CAL LNEXT
       JTC NXM2
       LAM
       CPI CURS
       JFZ NXM1
       INL
       JFZ NXM1
       INH
NXM1   LAM
       CPI MMSG
       RET
NXM2   LAI 1
       NDA
       RET
