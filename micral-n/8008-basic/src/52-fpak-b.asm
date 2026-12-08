* The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON), Intel 8008 port: continued.
* Original work © Datapoint Corporation, 1971–72; included as a reconstruction component
* (not MIT; see NOTICE and the header of 50-FPAK-A.ASM).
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
