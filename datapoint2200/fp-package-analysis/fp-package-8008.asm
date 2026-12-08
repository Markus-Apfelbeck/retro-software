* ================================================================================================
* The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON): Intel 8008 port
* ================================================================================================
* Original work (c) Datapoint Corporation, 1971-72; reproduced and annotated as a scientific
* analysis of a historic work. Ported to the Intel 8008 for 8008 Basic.
* Analysis, comments and port: the Calculator SIM project, December 2026.
*
* This file is the same program as fp-package.asm, written in the MCS-8 assembly language of the
* 8008 (Intel MCS-8 user's manual Rev 4, Appendix II; assembled with asm8008, the Calculator SIM
* project's 8008 assembler): LrI for LA/LB.., ADI..CPI for the immediates, RLC/RRC for SLC/SRC,
* CAL and RET. It assembles to the original bytes with exactly two
* changes, both parity-conditional instructions:
*   1093 hex  JTP -> JFP   (the normalisation test in NORM)
*   16BE hex  RTP -> RFP   (the normalisation test in FCON)
* The Datapoint 2200 sets its parity flip-flop for an ODD number of one bits; the 8008 sets P for an
* EVEN number. Every other instruction of the package has the same encoding and the same flags on
* both processors. The package uses no 2200 Version II instruction, no I/O and no CTOS routine.
*
* Load address: as on the tape, 0200-17DD hex. RAM used: 0224-0244, 0936-0937, 1700-171C, 1725-172A,
* 172C-172D, 1732-1733, 174E-1757 hex. Unused: 08A8-08FF, 0C1F-0D01, 0D63-0D6A, 1069-106C, 16EE-16FF hex.
* Call depth: the functions need all seven 8008 call levels, counting the caller's CAL: call them
* from the top level of a program only. Arithmetic needs up to 6, conversion 6.
*
* Source: BASCAL, CTOS file 7 on the DDHF collection's (Dansk Datahistorisk Forening) cassette
* 0000435 side A ("Demo"), bitsavers bits/Datapoint/cassetteDumps_DDHF, tape image SHA-256
* ab25800e57b26f961a5c0d6bb019526b69f1245d1426dddb72843d5e9a200149. See README.md.
*
* Workspace and other symbols outside the assembled ranges
T0224  EQU    1044B
TFLAG  EQU    1045B      FTRANS: COS offset / sign flags
TERR   EQU    1046B      FTRANS: error flag
TINT   EQU    1051B      FTRANS: 16-bit integer (high, low)
TA     EQU    1054B      FTRANS temporary (5 bytes)
TB     EQU    1061B      FTRANS temporary (5 bytes)
TC     EQU    1066B      FTRANS temporary (5 bytes)
TD     EQU    1073B      FTRANS temporary (5 bytes)
TE     EQU    1100B      FTRANS temporary (5 bytes)
FCST   EQU    4466B      FCON parser: current state address (high, low)
EOVF   EQU    13400B     FPAK error flag: overflow
EDV0   EQU    13402B     FPAK error flag: divide by zero
FAC    EQU    13403B     floating accumulator: exponent
FACM   EQU    13404B     FAC mantissa, high byte
FACM1  EQU    13405B     FAC mantissa, byte 2
FACG   EQU    13407B     FAC mantissa, byte 4 (guard)
R1     EQU    13410B     register R1: exponent
R1M    EQU    13411B     R1 mantissa
R1G    EQU    13414B     R1 guard byte
R2     EQU    13415B     register R2: exponent
R2M    EQU    13416B     R2 mantissa
R2G    EQU    13421B     R2 guard byte
R3     EQU    13422B     register R3: exponent
SUBFL  EQU    13427B     ADD/SUB: subtract flag; DIV: quotient exponent
QBYTE  EQU    13430B     DIV: quotient byte being built; MUL: multiplier byte
BITCT  EQU    13431B     DIV/MUL: bit counter
NEGF   EQU    13432B     NEGX: skip-normalise flag
SGNB   EQU    13434B     DIV/MUL: sign byte of the memory operand
XMODE  EQU    13445B     precision mode: 0 stored (round), 1 extended
CARIN  EQU    13446B     MADD: carry in
NBYT   EQU    13447B     active mantissa width in bytes
OVFL   EQU    13450B     MADD: overflow out
OPADR  EQU    13451B     saved operand address (high, low)
FCV    EQU    13516B     FCON: value being built (5 bytes)
FCDP   EQU    13523B     FCON: decimal places
FCEX   EQU    13525B     FCON: decimal exponent
FCSGN  EQU    13526B     FCON: sign of the value
FCK    EQU    13527B     FCON: table index
W17A5  EQU    13645B
       ORG    1000B      0200 hex
* ------------------------------------------------------------------------------------------------
* VATAN: Vector: ATAN2
* Entry vector of the transcendental package. ATAN2: x in FAC, y at (H:L).
* Goes to: ATAN2
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
* The six function entries, then the five error-branch setters (D:E = handler).
VATAN  JMP    ATAN2      Two-argument arctangent
* ------------------------------------------------------------------------------------------------
* VCOS: Vector: COS
* COS of FAC.
* Goes to: COS
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
VCOS   JMP    COS        Cosine
* ------------------------------------------------------------------------------------------------
* VEXP: Vector: EXP
* EXP of FAC.
* Goes to: EXP
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
VEXP   JMP    EXP        Exponential
* ------------------------------------------------------------------------------------------------
* VLOG: Vector: LOG
* Natural logarithm of FAC.
* Goes to: LOG
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
VLOG   JMP    LOG        Natural logarithm
* ------------------------------------------------------------------------------------------------
* VSIN: Vector: SIN
* SIN of FAC.
* Goes to: SIN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VSIN   JMP    SIN        Sine
* ------------------------------------------------------------------------------------------------
* VSQRT: Vector: SQRT
* Square root of FAC.
* Goes to: SQRT
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
VSQRT  JMP    SQRT       Square root
* ------------------------------------------------------------------------------------------------
* VEATN: Vector: set the ATAN(0,0) branch
* D:E = handler address.
* Goes to: SETAT
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VEATN  JMP    SETAT      Set the ATAN(0,0) slot
* ------------------------------------------------------------------------------------------------
* VESC: Vector: set the SIN/COS range branch
* D:E = handler address.
* Goes to: SETSC
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VESC   JMP    SETSC      Set the SIN/COS range slot
* ------------------------------------------------------------------------------------------------
* VEEXP: Vector: set the EXP overflow branch
* D:E = handler address.
* Goes to: SETEX
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VEEXP  JMP    SETEX      Set the EXP overflow slot
* ------------------------------------------------------------------------------------------------
* VELOG: Vector: set the LOG domain branch
* D:E = handler address.
* Goes to: SETLG
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VELOG  JMP    SETLG      Set the LOG domain slot
* ------------------------------------------------------------------------------------------------
* VESC2: Vector: set the SIN/COS range branch (second slot, same target as 0215)
* D:E = handler address.
* Goes to: SETSC
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VESC2  JMP    SETSC      Set the SIN/COS range slot
* ------------------------------------------------------------------------------------------------
* VESQR: Vector: set the SQRT domain branch
* D:E = handler address.
* Goes to: SETSQ
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
VESQR  JMP    SETSQ      Set the SQRT domain slot
       ORG    1105B      0245 hex
* ------------------------------------------------------------------------------------------------
* XATN: Error slot: ATAN(0,0)
* A JMP whose address the setter replaces. Default: to XRTN.
* Reached from: ATAN2
* Goes to: XRTN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XATN   JMP    XRTN       Default error handler
* ------------------------------------------------------------------------------------------------
* XSC: Error slot: SIN/COS argument out of range
* Default: to XRTN.
* Reached from: SCERR
* Goes to: XRTN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XSC    JMP    XRTN       Default error handler
* ------------------------------------------------------------------------------------------------
* XEXP: Error slot: EXP overflow
* Default: to XRTN.
* Reached from: EXP
* Goes to: XRTN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XEXP   JMP    XRTN       Default error handler
* ------------------------------------------------------------------------------------------------
* XLOG: Error slot: LOG of a value <= 0
* Default: to XRTN.
* Reached from: LOG
* Goes to: XRTN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XLOG   JMP    XRTN       Default error handler
* ------------------------------------------------------------------------------------------------
* XSQR: Error slot: SQRT of a negative value
* Default: to XRTN.
* Reached from: SQRT
* Goes to: XRTN
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XSQR   JMP    XRTN       Default error handler
* ------------------------------------------------------------------------------------------------
* XRTN: Default error handler
* A plain RETURN: the error is ignored and control returns to the caller of the function.
* Reached from: XATN, XEXP, XLOG, XSC, XSQR
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
XRTN   RET
* Constant tables of the functions. Each constant is 5 bytes: the exponent (two's complement),
* then the mantissa (two's complement fraction, binary point after the sign bit), high byte first.
* Value = mantissa * 2^exponent. The exact decimal value of each constant is given beside it.
KZERO  DEF    200B,0B,0B,0B,0B = 0  (zero)  [m/2^31 * 2^-128, m = 0]
KONE   DEF    1B,100B,0B,0B,0B = 1  (1)  [m/2^31 * 2^1, m = 1073741824]
KTWO   DEF    2B,100B,0B,0B,0B = 2  (2)  [m/2^31 * 2^2, m = 1073741824]
KL2E   DEF    1B,134B,125B,35B,225B = 1.44269504119  (log2(e), EXP argument scale)  [m/2^31 * 2^1, m = 1549082005]
KONE2  DEF    1B,100B,0B,0B,0B = 1  (1, EXP series constant term)  [m/2^31 * 2^1, m = 1073741824]
KE1    DEF    0B,130B,271B,13B,374B = 0.693147180602  (EXP c1 (ln 2))  [m/2^31 * 2^0, m = 1488522236]
KE2    DEF    376B,172B,376B,370B,46B = 0.240226511611  (EXP c2 ((ln 2)^2/2, economised))  [m/2^31 * 2^-2, m = 2063530022]
KE3    DEF    374B,161B,254B,35B,3B = 0.055504061369  (EXP c3)  [m/2^31 * 2^-4, m = 1907105027]
KE4    DEF    372B,116B,313B,57B,62B = 0.00961837022624  (EXP c4)  [m/2^31 * 2^-6, m = 1321938738]
KE5    DEF    367B,127B,126B,163B,106B = 0.00133266748708  (EXP c5)  [m/2^31 * 2^-9, m = 1465283398]
KE6    DEF    364B,121B,134B,110B,62B = 0.000155182793833  (EXP c6)  [m/2^31 * 2^-12, m = 1365002290]
KE7    DEF    360B,166B,264B,347B,66B = 1.4150935769e-05  (EXP c7)  [m/2^31 * 2^-16, m = 1991567158]
KE8    DEF    355B,175B,327B,244B,124B = 1.87519716022e-06  (EXP c8)  [m/2^31 * 2^-19, m = 2111284308]
KLN2   DEF    0B,130B,271B,13B,374B = 0.693147180602  (ln 2, LOG final factor)  [m/2^31 * 2^0, m = 1488522236]
KL1    DEF    2B,134B,125B,35B,225B = 2.88539008237  (LOG a1 = 2/ln 2)  [m/2^31 * 2^2, m = 1549082005]
KL3    DEF    0B,173B,34B,47B,161B = 0.96179669397  (LOG a3 = 2/(3 ln 2))  [m/2^31 * 2^0, m = 2065442673]
KL5    DEF    0B,111B,335B,261B,104B = 0.577078016475  (LOG a5 = 2/(5 ln 2))  [m/2^31 * 2^0, m = 1239265604]
KL7    DEF    377B,151B,205B,330B,252B = 0.41219858313  (LOG a7 = 2/(7 ln 2))  [m/2^31 * 2^-1, m = 1770379434]
KL9    DEF    377B,122B,22B,304B,366B = 0.32059889799  (LOG a9 = 2/(9 ln 2))  [m/2^31 * 2^-1, m = 1376961782]
KL11   DEF    377B,103B,46B,241B,46B = 0.26230818918  (LOG a11 = 2/(11 ln 2))  [m/2^31 * 2^-1, m = 1126605094]
K2PI   DEF    0B,121B,174B,301B,267B = 0.636619772296  (2/pi, SIN argument scale)  [m/2^31 * 2^0, m = 1367130551]
KPI2   DEF    1B,144B,207B,355B,121B = 1.57079632673  (pi/2: COS offset and SIN s1)  [m/2^31 * 2^1, m = 1686629713]
KS3    DEF    0B,255B,121B,14B,147B = -0.645964097697  (SIN s3 = -(pi/2)^3/3!)  [m/2^31 * 2^0, m = -1387197337]
KS5    DEF    375B,121B,232B,361B,234B = 0.0796926261391  (SIN s5 = (pi/2)^5/5!)  [m/2^31 * 2^-3, m = 1369108892]
KS7    DEF    371B,263B,113B,115B,223B = -0.0046817533912  (SIN s7)  [m/2^31 * 2^-7, m = -1286910573]
KS9    DEF    364B,124B,35B,303B,345B = 0.000160439053275  (SIN s9)  [m/2^31 * 2^-12, m = 1411236837]
KS11   DEF    356B,207B,131B,34B,354B = -3.59570689312e-06  (SIN s11 (economised))  [m/2^31 * 2^-18, m = -2024203028]
KS13   DEF    350B,165B,116B,343B,276B = 5.46258699941e-08  (SIN s13 (economised))  [m/2^31 * 2^-24, m = 1968104382]
KPI    DEF    2B,144B,207B,355B,121B = 3.14159265347  (pi)  [m/2^31 * 2^2, m = 1686629713]
KPI4   DEF    0B,144B,207B,355B,121B = 0.785398163367  (pi/4)  [m/2^31 * 2^0, m = 1686629713]
KTP8   DEF    377B,152B,11B,346B,150B = 0.414213562384  (tan(pi/8))  [m/2^31 * 2^-1, m = 1779033704]
KONE3  DEF    1B,100B,0B,0B,0B = 1  (1, ATAN series constant term)  [m/2^31 * 2^1, m = 1073741824]
KA3    DEF    377B,252B,252B,252B,252B = -0.333333333489  (ATAN b3 (about -1/3))  [m/2^31 * 2^-1, m = -1431655766]
KA5    DEF    376B,146B,146B,144B,36B = 0.199999931967  (ATAN b5 (about 1/5))  [m/2^31 * 2^-2, m = 1717986334]
KA7    DEF    376B,266B,333B,332B,36B = -0.142853912199  (ATAN b7 (about -1/7))  [m/2^31 * 2^-2, m = -1227105762]
KA9    DEF    375B,161B,263B,75B,57B = 0.111035305017  (ATAN b9)  [m/2^31 * 2^-3, m = 1907572015]
KA11   DEF    375B,243B,350B,365B,274B = -0.0899316410068  (ATAN b11)  [m/2^31 * 2^-3, m = -1545013828]
KA13   DEF    375B,107B,161B,36B,374B = 0.0697674599942  (ATAN b13)  [m/2^31 * 2^-3, m = 1198595836]
KA15   DEF    374B,262B,313B,317B,165B = -0.0376972000522  (ATAN b15)  [m/2^31 * 2^-4, m = -1295265931]
* ------------------------------------------------------------------------------------------------
* SETSC: Set the SIN/COS range slot
* HL := address field of XSC, then SETSLT.
* Reached from: VESC, VESC2
* Goes to: SETSLT
* Workspace: XSC+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETSC  LLI    111B       HL XSC+1
       LHI    2B
       JMP    SETSLT     Store D:E as a jump address
* ------------------------------------------------------------------------------------------------
* SETLG: Set the LOG domain slot
* HL := address field of XLOG, then SETSLT.
* Reached from: VELOG
* Goes to: SETSLT
* Workspace: XLOG+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETLG  LLI    117B       HL XLOG+1
       LHI    2B
       JMP    SETSLT     Store D:E as a jump address
* ------------------------------------------------------------------------------------------------
* SETEX: Set the EXP overflow slot
* HL := address field of XEXP, then SETSLT.
* Reached from: VEEXP
* Goes to: SETSLT
* Workspace: XEXP+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETEX  LLI    114B       HL XEXP+1
       LHI    2B
       JMP    SETSLT     Store D:E as a jump address
* ------------------------------------------------------------------------------------------------
* SETSQ: Set the SQRT domain slot
* HL := address field of XSQR, then SETSLT.
* Reached from: VESQR
* Goes to: SETSLT
* Workspace: XSQR+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETSQ  LLI    122B       HL XSQR+1
       LHI    2B
       JMP    SETSLT     Store D:E as a jump address
* ------------------------------------------------------------------------------------------------
* SETAT: Set the ATAN(0,0) slot
* HL := address field of XATN, falls into SETSLT.
* Reached from: VEATN
* Workspace: XATN+1
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETAT  LLI    106B       HL XATN+1
       LHI    2B
* ------------------------------------------------------------------------------------------------
* SETSLT: Store D:E as a jump address
* Writes E (low) and D (high) at (H:L) and (H:L)+1. No inc/dec instruction exists on the 2200, so L is
* advanced with LAL/AD 1/LLA.
* Reached from: SETEX, SETLG, SETSC, SETSQ
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SETSLT LME
       LAL
       ADI    1B
       LLA
       LMD
       RET
* ------------------------------------------------------------------------------------------------
* LOG: Natural logarithm
* x = m*2^n, m in [0.5,1). z = (m-1)/(m+1). log2 m = z*(a1 + z^2*(a3 + ... + z^2*a11)), a = 2/((2k+1)
* ln 2). Result ln2*(n + log2 m). x <= 0 takes XLOG with FAC unchanged. Extended mode; one final
* rounding.
* Reached from: VLOG
* Goes to: ADDX, DIVX, HORNR, ISZRO, LOD5, MULX, RND24, STO5, SUBX, VFLOT, XLOG
* Workspace: TERR+1, TINT+1, TA, TB, TC, TD, TE, KONE, KLN2, KL1, KL3, KL5, KL7, KL9, KL11, FAC, FACM,
* XMODE
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
* LOG: clear the error flag, test for zero (ISZRO) and for a negative argument (sign of FACM).
LOG    XRA
       LLI    47B        HL TERR+1
       LHI    2B
       LMA
       CAL    ISZRO      Test the FAC mantissa for zero
       JTZ    L0354
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       JFS    L035E
L0354  LAI    1B
       LLI    47B        HL TERR+1
       LHI    2B
       LMA
       JMP    XLOG       Error slot: LOG of a value <= 0
* LOG: n := exponent (FLOAT of the sign-extended byte), m := mantissa with exponent 0, in [0.5,1).
L035E  LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       LLI    52B        HL TINT+1
       LHI    2B
       LMA
       ORA
       LBI    0B
       JFS    L0377
       LBI    377B
L0377  LLI    51B
       LMB
       CAL    VFLOT      Vector: FLOAT
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LAI    1B
       LMA
       LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       XRA
       LMA
* LOG: z := (m-1)/(m+1), z2 := z*z (TD, TE).
       CAL    LOD5       Load FAC (5 bytes)
       LLI    132B       HL KONE: 1
       LHI    2B
       CAL    ADDX       ADD in the current mode
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       LLI    132B       HL KONE: 1
       LHI    2B
       CAL    SUBX       SUBTRACT in the current mode
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    DIVX       DIVIDE in the current mode
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    100B       HL TE: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
* LOG: Horner from a11 down to a3 in z^2 (HORNR), then + a1.
       LLI    264B       HL KL11: LOG a11 = 2/(11 ln 2)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       LLI    100B       HL TE: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    257B       HL KL9: LOG a9 = 2/(9 ln 2)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    252B       HL KL7: LOG a7 = 2/(7 ln 2)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    245B       HL KL5: LOG a5 = 2/(5 ln 2)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    240B       HL KL3: LOG a3 = 2/(3 ln 2)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    233B       HL KL1: LOG a1 = 2/ln 2
       LHI    2B
       CAL    ADDX       ADD in the current mode
* LOG: * z, + n, * ln 2, round.
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    ADDX       ADD in the current mode
       LLI    226B       HL KLN2: ln 2, LOG final factor
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       CAL    RND24      Round to the stored precision
       RET
* ------------------------------------------------------------------------------------------------
* HORNR: One Horner step in z^2
* FAC := (FAC + (H:L)) * W0240 (the saved square). Extended mode.
* Reached from: ATAN2, LOG, SINCOS
* Goes to: ADDX, MULX
* Workspace: TE
* Call depth below this entry (static): 7
* ------------------------------------------------------------------------------------------------
HORNR  CAL    ADDX       ADD in the current mode
       LLI    100B       HL TE: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       RET
* ------------------------------------------------------------------------------------------------
* EXP: Exponential
* y = x*log2(e). If |y| < 2^-8 the result is exactly 1 (exponent test, no series). If y >= 2^7
* overflow (XEXP) or, for negative y, zero. Else y = n + f, n = floor(y) (by FIX), 0 <= f < 1; 2^f = 1
* + f*(c1 + f*(c2 + ... + f*c8)); the exponent is then increased by n (overflow -> XEXP).
* Reached from: VEXP
* Goes to: ADDX, EADDV, ECMP, EXPHN, ISZRO, MULX, NORM, RND24, SHLSET, STO5, VFIX, VFLOD, XEXP
* Workspace: TERR, TINT, TINT+1, TD, KZERO, KONE, KL2E, KONE2, KE1, KE2, KE3, KE4, KE5, KE6, KE7, KE8,
* FAC, FACM, XMODE
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
* EXP: extended mode; zero gives 1.
EXP    LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LAI    1B
       LMA
       XRA
       LLI    46B        HL TERR: FTRANS: error flag
       LHI    2B
       LMA
       LLI    52B        -> TINT+1
       LMA
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L043F
L0437  LLI    132B       HL KONE: 1
       LHI    2B
       CAL    VFLOD      Vector: LOAD
       RET
* EXP: y := x * log2(e). If the exponent of y is <= -8 (|y| < 2^-8) the result is exactly 1.
L043F  LLI    144B       HL KL2E: log2(e), EXP argument scale
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       LBI    370B
       CAL    ECMP       Exponent compare
       JTZ    L0437
       JTS    L0437
* EXP: an exponent of y >= 8 (|y| >= 128): overflow for positive y (XEXP), zero for negative y.
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       LBI    10B
       CAL    ECMP       Exponent compare
       JTS    L047E
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       JTS    L0476
L046C  LAI    1B
       LLI    46B        HL TERR: FTRANS: error flag
       LHI    2B
       LMA
       JMP    XEXP       Error slot: EXP overflow
L0476  LLI    125B       HL KZERO: zero
       LHI    2B
       CAL    VFLOD      Vector: LOAD
       RET
* EXP: n := FIX(y) (floor); f := y - n by shifting the integer bits out of the mantissa.
L047E  LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       ORA
       JTS    L04AA
       JTZ    L04AA
       LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       CAL    VFIX       Vector: FIX
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LBM
       CAL    SHLSET     Shift FAC left by B bits
       XRA
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LMA
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAI    177B
       NDM
       LMA
       CAL    NORM       Normalise and round
* EXP: Horner in f with c8 .. c1, then + 1 and one rounding; finally the exponent += n.
L04AA  LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    221B       HL KE8: EXP c8
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    214B       HL KE7: EXP c7
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    207B       HL KE6: EXP c6
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    202B       HL KE5: EXP c5
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    175B       HL KE4: EXP c4
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    170B       HL KE3: EXP c3
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    163B       HL KE2: EXP c2 ((ln 2)^2/2, economised)
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    156B       HL KE1: EXP c1 (ln 2)
       LHI    2B
       CAL    EXPHN      One Horner step in f
       LLI    151B       HL KONE2: 1, EXP series constant term
       LHI    2B
       CAL    ADDX       ADD in the current mode
       CAL    RND24      Round to the stored precision
       LLI    52B        HL TINT+1
       LHI    2B
       LAM
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LBM
       CAL    EADDV      Signed byte add with overflow
       JTC    L046C
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LMA
       RET
* ------------------------------------------------------------------------------------------------
* EXPHN: One Horner step in f
* FAC := (FAC + (H:L)) * W023B (f). Extended mode.
* Reached from: EXP
* Goes to: ADDX, MULX
* Workspace: TD
* Call depth below this entry (static): 7
* ------------------------------------------------------------------------------------------------
EXPHN  CAL    ADDX       ADD in the current mode
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       RET
* ------------------------------------------------------------------------------------------------
* SQRT: Square root
* Zero gives zero; negative takes XSQR with FAC unchanged. A first guess is built from the halved
* exponent and the top mantissa bits (piecewise linear seed), then exactly three Heron steps (HERON),
* then one rounding (RND24). No convergence test.
* Reached from: VSQRT
* Goes to: CLRFAC, HERON, ISZRO, RND24, SHR1, STO5, XSQR
* Workspace: TERR+2, TINT, TA, TB, FAC, FACM, XMODE, NBYT
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
* SQRT: zero gives zero; a negative argument takes XSQR.
SQRT   LLI    50B        HL TERR+2
       LHI    2B
       XRA
       LMA
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L0528
       LAI    200B
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LMA
       RET
L0528  LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       JFS    L053B
       LAI    1B
       LLI    50B        HL TERR+2
       LHI    2B
       LMA
       JMP    XSQR       Error slot: SQRT of a negative value
* SQRT: the first guess: exponent halved (rounded up), mantissa top bits adjusted piecewise.
L053B  LAI    4B
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LMA
       LAI    1B
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LMA
       LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       RRC
       JFC    L055C
       CAL    SHR1       Shift the FAC mantissa right one bit
L055C  LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       CPI    177B
       JTZ    L0578
       CPI    77B
       JTZ    L056E
       JFS    L0573
L056E  XRI    100B
       JMP    L0578
L0573  NDI    376B
       RRC
       ORI    100B
L0578  LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       LMA
       CAL    CLRFAC     Clear FAC
       LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       LAM
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LMA
       LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       LAM
       NDI    376B
       JFS    L0596
       ORI    1B
L0596  RRC
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LMA
* SQRT: exactly three Heron steps, then RND24. There is no convergence test.
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       CAL    HERON      One Heron step
       CAL    HERON      One Heron step
       CAL    HERON      One Heron step
       CAL    RND24      Round to the stored precision
       RET
* ------------------------------------------------------------------------------------------------
* HERON: One Heron step
* y := (x/y + y)/2 with x at W0231 and y at W022C; the halving is an exponent decrement; the lowest
* bit of the extended mantissa is cleared.
* Reached from: SQRT
* Goes to: ADDX, DIVX, EXPSB, LOD5, STO5
* Workspace: TA, TB, FACG
* Call depth below this entry (static): 7
* ------------------------------------------------------------------------------------------------
HERON  LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    DIVX       DIVIDE in the current mode
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    ADDX       ADD in the current mode
       LAI    1B
       CAL    EXPSB      Subtract A from the FAC exponent
       LLI    7B         HL FACG: FAC mantissa, byte 4 (guard)
       LHI    27B
       LAM
       NDI    376B
       LMA
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       RET
* ------------------------------------------------------------------------------------------------
* SIN: Sine
* Clears the COS offset flag and enters SINCOS.
* Reached from: VSIN
* Workspace: XMODE
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SIN    LAI    1B
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LMA
* ------------------------------------------------------------------------------------------------
* SINCOS: Sine kernel
* Range check (exponent of x at most 7, else XSC); an exponent <= -18 returns x unchanged; u = x*2/pi,
* split into quadrant bits and fraction, fold to t in [-1,1], sin = t*(s1 + t^2*(s3 + ... + t^2*s13)),
* one rounding.
* Reached from: COS
* Goes to: ADDX, ECMP, FNEG, HORNR, MULX, NORM, RND24, SCERR, SHL1, SHLSET, STO5
* Workspace: TFLAG, TINT, TD, TE, K2PI, KPI2, KS3, KS5, KS7, KS9, KS11, KS13, FAC, FACM, NBYT
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
* SIN/COS: range test: the exponent of x must be <= 7 (|x| < 128), else XSC with FAC unchanged.
SINCOS XRA
       LLI    45B        HL TFLAG: FTRANS: COS offset / sign flags
       LHI    2B
       LMA
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       LBI    10B
       CAL    ECMP       Exponent compare
       JFS    SCERR      SIN/COS range error
* SIN/COS: an exponent of x <= -18 (|x| < 2^-18): the result is x itself, returned unrounded.
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       LBI    356B
       CAL    ECMP       Exponent compare
       RTS
       RTZ
* SIN/COS: u := x * 2/pi. The integer bits of u give the quadrant, the fraction is folded to t in [-1,1].
       LLI    271B       HL K2PI: 2/pi, SIN argument scale
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       ORA
       JTZ    L064A
       JTS    L064A
       LLI    47B        HL NBYT: active mantissa width in bytes
       LHI    27B
       LAI    4B
       LMA
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       XRA
       LBM
       LMA
       LAB
       SUI    1B
       LBA
       CAL    SHLSET     Shift FAC left by B bits
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       RLC
       XRM
       LBI    0B
       JFS    L0636
       LBI    1B
L0636  LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       LMB
       CAL    SHL1       Shift the FAC mantissa left one bit
       CAL    NORM       Normalise and round
       LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       LAM
       ORA
       CFZ    FNEG       NEGATE
* SIN/COS: t2 := t*t; Horner from s13 down to s3 in t2, then + s1 (pi/2), * t, round.
L064A  LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    100B       HL TE: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    334B       HL KS13: SIN s13 (economised)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    327B       HL KS11: SIN s11 (economised)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    322B       HL KS9: SIN s9
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    315B       HL KS7: SIN s7
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    310B       HL KS5: SIN s5 = (pi/2)^5/5!
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    303B       HL KS3: SIN s3 = -(pi/2)^3/3!
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    276B       HL KPI2: pi/2: COS offset and SIN s1
       LHI    2B
       CAL    ADDX       ADD in the current mode
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       CAL    RND24      Round to the stored precision
       RET
* ------------------------------------------------------------------------------------------------
* SCERR: SIN/COS range error
* Sets the FTRANS error flag and jumps to XSC.
* Reached from: SINCOS
* Goes to: XSC
* Workspace: TFLAG
* Call depth below this entry (static): 0
* ------------------------------------------------------------------------------------------------
SCERR  LAI    1B
       LLI    45B        HL TFLAG: FTRANS: COS offset / sign flags
       LHI    2B
       LMA
       JMP    XSC        Error slot: SIN/COS argument out of range
* ------------------------------------------------------------------------------------------------
* COS: Cosine
* Sets extended mode, adds pi/2 (KPI2) and continues in SINCOS: COS(x) = SIN(x + pi/2).
* Reached from: VCOS
* Goes to: ADDX, SINCOS
* Workspace: KPI2, XMODE
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
COS    LAI    1B
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LMA
       LLI    276B       HL KPI2: pi/2: COS offset and SIN s1
       LHI    2B
       CAL    ADDX       ADD in the current mode
       JMP    SINCOS     Sine kernel
* ------------------------------------------------------------------------------------------------
* ATAN2: Two-argument arctangent
* x = FAC, y = (H:L). Reduces to t = min(|x|,|y|)/max(|x|,|y|); if t > tan(pi/8) uses (t-1)/(t+1) and
* adds pi/4; odd series 1, b3..b15 in t^2; then octant and quadrant fix-up with pi/2 and pi. ATAN(0,0)
* takes XATN with result 0.
* Reached from: VATAN
* Goes to: ADDX, DIVX, EADDV, ESUBV, FNEG, HORNR, ISZRO, LOD5, MULX, NEGX, RND24, STO5, SUBX, VFLOD,
* VFSUB, XATN
* Workspace: T0224, TINT, TINT+1, TINT+2, TA, TA+1, TB, TB+1, TC, TD, TE, KZERO, KONE, KTWO, KPI2,
* KPI, KPI4, KTP8, KONE3, KA3, KA5, KA7, KA9, KA11, KA13, KA15, FAC, FACM, XMODE
* Call depth below this entry (static): 8
* ------------------------------------------------------------------------------------------------
* ATAN2: x is in FAC, the address of y in H:L. Zero cases first: x = 0 gives +/-pi/2, y = 0 gives 0 or pi,
* both zero take XATN.
ATAN2  LDH
       LEL
       LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       LMD
       LLI    52B        -> TINT+1
       LME
       XRA
       LLI    44B        HL T0224
       LHI    2B
       LMA
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    51B        HL TINT: FTRANS: 16-bit integer (high, low)
       LHI    2B
       LDM
       LLI    52B        -> TINT+1
       LLM
       LHD
       CAL    VFLOD      Vector: LOAD
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L06F6
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       CAL    ISZRO      Test the FAC mantissa for zero
       JTZ    L086C
L06EC  LLI    125B       HL KZERO: zero
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       JMP    L0845
L06F6  LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       CAL    ISZRO      Test the FAC mantissa for zero
       JFZ    L071E
       LLI    276B       HL KPI2: pi/2: COS offset and SIN s1
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       CAL    RND24      Round to the stored precision
       LLI    62B        HL TB+1
       LHI    2B
       LAM
       ORA
       CTS    FNEG       NEGATE
       RET
* ATAN2: t := smaller/larger of |x| and |y|; the swap is remembered for the octant fix-up.
L071E  XRA
       LLI    52B        HL TINT+1
       LHI    2B
       LMA
       LLI    53B        -> TINT+2
       LMA
       LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       LAM
       LLI    54B        -> TA
       LBM
       CAL    ESUBV      Signed byte subtract with overflow
       JTC    L0876
       LBI    1B
       CAL    EADDV      Signed byte add with overflow
       JTC    L0876
       LLI    45B        HL XMODE: precision mode: 0 stored (round), 1 extended
       LHI    27B
       LAI    1B
       LMA
       LLI    61B        HL TB: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       LLI    54B        HL TA: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    DIVX       DIVIDE in the current mode
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       CTS    NEGX       Negate FAC, normalising
       LLI    3B         HL FAC: floating accumulator: exponent
       LHI    27B
       LAM
       ORA
       JTZ    L0783
       JTS    L0783
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    132B       HL KONE: 1
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    DIVX       DIVIDE in the current mode
       LLI    52B        HL TINT+1
       LHI    2B
       LAI    1B
       LMA
* ATAN2: if t > tan(pi/8): t := (t-1)/(t+1) and pi/4 is added at the end.
L0783  LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    353B       HL KTP8: tan(pi/8)
       LHI    2B
       CAL    SUBX       SUBTRACT in the current mode
       LLI    4B         HL FACM: FAC mantissa, high byte
       LHI    27B
       LAM
       ORA
       JFS    L07A4
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       JMP    L07CE
L07A4  LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       LLI    132B       HL KONE: 1
       LHI    2B
       CAL    ADDX       ADD in the current mode
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    137B       HL KTWO: 2
       LHI    2B
       CAL    SUBX       SUBTRACT in the current mode
       LLI    66B        HL TC: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    DIVX       DIVIDE in the current mode
       LLI    53B        HL TINT+2
       LHI    2B
       LAI    1B
       LMA
* ATAN2: odd series in t: Horner in t^2 from b15 down to b3, then + 1, * t.
L07CE  LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    100B       HL TE: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    STO5       Store FAC (5 bytes)
       LLI    23B        HL KA15: ATAN b15
       LHI    3B
       CAL    MULX       MULTIPLY in the current mode
       LLI    16B        HL KA13: ATAN b13
       LHI    3B
       CAL    HORNR      One Horner step in z^2
       LLI    11B        HL KA11: ATAN b11
       LHI    3B
       CAL    HORNR      One Horner step in z^2
       LLI    4B         HL KA9: ATAN b9
       LHI    3B
       CAL    HORNR      One Horner step in z^2
       LLI    377B       HL KA7: ATAN b7 (about -1/7)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    372B       HL KA5: ATAN b5 (about 1/5)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    365B       HL KA3: ATAN b3 (about -1/3)
       LHI    2B
       CAL    HORNR      One Horner step in z^2
       LLI    360B       HL KONE3: 1, ATAN series constant term
       LHI    2B
       CAL    ADDX       ADD in the current mode
       LLI    73B        HL TD: FTRANS temporary (5 bytes)
       LHI    2B
       CAL    MULX       MULTIPLY in the current mode
       LLI    53B        HL TINT+2
       LHI    2B
       LAM
       ORA
       JTZ    L0832
       LLI    346B       HL KPI4: pi/4
       LHI    2B
       CAL    ADDX       ADD in the current mode
* ATAN2: octant and quadrant fix-up with pi/4, pi/2 and pi; round.
L0832  LLI    52B        HL TINT+1
       LHI    2B
       LAM
       ORA
       JTZ    L0845
       CAL    NEGX       Negate FAC, normalising
       LLI    276B       HL KPI2: pi/2: COS offset and SIN s1
       LHI    2B
       CAL    ADDX       ADD in the current mode
L0845  LLI    55B        HL TA+1
       LHI    2B
       LAM
       ORA
       JFS    L085F
       LLI    341B       HL KPI: pi
       LHI    2B
       CAL    VFSUB      Vector: SUBTRACT
       LLI    62B        HL TB+1
       LHI    2B
       LAM
       ORA
       CFS    FNEG       NEGATE
       RET
L085F  LLI    62B        HL TB+1
       LHI    2B
       LAM
       ORA
       CFS    RND24      Round to the stored precision
       CTS    FNEG       NEGATE
       RET
L086C  LAI    1B
       LLI    44B        HL T0224
       LHI    2B
       LMA
       JMP    XATN       Error slot: ATAN(0,0)
L0876  ORA
       JFS    L06EC
       LLI    276B       HL KPI2: pi/2: COS offset and SIN s1
       LHI    2B
       CAL    LOD5       Load FAC (5 bytes)
       CAL    RND24      Round to the stored precision
       JMP    L0845
* ------------------------------------------------------------------------------------------------
* STO5: Store FAC (5 bytes)
* Copies FAC (exponent and 4 mantissa bytes) to (H:L). Used by FTRANS for its temporaries.
* Reached from: ATAN2, EXP, HERON, LOG, SINCOS, SQRT
* Goes to: NXTSW, XCHG
* Workspace: FAC
* Call depth below this entry (static): 1
* ------------------------------------------------------------------------------------------------
STO5   LCI    5B
       LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       CAL    XCHG       Exchange HL and DE
L0890  LBM
       CAL    NXTSW      Advance and swap
       LMB
       CAL    NXTSW      Advance and swap
       LAC
       SUI    1B
       LCA
       JFZ    L0890
       RET
* ------------------------------------------------------------------------------------------------
* LOD5: Load FAC (5 bytes)
* Copies 5 bytes at (H:L) into FAC without clearing the guard byte.
* Reached from: ATAN2, HERON, LOG
* Goes to: MOV5
* Workspace: FAC
* Call depth below this entry (static): 2
* ------------------------------------------------------------------------------------------------
LOD5   LEI    3B         DE FAC: floating accumulator: exponent
       LDI    27B
       CAL    MOV5       Copy 5 bytes
       RET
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
       ORG    13435B     171D hex
* FPAK workspace, initial values from the tape.
       DEF    0B,0B
TOL    DEF    2B,0B,377B,377B TOL = 2
NTOL   DEF    375B,0B
       ORG    13453B     172B hex
SHRCL  DEF    106B       CAL; its address field is written at run time
       ORG    *+2
L172E  JMP    L0DF6
SHLCL  DEF    106B       CAL; its address field is written at run time
       ORG    *+2
L1734  JMP    L0E0B
* The FPAK error slots: each a JMP whose address field the setters replace. Default: to XRTN2 (RETURN).
XDIV0  JMP    XRTN2
XOVF   JMP    XRTN2
XUNF   JMP    XRTN2
XRTN2  RET
* Constants of NEGX and RND24, 5 bytes each in the working format (exponent byte, then mantissa).
KONEL  DEF    0B,0B,0B,0B,1B KONEL: 00 | 00 00 00 01
KRUP   DEF    0B,0B,0B,1B KRUP: 00 | 00 00 01, 5th byte shared with KRDN
KRDN   DEF    0B,377B,377B,377B KRDN: 00 | FF FF FF (and 00 from the next byte)
       ORG    13535B     175D hex
* FCON tables: exponent bytes (signed decimal beside them) and 4-byte power-of-ten mantissas.
FCTAB  DEF    6B,255B,74B,24B,314B,356B,372B,120B signed: 6 -83 60 20 -52 -18 -6 80
       DEF    301B,351B,65B,23B,7B,127B,36B,13B signed: -63 -23 53 19 7 87 30 11
       DEF    32B,12B,3B,363B,367B,372B,375B,1B signed: 26 10 3 -13 -9 -6 -3 1
       DEF    4B,7B,12B,16B,3B,3B,3B,3B signed: 4 7 10 14 3 3 3 3
       DEF    3B,2B,2B,2B,1B,1B,1B,0B signed: 3 2 2 2 1 1 1 0
       DEF    0B,0B,377B,377B,377B,377B,376B,376B signed: 0 0 -1 -1 -1 -1 -2 -2
       DEF    376B,375B,375B,375B,374B,374B,374B,0B signed: -2 -3 -3 -3 -4 -4 -4 0
       DEF    0B,0B,0B,0B signed: 0 0 0 0
FCPWR  DEF    0B,152B,351B,34B,122B,157B,5B,265B see the power-of-ten notes in the README
       DEF    235B,172B,22B,0B,0B,172B,231B,202B see the power-of-ten notes in the README
       DEF    71B,166B,17B,45B,77B,153B,137B,312B see the power-of-ten notes in the README
       DEF    153B,150B,333B,213B,214B,101B,211B,67B see the power-of-ten notes in the README
       DEF    114B,121B,353B,205B,37B,146B,146B,146B see the power-of-ten notes in the README
       DEF    146B,100B,0B,0B,0B,120B,0B,0B see the power-of-ten notes in the README
       DEF    0B,144B,0B,0B,0B,175B,0B,0B see the power-of-ten notes in the README
       DEF    0B,116B,40B,0B,0B,0B,0B,2B see the power-of-ten notes in the README
       DEF    237B,0B,0B,0B,103B see the power-of-ten notes in the README
       END
