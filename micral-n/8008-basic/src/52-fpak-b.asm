* The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON), Intel 8008 port: continued.
* Original work (c) Datapoint Corporation, 1971-72; see the header of 50-FPAK-A.ASM.
       ORG    6402B      0D02 hex
* ------------------------------------------------------------------------------------------------
* FLOAT: FLOAT
* FAC := the 16-bit integer (high byte first) at (H:L): mantissa bytes D,E, exponent 15, then NORM.
* Reached from: VFLOT
* Goes to: CLRFAC, GETOP, INCHL, NORM, SAVOP
* Workspace: FACM1
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
* FLOAT: the two bytes at (H:L) become the two high mantissa bytes; exponent 15; NORM.
FLOAT  CAL    SAVOP      Save the operand address
       CAL    CLRFAC     Clear FAC
       CAL    GETOP      Fetch the operand address
       LDM
       CAL    INCHL      HL := HL + 1
       LEM
       LLI    5B         HL FACM1: FAC mantissa, byte 2
       LHI    27B
       LME
       LLI    4B         -> FACM
       LMD
       LAI    17B
       LLI    3B         -> FAC
       LMA
       XRA
       LLI    50B        -> OVFL
       LMA
       LLI    45B        -> XMODE
       LMA
       CAL    NORM       Normalise and round
       RET
* ------------------------------------------------------------------------------------------------
* FIX: FIX
* Copies FAC to R3, shifts the mantissa right by 23-exponent bits (SHR dispatch), stores the two high
* mantissa bytes at (H:L), restores FAC. Floor; no range check.
* Reached from: VFIX
* Goes to: F2R3, GETOP, INCHL, R32F, SAVOP, SHLSET, SHRSET
* Workspace: FAC, FACM1
* Call depth below this entry (static): 3
* ------------------------------------------------------------------------------------------------
* FIX: shift a copy of the mantissa right by 23 - exponent; the two bytes that end in FACM1, FACM2 are
* stored at (H:L), (H:L)+1. No range check: values outside 16 bits wrap.
FIX    CAL    SAVOP      Save the operand address
       CAL    F2R3       FAC to R3
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LBM
       LLI    47B        -> NBYT
       LCI    3B
       LMC
       LAI    27B
       SUB
       JTS    L0D48
       JTZ    L0D4F
       LBA
       CAL    SHRSET     Shift FAC right by B bits
       JMP    L0D4F
L0D48  LBA
       XRA
       SUB
       LBA
       CAL    SHLSET     Shift FAC left by B bits
L0D4F  LLI    5B         HL FACM1: FAC mantissa, byte 2
       LHI    27B
       LBM
       LLI    6B         -> FACM2
       LCM
       CAL    GETOP      Fetch the operand address
       LMB
       CAL    INCHL      HL := HL + 1
       LMC
       CAL    R32F       R3 to FAC
       RET
       ORG    6553B      0D6B hex
* ------------------------------------------------------------------------------------------------
* FLOAD: LOAD
* Stored mode, then LDOP.
* Reached from: R32R2, VFLOD
* Goes to: GETOP, SAVOP
* Workspace: XMODE
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
FLOAD  CAL    SAVOP      Save the operand address
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       XRA
       LMA
       CAL    GETOP      Fetch the operand address
* ------------------------------------------------------------------------------------------------
* LDOP: Load the operand into FAC
* Copies 5 bytes from (H:L) to FAC; in stored mode (XMODE = 0) clears the guard byte, so a stored
* value is "5 bytes with the last ignored".
* Reached from: ADDSUB, DIVCOM, MULCOM
* Goes to: MOV5
* Workspace: FAC, XMODE
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
LDOP   LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LAM
       ORA
       RFZ
       LLI    7B         -> FACG
       LMA
       RET
* ------------------------------------------------------------------------------------------------
* CLRFAC: Clear FAC
* Five zero bytes into FAC (the caller then sets the zero exponent 200 octal).
* Reached from: DIVCOM, FCNOP, FLOAT, SQRT
* Goes to: INCHL
* Workspace: FAC
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
CLRFAC LCI    4B
       LBI    0B
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
L0D91  LMB
       CAL    INCHL      HL := HL + 1
       LAC
       SUI    1B
       LCA
       JFS    L0D91
       RET
* ------------------------------------------------------------------------------------------------
* ISZRO: Test the FAC mantissa for zero
* Z set when all four mantissa bytes are zero.
* Reached from: ATAN2, DIVCOM, EXP, FOUT, LOG, MULCOM, NORM, SQRT
* Workspace: FACM
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
ISZRO  LCI    4B
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
L0DA3  LAM
       ORA
       RFZ
       LAL
       ADI    1B
       LLA
       LAC
       SUI    1B
       LCA
       JFZ    L0DA3
       RET
* ------------------------------------------------------------------------------------------------
* SHRSET: Shift FAC right by B bits
* Points the two dispatch CALLs (SHRCL, SHLCL) at the right-shift workers, then SHIFT. B >= 8 moves
* whole bytes, the rest bit by bit.
* Reached from: ADDSUB, FIX, FOUT
* Goes to: BYTSHR, SHIFT, SHL1, SHR1
* Workspace: SHRCL+1
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
SHRSET LEI    26B        DE BYTSHR: Move the mantissa one byte right
       LDI    16B
       LLI    54B        HL SHRCL+1
       LHI    27B
       LME
       LLI    55B        -> SHRCL+2
       LMD
       LEI    215B       DE SHR1: Shift the FAC mantissa right one bit
       LDI    16B
       LLI    62B        -> SHLCL+1
       LME
       LLI    63B        -> SHLCL+2
       LMD
       JMP    SHIFT      Shift dispatcher
* ------------------------------------------------------------------------------------------------
* SHLSET: Shift FAC left by B bits
* As SHRSET, with the left-shift workers.
* Reached from: EXP, FIX, SINCOS
* Goes to: BYTSHR, SHL1, SHR1
* Workspace: L0E3E, SHRCL+1
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
SHLSET LEI    76B        DE L0E3E
       LDI    16B
       LLI    54B        HL SHRCL+1
       LHI    27B
       LME
       LLI    55B        -> SHRCL+2
       LMD
       LEI    145B       DE SHL1: Shift the FAC mantissa left one bit
       LDI    16B
       LLI    62B        -> SHLCL+1
       LME
       LLI    63B        -> SHLCL+2
       LMD
* ------------------------------------------------------------------------------------------------
* SHIFT: Shift dispatcher
* While B >= 8: one byte move through SHRCL; then B single-bit shifts through SHLCL... (the two RAM
* CALLs carry the worker addresses).
* Reached from: FCIX4, SHRSET
* Goes to: BYTSHR, FCIX4, SHL1, SHR1
* Workspace: SUBFL
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
SHIFT  LAB
       ORA
       JTS    L0E15
       JTZ    L0E15
L0DE9  SUI    10B
       JTS    L0DFE
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LMA
       JMP    SHRCL
L0DF6  LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAM
       JMP    L0DE9
L0DFE  ADI    10B
       JTZ    L0E15
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
L0E07  LMA
       JMP    SHLCL
L0E0B  LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAM
       SUI    1B
       JFZ    L0E07
L0E15  RET
* ------------------------------------------------------------------------------------------------
* BYTSHR: Move the mantissa one byte right
* Over NBYT bytes, with sign fill.
* Reached from: MANTML, SHIFT, SHLSET, SHRSET
* Goes to: ADDHL, INCHL, NXTSW
* Workspace: FACM, NBYT
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
BYTSHR LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       SUI    2B
       LLI    4B         -> FACM
       JTS    L0E35
L0E22  LCA
       CAL    ADDHL      HL := HL + A
       LBM
       CAL    INCHL      HL := HL + 1
       LMB
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAC
       SUI    1B
       JFS    L0E22
L0E35  LAM
       ORA
       JFS    L0E3C
       LCI    377B
L0E3C  LMC
       RET
L0E3E  LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       SUI    1B
       LCA
       LLI    4B         -> FACM
       JTZ    L0E63
       LEI    4B         DE FACM: FAC mantissa, high byte
       LDI    27B
       CAL    INCHL      HL := HL + 1
L0E52  LBM
       CAL    NXTSW      Advance and swap
       LMB
       CAL    NXTSW      Advance and swap
       LAC
       SUI    1B
       LCA
       JFZ    L0E52
       LHD
       LLE
L0E63  LMC
       RET
* ------------------------------------------------------------------------------------------------
* SHL1: Shift the FAC mantissa left one bit
* Over NBYT bytes, from the low byte up.
* Reached from: DIVZ, FCMOD, NORM, SHIFT, SHLSET, SHRSET, SINCOS
* Goes to: ADDHL
* Workspace: FACM, NBYT
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
SHL1   LDI    0B
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       SUI    1B
       LCA
L0E6F  LBI    0B
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       CAL    ADDHL      HL := HL + A
       LAM
       ORA
       JFS    L0E7F
       LBI    1B
L0E7F  RLC
       NDI    376B
       ORD
       LMA
       LDB
       LAC
       SUI    1B
       LCA
       JFS    L0E6F
       RET
* ------------------------------------------------------------------------------------------------
* SHR1: Shift the FAC mantissa right one bit
* Arithmetic (the sign is kept) over NBYT bytes.
* Reached from: DIVCOM, MANTML, NORM, R32R2, SHIFT, SHLSET, SHRSET, SQRT
* Goes to: INCHL
* Workspace: NBYT
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
SHR1   LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       SUI    1B
       LCA
       LLI    4B         -> FACM
       LDI    0B
       LBI    0B
       LAM
       ORA
       JFS    L0EA6
       LDI    200B
       JMP    L0EA6
L0EA5  LAM
L0EA6  LBI    0B
       RRC
       JFC    L0EAE
       LBI    200B
L0EAE  NDI    177B
       ORD
       LMA
       LDB
       CAL    INCHL      HL := HL + 1
       LAC
       SUI    1B
       LCA
       JFS    L0EA5
       RET
* ------------------------------------------------------------------------------------------------
* MANTML: Mantissa product
* acc := 0; for each multiplier byte from the lowest, for each bit from the lowest: if set, add the
* multiplicand over the active high bytes (one more byte per multiplier byte); shift the accumulator
* right one bit (SHR1). A zero multiplier byte is skipped as one byte move (BYTSHR).
* Reached from: FCMOD, MULCOM
* Goes to: BYTSHR, F2R1, MADD, MOV5, R12F, SHR1
* Workspace: R1, SUBFL, QBYTE, BITCT, NBYT, OVFL
* Call depth below this entry (static): 3
* ------------------------------------------------------------------------------------------------
* MANTML: the multiplicand is in R1 (copied from FAC), the multiplier in R3; the accumulator is FAC.
MANTML XRA
       LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       LMA
       LAI    0B
       LLI    46B        -> CARIN
       LMA
       LLI    15B        -> R2
       LEI    10B        DE R1: register R1: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       LLI    11B
       XRA
       LMA
       CAL    R12F       R1 to FAC
       LAI    1B
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LMA
L0EE0  LCA
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAL
       SUC
       LLA
       LBM
       LLI    47B        -> NBYT
       LAM
       ADI    1B
       LMA
       LAB
       ORA
       JFZ    L0F08
       CAL    BYTSHR     Move the mantissa one byte right
       CAL    F2R1       FAC to R1
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       CPI    4B
       JTZ    L0EE0
       JTS    L0EE0
       RET
* MANTML: 8 bits of one multiplier byte, lowest first: if set, add the multiplicand over the active bytes;
* then shift the accumulator right one bit.
L0F08  LLI    30B        HL QBYTE: DIV: quotient byte being built; MUL: multiplier byte
       LHI    27B
       LMA
       LLI    31B        -> BITCT
       LBI    10B
       LMB
L0F12  NDI    1B
       JTZ    L0F2A
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       SUI    1B
       LMA
       CAL    MADD       Multi-byte mantissa add
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       ADI    1B
       LMA
L0F2A  CAL    SHR1       Shift the FAC mantissa right one bit
       LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       LAM
       LBI    0B
       LMB
       RRC
       LLI    4B         -> FACM
       XRM
       LMA
       CAL    F2R1       FAC to R1
       LLI    31B        HL BITCT: DIV/MUL: bit counter
       LHI    27B
       LAM
       SUI    1B
       LMA
       JTZ    L0F53
       JTS    L0F53
       LLI    30B        -> QBYTE
       LAM
       RRC
       LMA
       JMP    L0F12
L0F53  LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAM
       CPI    4B
       JTZ    L0EE0
       JTS    L0EE0
       RET
* ------------------------------------------------------------------------------------------------
* EADDV: Signed byte add with overflow
* A := A + B; carry set on two's-complement overflow (computed from the operand and result signs with
* SRC/SLC).
* Reached from: ATAN2, ESUBV, EXP, EXPAD, FCEDG, MADD
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
EADDV  LCA
       XRB
       LEA
       LAC
       ADB
       LCA
       LAI    0B
       ACI    0B
       RRC
       XRE
       XRC
       RLC
       LAC
       RET
* ------------------------------------------------------------------------------------------------
* ESUBV: Signed byte subtract with overflow
* A := A - B via EADDV; the case B = -128 is done in two steps.
* Reached from: ATAN2, ECMP, EXPSB
* Goes to: EADDV
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
ESUBV  LCA
       XRA
       SUB
       LBA
       CPI    200B
       LAC
       JFZ    L0F85
       LBI    177B
       CAL    EADDV      Signed byte add with overflow
       JTC    L0F88
       LBI    1B
L0F85  CAL    EADDV      Signed byte add with overflow
L0F88  RET
* ------------------------------------------------------------------------------------------------
* EDIFF: Exponent difference
* A := (H:L) - FAC exponent, sign-corrected on overflow.
* Reached from: ADDSUB
* Workspace: FAC
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
EDIFF  LBM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
* ------------------------------------------------------------------------------------------------
* ECMP: Exponent compare
* A := A - B with the sign flip on overflow, for comparisons.
* Reached from: EXP, FCEND, FOUT, SINCOS
* Goes to: ESUBV
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
ECMP   CAL    ESUBV      Signed byte subtract with overflow
       JFC    L0F97
       XRI    200B
L0F97  ORA
       RET
* ------------------------------------------------------------------------------------------------
* MADD: Multi-byte mantissa add
* R1 := R1 + R2 over NBYT bytes, carry-in CARIN, from the low byte up; OVFL := 1 on two's-complement
* overflow.
* Reached from: ADDSUB, DIVZ, FCMOD, FNEG, MANTML, RND24
* Goes to: ADDHL, EADDV
* Workspace: R1M, R2M, CARIN, OVFL
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
MADD   LDI    0B
       LLI    46B        HL CARIN: MADD: carry in
       LHI    27B
       LEM
       LLI    47B        -> NBYT
       LAM
       SUI    1B
       LCA
       JTZ    L0FD6
L0FA9  LLI    16B        HL R2M: R2 mantissa
       LHI    27B
       CAL    ADDHL      HL := HL + A
       LBM
       LAC
       LLI    11B        HL R1M: R1 mantissa
       LHI    27B
       CAL    ADDHL      HL := HL + A
       LAD
       RRC
       LAM
       ACB
       LDI    0B
       JFC    L0FC4
       LDI    1B
L0FC4  LBA
       LAE
       ORA
       JFZ    L0FCE
       LAL
       SUI    5B
       LLA
L0FCE  LMB
       LAC
       SUI    1B
       LCA
       JFZ    L0FA9
L0FD6  LLI    16B        HL R2M: R2 mantissa
       LHI    27B
       LAM
       LLI    11B        -> R1M
       LBM
       CAL    EADDV      Signed byte add with overflow
       JFC    L0FF5
       ORA
       JFS    L0FED
       ADD
       LCA
       JMP    L1002
L0FED  ADD
       LCA
       JFS    L1002
       JMP    L0FFD
L0FF5  LBD
       CAL    EADDV      Signed byte add with overflow
       LCA
       JTC    L1002
L0FFD  LBI    0B
       JMP    L1004
L1002  LBI    1B
L1004  LLI    46B        HL CARIN: MADD: carry in
       LHI    27B
       LAM
       LLI    4B         -> FACM
       ORA
       JTZ    L1013
       LAL
       ADI    5B
       LLA
L1013  LMC
       LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       LMB
       RET
* ------------------------------------------------------------------------------------------------
* NEGX: Negate FAC, normalising
* One's complement of the 4 mantissa bytes plus one (KONEL), then NORM when NEGF = 0.
* Reached from: ADDSUB, ATAN2, DIVZ, MULCOM
* Goes to: FNEG
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
NEGX   XRA
       JMP    L102B
* ------------------------------------------------------------------------------------------------
* NEGX1: Negate FAC, flag set
* As NEGX with NEGF := 1 (no final normalisation).
* Reached from: R32R2
* Goes to: FNEG
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
NEGX1  LAI    1B
       JMP    L1024
* ------------------------------------------------------------------------------------------------
* FNEG: NEGATE
* Stored mode, then NEGX.
* Reached from: ATAN2, FABS, FCEND, FOUT, NEGX, NEGX1, SINCOS, VFNEG
* Goes to: F2R1, INCHL, MADD, MOV5, NORM
* Workspace: R2, NEGF, XMODE, NBYT, KONEL
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
FNEG   XRA
L1024  LBI    0B
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LMB
L102B  LLI    32B        HL NEGF: NEGX: skip-normalise flag
       LHI    27B
       LMA
       LCI    4B
       LLI    4B         -> FACM
L1034  LAM
       XRI    377B
       LMA
       CAL    INCHL      HL := HL + 1
       LAC
       SUI    1B
       LCA
       JFZ    L1034
       CAL    F2R1       FAC to R1
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       LLI    101B       HL KONEL: constant: +1 in the lowest mantissa byte (for NEGX)
       LHI    27B
       CAL    MOV5       Copy 5 bytes
       LAI    4B
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LMA
       LAI    0B
       LLI    46B        -> CARIN
       LMA
       CAL    MADD       Multi-byte mantissa add
       LLI    32B        HL NEGF: NEGX: skip-normalise flag
       LHI    27B
       LAM
       ORA
       CTZ    NORM       Normalise and round
       RET
       ORG    10155B     106D hex
* ------------------------------------------------------------------------------------------------
* NORM: Normalise and round
* Clears the error flags. If the last add overflowed (OVFL) shifts right one bit, flips the sign and
* raises the exponent. Zero gets the exponent 200 octal. Otherwise shifts left until the sign bit and
* bit 30 differ (the parity test on the top two bits: on the 2200 "parity odd" means they differ; on
* an 8008 the test must be inverted), lowering the exponent (underflow branch on wrap). In stored mode
* continues into RND24.
* Reached from: ADDSUB, DIVZ, EXP, FCMOD, FLOAT, FNEG, FOUT, MULCOM, RND24, SINCOS
* Goes to: CLRER, EXPAD, EXPSB, ISZRO, SHL1, SHR1
* Workspace: FAC, FACM, XMODE, NBYT
* Call depth below this entry (static): 3
* ------------------------------------------------------------------------------------------------
* NORM: clear the error flags; NBYT := 4. An overflow of the last add (OVFL) is undone first (at L10A1).
NORM   CAL    CLRER      Clear the error flags
       LAI    4B
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LMA
       LLI    50B        -> OVFL
       LAM
       ORA
       JFZ    L10A1
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L108C
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LCI    200B
       LMC
       RET
* NORM: the normalisation loop. Normalised means the sign bit and bit 30 differ.
L108C  LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
* The parity test (see the 2200/8008 note): JTP on the 2200, JFP in the 8008 port.
       NDI    300B
* NORM: after ND 0300 the A register holds the top two mantissa bits. They differ (normalised)
* exactly when A has an ODD number of one bits. The 2200 sets its parity flip-flop for odd parity
* (Reference Manual pp. 2-3, 3-3), so JTP leaves the shift loop. The 8008 sets P for EVEN parity
* (MCS-8 manual p. 8), so the 8008 port uses JFP.
       JFP    L10B3      8008: parity even = NOT normalised (changed from the 2200 code)
       CAL    SHL1       Shift the FAC mantissa left one bit
       LAI    1B
       CAL    EXPSB      Subtract A from the FAC exponent
       JMP    L108C
* NORM: overflow of the last add: shift right one bit, flip the sign bit back, exponent + 1, then round.
L10A1  XRA
       LMA
       CAL    SHR1       Shift the FAC mantissa right one bit
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       XRI    200B
       LMA
       LAI    1B
       CAL    EXPAD      Add A to the FAC exponent
* NORM: in extended mode (XMODE <> 0) stop here; in stored mode continue into RND24.
L10B3  LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LAM
       ORA
       RFZ
* ------------------------------------------------------------------------------------------------
* RND24: Round to the stored precision
* g := guard byte; guard := 0. If g >= 200 octal adds KRUP (+1 unit of the 24-bit mantissa) when FAC
* is positive, KRDN (-1 unit) when negative. An overflow re-normalises (NORM), which rounds again.
* Reached from: ATAN2, EXP, FCEND, LOG, SINCOS, SQRT
* Goes to: F2R1, MADD, MOV5, NORM
* Workspace: R2, CARIN, NBYT, OVFL, KRUP, KRDN
* Call depth below this entry (static): 3
* ------------------------------------------------------------------------------------------------
* RND24: NBYT := 3 (round on the 3 high mantissa bytes); g := guard byte (FACG); FACG := 0.
* If g < 0200 (the sign of g clear) the truncation stands.
RND24  LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAI    3B
       LAM
       LLI    7B         -> FACG
       LAM
       LBI    0B
       LMB
       ORA
       RFS
* RND24: negative mantissa: add KRDN (-1 unit); positive: add KRUP (+1 unit).
       LLI    4B         -> FACM
       LAM
       ORA
       JFS    L10E1
       CAL    F2R1       FAC to R1
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       LLI    112B       HL KRDN: constant: -1 unit of the 24-bit mantissa (RND24, negative)
       LHI    27B
       CAL    MOV5       Copy 5 bytes
       JMP    L10EF
L10E1  CAL    F2R1       FAC to R1
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       LLI    106B       HL KRUP: constant: +1 unit of the 24-bit mantissa (RND24, positive)
       LHI    27B
       CAL    MOV5       Copy 5 bytes
* RND24: add over 3 bytes; an overflow goes back to NORM's overflow path, which rounds again.
L10EF  LAI    0B
       LLI    46B        HL CARIN: MADD: carry in
       LHI    27B
       LMA
       CAL    MADD       Multi-byte mantissa add
       LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       LAM
       ORA
       RTZ
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAI    4B
       LMA
       LLI    50B        -> OVFL
       JMP    L10A1
* ------------------------------------------------------------------------------------------------
* NXTSW: Advance and swap
* HL := HL + 1, then exchange HL and DE (H:L <-> D:E): a copy-loop step.
* Reached from: BYTSHR, FSTO4, MOV5, STO5
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
NXTSW  LAL
       ADI    1B
       LLE
       LEA
       LAH
       ACI    0B
       LHD
       LDA
       RET
* ------------------------------------------------------------------------------------------------
* XCHG: Exchange HL and DE
* Purpose: not yet annotated.
* Reached from: FSTO4, STO5
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XCHG   LAL
       LLE
       LEA
       LAH
       LHD
       LDA
       RET
* ------------------------------------------------------------------------------------------------
* INCHL: HL := HL + 1
* The 2200 has no increment instruction.
* Reached from: BYTSHR, CLRFAC, DIVCOM, FIX, FLOAT, FNEG, FOUT, MULCOM, SHR1, SYNJMP
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
INCHL  LAL
       ADI    1B
       LLA
       LAH
       ACI    0B
       LHA
       RET
* ------------------------------------------------------------------------------------------------
* MOV5: Copy 5 bytes
* From (H:L) to (D:E).
* Reached from: ADDSUB, DIVZ, F2R1, F2R2, F2R3, FCDIG, FCMOD, FNEG, FOUT, LDOP, LOD5, MANTML, MULCOM,
* R12F, R32F, R32R1, R32R2, RND24
* Goes to: NXTSW
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
MOV5   LAI    5B
L1129  LCA
       LBM
       CAL    NXTSW      Advance and swap
       LMB
       CAL    NXTSW      Advance and swap
       LAC
       SUI    1B
       JFZ    L1129
       RET
* ------------------------------------------------------------------------------------------------
* F2R1: FAC to R1
* Purpose: not yet annotated.
* Reached from: ADDSUB, DIVCOM, DIVZ, FCMOD, FNEG, FOUT, MANTML, RND24
* Goes to: MOV5
* Workspace: FAC, R1
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
F2R1   LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LEI    10B        DE R1: register R1: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
* ------------------------------------------------------------------------------------------------
* F2R2: FAC to R2
* Purpose: not yet annotated.
* Reached from: ADDSUB, DIVZ, FCMOD, MULCOM, R32R2
* Goes to: MOV5
* Workspace: FAC, R2
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
F2R2   LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
* ------------------------------------------------------------------------------------------------
* F2R3: FAC to R3
* Purpose: not yet annotated.
* Reached from: ADDSUB, FIX, MULCOM, R32R2
* Goes to: MOV5
* Workspace: FAC, R3
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
F2R3   LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LEI    22B        DE R3: register R3: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
* ------------------------------------------------------------------------------------------------
* R12F: R1 to FAC
* Purpose: not yet annotated.
* Reached from: ADDSUB, DIVZ, FCJMP, MANTML
* Goes to: MOV5
* Workspace: FAC, R1
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
R12F   LLI    10B        HL R1: register R1: exponent
       LHI    27B
       LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
* ------------------------------------------------------------------------------------------------
* R32F: R3 to FAC
* Purpose: not yet annotated.
* Reached from: DIVZ, FIX
* Goes to: MOV5
* Workspace: FAC, R3
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
R32F   LLI    22B        HL R3: register R3: exponent
       LHI    27B
       LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
* ------------------------------------------------------------------------------------------------
* R32R1: R3 to R1
* Purpose: not yet annotated.
* Reached from: ADDSUB, DIVZ
* Goes to: MOV5
* Workspace: R1, R3
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
R32R1  LLI    22B        HL R3: register R3: exponent
       LHI    27B
       LEI    10B        DE R1: register R1: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
* ------------------------------------------------------------------------------------------------
* R32R2: R3 to R2
* Purpose: not yet annotated.
* Reached from: ADDSUB, MULCOM
* Goes to: F2R2, F2R3, FLOAD, GETOP, MOV5, NEGX1, SHR1
* Workspace: R2, R3, SUBFL
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
R32R2  LLI    22B        HL R3: register R3: exponent
       LHI    27B
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
L118D  CAL    F2R3       FAC to R3
       CAL    GETOP      Fetch the operand address
       CAL    FLOAD      LOAD
       LLI    27B        HL SUBFL: ADD/SUB: subtract flag; DIV: quotient exponent
       LHI    27B
       LAM
       ORA
       JFZ    L11A2
       CAL    SHR1       Shift the FAC mantissa right one bit
L11A2  CAL    NEGX1      Negate FAC, flag set
       CAL    F2R2       FAC to R2
       RET
* ------------------------------------------------------------------------------------------------
* ADDHL: HL := HL + A
* Purpose: not yet annotated.
* Reached from: BYTSHR, MADD, SHL1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
ADDHL  ADL
       LLA
       LAH
       ACI    0B
       LHA
       RET
* ------------------------------------------------------------------------------------------------
* SAVOP: Save the operand address
* OPADR := H:L.
* Reached from: ADDX, DIVX, FADD, FDIV, FIN, FIX, FLOAD, FLOAT, FMUL, FOUT, FSUB, MULX, SUBX, SYNJMP
* Workspace: OPADR
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SAVOP  LDH
       LEL
       LLI    51B        HL OPADR: saved operand address (high, low)
       LHI    27B
       LMD
       LLI    52B        -> OPADL
       LME
       RET
* ------------------------------------------------------------------------------------------------
* GETOP: Fetch the operand address
* H:L := OPADR.
* Reached from: ADDSUB, DIVCOM, FCEND, FCSYN, FIX, FLOAD, FLOAT, FOUT, MULCOM, R32R2, SYNJMP
* Workspace: OPADR
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
GETOP  LLI    51B        HL OPADR: saved operand address (high, low)
       LHI    27B
       LDM
       LLI    52B        -> OPADL
       LEM
       LHD
       LLE
       RET
* ------------------------------------------------------------------------------------------------
* EXPAD: Add A to the FAC exponent
* With EADDV; on overflow EXPER.
* Reached from: DIVZ, MULCOM, NORM
* Goes to: EADDV, EXPER
* Workspace: FAC
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
EXPAD  LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LBM
       CAL    EADDV      Signed byte add with overflow
       LMA
       RFC
       JMP    EXPER      Exponent out of range
* ------------------------------------------------------------------------------------------------
* EXPSB: Subtract A from the FAC exponent
* With ESUBV; on overflow EXPER.
* Reached from: DIVZ, FCMOD, HERON, NORM
* Goes to: ESUBV, EXPER
* Workspace: FAC
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
EXPSB  LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LBA
       LAM
       CAL    ESUBV      Signed byte subtract with overflow
       LMA
       RFC
       JMP    EXPER      Exponent out of range
* ------------------------------------------------------------------------------------------------
* EXPER: Exponent out of range
* A wrapped exponent that is negative means overflow (EOVF := 1, XOVF), positive means underflow (EUNF
* := 1, XUNF). The slot is entered by a jump: a handler that returns resumes the interrupted
* operation, which continues with the wrapped exponent.
* Reached from: EXPAD, EXPSB
* Goes to: FCIX4
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
* EXPER: the error flag (EOVF or EUNF), then a jump to the slot. A handler that returns ends this
* subroutine level: the interrupted operation goes on with the wrapped exponent.
EXPER  ORA
       LBI    1B
       LHI    27B
       JFS    L11EF
       LLI    0B         -> EOVF
       LMB
       JMP    XOVF
L11EF  LLI    1B
       LMB
       JMP    XUNF
* ------------------------------------------------------------------------------------------------
* CLRER: Clear the error flags
* EOVF, EUNF and EDV0 := 0.
* Reached from: DIVZ, MULCOM, NORM
* Workspace: EOVF
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
CLRER  LEI    0B
       LLI    0B         HL EOVF: FPAK error flag: overflow
       LHI    27B
       LME
       LLI    1B         -> EUNF
       LME
       LLI    2B         -> EDV0
       LME
       RET
* ------------------------------------------------------------------------------------------------
* FOUT: FP to ASCII
* Six significant digits. The value is scaled by powers of ten (tables FCPWR) into a 6-digit integer
* and a decimal exponent, then printed as an integer (no point), fixed (0.1 <= |x| < 10^6, trailing
* zeros kept, no leading zero) or E form (d.dddddE[-]n). One space ends the text.
* Reached from: VFOUT
* Goes to: DECHL, ECMP, F2R1, FCIX1, FCIX4, FCMOD, FNEG, GETOP, INCHL, ISZRO, MOV5, NORM, SAVOP,
* SHRSET
* Workspace: FAC, FACM, R2, FCV, FCV+1, FCV+2, FCV+3, FCEX, FCK, FCTAB
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
* FOUT: extended mode; remember and remove the sign.
FOUT   CAL    SAVOP      Save the operand address
       CAL    FCMOD      FCON working mode
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       LLI    126B       -> FCSGN
       LMA
       ORA
       JFS    L1218
       CAL    FNEG       NEGATE
L1218  XRA
       LLI    121B       HL FCV+3
       LHI    27B
       LMA
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L122E
       LAI    1B
       LLI    121B       HL FCV+3
       LHI    27B
       LMA
       JMP    L1344
L122E  XRA
       LLI    127B       HL FCK: FCON: table index
       LHI    27B
       LMA
L1234  LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LBM
       LEI    152B
       CAL    FCIX1      Table index
       LAM
       LDB
       LHA
       CAL    ECMP       Exponent compare
       JFS    L1268
       LEI    144B
       CAL    FCIX1      Table index
       LAM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       ADM
       LMA
       LEI    147B
       CAL    FCIX1      Table index
       LAM
       LLI    121B
       ADM
       LMA
       LEI    245B
       CAL    FCIX4      Table index x4
       CAL    L1683
       JMP    L1290
L1268  XRA
       SUD
       LBA
       LAH
       CAL    ECMP       Exponent compare
       JFS    L1290
       LEI    136B
       CAL    FCIX1      Table index
       LAM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       ADM
       LMA
       LEI    141B
       CAL    FCIX1      Table index
       LAM
       LLI    121B
       ADM
       LMA
       LEI    231B
       CAL    FCIX4      Table index x4
       CAL    L1683
L1290  LLI    127B       HL FCK: FCON: table index
       LHI    27B
       LAM
       ADI    1B
       CPI    3B
       LMA
       JTS    L1234
       CAL    NORM       Normalise and round
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       ADI    206B
       LLA
       LAM
       LLI    127B       -> FCK
       LMA
L12AC  LBA
       LLI    121B
       LAM
       SUB
       LMA
       LEI    164B
       CAL    FCIX1      Table index
       LAM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       ADM
       LMA
       LEI    301B
       CAL    FCIX4      Table index x4
       CAL    L1683
       CAL    L16B0
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       ORA
       JTS    L12DF
       JTZ    L12DF
       LAI    377B
       LLI    127B       HL FCK: FCON: table index
       LHI    27B
       LMA
       JMP    L12AC
L12DF  LAI    4B
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       SUM
       LBA
       CAL    SHRSET     Shift FAC right by B bits
       CAL    F2R1       FAC to R1
       LLI    135B       HL FCTAB: FCON: exponent byte tables
       LHI    27B
       LAM
       ADI    1B
       ADA
       ADA
       ADI    275B
       LLA
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       CAL    L1679
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       NDI    170B
       JTZ    L1315
       LLI    121B       HL FCV+3
       LHI    27B
       LAM
       ADI    1B
       LMA
L1315  LLI    135B       HL FCTAB: FCON: exponent byte tables
       LHI    27B
       LAM
       LLI    121B       -> FCV+3
       LBM
       LDB
       CAL    ECMP       Exponent compare
       JTS    L132D
       LAI    377B
       LBD
       CAL    ECMP       Exponent compare
       JTS    L1344
L132D  LLI    120B       HL FCV+2
       LHI    27B
       LAI    1B
       LMA
       LLI    135B       -> FCTAB
       LAM
       SUI    2B
       LLI    117B       -> FCV+1
       LMA
       LBI    377B
       LLI    124B       -> FCDP+1
       LMB
       JMP    L1357
L1344  LLI    121B       HL FCV+3
       LHI    27B
       LBM
       LLI    120B       -> FCV+2
       LMB
       LLI    135B       -> FCTAB
       LAM
       SUB
       LLI    117B       -> FCV+1
       LMA
       LLI    124B       -> FCDP+1
       XRA
       LMA
L1357  LLI    135B       HL FCTAB: FCON: exponent byte tables
       LHI    27B
       LAM
       LLI    125B       -> FCEX
       LMA
       LLI    126B       -> FCSGN
       LAM
       ORA
       JFS    L136B
       LAI    55B
       CAL    L1462
L136B  LLI    120B       HL FCV+2
       LHI    27B
       LAM
       SUI    1B
       LMA
       JTS    L137F
       CAL    L143A
       CAL    L1462
       JMP    L136B
L137F  LLI    124B
       LAM
       ORA
       JFS    L1391
       CAL    L143A
       LLI    116B       HL FCV: FCON: value being built (5 bytes)
       LHI    27B
       LMA
       JMP    L13B6
L1391  LLI    120B       HL FCV+2
       LHI    27B
       XRA
       LMA
L1397  LLI    117B
       LAM
       SUI    1B
       LMA
       JTS    L142E
       CAL    L143A
       LLI    116B       HL FCV: FCON: value being built (5 bytes)
       LHI    27B
       LMA
       CPI    60B
       JFZ    L13B6
       LLI    120B       -> FCV+2
       LAM
       ADI    1B
       LMA
       JMP    L1397
L13B6  LAI    56B
       CAL    L1462
L13BB  LLI    120B       HL FCV+2
       LHI    27B
       LAM
       SUI    1B
       LMA
       JTS    L13CE
       LAI    60B
       CAL    L1462
       JMP    L13BB
L13CE  LLI    116B       HL FCV: FCON: value being built (5 bytes)
       LHI    27B
       LAM
       CAL    L1462
L13D6  LLI    117B       HL FCV+1
       LHI    27B
       LAM
       SUI    1B
       LMA
       JTS    L13EA
       CAL    L143A
       CAL    L1462
       JMP    L13D6
L13EA  LLI    124B
       LAM
       ORA
       JFS    L142E
       LAI    105B
       CAL    L1462
       LLI    121B       HL FCV+3
       LHI    27B
       LAM
       SUI    1B
       LMA
       JFS    L140D
       LAI    55B
       CAL    L1462
       LLI    121B       HL FCV+3
       LHI    27B
       XRA
       SUM
       LMA
L140D  CPI    12B
       JTS    L1429
       LBI    0B
L1414  SUI    12B
       LCA
       LAB
       ADI    1B
       LBA
       LAC
       CPI    12B
       JFS    L1414
       LCA
       LAB
       ADI    60B
       CAL    L1462
       LAC
L1429  ADI    60B
       CAL    L1462
L142E  LAI    40B
       CAL    L1462
       CAL    GETOP      Fetch the operand address
       CAL    DECHL      HL := HL - 1
       RET
L143A  LLI    125B       HL FCEX: FCON: decimal exponent
       LHI    27B
       LAM
       SUI    1B
       LMA
       LAI    60B
       RTS
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       NDI    170B
       CTZ    L1659
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       RRC
       RRC
       RRC
       NDI    37B
       LBA
       LAM
       NDI    7B
       LMA
       LAB
       ADI    60B
       RET
L1462  LBA
       CAL    GETOP      Fetch the operand address
       LMB
       CAL    INCHL      HL := HL + 1
       CAL    SAVOP      Save the operand address
       RET
* ------------------------------------------------------------------------------------------------
* FIN: ASCII to FP
* Table-driven parser (FCPAR): each state is a list of character ranges with an action routine and a
* next state; spaces and a sign, digits, a point, E with a sign and digits. Any other character ends
* the number (FCEND) or, where a number is incomplete, takes the syntax branch (FCSYN). The digits are
* accumulated in the working format and scaled by powers of ten from the tables.
* Reached from: FCJMP, FCNOP, VFIN
* Goes to: FCJMP, FCMOD, FCNOP, FCSYN, SAVOP, SYNJMP
* Workspace: FCST, FCST+1, FCJMP+1, FCJMP+2
* Call depth below this entry (static): 6
* ------------------------------------------------------------------------------------------------
* FIN: clear the value and the counters, then run the parser table from state 04470 (0938 hex).
FIN    CAL    SAVOP      Save the operand address
       CAL    FCMOD      FCON working mode
       CAL    L14CF
       LAI    70B
       LLI    66B        HL FCST: FCON parser: current state address (high, low)
       LHI    11B
       LMA
L147E  CAL    L1631
       LLI    67B        HL FCST+1
       LHI    11B
       LMA
       LBA
       ORA
       JTS    FCSYN      Parser action: syntax error
L148B  LLI    66B
       LLM
       LDM
       LAL
       ADI    1B
       LLA
       LCM
       LAB
       CPD
       JTS    L14B4
       LAC
       CPB
       JTS    L14B4
       LAL
       ADI    1B
       LLA
       LDM
       ADI    1B
       LLA
       LEM
       LLI    262B       HL FCJMP+1
       LHI    24B
       LMD
       LLI    263B       HL FCJMP+2
       LHI    24B
       LME
* ------------------------------------------------------------------------------------------------
* FCJMP: Parser dispatch jump
* A JMP whose address field FIN writes with the action routine of the matching table entry (initially
* a jump to itself).
* Reached from: FCDIG, FIN
* Goes to: FIN, R12F
* Call depth below this entry (static): 3
* ------------------------------------------------------------------------------------------------
FCJMP  JMP    FCJMP
L14B4  LLI    66B
       LAM
       ADI    5B
       LMA
       JMP    L148B
L14BD  CAL    R12F       R1 to FAC
* ------------------------------------------------------------------------------------------------
* FCNOP: Parser action: accept the character
* Purpose: not yet annotated.
* Reached from: FCDIG, FCEDG, FCENG, FCNEG, FIN
* Goes to: CLRFAC, FIN
* Workspace: FCST, FCV+3
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
FCNOP  LLI    66B        HL FCST: FCON parser: current state address (high, low)
       LHI    11B
       LAM
       ADI    4B
       LLA
       LAM
       LLI    66B        -> FCST
       LMA
       JMP    L147E
L14CF  CAL    CLRFAC     Clear FAC
       LLI    121B       HL FCV+3
       LHI    27B
       XRA
       LMA
       LLI    122B       -> FCV+4
       LMA
       LLI    126B       -> FCSGN
       LAI    377B
       LMA
       LLI    123B       -> FCDP
       LMA
       RET
* ------------------------------------------------------------------------------------------------
* FCNEG: Parser action: minus sign of the mantissa
* Purpose: not yet annotated.
* Goes to: FCNOP
* Workspace: FCSGN
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
FCNEG  LLI    126B       HL FCSGN: FCON: sign of the value
       LHI    27B
       XRA
       LMA
       JMP    FCNOP      Parser action: accept the character
* ------------------------------------------------------------------------------------------------
* FCFRD: Parser action: a fraction digit
* Counts the digit as a decimal place, then FCDIG.
* Workspace: FCV+3
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
FCFRD  LLI    121B       HL FCV+3
       LHI    27B
       LAM
       SUI    1B
       LMA
* ------------------------------------------------------------------------------------------------
* FCDIG: Parser action: a mantissa digit
* value := value * 10 + digit.
* Goes to: FCJMP, FCMOD, FCNOP, MOV5
* Workspace: FCST+1, FAC, R1, R2, FCV+3, FCPWR
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
FCDIG  CAL    L1659
       JFZ    L1521
       LLI    67B        HL FCST+1
       LHI    11B
       LAM
       SUI    60B
       LLI    231B       HL FCPWR: FCON: power-of-ten mantissas
       LHI    27B
       LMA
       LLI    225B       -> W1795
       LEI    15B        DE R2: register R2: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LEI    10B        DE R1: register R1: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       CAL    L1679
       JMP    FCNOP      Parser action: accept the character
L1521  LLI    121B       HL FCV+3
       LHI    27B
       LAM
       ADI    1B
       LMA
       JMP    L14BD
* ------------------------------------------------------------------------------------------------
* FCENG: Parser action: minus sign of the exponent
* Purpose: not yet annotated.
* Goes to: FCNOP
* Workspace: FCDP
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
FCENG  LLI    123B       HL FCDP: FCON: decimal places
       LHI    27B
       XRA
       LMA
       JMP    FCNOP      Parser action: accept the character
* ------------------------------------------------------------------------------------------------
* FCEDG: Parser action: an exponent digit
* Purpose: not yet annotated.
* Goes to: EADDV, FCNOP, FCSYN
* Workspace: FCST+1, FCV+4
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
FCEDG  LLI    67B        HL FCST+1
       LHI    11B
       LAM
       SUI    60B
       LBA
       LLI    122B       HL FCV+4
       LHI    27B
       LAM
       RLC
       JTS    FCSYN      Parser action: syntax error
       NDI    376B
       LCA
       RLC
       JTS    FCSYN      Parser action: syntax error
       RLC
       JTS    FCSYN      Parser action: syntax error
       NDI    374B
       ADC
       CAL    EADDV      Signed byte add with overflow
       LMA
       JFC    FCNOP      Parser action: accept the character
       JMP    FCSYN      Parser action: syntax error
* ------------------------------------------------------------------------------------------------
* FCEND: Parser action: end of the number
* Applies the decimal exponent with the power-of-ten tables and rounds.
* Reached from: SYNJMP
* Goes to: DECHL, ECMP, FCIX1, FCIX4, FCMOD, FNEG, GETOP, RND24
* Workspace: FAC, FCDP, FCSGN, FCK, W17A5
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
FCEND  LLI    123B       HL FCDP: FCON: decimal places
       LHI    27B
       LAM
       ORA
       JFZ    L156B
       LLI    122B       -> FCV+4
       SUM
       LMA
L156B  LLI    122B
       LAM
       LLI    121B
       ADM
       LMA
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAI    37B
       LMA
       CAL    L16A4
       LLI    127B       HL FCK: FCON: table index
       LHI    27B
       XRA
       LMA
L1582  LLI    121B
       LBM
       LDB
       LEI    155B
       CAL    FCIX1      Table index
       LAM
       LHA
       CAL    ECMP       Exponent compare
       JFS    L15B7
       LEI    136B
       CAL    FCIX1      Table index
       LAM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       ADM
       LMA
       LEI    141B
       CAL    FCIX1      Table index
       LAM
       LLI    121B
       ADM
       LMA
       LEI    231B
       CAL    FCIX4      Table index x4
       CAL    L1683
       CAL    L16A4
       JMP    L15E4
L15B7  XRA
       SUD
       LBA
       LAH
       CAL    ECMP       Exponent compare
       JFS    L15E4
       LEI    144B
       CAL    FCIX1      Table index
       LAM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       ADM
       LMA
       LEI    147B
       CAL    FCIX1      Table index
       LAM
       LLI    121B
       ADM
       LMA
       LEI    245B       DE W17A5
       LDI    27B
       CAL    FCIX4      Table index x4
       CAL    L1683
       CAL    L16A4
L15E4  LLI    127B       HL FCK: FCON: table index
       LHI    27B
       LAM
       ADI    1B
       LMA
       CPI    3B
       JTS    L1582
       LLI    121B       -> FCV+3
       LAM
       ADI    164B
       LLA
       LBM
       LLI    3B         -> FAC
       LAM
       ADB
       LMA
       LLI    121B       -> FCV+3
       LAM
       ADA
       ADA
       ADI    301B
       LLA
       CAL    L1683
       CAL    L16A4
       CAL    RND24      Round to the stored precision
       LLI    126B       HL FCSGN: FCON: sign of the value
       LHI    27B
       LAM
       ORA
       CTZ    FNEG       NEGATE
       CAL    GETOP      Fetch the operand address
       CAL    DECHL      HL := HL - 1
       NDI    0B
L161F  RET
* ------------------------------------------------------------------------------------------------
* FCSYN: Parser action: syntax error
* Jumps through the syntax slot (set by VSSYN); default: return.
* Reached from: FCEDG, FIN
* Goes to: DECHL, GETOP
* Workspace: FCST+1
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
FCSYN  LLI    67B        HL FCST+1
       LHI    11B
       LBM
       CAL    GETOP      Fetch the operand address
       CAL    DECHL      HL := HL - 1
       ORI    1B
       LAB
* ------------------------------------------------------------------------------------------------
* SYNJMP: Syntax error jump
* A JMP whose address field SSYN sets; default: to the RETURN before FCSYN.
* Reached from: FIN
* Goes to: FCEND, GETOP, INCHL, SAVOP
* Call depth below this entry (static): 5
* ------------------------------------------------------------------------------------------------
SYNJMP JMP    L161F
L1631  CAL    GETOP      Fetch the operand address
       LBM
       CAL    INCHL      HL := HL + 1
       CAL    SAVOP      Save the operand address
       LAB
       RET
* ------------------------------------------------------------------------------------------------
* SSYN: Set the syntax slot
* Stores D:E into the address field of the jump at 162E.
* Reached from: VSSYN
* Workspace: SYNJMP+1, SYNJMP+2
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SSYN   LLI    57B        HL SYNJMP+1
       LHI    26B
       LME
       LLI    60B        HL SYNJMP+2
       LHI    26B
       LMD
       RET
* ------------------------------------------------------------------------------------------------
* FCMOD: FCON working mode
* XMODE := 1 (extended), NBYT := 4, CARIN := 0.
* Reached from: FCDIG, FCEND, FIN, FOUT
* Goes to: EXPSB, F2R1, F2R2, MADD, MANTML, MOV5, NORM, SHL1
* Workspace: FAC, FACM, R3, NEGF, XMODE, NBYT, OVFL
* Call depth below this entry (static): 4
* ------------------------------------------------------------------------------------------------
FCMOD  LAI    1B
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LMA
       LAI    4B
       LLI    47B        -> NBYT
       LMA
       XRA
       LLI    46B        -> CARIN
       LMA
       RET
L1659  LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       NDI    360B
       JFZ    L16AD
       CAL    F2R1       FAC to R1
       CAL    SHL1       Shift the FAC mantissa left one bit
       CAL    SHL1       Shift the FAC mantissa left one bit
       CAL    F2R2       FAC to R2
       CAL    L1679
       CAL    SHL1       Shift the FAC mantissa left one bit
       XRA
       LHI    27B
       RET
L1679  CAL    MADD       Multi-byte mantissa add
       LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       XRA
       LMA
       RET
L1683  LEI    22B        DE R3: register R3: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       CAL    F2R2       FAC to R2
       CAL    MANTML     Mantissa product
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       ADI    1B
       LMA
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAI    4B
       LMA
       LLI    50B        -> OVFL
       XRA
       LMA
       RET
L16A4  LLI    50B        HL OVFL: MADD: overflow out
       LHI    27B
       XRA
       LMA
       JMP    NORM       Normalise and round
L16AD  ORI    377B
       RET
L16B0  LLI    32B        HL NEGF: NEGX: skip-normalise flag
       LHI    27B
       LAI    4B
       LMA
* FCON normalisation; the RTP at 16BE is the second parity site.
L16B7  LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       NDI    300B
* FCON normalisation: the same test as in NORM, as a conditional return: RTP on the 2200, RFP on
* the 8008.
       RFP               8008: parity even = NOT normalised (changed from the 2200 code)
       CAL    SHL1       Shift the FAC mantissa left one bit
       LAI    1B
       CAL    EXPSB      Subtract A from the FAC exponent
       LLI    32B        HL NEGF: NEGX: skip-normalise flag
       LHI    27B
       LAM
       SUI    1B
       LMA
       JFZ    L16B7
       RET
* ------------------------------------------------------------------------------------------------
* DECHL: HL := HL - 1
* Purpose: not yet annotated.
* Reached from: FCEND, FCSYN, FOUT
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
DECHL  LAL
       SUI    1B
       LLA
       LAH
       SBI    0B
       LHA
       RET
* ------------------------------------------------------------------------------------------------
* FCIX1: Table index
* L := E + FCK (byte tables).
* Reached from: FCEND, FCIX4, FOUT
* Workspace: FCK
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
FCIX1  LLI    127B       HL FCK: FCON: table index
       LHI    27B
       LAM
L16E1  ADE
       LLA
       RET
* ------------------------------------------------------------------------------------------------
* FCIX4: Table index x4
* L := E + 4*FCK (4-byte tables).
* Reached from: DIVZ, EXPER, FCEND, FOUT, SHIFT
* Goes to: FCIX1, SHIFT
* Workspace: FCK
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
FCIX4  LLI    127B       HL FCK: FCON: table index
       LHI    27B
       LAM
       ADA
       ADA
       JMP    L16E1
