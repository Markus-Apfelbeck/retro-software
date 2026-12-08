* The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON), Intel 8008 port: continued.
* Original work © Datapoint Corporation, 1971–72; included as a reconstruction component
* (not MIT; see NOTICE and the header of 50-FPAK-A.ASM).
       ORG    4400B      0900 hex
* ------------------------------------------------------------------------------------------------
* VFADD: Vector: ADD
* FAC := FAC + (H:L) (stored operand, rounded result).
* Goes to: FADD
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
VFADD  JMP    FADD       ADD
* ------------------------------------------------------------------------------------------------
* VFSUB: Vector: SUBTRACT
* FAC := FAC - (H:L).
* Reached from: ATAN2
* Goes to: FSUB
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
VFSUB  JMP    FSUB       SUBTRACT
* ------------------------------------------------------------------------------------------------
* VFMUL: Vector: MULTIPLY
* FAC := FAC * (H:L).
* Goes to: FMUL
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
VFMUL  JMP    FMUL       MULTIPLY
* ------------------------------------------------------------------------------------------------
* VFDIV: Vector: DIVIDE
* FAC := FAC / (H:L).
* Goes to: FDIV
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
VFDIV  JMP    FDIV       DIVIDE
* ------------------------------------------------------------------------------------------------
* VFLOD: Vector: LOAD
* FAC := (H:L) as a stored value.
* Reached from: ATAN2, EXP
* Goes to: FLOAD
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
VFLOD  JMP    FLOAD      LOAD
* ------------------------------------------------------------------------------------------------
* VFSTO: Vector: STORE
* (H:L) := FAC, 4 bytes.
* Goes to: FSTO4
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
VFSTO  JMP    FSTO4      STORE, 4 bytes
* ------------------------------------------------------------------------------------------------
* VBASC: Vector slot used by BASCAL
* Leads into BASCAL application code (06037 octal), which is outside the package and not part of this
* listing. The slot is where the catalogue's COMPARE would be expected.
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VBASC  DEF    104B,37B,14B
* ------------------------------------------------------------------------------------------------
* VFNEG: Vector: NEGATE
* FAC := -FAC.
* Goes to: FNEG
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
VFNEG  JMP    FNEG       NEGATE
* ------------------------------------------------------------------------------------------------
* VFABS: Vector: ABSOLUTE VALUE
* FAC := |FAC|.
* Goes to: FABS
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
VFABS  JMP    FABS       ABSOLUTE VALUE
* ------------------------------------------------------------------------------------------------
* VFIX: Vector: FIX
* (H:L) := FAC as a 16-bit integer, high byte first, floor; wraps.
* Reached from: EXP
* Goes to: FIX
* Call depth below this entry (static): 3
* ------------------------------------------------------------------------------------------------
VFIX   JMP    FIX        FIX
* ------------------------------------------------------------------------------------------------
* VFLOT: Vector: FLOAT
* FAC := the 16-bit integer at (H:L), high byte first.
* Reached from: LOG
* Goes to: FLOAT
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
VFLOT  JMP    FLOAT      FLOAT
* ------------------------------------------------------------------------------------------------
* VFOUT: Vector: FP to ASCII
* Writes FAC as text at (H:L), one space after it.
* Goes to: FOUT
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
VFOUT  JMP    FOUT       FP to ASCII
* ------------------------------------------------------------------------------------------------
* VFIN: Vector: ASCII to FP
* Reads text at (H:L) into FAC; H:L ends on the terminating character.
* Goes to: FIN
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
VFIN   JMP    FIN        ASCII to FP
* ------------------------------------------------------------------------------------------------
* VSOVF: Vector: set the overflow branch
* D:E = handler address (slot XOVF).
* Goes to: SOVF
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VSOVF  JMP    SOVF       Set the overflow slot
* ------------------------------------------------------------------------------------------------
* VSUNF: Vector: set the underflow branch
* D:E = handler address (slot XUNF).
* Goes to: SUNF
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VSUNF  JMP    SUNF       Set the underflow slot
* ------------------------------------------------------------------------------------------------
* VSDV0: Vector: set the divide-by-zero branch
* D:E = handler address (slot XDIV0).
* Goes to: SDV0
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VSDV0  JMP    SDV0       Set the divide-by-zero slot
* ------------------------------------------------------------------------------------------------
* VSSYN: Vector: set the input syntax branch
* D:E = handler address (the jump in FCSYN).
* Goes to: SSYN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VSSYN  JMP    SSYN       Set the syntax slot
* ------------------------------------------------------------------------------------------------
* VSTOL: Vector: set the compare tolerance
* A = tolerance; stored with its negative. No routine of this copy reads it.
* Goes to: STOL
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VSTOL  JMP    STOL       Set the compare tolerance
       ORG    4470B      0938 hex
* FCON input parser table. Each entry is 5 bytes: the lowest and highest character of a range, the action
* routine (an address, low byte first), and the next state as an offset from 04400 (0900 hex). A state is
* a run of entries ending with the catch-all range 0..0177.
PSTART DEF    40B,40B
       DAD    FCNOP      space -> FCNOP, then state PSTART
       DEF    PSTART-4400B next state
       DEF    '+','+'
       DAD    FCNOP      + -> FCNOP, then state PSIGN
       DEF    PSIGN-4400B next state
       DEF    '-','-'
       DAD    FCNEG      - -> FCNEG, then state PSIGN
       DEF    PSIGN-4400B next state
PSIGN  DEF    '0','9'
       DAD    FCDIG      0..9 -> FCDIG, then state PINT
       DEF    PINT-4400B next state
       DEF    '.','.'
       DAD    FCNOP      . -> FCNOP, then state PPOINT
       DEF    PPOINT-4400B next state
       DEF    0B,177B
       DAD    FCSYN      any other character -> FCSYN (the number ends here)
       DEF    0          no next state
PINT   DEF    '0','9'
       DAD    FCDIG      0..9 -> FCDIG, then state PINT
       DEF    PINT-4400B next state
       DEF    '.','.'
       DAD    FCNOP      . -> FCNOP, then state PFRAC
       DEF    PFRAC-4400B next state
       DEF    'E','E'
       DAD    FCNOP      E -> FCNOP, then state PEXP
       DEF    PEXP-4400B next state
       DEF    0B,177B
       DAD    FCEND      any other character -> FCEND (the number ends here)
       DEF    0          no next state
PPOINT DEF    '0','9'
       DAD    FCFRD      0..9 -> FCFRD, then state PFRAC
       DEF    PFRAC-4400B next state
       DEF    0B,177B
       DAD    FCSYN      any other character -> FCSYN (the number ends here)
       DEF    0          no next state
PFRAC  DEF    '0','9'
       DAD    FCFRD      0..9 -> FCFRD, then state PFRAC
       DEF    PFRAC-4400B next state
       DEF    'E','E'
       DAD    FCNOP      E -> FCNOP, then state PEXP
       DEF    PEXP-4400B next state
       DEF    0B,177B
       DAD    FCEND      any other character -> FCEND (the number ends here)
       DEF    0          no next state
PEXP   DEF    '+','+'
       DAD    FCNOP      + -> FCNOP, then state PESIGN
       DEF    PESIGN-4400B next state
       DEF    '-','-'
       DAD    FCENG      - -> FCENG, then state PESIGN
       DEF    PESIGN-4400B next state
PESIGN DEF    '0','9'
       DAD    FCEDG      0..9 -> FCEDG, then state PEDIG
       DEF    PEDIG-4400B next state
       DEF    0B,177B
       DAD    FCSYN      any other character -> FCSYN (the number ends here)
       DEF    0          no next state
PEDIG  DEF    '0','9'
       DAD    FCEDG      0..9 -> FCEDG, then state PEDIG
       DEF    PEDIG-4400B next state
       DEF    0B,177B
       DAD    FCEND      any other character -> FCEND (the number ends here)
       DEF    0          no next state
* ------------------------------------------------------------------------------------------------
* SDV0: Set the divide-by-zero slot
* HL := address field of XDIV0, then SETSL2.
* Reached from: VSDV0
* Goes to: SETSL2
* Workspace: XDIV0+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SDV0   LLI    70B        HL XDIV0+1
       LHI    27B
       JMP    SETSL2     Store D:E as a jump address
* ------------------------------------------------------------------------------------------------
* SOVF: Set the overflow slot
* HL := address field of XOVF, then SETSL2.
* Reached from: VSOVF
* Goes to: SETSL2
* Workspace: XOVF+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SOVF   LLI    73B        HL XOVF+1
       LHI    27B
       JMP    SETSL2     Store D:E as a jump address
* ------------------------------------------------------------------------------------------------
* SUNF: Set the underflow slot
* HL := address field of XUNF, falls into SETSL2.
* Reached from: VSUNF
* Workspace: XUNF+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SUNF   LLI    76B        HL XUNF+1
       LHI    27B
* ------------------------------------------------------------------------------------------------
* SETSL2: Store D:E as a jump address
* As SETSLT, for the FPAK slots.
* Reached from: SDV0, SOVF
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETSL2 LME
       LAL
       ADI    1B
       LLA
       LMD
       RET
* ------------------------------------------------------------------------------------------------
* STOL: Set the compare tolerance
* TOL := A; NTOL := -(A+1).
* Reached from: VSTOL
* Workspace: TOL
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
STOL   LLI    37B        HL TOL: compare tolerance
       LHI    27B
       LMA
       ADI    1B
       XRI    377B
       ADI    1B
       LLI    43B        -> NTOL
       LMA
       RET
* ------------------------------------------------------------------------------------------------
* FSTO4: STORE, 4 bytes
* Copies FAC exponent and the 3 high mantissa bytes to (H:L).
* Reached from: VFSTO
* Goes to: NXTSW, XCHG
* Workspace: FAC
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
FSTO4  LCI    4B
       LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       CAL    XCHG       Exchange HL and DE
L09D2  LBM
       CAL    NXTSW      Advance and swap
       LMB
       CAL    NXTSW      Advance and swap
       LAC
       SUI    1B
       LCA
       JFZ    L09D2
       RET
* ------------------------------------------------------------------------------------------------
* FABS: ABSOLUTE VALUE
* Calls FNEG when the mantissa is negative.
* Reached from: VFABS
* Goes to: FNEG
* Workspace: FACM
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
FABS   LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       CTS    FNEG       NEGATE
       RET
* ------------------------------------------------------------------------------------------------
* ADDX: ADD in the current mode
* Extended-mode entry used by FTRANS: the precision flag is left as it is.
* Reached from: ATAN2, COS, EXP, EXPHN, HERON, HORNR, LOG, SINCOS
* Goes to: FADD, SAVOP
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
ADDX   CAL    SAVOP      Save the operand address
       XRA
       JMP    L0A02
* ------------------------------------------------------------------------------------------------
* SUBX: SUBTRACT in the current mode
* Extended-mode entry used by FTRANS.
* Reached from: ATAN2, LOG
* Goes to: FSUB, SAVOP
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
SUBX   CAL    SAVOP      Save the operand address
       JMP    L0A13
* ------------------------------------------------------------------------------------------------
* FADD: ADD
* Stored mode (XMODE := 0), subtract flag 0, then ADDSUB.
* Reached from: ADDX, VFADD
* Goes to: ADDSUB, SAVOP
* Workspace: SUBFL, XMODE
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
FADD   CAL    SAVOP      Save the operand address
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       XRA
       LMA
L0A02  LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LMA
       JMP    ADDSUB     Common add/subtract
* ------------------------------------------------------------------------------------------------
* FSUB: SUBTRACT
* Stored mode, subtract flag 1, then ADDSUB.
* Reached from: SUBX, VFSUB
* Goes to: SAVOP
* Workspace: SUBFL, XMODE
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
FSUB   CAL    SAVOP      Save the operand address
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       XRA
       LMA
L0A13  LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAI    1B
       LMA
* ------------------------------------------------------------------------------------------------
* ADDSUB: Common add/subtract
* Saves FAC to R3, loads the operand to FAC (cut to 4 bytes in stored mode), negates it for SUB (NEGX,
* normalising). The operand with the smaller exponent is shifted right by the difference (by bytes,
* then bits, through the SHR dispatch); a difference of 26 or more skips the addition. The mantissas
* are added over 4 bytes, the sum normalised (NORM) and, in stored mode, rounded (RND24).
* Reached from: FADD
* Goes to: EDIFF, F2R1, F2R2, F2R3, GETOP, LDOP, MADD, MOV5, NEGX, NORM, R12F, R32R1, R32R2, SHRSET
* Workspace: FAC, R1, R3, SUBFL, CARIN
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
ADDSUB CAL    F2R3       FAC to R3
       CAL    GETOP      Fetch the operand address
       CAL    LDOP       Load the operand into FAC
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAM
       ORA
       JTZ    L0A2F
       CAL    NEGX       Negate FAC, normalising
* ADD/SUB: compare the exponents; the operand with the smaller one is moved to the shift position.
L0A2F  LLI    22B        HL R3: register R3: exponent
       LHI    27B
       CAL    EDIFF      Exponent difference
       JTS    L0A42
       CAL    F2R1       FAC to R1
       CAL    R32R2      R3 to R2
       JMP    L0A48
L0A42  CAL    R32R1      R3 to R1
       CAL    F2R2       FAC to R2
* ADD/SUB: d := exponent difference. d < 0 or d >= 26 (032 octal): the smaller operand is ignored entirely.
L0A48  LLI    10B        HL R1: register R1: exponent
       LHI    27B
       LAM
       LLI    15B        -> R2
       SUM
       JTS    L0A7E
       CPI    32B
       JFS    L0A7E
* ADD/SUB: shift the smaller mantissa right by d (whole bytes, then bits, floor) and add over 4 bytes.
       LLI    27B        -> SUBFL
       LMA
       LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       LLI    15B        -> R2
       CAL    MOV5       Copy 5 bytes
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LBM
       LAI    4B
       LLI    47B        -> NBYT
       LMA
       CAL    SHRSET     Shift FAC right by B bits
       CAL    F2R2       FAC to R2
       LLI    46B        HL CARIN: MADD: carry in
       LHI    27B
       LAI    1B
       LMA
       CAL    MADD       Multi-byte mantissa add
L0A7E  CAL    R12F       R1 to FAC
       CAL    NORM       Normalise and round
       RET
* ------------------------------------------------------------------------------------------------
* MULX: MULTIPLY in the current mode
* Extended-mode entry used by FTRANS.
* Reached from: ATAN2, EXP, EXPHN, HORNR, LOG, SINCOS
* Goes to: MULCOM, SAVOP
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
MULX   CAL    SAVOP      Save the operand address
       JMP    MULCOM     Common multiply
* ------------------------------------------------------------------------------------------------
* FMUL: MULTIPLY
* Stored mode, then MULCOM.
* Reached from: VFMUL
* Goes to: SAVOP
* Workspace: XMODE
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
FMUL   CAL    SAVOP      Save the operand address
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       XRA
       LMA
* ------------------------------------------------------------------------------------------------
* MULCOM: Common multiply
* Zero operands give zero. A negative multiplier negates both factors (NEGX, normalising). The
* exponents add (EXPAD, with overflow branch). MANTML forms the product by shift-and-add; NORM and
* RND24 finish.
* Reached from: MULX
* Goes to: CLRER, EXPAD, F2R2, F2R3, GETOP, INCHL, ISZRO, LDOP, MANTML, MOV5, NEGX, NORM, R32R2
* Workspace: FACM, R2, R3
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
* MUL: a zero factor gives zero. A negative multiplier: negate both factors (NEGX normalises them).
MULCOM CAL    ISZRO      Test the FAC mantissa for zero
       RTZ
       CAL    GETOP      Fetch the operand address
       CAL    INCHL      HL := HL + 1
       LAM
       ORA
       JFS    L0AA6
       CAL    NEGX       Negate FAC, normalising
L0AA6  CAL    F2R2       FAC to R2
       CAL    GETOP      Fetch the operand address
       CAL    LDOP       Load the operand into FAC
       CAL    ISZRO      Test the FAC mantissa for zero
       RTZ
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       JFS    L0ACD
       LEI    22B        DE R3: register R3: exponent
       LDI    27B
       LLI    15B        HL R2: register R2: exponent
       LHI    27B
       CAL    MOV5       Copy 5 bytes
       CAL    NEGX       Negate FAC, normalising
       CAL    R32R2      R3 to R2
* MUL: exponent := sum of the exponents (+1 for the doubling), then the mantissa product MANTML.
L0ACD  CAL    CLRER      Clear the error flags
       LLI    15B        HL R2: register R2: exponent
       LHI    27B
       LAM
       CAL    EXPAD      Add A to the FAC exponent
       LAI    1B
       CAL    EXPAD      Add A to the FAC exponent
       CAL    F2R3       FAC to R3
       CAL    MANTML     Mantissa product
       LLI    22B        HL R3: register R3: exponent
       LHI    27B
       LAM
       LLI    3B         -> FAC
       LMA
       CAL    NORM       Normalise and round
       RET
* ------------------------------------------------------------------------------------------------
* DIVX: DIVIDE in the current mode
* Extended-mode entry used by FTRANS.
* Reached from: ATAN2, HERON, LOG
* Goes to: DIVCOM, SAVOP
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
DIVX   CAL    SAVOP      Save the operand address
       JMP    DIVCOM     Common divide
* ------------------------------------------------------------------------------------------------
* FDIV: DIVIDE
* Stored mode, then DIVCOM.
* Reached from: VFDIV
* Goes to: SAVOP
* Workspace: XMODE
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
FDIV   CAL    SAVOP      Save the operand address
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       XRA
       LMA
* ------------------------------------------------------------------------------------------------
* DIVCOM: Common divide
* 0/x = 0; x/0 takes XDIV0 (EDV0 := 1). The dividend is shifted right one bit over its 3 high mantissa
* bytes (its lowest stored bit is lost) and the quotient exponent raised by one. Restoring division:
* the divisor, negated when the signs agree, is added to the partial remainder; if the sum keeps the
* dividend's sign the quotient bit is 1 and the sum is kept, else the bit is 0 and the old remainder
* is kept; the remainder is shifted left. 4 quotient bytes of 8 bits; the add and shift work over 4,
* 3, 2, then 1 high bytes (NBYT), so low bytes drop out as the quotient grows. A negative quotient is
* negated (NEGX); NORM and RND24 finish.
* Reached from: DIVX
* Goes to: CLRFAC, DIVZ, F2R1, GETOP, INCHL, ISZRO, LDOP, SHR1
* Workspace: FAC, R1G, SGNB
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
* DIV: dividend zero: the result is zero, unless the divisor is zero too (DIVZ).
DIVCOM CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L0B1B
       CAL    GETOP      Fetch the operand address
       CAL    LDOP       Load the operand into FAC
       CAL    ISZRO      Test the FAC mantissa for zero
       JTZ    DIVZ       Divide by zero
       CAL    CLRFAC     Clear FAC
       LAI    200B
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LMA
       RET
* DIV: remember both sign bytes; shift the dividend right one bit over its 3 high mantissa bytes
* (NBYT = 3: the lowest stored bit is lost); the shifted dividend is the first partial remainder (R1).
L0B1B  CAL    GETOP      Fetch the operand address
       CAL    INCHL      HL := HL + 1
       LAM
       LLI    34B        HL SGNB: DIV/MUL: sign byte of the memory operand
       LHI    27B
       LMA
       LLI    4B         -> FACM
       LAM
       LLI    33B        -> SGNA
       LMA
       LAI    0B
       LLI    46B        -> CARIN
       LMA
       LAI    3B
       LLI    47B        -> NBYT
       LMA
       CAL    SHR1       Shift the FAC mantissa right one bit
       CAL    F2R1       FAC to R1
       LLI    14B        HL R1G: R1 guard byte
       LHI    27B
       XRA
       LMA
       CAL    GETOP      Fetch the operand address
       CAL    LDOP       Load the operand into FAC
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L0B59
* ------------------------------------------------------------------------------------------------
* DIVZ: Divide by zero
* EDV0 := 1, then the XDIV0 slot.
* Reached from: DIVCOM
* Goes to: CLRER, EXPAD, EXPSB, F2R1, F2R2, FCIX4, MADD, MOV5, NEGX, NORM, R12F, R32F, R32R1, SHL1
* Workspace: EDV0, FAC, FACM, R1, R2G, R3, SUBFL, QBYTE, BITCT, NBYT, OVFL
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
DIVZ   LAI    1B
       LLI    2B         HL EDV0: FPAK error flag: divide by zero
       LHI    27B
       LMA
       JMP    XDIV0
* DIV: equal signs: negate the divisor, so that adding it reduces the magnitude of the remainder.
L0B59  LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       LLI    11B        -> R1M
       XRM
       JTS    L0B73
       LLI    10B        -> R1
       LEI    22B        DE R3: register R3: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       CAL    NEGX       Negate FAC, normalising
       CAL    R32R1      R3 to R1
* DIV: quotient exponent := dividend exponent - divisor exponent + 1. Divisor to R2, NBYT := 4.
L0B73  CAL    CLRER      Clear the error flags
       LLI    10B        HL R1: register R1: exponent
       LHI    27B
       LBM
       LLI    3B         -> FAC
       LAM
       LMB
       CAL    EXPSB      Subtract A from the FAC exponent
       LAI    1B
       CAL    EXPAD      Add A to the FAC exponent
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       LLI    27B        -> SUBFL
       LMA
       CAL    F2R2       FAC to R2
       LLI    21B        HL R2G: R2 guard byte
       LHI    27B
       XRA
       LMA
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAI    4B
       LMA
* DIV: one quotient byte: QBYTE := 0, BITCT := 8.
L0B9F  LLI    30B        HL QBYTE: DIV: quotient byte being built; MUL: multiplier byte
       LHI    27B
       LBI    0B
       LMB
       LBI    10B
       LLI    31B        -> BITCT
       LMB
* DIV: one quotient bit: FAC := R1 + R2 (over NBYT bytes); QBYTE rotated left.
* If the sum has the dividend's sign the bit is 1 and the sum becomes the remainder; else the bit is 0.
L0BAB  CAL    MADD       Multi-byte mantissa add
       LLI    30B        HL QBYTE: DIV: quotient byte being built; MUL: multiplier byte
       LHI    27B
       LAM
       RLC
       LMA
       LLI    33B        -> SGNA
       LAM
       LLI    4B         -> FACM
       XRM
       JTS    L0BCF
       CAL    SHL1       Shift the FAC mantissa left one bit
       CAL    F2R1       FAC to R1
       LLI    30B        HL QBYTE: DIV: quotient byte being built; MUL: multiplier byte
       LHI    27B
       LAM
       ADI    1B
       LMA
       JMP    L0BD8
* DIV: bit 0: restore the old remainder. Either way the remainder is shifted left one bit (SHL1) into R1.
L0BCF  CAL    R12F       R1 to FAC
       CAL    SHL1       Shift the FAC mantissa left one bit
       CAL    F2R1       FAC to R1
L0BD8  LLI    31B        HL BITCT: DIV/MUL: bit counter
       LHI    27B
       LAM
       SUI    1B
       LMA
       JFZ    L0BAB
* DIV: store the quotient byte at R3M + (4 - NBYT); NBYT := NBYT - 1, so the next byte works on one byte
* less: the low bytes of the remainder and divisor drop out.
       LLI    30B        -> QBYTE
       LBM
       XRA
       LLI    47B        -> NBYT
       LAI    27B
       SUM
       LLA
       LMB
       LLI    47B        -> NBYT
       LAM
       SUI    1B
       JTZ    L0BFD
       JTS    L0BFD
       LMA
       JMP    L0B9F
* DIV: FAC := quotient with the saved exponent; a negative quotient is negated (NEGX), else NORM + RND24.
L0BFD  CAL    R32F       R3 to FAC
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAM
       LLI    3B         -> FAC
       LMA
       LLI    33B        -> SGNA
       LAM
       LLI    34B        -> SGNB
       XRM
       JFS    L0C15
       CAL    NEGX       Negate FAC, normalising
       RET
L0C15  LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       XRA
       LMA
       CAL    NORM       Normalise and round
       RET
