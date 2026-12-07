* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 40-SEM: the semantic and execution routines e1-e44 of appendix C,
* and the stacks of p. 11: the address stack (2 bytes wide), the
* expression stack (4 bytes) and operator stack (2 bytes: the operator
* and its F precedence), the FOR-loop stack and the user function
* stack.  Expressions are evaluated with the F and G precedence
* functions (p. 11, p. 15).  DESIGN-CHOICES.MD says what each routine
* does where the report only names it.
*
*** The expression stack.  EPUSH: push the stored value at D:E.
EPUSH  RST 1
       LLI ESP
       LAM
       CPI EXTOP
       JTZ CPXER
       ADI 4
       LMA
       SUI 4
       LLA
       LHI SPG
       JMP FMOVE
*** EPOP: H:L := the top value, popped.  ETOP: the same, not popped.
EPOP   RST 1
       LLI ESP
       LAM
       SUI 4
       LMA
       LLA
       LHI SPG
       RET
ETOP   RST 1
       LLI ESP
       LAM
       SUI 4
       LLA
       LHI SPG
       RET
*** The operator stack.  OPUSH: push operator B with F precedence C.
OPUSH  RST 1
       LLI OSP
       LAM
       CPI OPTOP
       JTZ CPXER
       ADI 2
       LMA
       SUI 2
       LLA
       LHI SPG
       LMB
       INL
       LMC
       RET
CPXER  LAI ERRCPX
       JMP ERROR
*** OTOP: B := the top operator, C := its F; Z set if the stack is
* empty.  OPOP: drop the top operator.
OTOP   RST 1
       LLI OSP
       LAM
       CPI OPBASE
       RTZ
       SUI 2
       LLA
       LHI SPG
       LBM
       INL
       LCM
       RET
OPOP   RST 1
       LLI OSP
       LAM
       SUI 2
       LMA
       RET
*** EVTOP: pop the top operator into A, unless the stack is empty or
* its top is a marker (F = 0): then Z is set.
EVTOP  CAL OTOP
       RTZ
       LAC
       NDA
       RTZ
       CAL OPOP
       LAB
       NDA
       RET
*** The address stack.  APUSH: push D:E.  APOP: pop it into D:E.
APUSH  RST 1
       LLI ASP
       LAM
       CPI ADTOP
       JTZ CPXER
       ADI 2
       LMA
       SUI 2
       LLA
       LHI SPG
       LME
       INL
       LMD
       RET
APOP   RST 1
       LLI ASP
       LAM
       SUI 2
       LMA
       LLA
       LHI SPG
       LEM
       INL
       LDM
       RET
*** VADR: H:L := the value field of symbol table entry A (+3).
VADR   ADI 3
       LLA
       LHI SYMPG
       RET
*** SEMV: D:E := the value field of the current token's entry.
SEMV   RST 1
       LLI SEM
       LAM
       ADI 3
       LEA
       LDI SYMPG
       RET
*
*** APPLY: apply operator A to the expression stack (p. 11).  It is
* entered by APLJ with its continuation in H:L and leaves through it:
* the power operator calls the package's functions, which use the
* 8008's call levels down to the routine's own return (DESIGN-CHOICES).
APLJ   LDH
       LEL
       LBA
       RST 1
       LLI ACONT
       LMI 104B
       INL
       LME
       INL
       LMD
       LAB
APPLY  CPI 43
       JTZ OPADD
       CPI 45
       JTZ OPSUB
       CPI 42
       JTZ OPMUL
       CPI 47
       JTZ OPDIV
       CPI 94
       JTZ OPPOW
       CPI TNEG
       JTZ OPNEG
       CPI TNOT
       JTZ OPNOT
       CPI TAND
       JTZ OPAND
       CPI TOR
       JTZ OPOR
       RST 1            a relation: FCMPS on the two values
       LLI FLGS
       LMA
       LLI ESP
       LAM
       SUI 4
       LMA
       LCA
       SUI 4
       LEA
       LDI SPG
       LHI SPG
       LLC
       CAL FCMPS
       LBA
       RST 1
       LLI FLGS
       LAM
       CPI TLT
       JTZ OPLT
       CPI TLE
       JTZ OPLE
       CPI TGT
       JTZ OPGT
       CPI TGE
       JTZ OPGE
       CPI TEQ
       JTZ OPEQ
       LAB                #: not equal
       JMP TRUTH
OPLT   LAB
       CPI 377B
       JMP TRUTHZ
OPGT   LAB
       CPI 1
       JMP TRUTHZ
OPEQ   LAB
       NDA
       JMP TRUTHZ
OPLE   LAB
       CPI 1
       JMP TRUTH1
OPGE   LAB
       CPI 377B
       JMP TRUTH1
* TRUTHZ: the top value := 1 if Z is set, else 0.  TRUTH1: the
* opposite.  TRUTH: 1 if A is not zero.
TRUTHZ LAI 1
       JTZ TRUTH
       XRA
       JMP TRUTH
TRUTH1 LAI 0
       JTZ TRUTH
       LAI 1
TRUTH  LBA
       CAL ETOP
       LAB
       NDA
       JTZ TRU0
       LDI WPG
       LEI FONE
       RST 3
       JMP APLX
TRU0   CAL FSZERO
APLX   JMP ACONT+RAMLO
* The operators use the package's public entries only (FP-INTERFACE.MD):
* the accumulator and an operand address in H:L.
OPADD  CAL OPLD
       CAL FADD
       JMP OPST
OPSUB  CAL OPLD
       CAL FSUB
       JMP OPST
OPMUL  CAL OPLD
       CAL FMUL
       JMP OPST
OPDIV  CAL OPLD
       CAL FDIV
       JMP OPST
OPPOW  CAL OPLD
       JMP POWER
OPST   CAL ETOP
       CAL FSTOR
       JMP APLX
* OPLD: FA := the value below the top; H:L := the top value, popped.
OPLD   RST 1
       LLI ESP
       LAM
       SUI 8
       LLA
       LHI SPG
       CAL FLOAD
       JMP EPOP
OPNEG  CAL ETOP
       CAL FNEGM
       JMP APLX
OPNOT  CAL ETOP
       CAL FTEST
       JMP TRUTHZ
OPAND  CAL EPOP
       CAL FTEST
       JTZ TRUTH
       CAL ETOP
       CAL FTEST
       JMP TRUTH
OPOR   CAL EPOP
       CAL FTEST
       JFZ TRUTH
       CAL ETOP
       CAL FTEST
       JMP TRUTH
*
*** FIXT2: D:E := the integer the package's FIX left in FIXT (high
* byte first).  The callers call FLOAD and FIX themselves: the package
* needs six call levels.
FIXT2  RST 1
       LLI FIXT
       LDM
       INL
       LEM
       RET
*
*** e1 (GOTO, GOSUB): a transfer follows.
E1     RST 1
       LLI CONDF
       LMI 0
ENONE  RET
*** e2 (LET, a scalar): its address to the address stack.
E2     CAL SEMV
       JMP APUSH
*** e3 (LET, end of line): the value to the variable.
* The routines that end a formula apply its operators themselves
* (EVTOP, APPLY), so that APPLY runs at the third call level and the
* 8008's seven levels suffice for the functions (DESIGN-CHOICES.MD).
E3     CAL EVTOP
       JTZ E3A
       SHL E3
       JMP APLJ
E3A    CAL EPOP
       LBH
       LCL
       CAL APOP
       LHD
       LLE
       LDB
       LEC
       RST 3
       JMP SC5
*** e4 (a sequence number after GOTO, GOSUB or THEN): find its line.
E4     RST 1
       LLI CONDF
       LAM
       NDA
       RFZ                the IF was false: no transfer
       LLI LEXV
       CAL FLOAD
       RST 1
       LLI FIXT
       CAL FIX
       CAL FIXT2
       CAL FINDL
       LDH
       LEL
       RST 1
       LLI JTGL
       LME
       INL
       LMD
       INL
       LMI 1
       RET
*** e5 (end of a transfer statement): make the transfer.
E5     RST 1
       LLI CONDF
       LAM
       LMI 0
       NDA
       RFZ
E5J    RST 1
       LLI JTGF
       LAM
       NDA
       RTZ
       LMI 0
       LLI JTGL
       LEM
       INL
       LDM
       LLI NXTL
       LME
       INL
       LMD
       LLI JMPF
       LMI 1
       RET
*** e6 (THEN): CONDF := the formula is zero (false).
E6     CAL EVTOP
       JTZ E6A
       SHL E6
       JMP APLJ
E6A    CAL EPOP
       CAL FTEST
       RST 1
       LLI CONDF
       LMI 0
       JFZ SC5
       LMI 1
       JMP SC5
*** e7 (STOP, END): stop the run.
E7     RST 1
       LLI STOPF
       LMI 1
       RET
*
*** e8 (FOR's variable).  PARSE: a FOR-loop stack entry for the nesting
* check (p. 12); UNPARSE: drop it (p. 13); EXECUTE: note the variable.
E8     RST 1
       LLI SEM
       LBM
       LLI MODE
       LAM
       CPI 4
       JTZ FSPOP
       CPI 2
       JTZ E8P
       LLI FORV
       LMB
       RET
E8P    LLI FSP
       LAM
       CPI FSBASE+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX
       JTZ E8ER
       ADI 12
       LMA
       SUI 12
       LLA
       LHI SPG
       LMB
       RET
E8ER   LAI ERRFOR
       JMP ERROR
FSPOP  LLI FSP
       LAM
       SUI 12
       LMA
       RET
*** e9 (TO): the first value to the variable.
E9     CAL EVTOP
       JTZ E9A
       SHL E9
       JMP APLJ
E9A    CAL EPOP
       LDH
       LEL
       RST 1
       LLI FORV
       LAM
       CAL VADR
       RST 3
       JMP SC5
*** e10 (STEP, or end of line): the limit; the step is 1 for now.
E10    CAL EVTOP
       JTZ E10A
       SHL E10
       JMP APLJ
E10A   CAL EPOP
       LDH
       LEL
       RST 1
       LLI LIMT
       RST 3
       LDI WPG
       LEI FONE
       RST 1
       LLI STPV
       RST 3
       JMP SC5
*** e11 (end of line after STEP): the step.
E11    CAL EVTOP
       JTZ E11A
       SHL E11
       JMP APLJ
E11A   CAL EPOP
       LDH
       LEL
       RST 1
       LLI STPV
       RST 3
       JMP SC5
*** e12 (FOR6): enter the loop.  Its body runs at least once; NEXT tests
* the limit (DESIGN-CHOICES.MD).
E12    RST 7           the loop starts on the next line
       LDH
       LEL
       RST 1
       LLI FORP
       LME
       INL
       LMD
       LLI FORV           an older entry for this variable goes
       LAM
       CAL FSFND
       JTC E12A
       RST 1
       LLI FSP
       LMA
E12A   RST 1            push the entry
       LLI FSP
       LAM
       CPI FSBASE+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX+FORMAX
       JTZ E8ER
       ADI 12
       LMA
       SUI 12
       LEA
       LLI FORV
       LBM
       INL
       LCM
       INL
       LDM
       LHI SPG
       LLE
       LMB
       INL
       LMC
       INL
       LMD
       LAE
       ADI 4
       LLA
       LDI WPG
       LEI LIMT
       RST 3
       LDI WPG
       LEI STPV
       JMP FMOVE
*** FORTST: Z := the loop is over: the variable is beyond the limit
* in the direction of the step.  The variable is FORV, the limit at
* LIMT, the step at STPV.
FORTST RST 1
       LLI FORV
       LAM
       ADI 3
       LEA
       LDI SYMPG
       LLI LIMT
       CAL FCMPS
       LBA
       RST 1
       LLI STPV
       CAL FTEST
       LAB
       JTS FTS1
       CPI 1
       RET
FTS1   CPI 377B
       RET
*** FSFND: find the FOR-loop stack entry of variable A, from the top.
* Found: carry clear, A := the entry's offset.  Not found: carry set.
FSFND  LBA
       RST 1
       LLI FSP
       LAM
FSF1   CPI FSBASE
       JTZ FSF2
       SUI 12
       LLA
       LHI SPG
       LAM
       CPB
       LAL
       RTZ
       JMP FSF1
FSF2   LAI 1
       RAR
       RET
*** SETNX: the run continues at H:L.
SETNX  LDH
       LEL
       RST 1
       LLI NXTL
       LME
       INL
       LMD
       LLI JMPF
       LMI 1
       RET
*
*** e13 (NEXT's variable).  PARSE: it must close the innermost FOR;
* UNPARSE: reopen it; EXECUTE: step, test, and loop or fall through.
E13    RST 1
       LLI SEM
       LBM
       LLI MODE
       LAM
       CPI 4
       JTZ E8P
       CPI 2
       JTZ E13P
       LAB
       CAL FSFND
       JTC E13ER
       ADI 12             the loops inside it are left
       RST 1
       LLI FSP
       LMA
       SUI 12
       LLA                copy the entry to FORV, FORP, LIMT, STPV
       LHI SPG
       LBM
       INL
       LCM
       INL
       LDM
       RST 1
       LLI FORV
       LMB
       INL
       LMC
       INL
       LMD
       LLI FSP
       LAM
       SUI 8
       LEA
       LDI SPG
       LLI LIMT
       RST 3
       RST 1
       LLI FSP
       LAM
       SUI 4
       LEA
       LDI SPG
       LLI STPV
       RST 3
       RST 1            the variable plus the step
       LLI FORV
       LAM
       CAL VADR
       CAL FLOAD
       RST 1
       LLI STPV
       CAL FADD
       RST 1
       LLI FORV
       LAM
       CAL VADR
       CAL FSTOR
       CAL FORTST
       JTZ FSPOP          over: the entry goes, the run falls through
       RST 1            again: back to the line after the FOR
       LLI FORP
       LEM
       INL
       LDM
       LLI JTGL
       LME
       INL
       LMD
       INL
       LMI 1
       RET
E13P   LLI FSP
       LAM
       CPI FSBASE
       JTZ E13ER
       SUI 12
       LLA
       LHI SPG
       LAM
       CPB
       JFZ E13ER
       RST 1
       JMP FSPOP
E13ER  LAI ERRNXT
       JMP ERROR
*
*** e14 (REM): the rest of the line is passed by.
E14    RST 7
E14A   LAM
       CPI TEOL
       JTZ E14B
       CPI MBOT
       JFC E14C
       INL
       JFZ E14A
       INH
       JMP E14A
E14B   INL
       JFZ E14C
       INH
E14C   RST 4
       RST 1
       LLI SYMB
       LMI CPUN
       INL
       LMI TEOL
       RET
*** e16 (end of GOSUB): the return line to the address stack, then the
* transfer (p. 11: the address stack serves GOTO and GOSUB).
E16    RST 7
       LDH
       LEL
       RST 1
       LLI ASP
       LAM
       CPI ADTOP
       JTZ E16ER
       CAL APUSH
       JMP E5J
E16ER  LAI ERRGOS
       JMP ERROR
*** e17 (RETURN): the transfer to the line after the last GOSUB.
E17    RST 1
       LLI ASP
       LAM
       CPI ADBASE
       JTZ E17ER
       CAL APOP
       RST 1
       LLI JTGL
       LME
       INL
       LMD
       INL
       LMI 1
       RET
E17ER  LAI ERRRET
       JMP ERROR
*
*** e18 (an array's left parenthesis): it must be dimensioned (p. 12).
* Its entry and a subscript count go to the address stack, and in
* EXECUTE mode a marker to the operator stack.
E18    RST 1
       LLI SEM
       LAM
       LDA
       LEI 0
       LLA
       LHI SYMPG
       LAM
       NDI 10B
       JTZ E18ER
       CAL ISEXE
       JFZ APUSH
       LAD                EXECUTE: it must have its storage
       ADI 3
       LLA
       LHI SYMPG
       LAM
       INL
       ORM
       JTZ E18ER
       CAL APUSH
       LBI TAMK
       LCI 0
       JMP OPUSH
E18ER  LAI ERRNDA
       JMP ERROR
*** e19 (a comma between subscripts).
E19    CAL ISEXE
       JFZ E19C
E19B   CAL EVTOP
       JTZ E19C
       SHL E19B
       JMP APLJ
E19C   RST 1
       LLI ASP
       LAM
       SUI 2
       LLA
       LHI SPG
       LAM
       ADI 1
       LMA
       CPI 3
       JFZ SC5
       LAI ERRSUB
       JMP ERROR
*** e20 (the array's right parenthesis): the element's address to the
* address stack.  All arrays have three dimensions inside, the missing
* subscripts being zero (p. 19).  Elements are stored with the last
* subscript running fastest.
E20    CAL ISEXE
       JFZ E20X
E20Y   CAL EVTOP
       JTZ E20X
       SHL E20Y
       JMP APLJ
E20X   CAL APOP           E := subscripts - 1, D := the entry
       CAL ISEXE
       JFZ SC5
       CAL OPOP           the marker
       RST 1
       LLI LCNT
       LME
       LAE
       ADI 1
       LLI SUBC
       LMA
       LLI LCNT
       LLI FNDS
       LMD
       LLI SUBV
       XRA
       LMA
       INL
       LMA
       INL
       LMA
E20A   RST 1            the subscripts, last first
       LLI LCNT
       LAM
       ADI SUBV
       LLA
       CAL GETSUB
       RST 1
       LLI LCNT
       LAM
       SUI 1
       LMA
       JFS E20A
       LCI 0              check them against the bounds
E20B   RST 1
       LAC
       ADI SUBV
       LLA
       LBM
       LLI FNDS
       LAM
       ADI 5
       ADC
       LLA
       LHI SYMPG
       LAM
       CPB
       JTC SUBER
       INC
       LAC
       CPI 3
       JFZ E20B
       RST 1            offset := ((i1*(u2+1) + i2)*(u3+1) + i3)*4
       LLI SUBV
       LEM
       LDI 0
       LLI FNDS
       LAM
       ADI 6
       LLA
       LHI SYMPG
       LAM
       CAL MULU
       RST 1
       LLI SUBV+1
       LAM
       ADC
       LEA
       LAB
       ACI 0
       LDA
       LLI FNDS
       LAM
       ADI 7
       LLA
       LHI SYMPG
       LAM
       CAL MULU
       RST 1
       LLI SUBV+2
       LAM
       ADC
       LCA
       LAB
       ACI 0
       LBA
       LAC                times 4
       ADA
       LCA
       LAB
       ACA
       LBA
       LAC
       ADA
       LCA
       LAB
       ACA
       LBA
       LLI FNDS           plus the array's storage
       LAM
       ADI 3
       LLA
       LHI SYMPG
       LAM
       ADC
       LEA
       INL
       LAM
       ACB
       LDA
       CAL APUSH
       JMP SC5
SUBER  LAI ERRSUB
       JMP ERROR
* GETSUB: pop a value, FIX it, and store it at H:L as a byte 0-255.
GETSUB LDH
       LEL
       RST 1
       LLI TMP5
       LME
       INL
       LMD
       CAL EPOP
       CAL FLOAD
       RST 1
       LLI FIXT
       CAL FIX
       CAL FIXT2
       LAD
       NDA
       JFZ SUBER
       RST 1
       LLI TMP5
       LAM
       INL
       LHM
       LLA
       LME
       RET
*** MULU: B:C := D:E * (A + 1); H is not zero on overflow.
MULU   LLA
       LHI 0
       LBD
       LCE
MU1    LAL
       NDA
       RTZ
       LAC
       ADE
       LCA
       LAB
       ACD
       LBA
       JFC MU2
       LHI 1
MU2    DCL
       JMP MU1
*
*** e21 (INPUT, a scalar): read its value.
E21    CAL SEMV
       RST 1
       LLI TGTL
       LME
       INL
       LMD
       LLI SUBN
       LMI 0
       LLI SEM
       LAM
       JMP INVAL
*** e22 (INPUT, an array element): read its value.
E22    CAL APOP
       RST 1
       LLI TGTL
       LME
       INL
       LMD
       LLI SUBN
       LMI 1
       LLI FNDS
       LAM
       JMP INVAL
*** e23 (PRINT): a new print list.
E23    RST 1
       LLI PRCNT
       LMI 0
       LLI PRFL
       LMI 1
       RET
*** e24 (a quoted string): PARSE passes it by; EXECUTE prints it.
E24    CAL ISEXE
       CTZ OSEP
       RST 7
E24A   LAM
       CPI CQUOT
       JTZ E24B
       CPI TEOL
       JTZ E24ER
       CPI MBOT
       JFC E24ER
       INL
       JFZ E24D
       INH
E24D   LBA
       RST 4
       CAL ISEXE
       LAB
       CTZ OUTCH
       RST 7
       JMP E24A
E24B   INL
       JFZ E24C
       INH
E24C   JMP STLP
E24ER  LAI 6
       JMP ERROR
*** e25 (a formula in a print list): print its value.
E25    CAL EVTOP
       JTZ E25A
       SHL E25
       JMP APLJ
E25A   CAL OSEP
       CAL EPOP
       CAL FLOAD
       CAL NOUT
       LAI 32             the package's space after a number
       RST 5
       JMP SC5
*** e26 (DIM's array).  UNPARSE: no longer defined (p. 13).  PARSE and
* EXECUTE: it must not be defined yet; defined now, with a bound count
* on the address stack.
E26    RST 1
       LLI SEM
       LAM
       LDA
       LEI 0
       LLA
       LHI SYMPG
       LAM
       LBA
       RST 1
       LLI MODE
       LAM
       LHI SYMPG
       LLD
       CPI 4
       JTZ E26U
       LAB
       NDI 10B
       JFZ E26ER
       LAB
       ORI 10B
       LMA
       JMP APUSH
E26U   LAB
       NDI 367B
       LMA
       RET
E26ER  LAI ERRDIM
       JMP ERROR
*** e27 (a comma between bounds).
E27    JMP E19
*** e28 (DIM's right parenthesis): in EXECUTE mode the bounds are
* stored and the array's storage taken from the heap, zeroed.
E28    CAL ISEXE
       JFZ E28X
E28Y   CAL EVTOP
       JTZ E28X
       SHL E28Y
       JMP APLJ
E28X   CAL APOP
       CAL ISEXE
       JFZ SC5
       RST 1
       LLI LCNT
       LME
       LLI FNDS
       LMD
       LAD
       ADI 5
       LLA
       LHI SYMPG
       XRA
       LMA
       INL
       LMA
       INL
       LMA
E28A   RST 1            the bounds, last first, to the entry
       LLI LCNT
       LAM
       ADI 5
       LLI FNDS
       ADM
       LLA
       LHI SYMPG
       CAL GETSUB
       RST 1
       LLI LCNT
       LAM
       SUI 1
       LMA
       JFS E28A
       LLI FNDS           size := (u1+1)*(u2+1)*(u3+1)*4
       LAM
       ADI 5
       LLA
       LHI SYMPG
       LEM
       LDI 0
       INE
       JFZ E28B
       IND
E28B   INL
       LAM
       LHI 0
       CAL MULU
       LAH
       NDA
       JFZ MEMER
       LDB
       LEC
       RST 1
       LLI FNDS
       LAM
       ADI 7
       LLA
       LHI SYMPG
       LAM
       CAL MULU
       LAH
       NDA
       JFZ MEMER
       LAC
       ADA
       LCA
       LAB
       ACA
       LBA
       JTC MEMER
       LAC
       ADA
       LCA
       LAB
       ACA
       LBA
       JTC MEMER
       RST 1            the storage: below the arrays so far,
       LLI HEAPL          above the end of the text
       LAM
       SUC
       LEA
       INL
       LAM
       SBB
       LDA
       JTC MEMER
       LLI EOML
       LAM
       SUE
       INL
       LAM
       SBD
       JFC MEMER
       LLI HEAPL          B:C := the old bottom, the end of the zeroing
       LCM
       INL
       LBM
       LLI HEAPL
       LME
       INL
       LMD
       LLI FNDS
       LAM
       ADI 3
       LLA
       LHI SYMPG
       LME
       INL
       LMD
       LHD
       LLE
E28C   LAL                every element zero (FSZERO)
       CPC
       JFZ E28D
       LAH
       CPB
       JTZ SC5
E28D   CAL FSZERO
       LAL
       NDA
       JFZ E28C
       INH
       JMP E28C
MEMER  LAI ERRMEM
       JMP ERROR
*** e29 (DEF's FN letter).  UNPARSE: no longer defined; PARSE and
* EXECUTE: it must not be defined yet; defined now.
E29    RST 1
       LLI SEM
       LAM
       LLI FNDS
       LMA
       LDA
       LLI MODE
       LCM
       LLD
       LHI SYMPG
       LBM
       LAC
       CPI 4
       JTZ E26U
       LAB
       NDI 10B
       JFZ E29ER
       LAB
       ORI 10B
       LMA
       RET
E29ER  LAI ERRFDF
       JMP ERROR
*** e30 (the dummy parameter): its displacement to the function's
* entry (p. 19).
E30    RST 1
       LLI SEM
       LBM
       LLI FNDS
       LAM
       ADI 5
       LLA
       LHI SYMPG
       LMB
       RET
*** e31 (DEF's =): the formula's address to the function's entry, high
* byte first (p. 19).  In EXECUTE mode the formula is only parsed.
E31    RST 7
       LDH
       LEL
       RST 1
       LLI FNDS
       LAM
       ADI 3
       LLA
       LHI SYMPG
       LMD
       INL
       LME
       CAL ISEXE
       RFZ
       LMI 2
       LLI MODEF
       LMI 1
       RET
*** e32 (a scalar in a formula): its value to the expression stack.
E32    CAL SEMV
       JMP EPUSH
*** e33 (an array element in a formula): its value.
E33    CAL ISEXE
       RFZ
       CAL APOP
       JMP EPUSH
*** e34 (a left parenthesis): a marker.
E34    LBI CLPAR
       LCI 0
       JMP OPUSH
*** e35 (unary + - NOT): minus and NOT to the operator stack.
E35    RST 1
       LLI SEM
       LAM
       CPI 43
       RTZ
       LBI TNOT
       LCI 12
       CPI TNOT
       JTZ OPUSH
       LBI TNEG
       LCI 9
       JMP OPUSH
*** e36 (a number): its value.
E36    LDI WPG
       LEI LEXV
       JMP EPUSH
*** e37 (a built-in function): a marker that names it.
E37    RST 1
       LLI SEM
       LBM
       LCI 0
       JMP OPUSH
*** e38 (FN): it must be defined.  EXECUTE: its entry to the address
* stack and a marker to the operator stack.
E38    RST 1
       LLI SEM
       LAM
       LDA
       LEI 0
       LLA
       LHI SYMPG
       LAM
       NDI 10B
       JTZ E38ER
       CAL ISEXE
       RFZ
       CAL APUSH
       LBI TFNMK
       LCI 0
       JMP OPUSH
E38ER  LAI ERRFND
       JMP ERROR
*** e39 (after a built-in function's argument): apply it.
E39    CAL EVTOP
       JTZ E39A
       SHL E39
       JMP APLJ
E39A   CAL OTOP
       RST 1
       LLI FLGS
       LMB
       CAL OPOP
       CAL ETOP
       CAL FLOAD
       RST 1            the package's function (FTRANS); E39 runs
       LLI FLGS           at the top level, as the package needs all
       LAM                seven call levels
       CPI TSIN
       JTZ E39S
       CPI TCOS
       JTZ E39C
       CPI TATN
       JTZ E39T
       CPI TEXP
       JTZ E39E
       CPI TLOG
       JTZ E39L
       CAL SQRT
       JMP E39Z
E39S   CAL SIN
       JMP E39Z
E39C   CAL COS
       JMP E39Z
E39E   CAL EXP
       JMP E39Z
E39L   CAL LOG
       JMP E39Z
E39T   CAL ETOP           ATN x: the angle of the point (1, x), ATAN2
       LDH                with x in FAC and y at H:L
       LEL
       RST 1
       LLI VTMP
       RST 3
       RST 1
       LLI FONE
       CAL FLOAD
       RST 1
       LLI VTMP
       CAL ATAN2
E39Z   CAL ETOP
       CAL FSTOR
       JMP SC5
*** e40 (FCN1): enter a user function.  The function stack (p. 11)
* keeps the function, the return address and the dummy parameter's
* old value; the argument becomes the parameter's value.
E40    CAL EVTOP
       JTZ E40A
       SHL E40
       JMP APLJ
E40A   CAL OPOP
       CAL APOP
       RST 1
       LLI USP
       LAM
       CPI FNTOP
       JTZ E40ER
       ADI 8
       LMA
       SUI 8
       LLA
       LHI SPG
       LMD                the function's entry
       INL
       LBL
       RST 7           the return address
       LDH
       LEL
       LHI SPG
       LLB
       LME
       INL
       LMD
       INL
       INL
       LCL
       RST 1
       LLI USP
       LAM
       SUI 8
       LLA
       LHI SPG
       LAM
       ADI 5
       LLA
       LHI SYMPG
       LAM                the parameter's entry
       RST 1
       LLI FLGS
       LMA
       ADI 3
       LEA
       LDI SYMPG
       LHI SPG
       LLC
       RST 3          its old value saved
       CAL EPOP
       LDH
       LEL
       RST 1
       LLI FLGS
       LAM
       CAL VADR
       RST 3          the argument becomes its value
       LBI TFNMK
       LCI 0
       CAL OPUSH
       JMP SC5
E40ER  LAI ERRFNN
       JMP ERROR
*** UFORM (special case 1): LPTR := the formula of the function on
* top of the function stack.
UFORM  RST 1
       LLI USP
       LAM
       SUI 8
       LLA
       LHI SPG
       LAM
       ADI 3
       LLA
       LHI SYMPG
       LDM
       INL
       LEM
       LHD
       LLE
       RST 4
       RST 1
       LLI TOKV
       LMI 0
       RET
*** e41 (FCN2): back from a user function: the parameter's old value
* and the return address come back; the result stays on the stack.
E41    CAL EVTOP
       JTZ E41A
       SHL E41
       JMP APLJ
E41A   CAL OPOP
       RST 1
       LLI USP
       LAM
       SUI 8
       LMA
       LLI FLGS
       LMA
       ADI 4
       LEA
       LDI SPG
       SUI 4
       LLA
       LHI SPG
       LAM
       ADI 5
       LLA
       LHI SYMPG
       LAM
       CAL VADR
       RST 3
       RST 1
       LLI FLGS
       LAM
       ADI 1
       LLA
       LHI SPG
       LAM
       INL
       LHM
       LLA
       RST 4
       RST 1
       LLI TOKV
       LMI 0
       JMP SC5
*** e42 (an operator after an operand): apply the stacked operators
* whose F is not below the new one's G, then stack it (p. 11).  A right
* parenthesis instead takes its left parenthesis off.
E42    CAL OTOP
       JTZ E42P
       LAC
       NDA
       JTZ E42M
       RST 1
       LLI TOKG
       LAC
       CPM
       JTC E42P
       CAL OPOP
       LAB
       SHL E42
       JMP APLJ
E42M   RST 1
       LLI SYMB
       LAM
       CPI CRP
       JFZ E42P
       CAL OPOP
       JMP SC5
E42P   RST 1
       LLI SYMB
       LAM
       CPI CRP
       JTZ SC5
       LLI SEM
       LBM
       LLI TOKF
       LCM
       CAL OPUSH
       JMP SC5
*** e43 (L4): nothing more; the element's address is stacked.
E43    RET
*** e44 (STEND): the end of a statement.  A PRINT statement ends its
* line on the data page; the run goes on at the next line unless a
* transfer was made.
E44    RST 1
       LLI MODEF
       LAM
       NDA
       JTZ E44A
       LMI 0
       LLI MODE
       LMI 1
E44A   LLI MODE
       LAM
       CPI 1
       RFZ
       LLI PRFL
       LAM
       NDA
       JTZ E44B
       LMI 0
       LAI TEOL
       RST 5
E44B   RST 1
       LLI JMPF
       LAM
       NDA
       RFZ
       RST 7           no transfer: the next line
       LDH
       LEL
       RST 1
       LLI NXTL
       LME
       INL
       LMD
       RET
