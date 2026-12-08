* ================================================================================================
* The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON): Intel 8008 port
* ================================================================================================
* Original work © Datapoint Corporation, 1971–72; included as a reconstruction component
* (not covered by the MIT licence of 8008 Basic; see NOTICE). Ported to the Intel 8008 for
* 8008 Basic.
*
* This file is the same program as fp-package.asm, written in the MCS-8 assembly language of the
* 8008 (asm8008, Intel MCS-8 user's manual Rev 4, Appendix II): LrI for LA/LB.., ADI..CPI for the
* immediates, RLC/RRC for SLC/SRC, CAL and RET. It assembles to the original bytes with exactly two
* changes, both parity-conditional instructions:
*   1093 hex  JTP -> JFP   (the normalisation test in NORM)
*   16BE hex  RTP -> RFP   (the normalisation test in FCON)
* The Datapoint 2200 sets its parity flip-flop for an ODD number of one bits; the 8008 sets P for an
* EVEN number. Every other instruction of the package has the same encoding and the same flags on
* both processors. The package uses no 2200 Version II instruction, no I/O and no CTOS routine.
*
* Load address: as on the tape, 0200-17DD hex, workspace on page 17 hex (1700-174D) and FTRANS
* temporaries at 0225-0244 hex. 0C1F-0D01 hex is free (BASCAL's own code in the original).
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
