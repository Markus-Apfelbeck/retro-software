. ================================================================================================
. The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON), as linked into BASCAL
. ================================================================================================
. Original work (c) Datapoint Corporation, 1971-72; reproduced and annotated as a scientific
. analysis of a historic work.
.
. Source: BASCAL, CTOS file 7 on the DDHF collection's (Dansk Datahistorisk Forening) cassette
. 0000435 side A ("Demo"), bitsavers bits/Datapoint/cassetteDumps_DDHF, tape image SHA-256
. ab25800e57b26f961a5c0d6bb019526b69f1245d1426dddb72843d5e9a200149. Load addresses as on the tape.
. Analysis and comments: the Calculator SIM project, December 2026. See README.md.
.
. Syntax: Datapoint 2200 assembler, Programmers' Manual (August 1971), Section 4, pp. 4-1 to 4-4:
. "." starts a comment line; labels of up to six characters in column 1; numbers with a leading
. zero are octal; HL and DE load L then H (E then D) with a symbol's value; SET sets the location;
. SK skips; DC and DA define bytes and addresses.
.
. Number format: 5-byte working values, exponent first (two's complement), then a 4-byte two's
. complement mantissa with the binary point after the sign bit, normalised so that the sign bit
. and bit 30 differ. Stored values are 4 bytes (the low mantissa byte dropped). Zero: exponent 0200.
.
. Not in this listing: BASCAL's own code inside the package area (06037-06401 octal, 0C1F-0D01 hex),
. reached only through the vector slot VBASC.
.
. Workspace and other symbols outside the assembled ranges
T0224  EQU    01044
TFLAG  EQU    01045      FTRANS: COS offset / sign flags
TERR   EQU    01046      FTRANS: error flag
TINT   EQU    01051      FTRANS: 16-bit integer (high, low)
TA     EQU    01054      FTRANS temporary (5 bytes)
TB     EQU    01061      FTRANS temporary (5 bytes)
TC     EQU    01066      FTRANS temporary (5 bytes)
TD     EQU    01073      FTRANS temporary (5 bytes)
TE     EQU    01100      FTRANS temporary (5 bytes)
FCST   EQU    04466      FCON parser: current state address (high, low)
EOVF   EQU    013400     FPAK error flag: overflow
EDV0   EQU    013402     FPAK error flag: divide by zero
FAC    EQU    013403     floating accumulator: exponent
FACM   EQU    013404     FAC mantissa, high byte
FACM1  EQU    013405     FAC mantissa, byte 2
FACG   EQU    013407     FAC mantissa, byte 4 (guard)
R1     EQU    013410     register R1: exponent
R1M    EQU    013411     R1 mantissa
R1G    EQU    013414     R1 guard byte
R2     EQU    013415     register R2: exponent
R2M    EQU    013416     R2 mantissa
R2G    EQU    013421     R2 guard byte
R3     EQU    013422     register R3: exponent
SUBFL  EQU    013427     ADD/SUB: subtract flag; DIV: quotient exponent
QBYTE  EQU    013430     DIV: quotient byte being built; MUL: multiplier byte
BITCT  EQU    013431     DIV/MUL: bit counter
NEGF   EQU    013432     NEGX: skip-normalise flag
SGNB   EQU    013434     DIV/MUL: sign byte of the memory operand
XMODE  EQU    013445     precision mode: 0 stored (round), 1 extended
CARIN  EQU    013446     MADD: carry in
NBYT   EQU    013447     active mantissa width in bytes
OVFL   EQU    013450     MADD: overflow out
OPADR  EQU    013451     saved operand address (high, low)
FCV    EQU    013516     FCON: value being built (5 bytes)
FCDP   EQU    013523     FCON: decimal places
FCEX   EQU    013525     FCON: decimal exponent
FCSGN  EQU    013526     FCON: sign of the value
FCK    EQU    013527     FCON: table index
W17A5  EQU    013645
       SET    01000      0200 hex
. ------------------------------------------------------------------------------------------------
. VATAN: Vector: ATAN2
. Entry vector of the transcendental package. ATAN2: x in FAC, y at (H:L).
. Goes to: ATAN2
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
. The six function entries, then the five error-branch setters (D:E = handler).
VATAN  JMP    ATAN2      Two-argument arctangent
. ------------------------------------------------------------------------------------------------
. VCOS: Vector: COS
. COS of FAC.
. Goes to: COS
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
VCOS   JMP    COS        Cosine
. ------------------------------------------------------------------------------------------------
. VEXP: Vector: EXP
. EXP of FAC.
. Goes to: EXP
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
VEXP   JMP    EXP        Exponential
. ------------------------------------------------------------------------------------------------
. VLOG: Vector: LOG
. Natural logarithm of FAC.
. Goes to: LOG
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
VLOG   JMP    LOG        Natural logarithm
. ------------------------------------------------------------------------------------------------
. VSIN: Vector: SIN
. SIN of FAC.
. Goes to: SIN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VSIN   JMP    SIN        Sine
. ------------------------------------------------------------------------------------------------
. VSQRT: Vector: SQRT
. Square root of FAC.
. Goes to: SQRT
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
VSQRT  JMP    SQRT       Square root
. ------------------------------------------------------------------------------------------------
. VEATN: Vector: set the ATAN(0,0) branch
. D:E = handler address.
. Goes to: SETAT
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VEATN  JMP    SETAT      Set the ATAN(0,0) slot
. ------------------------------------------------------------------------------------------------
. VESC: Vector: set the SIN/COS range branch
. D:E = handler address.
. Goes to: SETSC
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VESC   JMP    SETSC      Set the SIN/COS range slot
. ------------------------------------------------------------------------------------------------
. VEEXP: Vector: set the EXP overflow branch
. D:E = handler address.
. Goes to: SETEX
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VEEXP  JMP    SETEX      Set the EXP overflow slot
. ------------------------------------------------------------------------------------------------
. VELOG: Vector: set the LOG domain branch
. D:E = handler address.
. Goes to: SETLG
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VELOG  JMP    SETLG      Set the LOG domain slot
. ------------------------------------------------------------------------------------------------
. VESC2: Vector: set the SIN/COS range branch (second slot, same target as 0215)
. D:E = handler address.
. Goes to: SETSC
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VESC2  JMP    SETSC      Set the SIN/COS range slot
. ------------------------------------------------------------------------------------------------
. VESQR: Vector: set the SQRT domain branch
. D:E = handler address.
. Goes to: SETSQ
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VESQR  JMP    SETSQ      Set the SQRT domain slot
       SET    01105      0245 hex
. ------------------------------------------------------------------------------------------------
. XATN: Error slot: ATAN(0,0)
. A JMP whose address the setter replaces. Default: to XRTN.
. Reached from: ATAN2
. Goes to: XRTN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XATN   JMP    XRTN       Default error handler
. ------------------------------------------------------------------------------------------------
. XSC: Error slot: SIN/COS argument out of range
. Default: to XRTN.
. Reached from: SCERR
. Goes to: XRTN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XSC    JMP    XRTN       Default error handler
. ------------------------------------------------------------------------------------------------
. XEXP: Error slot: EXP overflow
. Default: to XRTN.
. Reached from: EXP
. Goes to: XRTN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XEXP   JMP    XRTN       Default error handler
. ------------------------------------------------------------------------------------------------
. XLOG: Error slot: LOG of a value <= 0
. Default: to XRTN.
. Reached from: LOG
. Goes to: XRTN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XLOG   JMP    XRTN       Default error handler
. ------------------------------------------------------------------------------------------------
. XSQR: Error slot: SQRT of a negative value
. Default: to XRTN.
. Reached from: SQRT
. Goes to: XRTN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XSQR   JMP    XRTN       Default error handler
. ------------------------------------------------------------------------------------------------
. XRTN: Default error handler
. A plain RETURN: the error is ignored and control returns to the caller of the function.
. Reached from: XATN, XEXP, XLOG, XSC, XSQR
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XRTN   RETURN
. Constant tables of the functions. Each constant is 5 bytes: the exponent (two's complement),
. then the mantissa (two's complement fraction, binary point after the sign bit), high byte first.
. Value = mantissa * 2^exponent. The exact decimal value of each constant is given beside it.
KZERO  DC     0200,0,0,0,0 = 0  (zero)  [m/2^31 * 2^-128, m = 0]
KONE   DC     01,0100,0,0,0 = 1  (1)  [m/2^31 * 2^1, m = 1073741824]
KTWO   DC     02,0100,0,0,0 = 2  (2)  [m/2^31 * 2^2, m = 1073741824]
KL2E   DC     01,0134,0125,035,0225 = 1.44269504119  (log2(e), EXP argument scale)  [m/2^31 * 2^1, m = 1549082005]
KONE2  DC     01,0100,0,0,0 = 1  (1, EXP series constant term)  [m/2^31 * 2^1, m = 1073741824]
KE1    DC     0,0130,0271,013,0374 = 0.693147180602  (EXP c1 (ln 2))  [m/2^31 * 2^0, m = 1488522236]
KE2    DC     0376,0172,0376,0370,046 = 0.240226511611  (EXP c2 ((ln 2)^2/2, economised))  [m/2^31 * 2^-2, m = 2063530022]
KE3    DC     0374,0161,0254,035,03 = 0.055504061369  (EXP c3)  [m/2^31 * 2^-4, m = 1907105027]
KE4    DC     0372,0116,0313,057,062 = 0.00961837022624  (EXP c4)  [m/2^31 * 2^-6, m = 1321938738]
KE5    DC     0367,0127,0126,0163,0106 = 0.00133266748708  (EXP c5)  [m/2^31 * 2^-9, m = 1465283398]
KE6    DC     0364,0121,0134,0110,062 = 0.000155182793833  (EXP c6)  [m/2^31 * 2^-12, m = 1365002290]
KE7    DC     0360,0166,0264,0347,066 = 1.4150935769e-05  (EXP c7)  [m/2^31 * 2^-16, m = 1991567158]
KE8    DC     0355,0175,0327,0244,0124 = 1.87519716022e-06  (EXP c8)  [m/2^31 * 2^-19, m = 2111284308]
KLN2   DC     0,0130,0271,013,0374 = 0.693147180602  (ln 2, LOG final factor)  [m/2^31 * 2^0, m = 1488522236]
KL1    DC     02,0134,0125,035,0225 = 2.88539008237  (LOG a1 = 2/ln 2)  [m/2^31 * 2^2, m = 1549082005]
KL3    DC     0,0173,034,047,0161 = 0.96179669397  (LOG a3 = 2/(3 ln 2))  [m/2^31 * 2^0, m = 2065442673]
KL5    DC     0,0111,0335,0261,0104 = 0.577078016475  (LOG a5 = 2/(5 ln 2))  [m/2^31 * 2^0, m = 1239265604]
KL7    DC     0377,0151,0205,0330,0252 = 0.41219858313  (LOG a7 = 2/(7 ln 2))  [m/2^31 * 2^-1, m = 1770379434]
KL9    DC     0377,0122,022,0304,0366 = 0.32059889799  (LOG a9 = 2/(9 ln 2))  [m/2^31 * 2^-1, m = 1376961782]
KL11   DC     0377,0103,046,0241,046 = 0.26230818918  (LOG a11 = 2/(11 ln 2))  [m/2^31 * 2^-1, m = 1126605094]
K2PI   DC     0,0121,0174,0301,0267 = 0.636619772296  (2/pi, SIN argument scale)  [m/2^31 * 2^0, m = 1367130551]
KPI2   DC     01,0144,0207,0355,0121 = 1.57079632673  (pi/2: COS offset and SIN s1)  [m/2^31 * 2^1, m = 1686629713]
KS3    DC     0,0255,0121,014,0147 = -0.645964097697  (SIN s3 = -(pi/2)^3/3!)  [m/2^31 * 2^0, m = -1387197337]
KS5    DC     0375,0121,0232,0361,0234 = 0.0796926261391  (SIN s5 = (pi/2)^5/5!)  [m/2^31 * 2^-3, m = 1369108892]
KS7    DC     0371,0263,0113,0115,0223 = -0.0046817533912  (SIN s7)  [m/2^31 * 2^-7, m = -1286910573]
KS9    DC     0364,0124,035,0303,0345 = 0.000160439053275  (SIN s9)  [m/2^31 * 2^-12, m = 1411236837]
KS11   DC     0356,0207,0131,034,0354 = -3.59570689312e-06  (SIN s11 (economised))  [m/2^31 * 2^-18, m = -2024203028]
KS13   DC     0350,0165,0116,0343,0276 = 5.46258699941e-08  (SIN s13 (economised))  [m/2^31 * 2^-24, m = 1968104382]
KPI    DC     02,0144,0207,0355,0121 = 3.14159265347  (pi)  [m/2^31 * 2^2, m = 1686629713]
KPI4   DC     0,0144,0207,0355,0121 = 0.785398163367  (pi/4)  [m/2^31 * 2^0, m = 1686629713]
KTP8   DC     0377,0152,011,0346,0150 = 0.414213562384  (tan(pi/8))  [m/2^31 * 2^-1, m = 1779033704]
KONE3  DC     01,0100,0,0,0 = 1  (1, ATAN series constant term)  [m/2^31 * 2^1, m = 1073741824]
KA3    DC     0377,0252,0252,0252,0252 = -0.333333333489  (ATAN b3 (about -1/3))  [m/2^31 * 2^-1, m = -1431655766]
KA5    DC     0376,0146,0146,0144,036 = 0.199999931967  (ATAN b5 (about 1/5))  [m/2^31 * 2^-2, m = 1717986334]
KA7    DC     0376,0266,0333,0332,036 = -0.142853912199  (ATAN b7 (about -1/7))  [m/2^31 * 2^-2, m = -1227105762]
KA9    DC     0375,0161,0263,075,057 = 0.111035305017  (ATAN b9)  [m/2^31 * 2^-3, m = 1907572015]
KA11   DC     0375,0243,0350,0365,0274 = -0.0899316410068  (ATAN b11)  [m/2^31 * 2^-3, m = -1545013828]
KA13   DC     0375,0107,0161,036,0374 = 0.0697674599942  (ATAN b13)  [m/2^31 * 2^-3, m = 1198595836]
KA15   DC     0374,0262,0313,0317,0165 = -0.0376972000522  (ATAN b15)  [m/2^31 * 2^-4, m = -1295265931]
. ------------------------------------------------------------------------------------------------
. SETSC: Set the SIN/COS range slot
. HL := address field of XSC, then SETSLT.
. Reached from: VESC, VESC2
. Goes to: SETSLT
. Workspace: XSC+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETSC  HL     XSC+1
       JMP    SETSLT     Store D:E as a jump address
. ------------------------------------------------------------------------------------------------
. SETLG: Set the LOG domain slot
. HL := address field of XLOG, then SETSLT.
. Reached from: VELOG
. Goes to: SETSLT
. Workspace: XLOG+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETLG  HL     XLOG+1
       JMP    SETSLT     Store D:E as a jump address
. ------------------------------------------------------------------------------------------------
. SETEX: Set the EXP overflow slot
. HL := address field of XEXP, then SETSLT.
. Reached from: VEEXP
. Goes to: SETSLT
. Workspace: XEXP+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETEX  HL     XEXP+1
       JMP    SETSLT     Store D:E as a jump address
. ------------------------------------------------------------------------------------------------
. SETSQ: Set the SQRT domain slot
. HL := address field of XSQR, then SETSLT.
. Reached from: VESQR
. Goes to: SETSLT
. Workspace: XSQR+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETSQ  HL     XSQR+1
       JMP    SETSLT     Store D:E as a jump address
. ------------------------------------------------------------------------------------------------
. SETAT: Set the ATAN(0,0) slot
. HL := address field of XATN, falls into SETSLT.
. Reached from: VEATN
. Workspace: XATN+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETAT  HL     XATN+1
. ------------------------------------------------------------------------------------------------
. SETSLT: Store D:E as a jump address
. Writes E (low) and D (high) at (H:L) and (H:L)+1. No inc/dec instruction exists on the 2200, so L is
. advanced with LAL/AD 1/LLA.
. Reached from: SETEX, SETLG, SETSC, SETSQ
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETSLT LME
       LAL
       AD     01
       LLA
       LMD
       RETURN
. ------------------------------------------------------------------------------------------------
. LOG: Natural logarithm
. x = m*2^n, m in [0.5,1). z = (m-1)/(m+1). log2 m = z*(a1 + z^2*(a3 + ... + z^2*a11)), a = 2/((2k+1)
. ln 2). Result ln2*(n + log2 m). x <= 0 takes XLOG with FAC unchanged. Extended mode; one final
. rounding.
. Reached from: VLOG
. Goes to: ADDX, DIVX, HORNR, ISZRO, LOD5, MULX, RND24, STO5, SUBX, VFLOT, XLOG
. Workspace: TERR+1, TINT+1, TA, TB, TC, TD, TE, KONE, KLN2, KL1, KL3, KL5, KL7, KL9, KL11, FAC, FACM,
. XMODE
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
. LOG: clear the error flag, test for zero (ISZRO) and for a negative argument (sign of FACM).
LOG    XRA
       HL     TERR+1
       LMA
       CALL   ISZRO      Test the FAC mantissa for zero
       JTZ    L0354
       HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       JFS    L035E
L0354  LA     01
       HL     TERR+1
       LMA
       JMP    XLOG       Error slot: LOG of a value <= 0
. LOG: n := exponent (FLOAT of the sign-extended byte), m := mantissa with exponent 0, in [0.5,1).
L035E  HL     TB         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     FAC        floating accumulator: exponent
       LAM
       HL     TINT+1
       LMA
       ORA
       LB     0
       JFS    L0377
       LB     0377
L0377  LL     051
       LMB
       CALL   VFLOT      Vector: FLOAT
       HL     TC         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LA     01
       LMA
       HL     TB         FTRANS temporary (5 bytes)
       XRA
       LMA
. LOG: z := (m-1)/(m+1), z2 := z*z (TD, TE).
       CALL   LOD5       Load FAC (5 bytes)
       HL     KONE       1
       CALL   ADDX       ADD in the current mode
       HL     TA         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     TB         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       HL     KONE       1
       CALL   SUBX       SUBTRACT in the current mode
       HL     TA         FTRANS temporary (5 bytes)
       CALL   DIVX       DIVIDE in the current mode
       HL     TD         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       HL     TE         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
. LOG: Horner from a11 down to a3 in z^2 (HORNR), then + a1.
       HL     KL11       LOG a11 = 2/(11 ln 2)
       CALL   LOD5       Load FAC (5 bytes)
       HL     TE         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       HL     KL9        LOG a9 = 2/(9 ln 2)
       CALL   HORNR      One Horner step in z^2
       HL     KL7        LOG a7 = 2/(7 ln 2)
       CALL   HORNR      One Horner step in z^2
       HL     KL5        LOG a5 = 2/(5 ln 2)
       CALL   HORNR      One Horner step in z^2
       HL     KL3        LOG a3 = 2/(3 ln 2)
       CALL   HORNR      One Horner step in z^2
       HL     KL1        LOG a1 = 2/ln 2
       CALL   ADDX       ADD in the current mode
. LOG: * z, + n, * ln 2, round.
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       HL     TC         FTRANS temporary (5 bytes)
       CALL   ADDX       ADD in the current mode
       HL     KLN2       ln 2, LOG final factor
       CALL   MULX       MULTIPLY in the current mode
       CALL   RND24      Round to the stored precision
       RETURN
. ------------------------------------------------------------------------------------------------
. HORNR: One Horner step in z^2
. FAC := (FAC + (H:L)) * W0240 (the saved square). Extended mode.
. Reached from: ATAN2, LOG, SINCOS
. Goes to: ADDX, MULX
. Workspace: TE
. Call depth below this entry (static): 7
. ------------------------------------------------------------------------------------------------
HORNR  CALL   ADDX       ADD in the current mode
       HL     TE         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       RETURN
. ------------------------------------------------------------------------------------------------
. EXP: Exponential
. y = x*log2(e). If |y| < 2^-8 the result is exactly 1 (exponent test, no series). If y >= 2^7
. overflow (XEXP) or, for negative y, zero. Else y = n + f, n = floor(y) (by FIX), 0 <= f < 1; 2^f = 1
. + f*(c1 + f*(c2 + ... + f*c8)); the exponent is then increased by n (overflow -> XEXP).
. Reached from: VEXP
. Goes to: ADDX, EADDV, ECMP, EXPHN, ISZRO, MULX, NORM, RND24, SHLSET, STO5, VFIX, VFLOD, XEXP
. Workspace: TERR, TINT, TINT+1, TD, KZERO, KONE, KL2E, KONE2, KE1, KE2, KE3, KE4, KE5, KE6, KE7, KE8,
. FAC, FACM, XMODE
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
. EXP: extended mode; zero gives 1.
EXP    HL     XMODE      precision mode: 0 stored (round), 1 extended
       LA     01
       LMA
       XRA
       HL     TERR       FTRANS: error flag
       LMA
       LL     052        -> TINT+1
       LMA
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L043F
L0437  HL     KONE       1
       CALL   VFLOD      Vector: LOAD
       RETURN
. EXP: y := x * log2(e). If the exponent of y is <= -8 (|y| < 2^-8) the result is exactly 1.
L043F  HL     KL2E       log2(e), EXP argument scale
       CALL   MULX       MULTIPLY in the current mode
       HL     FAC        floating accumulator: exponent
       LAM
       LB     0370
       CALL   ECMP       Exponent compare
       JTZ    L0437
       JTS    L0437
. EXP: an exponent of y >= 8 (|y| >= 128): overflow for positive y (XEXP), zero for negative y.
       HL     FAC        floating accumulator: exponent
       LAM
       LB     010
       CALL   ECMP       Exponent compare
       JTS    L047E
       HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       JTS    L0476
L046C  LA     01
       HL     TERR       FTRANS: error flag
       LMA
       JMP    XEXP       Error slot: EXP overflow
L0476  HL     KZERO      zero
       CALL   VFLOD      Vector: LOAD
       RETURN
. EXP: n := FIX(y) (floor); f := y - n by shifting the integer bits out of the mantissa.
L047E  HL     FAC        floating accumulator: exponent
       LAM
       ORA
       JTS    L04AA
       JTZ    L04AA
       HL     TINT       FTRANS: 16-bit integer (high, low)
       CALL   VFIX       Vector: FIX
       HL     FAC        floating accumulator: exponent
       LBM
       CALL   SHLSET     Shift FAC left by B bits
       XRA
       HL     FAC        floating accumulator: exponent
       LMA
       HL     FACM       FAC mantissa, high byte
       LA     0177
       NDM
       LMA
       CALL   NORM       Normalise and round
. EXP: Horner in f with c8 .. c1, then + 1 and one rounding; finally the exponent += n.
L04AA  HL     TD         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     KE8        EXP c8
       CALL   MULX       MULTIPLY in the current mode
       HL     KE7        EXP c7
       CALL   EXPHN      One Horner step in f
       HL     KE6        EXP c6
       CALL   EXPHN      One Horner step in f
       HL     KE5        EXP c5
       CALL   EXPHN      One Horner step in f
       HL     KE4        EXP c4
       CALL   EXPHN      One Horner step in f
       HL     KE3        EXP c3
       CALL   EXPHN      One Horner step in f
       HL     KE2        EXP c2 ((ln 2)^2/2, economised)
       CALL   EXPHN      One Horner step in f
       HL     KE1        EXP c1 (ln 2)
       CALL   EXPHN      One Horner step in f
       HL     KONE2      1, EXP series constant term
       CALL   ADDX       ADD in the current mode
       CALL   RND24      Round to the stored precision
       HL     TINT+1
       LAM
       HL     FAC        floating accumulator: exponent
       LBM
       CALL   EADDV      Signed byte add with overflow
       JTC    L046C
       HL     FAC        floating accumulator: exponent
       LMA
       RETURN
. ------------------------------------------------------------------------------------------------
. EXPHN: One Horner step in f
. FAC := (FAC + (H:L)) * W023B (f). Extended mode.
. Reached from: EXP
. Goes to: ADDX, MULX
. Workspace: TD
. Call depth below this entry (static): 7
. ------------------------------------------------------------------------------------------------
EXPHN  CALL   ADDX       ADD in the current mode
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       RETURN
. ------------------------------------------------------------------------------------------------
. SQRT: Square root
. Zero gives zero; negative takes XSQR with FAC unchanged. A first guess is built from the halved
. exponent and the top mantissa bits (piecewise linear seed), then exactly three Heron steps (HERON),
. then one rounding (RND24). No convergence test.
. Reached from: VSQRT
. Goes to: CLRFAC, HERON, ISZRO, RND24, SHR1, STO5, XSQR
. Workspace: TERR+2, TINT, TA, TB, FAC, FACM, XMODE, NBYT
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
. SQRT: zero gives zero; a negative argument takes XSQR.
SQRT   HL     TERR+2
       XRA
       LMA
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L0528
       LA     0200
       HL     FAC        floating accumulator: exponent
       LMA
       RETURN
L0528  HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       JFS    L053B
       LA     01
       HL     TERR+2
       LMA
       JMP    XSQR       Error slot: SQRT of a negative value
. SQRT: the first guess: exponent halved (rounded up), mantissa top bits adjusted piecewise.
L053B  LA     04
       HL     NBYT       active mantissa width in bytes
       LMA
       LA     01
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LMA
       HL     TB         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     FAC        floating accumulator: exponent
       LAM
       SRC
       JFC    L055C
       CALL   SHR1       Shift the FAC mantissa right one bit
L055C  HL     FACM       FAC mantissa, high byte
       LAM
       CP     0177
       JTZ    L0578
       CP     077
       JTZ    L056E
       JFS    L0573
L056E  XR     0100
       JMP    L0578
L0573  ND     0376
       SRC
       OR     0100
L0578  HL     TINT       FTRANS: 16-bit integer (high, low)
       LMA
       CALL   CLRFAC     Clear FAC
       HL     TINT       FTRANS: 16-bit integer (high, low)
       LAM
       HL     FACM       FAC mantissa, high byte
       LMA
       HL     TB         FTRANS temporary (5 bytes)
       LAM
       ND     0376
       JFS    L0596
       OR     01
L0596  SRC
       HL     FAC        floating accumulator: exponent
       LMA
. SQRT: exactly three Heron steps, then RND24. There is no convergence test.
       HL     TA         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       CALL   HERON      One Heron step
       CALL   HERON      One Heron step
       CALL   HERON      One Heron step
       CALL   RND24      Round to the stored precision
       RETURN
. ------------------------------------------------------------------------------------------------
. HERON: One Heron step
. y := (x/y + y)/2 with x at W0231 and y at W022C; the halving is an exponent decrement; the lowest
. bit of the extended mantissa is cleared.
. Reached from: SQRT
. Goes to: ADDX, DIVX, EXPSB, LOD5, STO5
. Workspace: TA, TB, FACG
. Call depth below this entry (static): 7
. ------------------------------------------------------------------------------------------------
HERON  HL     TB         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       HL     TA         FTRANS temporary (5 bytes)
       CALL   DIVX       DIVIDE in the current mode
       HL     TA         FTRANS temporary (5 bytes)
       CALL   ADDX       ADD in the current mode
       LA     01
       CALL   EXPSB      Subtract A from the FAC exponent
       HL     FACG       FAC mantissa, byte 4 (guard)
       LAM
       ND     0376
       LMA
       HL     TA         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       RETURN
. ------------------------------------------------------------------------------------------------
. SIN: Sine
. Clears the COS offset flag and enters SINCOS.
. Reached from: VSIN
. Workspace: XMODE
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SIN    LA     01
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LMA
. ------------------------------------------------------------------------------------------------
. SINCOS: Sine kernel
. Range check (exponent of x at most 7, else XSC); an exponent <= -18 returns x unchanged; u = x*2/pi,
. split into quadrant bits and fraction, fold to t in [-1,1], sin = t*(s1 + t^2*(s3 + ... + t^2*s13)),
. one rounding.
. Reached from: COS
. Goes to: ADDX, ECMP, FNEG, HORNR, MULX, NORM, RND24, SCERR, SHL1, SHLSET, STO5
. Workspace: TFLAG, TINT, TD, TE, K2PI, KPI2, KS3, KS5, KS7, KS9, KS11, KS13, FAC, FACM, NBYT
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
. SIN/COS: range test: the exponent of x must be <= 7 (|x| < 128), else XSC with FAC unchanged.
SINCOS XRA
       HL     TFLAG      FTRANS: COS offset / sign flags
       LMA
       HL     FAC        floating accumulator: exponent
       LAM
       LB     010
       CALL   ECMP       Exponent compare
       JFS    SCERR      SIN/COS range error
. SIN/COS: an exponent of x <= -18 (|x| < 2^-18): the result is x itself, returned unrounded.
       HL     FAC        floating accumulator: exponent
       LAM
       LB     0356
       CALL   ECMP       Exponent compare
       RTS
       RTZ
. SIN/COS: u := x * 2/pi. The integer bits of u give the quadrant, the fraction is folded to t in [-1,1].
       HL     K2PI       2/pi, SIN argument scale
       CALL   MULX       MULTIPLY in the current mode
       HL     FAC        floating accumulator: exponent
       LAM
       ORA
       JTZ    L064A
       JTS    L064A
       HL     NBYT       active mantissa width in bytes
       LA     04
       LMA
       HL     FAC        floating accumulator: exponent
       XRA
       LBM
       LMA
       LAB
       SU     01
       LBA
       CALL   SHLSET     Shift FAC left by B bits
       HL     FACM       FAC mantissa, high byte
       LAM
       SLC
       XRM
       LB     0
       JFS    L0636
       LB     01
L0636  HL     TINT       FTRANS: 16-bit integer (high, low)
       LMB
       CALL   SHL1       Shift the FAC mantissa left one bit
       CALL   NORM       Normalise and round
       HL     TINT       FTRANS: 16-bit integer (high, low)
       LAM
       ORA
       CFZ    FNEG       NEGATE
. SIN/COS: t2 := t*t; Horner from s13 down to s3 in t2, then + s1 (pi/2), * t, round.
L064A  HL     TD         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       HL     TE         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     KS13       SIN s13 (economised)
       CALL   MULX       MULTIPLY in the current mode
       HL     KS11       SIN s11 (economised)
       CALL   HORNR      One Horner step in z^2
       HL     KS9        SIN s9
       CALL   HORNR      One Horner step in z^2
       HL     KS7        SIN s7
       CALL   HORNR      One Horner step in z^2
       HL     KS5        SIN s5 = (pi/2)^5/5!
       CALL   HORNR      One Horner step in z^2
       HL     KS3        SIN s3 = -(pi/2)^3/3!
       CALL   HORNR      One Horner step in z^2
       HL     KPI2       pi/2: COS offset and SIN s1
       CALL   ADDX       ADD in the current mode
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       CALL   RND24      Round to the stored precision
       RETURN
. ------------------------------------------------------------------------------------------------
. SCERR: SIN/COS range error
. Sets the FTRANS error flag and jumps to XSC.
. Reached from: SINCOS
. Goes to: XSC
. Workspace: TFLAG
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SCERR  LA     01
       HL     TFLAG      FTRANS: COS offset / sign flags
       LMA
       JMP    XSC        Error slot: SIN/COS argument out of range
. ------------------------------------------------------------------------------------------------
. COS: Cosine
. Sets extended mode, adds pi/2 (KPI2) and continues in SINCOS: COS(x) = SIN(x + pi/2).
. Reached from: VCOS
. Goes to: ADDX, SINCOS
. Workspace: KPI2, XMODE
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
COS    LA     01
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LMA
       HL     KPI2       pi/2: COS offset and SIN s1
       CALL   ADDX       ADD in the current mode
       JMP    SINCOS     Sine kernel
. ------------------------------------------------------------------------------------------------
. ATAN2: Two-argument arctangent
. x = FAC, y = (H:L). Reduces to t = min(|x|,|y|)/max(|x|,|y|); if t > tan(pi/8) uses (t-1)/(t+1) and
. adds pi/4; odd series 1, b3..b15 in t^2; then octant and quadrant fix-up with pi/2 and pi. ATAN(0,0)
. takes XATN with result 0.
. Reached from: VATAN
. Goes to: ADDX, DIVX, EADDV, ESUBV, FNEG, HORNR, ISZRO, LOD5, MULX, NEGX, RND24, STO5, SUBX, VFLOD,
. VFSUB, XATN
. Workspace: T0224, TINT, TINT+1, TINT+2, TA, TA+1, TB, TB+1, TC, TD, TE, KZERO, KONE, KTWO, KPI2,
. KPI, KPI4, KTP8, KONE3, KA3, KA5, KA7, KA9, KA11, KA13, KA15, FAC, FACM, XMODE
. Call depth below this entry (static): 8
. ------------------------------------------------------------------------------------------------
. ATAN2: x is in FAC, the address of y in H:L. Zero cases first: x = 0 gives +/-pi/2, y = 0 gives 0 or pi,
. both zero take XATN.
ATAN2  LDH
       LEL
       HL     TINT       FTRANS: 16-bit integer (high, low)
       LMD
       LL     052        -> TINT+1
       LME
       XRA
       HL     T0224
       LMA
       HL     TA         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     TINT       FTRANS: 16-bit integer (high, low)
       LDM
       LL     052        -> TINT+1
       LLM
       LHD
       CALL   VFLOD      Vector: LOAD
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L06F6
       HL     TA         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       CALL   ISZRO      Test the FAC mantissa for zero
       JTZ    L086C
L06EC  HL     KZERO      zero
       CALL   LOD5       Load FAC (5 bytes)
       JMP    L0845
L06F6  HL     TB         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     TA         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L071E
       HL     KPI2       pi/2: COS offset and SIN s1
       CALL   LOD5       Load FAC (5 bytes)
       CALL   RND24      Round to the stored precision
       HL     TB+1
       LAM
       ORA
       CTS    FNEG       NEGATE
       RETURN
. ATAN2: t := smaller/larger of |x| and |y|; the swap is remembered for the octant fix-up.
L071E  XRA
       HL     TINT+1
       LMA
       LL     053        -> TINT+2
       LMA
       HL     TB         FTRANS temporary (5 bytes)
       LAM
       LL     054        -> TA
       LBM
       CALL   ESUBV      Signed byte subtract with overflow
       JTC    L0876
       LB     01
       CALL   EADDV      Signed byte add with overflow
       JTC    L0876
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LA     01
       LMA
       HL     TB         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       HL     TA         FTRANS temporary (5 bytes)
       CALL   DIVX       DIVIDE in the current mode
       HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       CTS    NEGX       Negate FAC, normalising
       HL     FAC        floating accumulator: exponent
       LAM
       ORA
       JTZ    L0783
       JTS    L0783
       HL     TC         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     KONE       1
       CALL   LOD5       Load FAC (5 bytes)
       HL     TC         FTRANS temporary (5 bytes)
       CALL   DIVX       DIVIDE in the current mode
       HL     TINT+1
       LA     01
       LMA
. ATAN2: if t > tan(pi/8): t := (t-1)/(t+1) and pi/4 is added at the end.
L0783  HL     TC         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     KTP8       tan(pi/8)
       CALL   SUBX       SUBTRACT in the current mode
       HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       JFS    L07A4
       HL     TC         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       JMP    L07CE
L07A4  HL     TC         FTRANS temporary (5 bytes)
       CALL   LOD5       Load FAC (5 bytes)
       HL     KONE       1
       CALL   ADDX       ADD in the current mode
       HL     TC         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     KTWO       2
       CALL   SUBX       SUBTRACT in the current mode
       HL     TC         FTRANS temporary (5 bytes)
       CALL   DIVX       DIVIDE in the current mode
       HL     TINT+2
       LA     01
       LMA
. ATAN2: odd series in t: Horner in t^2 from b15 down to b3, then + 1, * t.
L07CE  HL     TD         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       HL     TE         FTRANS temporary (5 bytes)
       CALL   STO5       Store FAC (5 bytes)
       HL     KA15       ATAN b15
       CALL   MULX       MULTIPLY in the current mode
       HL     KA13       ATAN b13
       CALL   HORNR      One Horner step in z^2
       HL     KA11       ATAN b11
       CALL   HORNR      One Horner step in z^2
       HL     KA9        ATAN b9
       CALL   HORNR      One Horner step in z^2
       HL     KA7        ATAN b7 (about -1/7)
       CALL   HORNR      One Horner step in z^2
       HL     KA5        ATAN b5 (about 1/5)
       CALL   HORNR      One Horner step in z^2
       HL     KA3        ATAN b3 (about -1/3)
       CALL   HORNR      One Horner step in z^2
       HL     KONE3      1, ATAN series constant term
       CALL   ADDX       ADD in the current mode
       HL     TD         FTRANS temporary (5 bytes)
       CALL   MULX       MULTIPLY in the current mode
       HL     TINT+2
       LAM
       ORA
       JTZ    L0832
       HL     KPI4       pi/4
       CALL   ADDX       ADD in the current mode
. ATAN2: octant and quadrant fix-up with pi/4, pi/2 and pi; round.
L0832  HL     TINT+1
       LAM
       ORA
       JTZ    L0845
       CALL   NEGX       Negate FAC, normalising
       HL     KPI2       pi/2: COS offset and SIN s1
       CALL   ADDX       ADD in the current mode
L0845  HL     TA+1
       LAM
       ORA
       JFS    L085F
       HL     KPI        pi
       CALL   VFSUB      Vector: SUBTRACT
       HL     TB+1
       LAM
       ORA
       CFS    FNEG       NEGATE
       RETURN
L085F  HL     TB+1
       LAM
       ORA
       CFS    RND24      Round to the stored precision
       CTS    FNEG       NEGATE
       RETURN
L086C  LA     01
       HL     T0224
       LMA
       JMP    XATN       Error slot: ATAN(0,0)
L0876  ORA
       JFS    L06EC
       HL     KPI2       pi/2: COS offset and SIN s1
       CALL   LOD5       Load FAC (5 bytes)
       CALL   RND24      Round to the stored precision
       JMP    L0845
. ------------------------------------------------------------------------------------------------
. STO5: Store FAC (5 bytes)
. Copies FAC (exponent and 4 mantissa bytes) to (H:L). Used by FTRANS for its temporaries.
. Reached from: ATAN2, EXP, HERON, LOG, SINCOS, SQRT
. Goes to: NXTSW, XCHG
. Workspace: FAC
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
STO5   LC     05
       DE     FAC        floating accumulator: exponent
       CALL   XCHG       Exchange HL and DE
L0890  LBM
       CALL   NXTSW      Advance and swap
       LMB
       CALL   NXTSW      Advance and swap
       LAC
       SU     01
       LCA
       JFZ    L0890
       RETURN
. ------------------------------------------------------------------------------------------------
. LOD5: Load FAC (5 bytes)
. Copies 5 bytes at (H:L) into FAC without clearing the guard byte.
. Reached from: ATAN2, HERON, LOG
. Goes to: MOV5
. Workspace: FAC
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
LOD5   DE     FAC        floating accumulator: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
       SET    04400      0900 hex
. ------------------------------------------------------------------------------------------------
. VFADD: Vector: ADD
. FAC := FAC + (H:L) (stored operand, rounded result).
. Goes to: FADD
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
VFADD  JMP    FADD       ADD
. ------------------------------------------------------------------------------------------------
. VFSUB: Vector: SUBTRACT
. FAC := FAC - (H:L).
. Reached from: ATAN2
. Goes to: FSUB
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
VFSUB  JMP    FSUB       SUBTRACT
. ------------------------------------------------------------------------------------------------
. VFMUL: Vector: MULTIPLY
. FAC := FAC * (H:L).
. Goes to: FMUL
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
VFMUL  JMP    FMUL       MULTIPLY
. ------------------------------------------------------------------------------------------------
. VFDIV: Vector: DIVIDE
. FAC := FAC / (H:L).
. Goes to: FDIV
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
VFDIV  JMP    FDIV       DIVIDE
. ------------------------------------------------------------------------------------------------
. VFLOD: Vector: LOAD
. FAC := (H:L) as a stored value.
. Reached from: ATAN2, EXP
. Goes to: FLOAD
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
VFLOD  JMP    FLOAD      LOAD
. ------------------------------------------------------------------------------------------------
. VFSTO: Vector: STORE
. (H:L) := FAC, 4 bytes.
. Goes to: FSTO4
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
VFSTO  JMP    FSTO4      STORE, 4 bytes
. ------------------------------------------------------------------------------------------------
. VBASC: Vector slot used by BASCAL
. Leads into BASCAL application code (06037 octal), which is outside the package and not part of this
. listing. The slot is where the catalogue's COMPARE would be expected.
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VBASC  DC     0104,037,014
. ------------------------------------------------------------------------------------------------
. VFNEG: Vector: NEGATE
. FAC := -FAC.
. Goes to: FNEG
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
VFNEG  JMP    FNEG       NEGATE
. ------------------------------------------------------------------------------------------------
. VFABS: Vector: ABSOLUTE VALUE
. FAC := |FAC|.
. Goes to: FABS
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
VFABS  JMP    FABS       ABSOLUTE VALUE
. ------------------------------------------------------------------------------------------------
. VFIX: Vector: FIX
. (H:L) := FAC as a 16-bit integer, high byte first, floor; wraps.
. Reached from: EXP
. Goes to: FIX
. Call depth below this entry (static): 3
. ------------------------------------------------------------------------------------------------
VFIX   JMP    FIX        FIX
. ------------------------------------------------------------------------------------------------
. VFLOT: Vector: FLOAT
. FAC := the 16-bit integer at (H:L), high byte first.
. Reached from: LOG
. Goes to: FLOAT
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
VFLOT  JMP    FLOAT      FLOAT
. ------------------------------------------------------------------------------------------------
. VFOUT: Vector: FP to ASCII
. Writes FAC as text at (H:L), one space after it.
. Goes to: FOUT
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
VFOUT  JMP    FOUT       FP to ASCII
. ------------------------------------------------------------------------------------------------
. VFIN: Vector: ASCII to FP
. Reads text at (H:L) into FAC; H:L ends on the terminating character.
. Goes to: FIN
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
VFIN   JMP    FIN        ASCII to FP
. ------------------------------------------------------------------------------------------------
. VSOVF: Vector: set the overflow branch
. D:E = handler address (slot XOVF).
. Goes to: SOVF
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VSOVF  JMP    SOVF       Set the overflow slot
. ------------------------------------------------------------------------------------------------
. VSUNF: Vector: set the underflow branch
. D:E = handler address (slot XUNF).
. Goes to: SUNF
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VSUNF  JMP    SUNF       Set the underflow slot
. ------------------------------------------------------------------------------------------------
. VSDV0: Vector: set the divide-by-zero branch
. D:E = handler address (slot XDIV0).
. Goes to: SDV0
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VSDV0  JMP    SDV0       Set the divide-by-zero slot
. ------------------------------------------------------------------------------------------------
. VSSYN: Vector: set the input syntax branch
. D:E = handler address (the jump in FCSYN).
. Goes to: SSYN
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VSSYN  JMP    SSYN       Set the syntax slot
. ------------------------------------------------------------------------------------------------
. VSTOL: Vector: set the compare tolerance
. A = tolerance; stored with its negative. No routine of this copy reads it.
. Goes to: STOL
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
VSTOL  JMP    STOL       Set the compare tolerance
       SET    04470      0938 hex
. FCON input parser table. Each entry is 5 bytes: the lowest and highest character of a range, the action
. routine (an address, low byte first), and the next state as an offset from 04400 (0900 hex). A state is
. a run of entries ending with the catch-all range 0..0177.
PSTART DC     040,040
       DA     FCNOP      space -> FCNOP, then state PSTART
       DC     PSTART-04400 next state
       DC     '+','+'
       DA     FCNOP      + -> FCNOP, then state PSIGN
       DC     PSIGN-04400 next state
       DC     '-','-'
       DA     FCNEG      - -> FCNEG, then state PSIGN
       DC     PSIGN-04400 next state
PSIGN  DC     '0','9'
       DA     FCDIG      0..9 -> FCDIG, then state PINT
       DC     PINT-04400 next state
       DC     '.','.'
       DA     FCNOP      . -> FCNOP, then state PPOINT
       DC     PPOINT-04400 next state
       DC     0,0177
       DA     FCSYN      any other character -> FCSYN (the number ends here)
       DC     0          no next state
PINT   DC     '0','9'
       DA     FCDIG      0..9 -> FCDIG, then state PINT
       DC     PINT-04400 next state
       DC     '.','.'
       DA     FCNOP      . -> FCNOP, then state PFRAC
       DC     PFRAC-04400 next state
       DC     'E','E'
       DA     FCNOP      E -> FCNOP, then state PEXP
       DC     PEXP-04400 next state
       DC     0,0177
       DA     FCEND      any other character -> FCEND (the number ends here)
       DC     0          no next state
PPOINT DC     '0','9'
       DA     FCFRD      0..9 -> FCFRD, then state PFRAC
       DC     PFRAC-04400 next state
       DC     0,0177
       DA     FCSYN      any other character -> FCSYN (the number ends here)
       DC     0          no next state
PFRAC  DC     '0','9'
       DA     FCFRD      0..9 -> FCFRD, then state PFRAC
       DC     PFRAC-04400 next state
       DC     'E','E'
       DA     FCNOP      E -> FCNOP, then state PEXP
       DC     PEXP-04400 next state
       DC     0,0177
       DA     FCEND      any other character -> FCEND (the number ends here)
       DC     0          no next state
PEXP   DC     '+','+'
       DA     FCNOP      + -> FCNOP, then state PESIGN
       DC     PESIGN-04400 next state
       DC     '-','-'
       DA     FCENG      - -> FCENG, then state PESIGN
       DC     PESIGN-04400 next state
PESIGN DC     '0','9'
       DA     FCEDG      0..9 -> FCEDG, then state PEDIG
       DC     PEDIG-04400 next state
       DC     0,0177
       DA     FCSYN      any other character -> FCSYN (the number ends here)
       DC     0          no next state
PEDIG  DC     '0','9'
       DA     FCEDG      0..9 -> FCEDG, then state PEDIG
       DC     PEDIG-04400 next state
       DC     0,0177
       DA     FCEND      any other character -> FCEND (the number ends here)
       DC     0          no next state
. ------------------------------------------------------------------------------------------------
. SDV0: Set the divide-by-zero slot
. HL := address field of XDIV0, then SETSL2.
. Reached from: VSDV0
. Goes to: SETSL2
. Workspace: XDIV0+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SDV0   HL     XDIV0+1
       JMP    SETSL2     Store D:E as a jump address
. ------------------------------------------------------------------------------------------------
. SOVF: Set the overflow slot
. HL := address field of XOVF, then SETSL2.
. Reached from: VSOVF
. Goes to: SETSL2
. Workspace: XOVF+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SOVF   HL     XOVF+1
       JMP    SETSL2     Store D:E as a jump address
. ------------------------------------------------------------------------------------------------
. SUNF: Set the underflow slot
. HL := address field of XUNF, falls into SETSL2.
. Reached from: VSUNF
. Workspace: XUNF+1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SUNF   HL     XUNF+1
. ------------------------------------------------------------------------------------------------
. SETSL2: Store D:E as a jump address
. As SETSLT, for the FPAK slots.
. Reached from: SDV0, SOVF
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SETSL2 LME
       LAL
       AD     01
       LLA
       LMD
       RETURN
. ------------------------------------------------------------------------------------------------
. STOL: Set the compare tolerance
. TOL := A; NTOL := -(A+1).
. Reached from: VSTOL
. Workspace: TOL
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
STOL   HL     TOL        compare tolerance
       LMA
       AD     01
       XR     0377
       AD     01
       LL     043        -> NTOL
       LMA
       RETURN
. ------------------------------------------------------------------------------------------------
. FSTO4: STORE, 4 bytes
. Copies FAC exponent and the 3 high mantissa bytes to (H:L).
. Reached from: VFSTO
. Goes to: NXTSW, XCHG
. Workspace: FAC
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
FSTO4  LC     04
       DE     FAC        floating accumulator: exponent
       CALL   XCHG       Exchange HL and DE
L09D2  LBM
       CALL   NXTSW      Advance and swap
       LMB
       CALL   NXTSW      Advance and swap
       LAC
       SU     01
       LCA
       JFZ    L09D2
       RETURN
. ------------------------------------------------------------------------------------------------
. FABS: ABSOLUTE VALUE
. Calls FNEG when the mantissa is negative.
. Reached from: VFABS
. Goes to: FNEG
. Workspace: FACM
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
FABS   HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       CTS    FNEG       NEGATE
       RETURN
. ------------------------------------------------------------------------------------------------
. ADDX: ADD in the current mode
. Extended-mode entry used by FTRANS: the precision flag is left as it is.
. Reached from: ATAN2, COS, EXP, EXPHN, HERON, HORNR, LOG, SINCOS
. Goes to: FADD, SAVOP
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
ADDX   CALL   SAVOP      Save the operand address
       XRA
       JMP    L0A02
. ------------------------------------------------------------------------------------------------
. SUBX: SUBTRACT in the current mode
. Extended-mode entry used by FTRANS.
. Reached from: ATAN2, LOG
. Goes to: FSUB, SAVOP
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
SUBX   CALL   SAVOP      Save the operand address
       JMP    L0A13
. ------------------------------------------------------------------------------------------------
. FADD: ADD
. Stored mode (XMODE := 0), subtract flag 0, then ADDSUB.
. Reached from: ADDX, VFADD
. Goes to: ADDSUB, SAVOP
. Workspace: SUBFL, XMODE
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
FADD   CALL   SAVOP      Save the operand address
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       XRA
       LMA
L0A02  HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LMA
       JMP    ADDSUB     Common add/subtract
. ------------------------------------------------------------------------------------------------
. FSUB: SUBTRACT
. Stored mode, subtract flag 1, then ADDSUB.
. Reached from: SUBX, VFSUB
. Goes to: SAVOP
. Workspace: SUBFL, XMODE
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
FSUB   CALL   SAVOP      Save the operand address
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       XRA
       LMA
L0A13  HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LA     01
       LMA
. ------------------------------------------------------------------------------------------------
. ADDSUB: Common add/subtract
. Saves FAC to R3, loads the operand to FAC (cut to 4 bytes in stored mode), negates it for SUB (NEGX,
. normalising). The operand with the smaller exponent is shifted right by the difference (by bytes,
. then bits, through the SHR dispatch); a difference of 26 or more skips the addition. The mantissas
. are added over 4 bytes, the sum normalised (NORM) and, in stored mode, rounded (RND24).
. Reached from: FADD
. Goes to: EDIFF, F2R1, F2R2, F2R3, GETOP, LDOP, MADD, MOV5, NEGX, NORM, R12F, R32R1, R32R2, SHRSET
. Workspace: FAC, R1, R3, SUBFL, CARIN
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
ADDSUB CALL   F2R3       FAC to R3
       CALL   GETOP      Fetch the operand address
       CALL   LDOP       Load the operand into FAC
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LAM
       ORA
       JTZ    L0A2F
       CALL   NEGX       Negate FAC, normalising
. ADD/SUB: compare the exponents; the operand with the smaller one is moved to the shift position.
L0A2F  HL     R3         register R3: exponent
       CALL   EDIFF      Exponent difference
       JTS    L0A42
       CALL   F2R1       FAC to R1
       CALL   R32R2      R3 to R2
       JMP    L0A48
L0A42  CALL   R32R1      R3 to R1
       CALL   F2R2       FAC to R2
. ADD/SUB: d := exponent difference. d < 0 or d >= 26 (032 octal): the smaller operand is ignored entirely.
L0A48  HL     R1         register R1: exponent
       LAM
       LL     015        -> R2
       SUM
       JTS    L0A7E
       CP     032
       JFS    L0A7E
. ADD/SUB: shift the smaller mantissa right by d (whole bytes, then bits, floor) and add over 4 bytes.
       LL     027        -> SUBFL
       LMA
       DE     FAC        floating accumulator: exponent
       LL     015        -> R2
       CALL   MOV5       Copy 5 bytes
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LBM
       LA     04
       LL     047        -> NBYT
       LMA
       CALL   SHRSET     Shift FAC right by B bits
       CALL   F2R2       FAC to R2
       HL     CARIN      MADD: carry in
       LA     01
       LMA
       CALL   MADD       Multi-byte mantissa add
L0A7E  CALL   R12F       R1 to FAC
       CALL   NORM       Normalise and round
       RETURN
. ------------------------------------------------------------------------------------------------
. MULX: MULTIPLY in the current mode
. Extended-mode entry used by FTRANS.
. Reached from: ATAN2, EXP, EXPHN, HORNR, LOG, SINCOS
. Goes to: MULCOM, SAVOP
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
MULX   CALL   SAVOP      Save the operand address
       JMP    MULCOM     Common multiply
. ------------------------------------------------------------------------------------------------
. FMUL: MULTIPLY
. Stored mode, then MULCOM.
. Reached from: VFMUL
. Goes to: SAVOP
. Workspace: XMODE
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
FMUL   CALL   SAVOP      Save the operand address
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       XRA
       LMA
. ------------------------------------------------------------------------------------------------
. MULCOM: Common multiply
. Zero operands give zero. A negative multiplier negates both factors (NEGX, normalising). The
. exponents add (EXPAD, with overflow branch). MANTML forms the product by shift-and-add; NORM and
. RND24 finish.
. Reached from: MULX
. Goes to: CLRER, EXPAD, F2R2, F2R3, GETOP, INCHL, ISZRO, LDOP, MANTML, MOV5, NEGX, NORM, R32R2
. Workspace: FACM, R2, R3
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
. MUL: a zero factor gives zero. A negative multiplier: negate both factors (NEGX normalises them).
MULCOM CALL   ISZRO      Test the FAC mantissa for zero
       RTZ
       CALL   GETOP      Fetch the operand address
       CALL   INCHL      HL := HL + 1
       LAM
       ORA
       JFS    L0AA6
       CALL   NEGX       Negate FAC, normalising
L0AA6  CALL   F2R2       FAC to R2
       CALL   GETOP      Fetch the operand address
       CALL   LDOP       Load the operand into FAC
       CALL   ISZRO      Test the FAC mantissa for zero
       RTZ
       HL     FACM       FAC mantissa, high byte
       LAM
       ORA
       JFS    L0ACD
       DE     R3         register R3: exponent
       HL     R2         register R2: exponent
       CALL   MOV5       Copy 5 bytes
       CALL   NEGX       Negate FAC, normalising
       CALL   R32R2      R3 to R2
. MUL: exponent := sum of the exponents (+1 for the doubling), then the mantissa product MANTML.
L0ACD  CALL   CLRER      Clear the error flags
       HL     R2         register R2: exponent
       LAM
       CALL   EXPAD      Add A to the FAC exponent
       LA     01
       CALL   EXPAD      Add A to the FAC exponent
       CALL   F2R3       FAC to R3
       CALL   MANTML     Mantissa product
       HL     R3         register R3: exponent
       LAM
       LL     03         -> FAC
       LMA
       CALL   NORM       Normalise and round
       RETURN
. ------------------------------------------------------------------------------------------------
. DIVX: DIVIDE in the current mode
. Extended-mode entry used by FTRANS.
. Reached from: ATAN2, HERON, LOG
. Goes to: DIVCOM, SAVOP
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
DIVX   CALL   SAVOP      Save the operand address
       JMP    DIVCOM     Common divide
. ------------------------------------------------------------------------------------------------
. FDIV: DIVIDE
. Stored mode, then DIVCOM.
. Reached from: VFDIV
. Goes to: SAVOP
. Workspace: XMODE
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
FDIV   CALL   SAVOP      Save the operand address
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       XRA
       LMA
. ------------------------------------------------------------------------------------------------
. DIVCOM: Common divide
. 0/x = 0; x/0 takes XDIV0 (EDV0 := 1). The dividend is shifted right one bit over its 3 high mantissa
. bytes (its lowest stored bit is lost) and the quotient exponent raised by one. Restoring division:
. the divisor, negated when the signs agree, is added to the partial remainder; if the sum keeps the
. dividend's sign the quotient bit is 1 and the sum is kept, else the bit is 0 and the old remainder
. is kept; the remainder is shifted left. 4 quotient bytes of 8 bits; the add and shift work over 4,
. 3, 2, then 1 high bytes (NBYT), so low bytes drop out as the quotient grows. A negative quotient is
. negated (NEGX); NORM and RND24 finish.
. Reached from: DIVX
. Goes to: CLRFAC, DIVZ, F2R1, GETOP, INCHL, ISZRO, LDOP, SHR1
. Workspace: FAC, R1G, SGNB
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
. DIV: dividend zero: the result is zero, unless the divisor is zero too (DIVZ).
DIVCOM CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L0B1B
       CALL   GETOP      Fetch the operand address
       CALL   LDOP       Load the operand into FAC
       CALL   ISZRO      Test the FAC mantissa for zero
       JTZ    DIVZ       Divide by zero
       CALL   CLRFAC     Clear FAC
       LA     0200
       HL     FAC        floating accumulator: exponent
       LMA
       RETURN
. DIV: remember both sign bytes; shift the dividend right one bit over its 3 high mantissa bytes
. (NBYT = 3: the lowest stored bit is lost); the shifted dividend is the first partial remainder (R1).
L0B1B  CALL   GETOP      Fetch the operand address
       CALL   INCHL      HL := HL + 1
       LAM
       HL     SGNB       DIV/MUL: sign byte of the memory operand
       LMA
       LL     04         -> FACM
       LAM
       LL     033        -> SGNA
       LMA
       LA     0
       LL     046        -> CARIN
       LMA
       LA     03
       LL     047        -> NBYT
       LMA
       CALL   SHR1       Shift the FAC mantissa right one bit
       CALL   F2R1       FAC to R1
       HL     R1G        R1 guard byte
       XRA
       LMA
       CALL   GETOP      Fetch the operand address
       CALL   LDOP       Load the operand into FAC
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L0B59
. ------------------------------------------------------------------------------------------------
. DIVZ: Divide by zero
. EDV0 := 1, then the XDIV0 slot.
. Reached from: DIVCOM
. Goes to: CLRER, EXPAD, EXPSB, F2R1, F2R2, FCIX4, MADD, MOV5, NEGX, NORM, R12F, R32F, R32R1, SHL1
. Workspace: EDV0, FAC, FACM, R1, R2G, R3, SUBFL, QBYTE, BITCT, NBYT, OVFL
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
DIVZ   LA     01
       HL     EDV0       FPAK error flag: divide by zero
       LMA
       JMP    XDIV0
. DIV: equal signs: negate the divisor, so that adding it reduces the magnitude of the remainder.
L0B59  HL     FACM       FAC mantissa, high byte
       LAM
       LL     011        -> R1M
       XRM
       JTS    L0B73
       LL     010        -> R1
       DE     R3         register R3: exponent
       CALL   MOV5       Copy 5 bytes
       CALL   NEGX       Negate FAC, normalising
       CALL   R32R1      R3 to R1
. DIV: quotient exponent := dividend exponent - divisor exponent + 1. Divisor to R2, NBYT := 4.
L0B73  CALL   CLRER      Clear the error flags
       HL     R1         register R1: exponent
       LBM
       LL     03         -> FAC
       LAM
       LMB
       CALL   EXPSB      Subtract A from the FAC exponent
       LA     01
       CALL   EXPAD      Add A to the FAC exponent
       HL     FAC        floating accumulator: exponent
       LAM
       LL     027        -> SUBFL
       LMA
       CALL   F2R2       FAC to R2
       HL     R2G        R2 guard byte
       XRA
       LMA
       HL     NBYT       active mantissa width in bytes
       LA     04
       LMA
. DIV: one quotient byte: QBYTE := 0, BITCT := 8.
L0B9F  HL     QBYTE      DIV: quotient byte being built; MUL: multiplier byte
       LB     0
       LMB
       LB     010
       LL     031        -> BITCT
       LMB
. DIV: one quotient bit: FAC := R1 + R2 (over NBYT bytes); QBYTE rotated left.
. If the sum has the dividend's sign the bit is 1 and the sum becomes the remainder; else the bit is 0.
L0BAB  CALL   MADD       Multi-byte mantissa add
       HL     QBYTE      DIV: quotient byte being built; MUL: multiplier byte
       LAM
       SLC
       LMA
       LL     033        -> SGNA
       LAM
       LL     04         -> FACM
       XRM
       JTS    L0BCF
       CALL   SHL1       Shift the FAC mantissa left one bit
       CALL   F2R1       FAC to R1
       HL     QBYTE      DIV: quotient byte being built; MUL: multiplier byte
       LAM
       AD     01
       LMA
       JMP    L0BD8
. DIV: bit 0: restore the old remainder. Either way the remainder is shifted left one bit (SHL1) into R1.
L0BCF  CALL   R12F       R1 to FAC
       CALL   SHL1       Shift the FAC mantissa left one bit
       CALL   F2R1       FAC to R1
L0BD8  HL     BITCT      DIV/MUL: bit counter
       LAM
       SU     01
       LMA
       JFZ    L0BAB
. DIV: store the quotient byte at R3M + (4 - NBYT); NBYT := NBYT - 1, so the next byte works on one byte
. less: the low bytes of the remainder and divisor drop out.
       LL     030        -> QBYTE
       LBM
       XRA
       LL     047        -> NBYT
       LA     027
       SUM
       LLA
       LMB
       LL     047        -> NBYT
       LAM
       SU     01
       JTZ    L0BFD
       JTS    L0BFD
       LMA
       JMP    L0B9F
. DIV: FAC := quotient with the saved exponent; a negative quotient is negated (NEGX), else NORM + RND24.
L0BFD  CALL   R32F       R3 to FAC
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LAM
       LL     03         -> FAC
       LMA
       LL     033        -> SGNA
       LAM
       LL     034        -> SGNB
       XRM
       JFS    L0C15
       CALL   NEGX       Negate FAC, normalising
       RETURN
L0C15  HL     OVFL       MADD: overflow out
       XRA
       LMA
       CALL   NORM       Normalise and round
       RETURN
       SET    06402      0D02 hex
. ------------------------------------------------------------------------------------------------
. FLOAT: FLOAT
. FAC := the 16-bit integer (high byte first) at (H:L): mantissa bytes D,E, exponent 15, then NORM.
. Reached from: VFLOT
. Goes to: CLRFAC, GETOP, INCHL, NORM, SAVOP
. Workspace: FACM1
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
. FLOAT: the two bytes at (H:L) become the two high mantissa bytes; exponent 15; NORM.
FLOAT  CALL   SAVOP      Save the operand address
       CALL   CLRFAC     Clear FAC
       CALL   GETOP      Fetch the operand address
       LDM
       CALL   INCHL      HL := HL + 1
       LEM
       HL     FACM1      FAC mantissa, byte 2
       LME
       LL     04         -> FACM
       LMD
       LA     017
       LL     03         -> FAC
       LMA
       XRA
       LL     050        -> OVFL
       LMA
       LL     045        -> XMODE
       LMA
       CALL   NORM       Normalise and round
       RETURN
. ------------------------------------------------------------------------------------------------
. FIX: FIX
. Copies FAC to R3, shifts the mantissa right by 23-exponent bits (SHR dispatch), stores the two high
. mantissa bytes at (H:L), restores FAC. Floor; no range check.
. Reached from: VFIX
. Goes to: F2R3, GETOP, INCHL, R32F, SAVOP, SHLSET, SHRSET
. Workspace: FAC, FACM1
. Call depth below this entry (static): 3
. ------------------------------------------------------------------------------------------------
. FIX: shift a copy of the mantissa right by 23 - exponent; the two bytes that end in FACM1, FACM2 are
. stored at (H:L), (H:L)+1. No range check: values outside 16 bits wrap.
FIX    CALL   SAVOP      Save the operand address
       CALL   F2R3       FAC to R3
       HL     FAC        floating accumulator: exponent
       LBM
       LL     047        -> NBYT
       LC     03
       LMC
       LA     027
       SUB
       JTS    L0D48
       JTZ    L0D4F
       LBA
       CALL   SHRSET     Shift FAC right by B bits
       JMP    L0D4F
L0D48  LBA
       XRA
       SUB
       LBA
       CALL   SHLSET     Shift FAC left by B bits
L0D4F  HL     FACM1      FAC mantissa, byte 2
       LBM
       LL     06         -> FACM2
       LCM
       CALL   GETOP      Fetch the operand address
       LMB
       CALL   INCHL      HL := HL + 1
       LMC
       CALL   R32F       R3 to FAC
       RETURN
       SET    06553      0D6B hex
. ------------------------------------------------------------------------------------------------
. FLOAD: LOAD
. Stored mode, then LDOP.
. Reached from: R32R2, VFLOD
. Goes to: GETOP, SAVOP
. Workspace: XMODE
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
FLOAD  CALL   SAVOP      Save the operand address
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       XRA
       LMA
       CALL   GETOP      Fetch the operand address
. ------------------------------------------------------------------------------------------------
. LDOP: Load the operand into FAC
. Copies 5 bytes from (H:L) to FAC; in stored mode (XMODE = 0) clears the guard byte, so a stored
. value is "5 bytes with the last ignored".
. Reached from: ADDSUB, DIVCOM, MULCOM
. Goes to: MOV5
. Workspace: FAC, XMODE
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
LDOP   DE     FAC        floating accumulator: exponent
       CALL   MOV5       Copy 5 bytes
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LAM
       ORA
       RFZ
       LL     07         -> FACG
       LMA
       RETURN
. ------------------------------------------------------------------------------------------------
. CLRFAC: Clear FAC
. Five zero bytes into FAC (the caller then sets the zero exponent 200 octal).
. Reached from: DIVCOM, FCNOP, FLOAT, SQRT
. Goes to: INCHL
. Workspace: FAC
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
CLRFAC LC     04
       LB     0
       HL     FAC        floating accumulator: exponent
L0D91  LMB
       CALL   INCHL      HL := HL + 1
       LAC
       SU     01
       LCA
       JFS    L0D91
       RETURN
. ------------------------------------------------------------------------------------------------
. ISZRO: Test the FAC mantissa for zero
. Z set when all four mantissa bytes are zero.
. Reached from: ATAN2, DIVCOM, EXP, FOUT, LOG, MULCOM, NORM, SQRT
. Workspace: FACM
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
ISZRO  LC     04
       HL     FACM       FAC mantissa, high byte
L0DA3  LAM
       ORA
       RFZ
       LAL
       AD     01
       LLA
       LAC
       SU     01
       LCA
       JFZ    L0DA3
       RETURN
. ------------------------------------------------------------------------------------------------
. SHRSET: Shift FAC right by B bits
. Points the two dispatch CALLs (SHRCL, SHLCL) at the right-shift workers, then SHIFT. B >= 8 moves
. whole bytes, the rest bit by bit.
. Reached from: ADDSUB, FIX, FOUT
. Goes to: BYTSHR, SHIFT, SHL1, SHR1
. Workspace: SHRCL+1
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
SHRSET DE     BYTSHR     Move the mantissa one byte right
       HL     SHRCL+1
       LME
       LL     055        -> SHRCL+2
       LMD
       DE     SHR1       Shift the FAC mantissa right one bit
       LL     062        -> SHLCL+1
       LME
       LL     063        -> SHLCL+2
       LMD
       JMP    SHIFT      Shift dispatcher
. ------------------------------------------------------------------------------------------------
. SHLSET: Shift FAC left by B bits
. As SHRSET, with the left-shift workers.
. Reached from: EXP, FIX, SINCOS
. Goes to: BYTSHR, SHL1, SHR1
. Workspace: L0E3E, SHRCL+1
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
SHLSET DE     L0E3E
       HL     SHRCL+1
       LME
       LL     055        -> SHRCL+2
       LMD
       DE     SHL1       Shift the FAC mantissa left one bit
       LL     062        -> SHLCL+1
       LME
       LL     063        -> SHLCL+2
       LMD
. ------------------------------------------------------------------------------------------------
. SHIFT: Shift dispatcher
. While B >= 8: one byte move through SHRCL; then B single-bit shifts through SHLCL... (the two RAM
. CALLs carry the worker addresses).
. Reached from: FCIX4, SHRSET
. Goes to: BYTSHR, FCIX4, SHL1, SHR1
. Workspace: SUBFL
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
SHIFT  LAB
       ORA
       JTS    L0E15
       JTZ    L0E15
L0DE9  SU     010
       JTS    L0DFE
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LMA
       JMP    SHRCL
L0DF6  HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LAM
       JMP    L0DE9
L0DFE  AD     010
       JTZ    L0E15
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
L0E07  LMA
       JMP    SHLCL
L0E0B  HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LAM
       SU     01
       JFZ    L0E07
L0E15  RETURN
. ------------------------------------------------------------------------------------------------
. BYTSHR: Move the mantissa one byte right
. Over NBYT bytes, with sign fill.
. Reached from: MANTML, SHIFT, SHLSET, SHRSET
. Goes to: ADDHL, INCHL, NXTSW
. Workspace: FACM, NBYT
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
BYTSHR HL     NBYT       active mantissa width in bytes
       LAM
       SU     02
       LL     04         -> FACM
       JTS    L0E35
L0E22  LCA
       CALL   ADDHL      HL := HL + A
       LBM
       CALL   INCHL      HL := HL + 1
       LMB
       HL     FACM       FAC mantissa, high byte
       LAC
       SU     01
       JFS    L0E22
L0E35  LAM
       ORA
       JFS    L0E3C
       LC     0377
L0E3C  LMC
       RETURN
L0E3E  HL     NBYT       active mantissa width in bytes
       LAM
       SU     01
       LCA
       LL     04         -> FACM
       JTZ    L0E63
       DE     FACM       FAC mantissa, high byte
       CALL   INCHL      HL := HL + 1
L0E52  LBM
       CALL   NXTSW      Advance and swap
       LMB
       CALL   NXTSW      Advance and swap
       LAC
       SU     01
       LCA
       JFZ    L0E52
       LHD
       LLE
L0E63  LMC
       RETURN
. ------------------------------------------------------------------------------------------------
. SHL1: Shift the FAC mantissa left one bit
. Over NBYT bytes, from the low byte up.
. Reached from: DIVZ, FCMOD, NORM, SHIFT, SHLSET, SHRSET, SINCOS
. Goes to: ADDHL
. Workspace: FACM, NBYT
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
SHL1   LD     0
       HL     NBYT       active mantissa width in bytes
       LAM
       SU     01
       LCA
L0E6F  LB     0
       HL     FACM       FAC mantissa, high byte
       CALL   ADDHL      HL := HL + A
       LAM
       ORA
       JFS    L0E7F
       LB     01
L0E7F  SLC
       ND     0376
       ORD
       LMA
       LDB
       LAC
       SU     01
       LCA
       JFS    L0E6F
       RETURN
. ------------------------------------------------------------------------------------------------
. SHR1: Shift the FAC mantissa right one bit
. Arithmetic (the sign is kept) over NBYT bytes.
. Reached from: DIVCOM, MANTML, NORM, R32R2, SHIFT, SHLSET, SHRSET, SQRT
. Goes to: INCHL
. Workspace: NBYT
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
SHR1   HL     NBYT       active mantissa width in bytes
       LAM
       SU     01
       LCA
       LL     04         -> FACM
       LD     0
       LB     0
       LAM
       ORA
       JFS    L0EA6
       LD     0200
       JMP    L0EA6
L0EA5  LAM
L0EA6  LB     0
       SRC
       JFC    L0EAE
       LB     0200
L0EAE  ND     0177
       ORD
       LMA
       LDB
       CALL   INCHL      HL := HL + 1
       LAC
       SU     01
       LCA
       JFS    L0EA5
       RETURN
. ------------------------------------------------------------------------------------------------
. MANTML: Mantissa product
. acc := 0; for each multiplier byte from the lowest, for each bit from the lowest: if set, add the
. multiplicand over the active high bytes (one more byte per multiplier byte); shift the accumulator
. right one bit (SHR1). A zero multiplier byte is skipped as one byte move (BYTSHR).
. Reached from: FCMOD, MULCOM
. Goes to: BYTSHR, F2R1, MADD, MOV5, R12F, SHR1
. Workspace: R1, SUBFL, QBYTE, BITCT, NBYT, OVFL
. Call depth below this entry (static): 3
. ------------------------------------------------------------------------------------------------
. MANTML: the multiplicand is in R1 (copied from FAC), the multiplier in R3; the accumulator is FAC.
MANTML XRA
       HL     OVFL       MADD: overflow out
       LMA
       LA     0
       LL     046        -> CARIN
       LMA
       LL     015        -> R2
       DE     R1         register R1: exponent
       CALL   MOV5       Copy 5 bytes
       LL     011
       XRA
       LMA
       CALL   R12F       R1 to FAC
       LA     01
       HL     NBYT       active mantissa width in bytes
       LMA
L0EE0  LCA
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LAL
       SUC
       LLA
       LBM
       LL     047        -> NBYT
       LAM
       AD     01
       LMA
       LAB
       ORA
       JFZ    L0F08
       CALL   BYTSHR     Move the mantissa one byte right
       CALL   F2R1       FAC to R1
       HL     NBYT       active mantissa width in bytes
       LAM
       CP     04
       JTZ    L0EE0
       JTS    L0EE0
       RETURN
. MANTML: 8 bits of one multiplier byte, lowest first: if set, add the multiplicand over the active bytes;
. then shift the accumulator right one bit.
L0F08  HL     QBYTE      DIV: quotient byte being built; MUL: multiplier byte
       LMA
       LL     031        -> BITCT
       LB     010
       LMB
L0F12  ND     01
       JTZ    L0F2A
       HL     NBYT       active mantissa width in bytes
       LAM
       SU     01
       LMA
       CALL   MADD       Multi-byte mantissa add
       HL     NBYT       active mantissa width in bytes
       LAM
       AD     01
       LMA
L0F2A  CALL   SHR1       Shift the FAC mantissa right one bit
       HL     OVFL       MADD: overflow out
       LAM
       LB     0
       LMB
       SRC
       LL     04         -> FACM
       XRM
       LMA
       CALL   F2R1       FAC to R1
       HL     BITCT      DIV/MUL: bit counter
       LAM
       SU     01
       LMA
       JTZ    L0F53
       JTS    L0F53
       LL     030        -> QBYTE
       LAM
       SRC
       LMA
       JMP    L0F12
L0F53  HL     NBYT       active mantissa width in bytes
       LAM
       CP     04
       JTZ    L0EE0
       JTS    L0EE0
       RETURN
. ------------------------------------------------------------------------------------------------
. EADDV: Signed byte add with overflow
. A := A + B; carry set on two's-complement overflow (computed from the operand and result signs with
. SRC/SLC).
. Reached from: ATAN2, ESUBV, EXP, EXPAD, FCEDG, MADD
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
EADDV  LCA
       XRB
       LEA
       LAC
       ADB
       LCA
       LA     0
       AC     0
       SRC
       XRE
       XRC
       SLC
       LAC
       RETURN
. ------------------------------------------------------------------------------------------------
. ESUBV: Signed byte subtract with overflow
. A := A - B via EADDV; the case B = -128 is done in two steps.
. Reached from: ATAN2, ECMP, EXPSB
. Goes to: EADDV
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
ESUBV  LCA
       XRA
       SUB
       LBA
       CP     0200
       LAC
       JFZ    L0F85
       LB     0177
       CALL   EADDV      Signed byte add with overflow
       JTC    L0F88
       LB     01
L0F85  CALL   EADDV      Signed byte add with overflow
L0F88  RETURN
. ------------------------------------------------------------------------------------------------
. EDIFF: Exponent difference
. A := (H:L) - FAC exponent, sign-corrected on overflow.
. Reached from: ADDSUB
. Workspace: FAC
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
EDIFF  LBM
       HL     FAC        floating accumulator: exponent
       LAM
. ------------------------------------------------------------------------------------------------
. ECMP: Exponent compare
. A := A - B with the sign flip on overflow, for comparisons.
. Reached from: EXP, FCEND, FOUT, SINCOS
. Goes to: ESUBV
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
ECMP   CALL   ESUBV      Signed byte subtract with overflow
       JFC    L0F97
       XR     0200
L0F97  ORA
       RETURN
. ------------------------------------------------------------------------------------------------
. MADD: Multi-byte mantissa add
. R1 := R1 + R2 over NBYT bytes, carry-in CARIN, from the low byte up; OVFL := 1 on two's-complement
. overflow.
. Reached from: ADDSUB, DIVZ, FCMOD, FNEG, MANTML, RND24
. Goes to: ADDHL, EADDV
. Workspace: R1M, R2M, CARIN, OVFL
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
MADD   LD     0
       HL     CARIN      MADD: carry in
       LEM
       LL     047        -> NBYT
       LAM
       SU     01
       LCA
       JTZ    L0FD6
L0FA9  HL     R2M        R2 mantissa
       CALL   ADDHL      HL := HL + A
       LBM
       LAC
       HL     R1M        R1 mantissa
       CALL   ADDHL      HL := HL + A
       LAD
       SRC
       LAM
       ACB
       LD     0
       JFC    L0FC4
       LD     01
L0FC4  LBA
       LAE
       ORA
       JFZ    L0FCE
       LAL
       SU     05
       LLA
L0FCE  LMB
       LAC
       SU     01
       LCA
       JFZ    L0FA9
L0FD6  HL     R2M        R2 mantissa
       LAM
       LL     011        -> R1M
       LBM
       CALL   EADDV      Signed byte add with overflow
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
       CALL   EADDV      Signed byte add with overflow
       LCA
       JTC    L1002
L0FFD  LB     0
       JMP    L1004
L1002  LB     01
L1004  HL     CARIN      MADD: carry in
       LAM
       LL     04         -> FACM
       ORA
       JTZ    L1013
       LAL
       AD     05
       LLA
L1013  LMC
       HL     OVFL       MADD: overflow out
       LMB
       RETURN
. ------------------------------------------------------------------------------------------------
. NEGX: Negate FAC, normalising
. One's complement of the 4 mantissa bytes plus one (KONEL), then NORM when NEGF = 0.
. Reached from: ADDSUB, ATAN2, DIVZ, MULCOM
. Goes to: FNEG
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
NEGX   XRA
       JMP    L102B
. ------------------------------------------------------------------------------------------------
. NEGX1: Negate FAC, flag set
. As NEGX with NEGF := 1 (no final normalisation).
. Reached from: R32R2
. Goes to: FNEG
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
NEGX1  LA     01
       JMP    L1024
. ------------------------------------------------------------------------------------------------
. FNEG: NEGATE
. Stored mode, then NEGX.
. Reached from: ATAN2, FABS, FCEND, FOUT, NEGX, NEGX1, SINCOS, VFNEG
. Goes to: F2R1, INCHL, MADD, MOV5, NORM
. Workspace: R2, NEGF, XMODE, NBYT, KONEL
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
FNEG   XRA
L1024  LB     0
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LMB
L102B  HL     NEGF       NEGX: skip-normalise flag
       LMA
       LC     04
       LL     04         -> FACM
L1034  LAM
       XR     0377
       LMA
       CALL   INCHL      HL := HL + 1
       LAC
       SU     01
       LCA
       JFZ    L1034
       CALL   F2R1       FAC to R1
       DE     R2         register R2: exponent
       HL     KONEL      constant: +1 in the lowest mantissa byte (for NEGX)
       CALL   MOV5       Copy 5 bytes
       LA     04
       HL     NBYT       active mantissa width in bytes
       LMA
       LA     0
       LL     046        -> CARIN
       LMA
       CALL   MADD       Multi-byte mantissa add
       HL     NEGF       NEGX: skip-normalise flag
       LAM
       ORA
       CTZ    NORM       Normalise and round
       RETURN
       SET    010155     106D hex
. ------------------------------------------------------------------------------------------------
. NORM: Normalise and round
. Clears the error flags. If the last add overflowed (OVFL) shifts right one bit, flips the sign and
. raises the exponent. Zero gets the exponent 200 octal. Otherwise shifts left until the sign bit and
. bit 30 differ (the parity test on the top two bits: on the 2200 "parity odd" means they differ; on
. an 8008 the test must be inverted), lowering the exponent (underflow branch on wrap). In stored mode
. continues into RND24.
. Reached from: ADDSUB, DIVZ, EXP, FCMOD, FLOAT, FNEG, FOUT, MULCOM, RND24, SINCOS
. Goes to: CLRER, EXPAD, EXPSB, ISZRO, SHL1, SHR1
. Workspace: FAC, FACM, XMODE, NBYT
. Call depth below this entry (static): 3
. ------------------------------------------------------------------------------------------------
. NORM: clear the error flags; NBYT := 4. An overflow of the last add (OVFL) is undone first (at L10A1).
NORM   CALL   CLRER      Clear the error flags
       LA     04
       HL     NBYT       active mantissa width in bytes
       LMA
       LL     050        -> OVFL
       LAM
       ORA
       JFZ    L10A1
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L108C
       HL     FAC        floating accumulator: exponent
       LC     0200
       LMC
       RETURN
. NORM: the normalisation loop. Normalised means the sign bit and bit 30 differ.
L108C  HL     FACM       FAC mantissa, high byte
       LAM
. The parity test (see the 2200/8008 note): JTP on the 2200, JFP in the 8008 port.
       ND     0300
. NORM: after ND 0300 the A register holds the top two mantissa bits. They differ (normalised)
. exactly when A has an ODD number of one bits. The 2200 sets its parity flip-flop for odd parity
. (Reference Manual pp. 2-3, 3-3), so JTP leaves the shift loop. The 8008 sets P for EVEN parity
. (MCS-8 manual p. 8), so the 8008 port uses JFP.
       JTP    L10B3      2200: parity odd = normalised
       CALL   SHL1       Shift the FAC mantissa left one bit
       LA     01
       CALL   EXPSB      Subtract A from the FAC exponent
       JMP    L108C
. NORM: overflow of the last add: shift right one bit, flip the sign bit back, exponent + 1, then round.
L10A1  XRA
       LMA
       CALL   SHR1       Shift the FAC mantissa right one bit
       HL     FACM       FAC mantissa, high byte
       LAM
       XR     0200
       LMA
       LA     01
       CALL   EXPAD      Add A to the FAC exponent
. NORM: in extended mode (XMODE <> 0) stop here; in stored mode continue into RND24.
L10B3  HL     XMODE      precision mode: 0 stored (round), 1 extended
       LAM
       ORA
       RFZ
. ------------------------------------------------------------------------------------------------
. RND24: Round to the stored precision
. g := guard byte; guard := 0. If g >= 200 octal adds KRUP (+1 unit of the 24-bit mantissa) when FAC
. is positive, KRDN (-1 unit) when negative. An overflow re-normalises (NORM), which rounds again.
. Reached from: ATAN2, EXP, FCEND, LOG, SINCOS, SQRT
. Goes to: F2R1, MADD, MOV5, NORM
. Workspace: R2, CARIN, NBYT, OVFL, KRUP, KRDN
. Call depth below this entry (static): 3
. ------------------------------------------------------------------------------------------------
. RND24: NBYT := 3 (round on the 3 high mantissa bytes); g := guard byte (FACG); FACG := 0.
. If g < 0200 (the sign of g clear) the truncation stands.
RND24  HL     NBYT       active mantissa width in bytes
       LA     03
       LAM
       LL     07         -> FACG
       LAM
       LB     0
       LMB
       ORA
       RFS
. RND24: negative mantissa: add KRDN (-1 unit); positive: add KRUP (+1 unit).
       LL     04         -> FACM
       LAM
       ORA
       JFS    L10E1
       CALL   F2R1       FAC to R1
       DE     R2         register R2: exponent
       HL     KRDN       constant: -1 unit of the 24-bit mantissa (RND24, negative)
       CALL   MOV5       Copy 5 bytes
       JMP    L10EF
L10E1  CALL   F2R1       FAC to R1
       DE     R2         register R2: exponent
       HL     KRUP       constant: +1 unit of the 24-bit mantissa (RND24, positive)
       CALL   MOV5       Copy 5 bytes
. RND24: add over 3 bytes; an overflow goes back to NORM's overflow path, which rounds again.
L10EF  LA     0
       HL     CARIN      MADD: carry in
       LMA
       CALL   MADD       Multi-byte mantissa add
       HL     OVFL       MADD: overflow out
       LAM
       ORA
       RTZ
       HL     NBYT       active mantissa width in bytes
       LA     04
       LMA
       LL     050        -> OVFL
       JMP    L10A1
. ------------------------------------------------------------------------------------------------
. NXTSW: Advance and swap
. HL := HL + 1, then exchange HL and DE (H:L <-> D:E): a copy-loop step.
. Reached from: BYTSHR, FSTO4, MOV5, STO5
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
NXTSW  LAL
       AD     01
       LLE
       LEA
       LAH
       AC     0
       LHD
       LDA
       RETURN
. ------------------------------------------------------------------------------------------------
. XCHG: Exchange HL and DE
. Purpose: not yet annotated.
. Reached from: FSTO4, STO5
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
XCHG   LAL
       LLE
       LEA
       LAH
       LHD
       LDA
       RETURN
. ------------------------------------------------------------------------------------------------
. INCHL: HL := HL + 1
. The 2200 has no increment instruction.
. Reached from: BYTSHR, CLRFAC, DIVCOM, FIX, FLOAT, FNEG, FOUT, MULCOM, SHR1, SYNJMP
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
INCHL  LAL
       AD     01
       LLA
       LAH
       AC     0
       LHA
       RETURN
. ------------------------------------------------------------------------------------------------
. MOV5: Copy 5 bytes
. From (H:L) to (D:E).
. Reached from: ADDSUB, DIVZ, F2R1, F2R2, F2R3, FCDIG, FCMOD, FNEG, FOUT, LDOP, LOD5, MANTML, MULCOM,
. R12F, R32F, R32R1, R32R2, RND24
. Goes to: NXTSW
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
MOV5   LA     05
L1129  LCA
       LBM
       CALL   NXTSW      Advance and swap
       LMB
       CALL   NXTSW      Advance and swap
       LAC
       SU     01
       JFZ    L1129
       RETURN
. ------------------------------------------------------------------------------------------------
. F2R1: FAC to R1
. Purpose: not yet annotated.
. Reached from: ADDSUB, DIVCOM, DIVZ, FCMOD, FNEG, FOUT, MANTML, RND24
. Goes to: MOV5
. Workspace: FAC, R1
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
F2R1   HL     FAC        floating accumulator: exponent
       DE     R1         register R1: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
. ------------------------------------------------------------------------------------------------
. F2R2: FAC to R2
. Purpose: not yet annotated.
. Reached from: ADDSUB, DIVZ, FCMOD, MULCOM, R32R2
. Goes to: MOV5
. Workspace: FAC, R2
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
F2R2   HL     FAC        floating accumulator: exponent
       DE     R2         register R2: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
. ------------------------------------------------------------------------------------------------
. F2R3: FAC to R3
. Purpose: not yet annotated.
. Reached from: ADDSUB, FIX, MULCOM, R32R2
. Goes to: MOV5
. Workspace: FAC, R3
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
F2R3   HL     FAC        floating accumulator: exponent
       DE     R3         register R3: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
. ------------------------------------------------------------------------------------------------
. R12F: R1 to FAC
. Purpose: not yet annotated.
. Reached from: ADDSUB, DIVZ, FCJMP, MANTML
. Goes to: MOV5
. Workspace: FAC, R1
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
R12F   HL     R1         register R1: exponent
       DE     FAC        floating accumulator: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
. ------------------------------------------------------------------------------------------------
. R32F: R3 to FAC
. Purpose: not yet annotated.
. Reached from: DIVZ, FIX
. Goes to: MOV5
. Workspace: FAC, R3
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
R32F   HL     R3         register R3: exponent
       DE     FAC        floating accumulator: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
. ------------------------------------------------------------------------------------------------
. R32R1: R3 to R1
. Purpose: not yet annotated.
. Reached from: ADDSUB, DIVZ
. Goes to: MOV5
. Workspace: R1, R3
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
R32R1  HL     R3         register R3: exponent
       DE     R1         register R1: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
. ------------------------------------------------------------------------------------------------
. R32R2: R3 to R2
. Purpose: not yet annotated.
. Reached from: ADDSUB, MULCOM
. Goes to: F2R2, F2R3, FLOAD, GETOP, MOV5, NEGX1, SHR1
. Workspace: R2, R3, SUBFL
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
R32R2  HL     R3         register R3: exponent
       DE     R2         register R2: exponent
       CALL   MOV5       Copy 5 bytes
       RETURN
L118D  CALL   F2R3       FAC to R3
       CALL   GETOP      Fetch the operand address
       CALL   FLOAD      LOAD
       HL     SUBFL      ADD/SUB: subtract flag; DIV: quotient exponent
       LAM
       ORA
       JFZ    L11A2
       CALL   SHR1       Shift the FAC mantissa right one bit
L11A2  CALL   NEGX1      Negate FAC, flag set
       CALL   F2R2       FAC to R2
       RETURN
. ------------------------------------------------------------------------------------------------
. ADDHL: HL := HL + A
. Purpose: not yet annotated.
. Reached from: BYTSHR, MADD, SHL1
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
ADDHL  ADL
       LLA
       LAH
       AC     0
       LHA
       RETURN
. ------------------------------------------------------------------------------------------------
. SAVOP: Save the operand address
. OPADR := H:L.
. Reached from: ADDX, DIVX, FADD, FDIV, FIN, FIX, FLOAD, FLOAT, FMUL, FOUT, FSUB, MULX, SUBX, SYNJMP
. Workspace: OPADR
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SAVOP  LDH
       LEL
       HL     OPADR      saved operand address (high, low)
       LMD
       LL     052        -> OPADL
       LME
       RETURN
. ------------------------------------------------------------------------------------------------
. GETOP: Fetch the operand address
. H:L := OPADR.
. Reached from: ADDSUB, DIVCOM, FCEND, FCSYN, FIX, FLOAD, FLOAT, FOUT, MULCOM, R32R2, SYNJMP
. Workspace: OPADR
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
GETOP  HL     OPADR      saved operand address (high, low)
       LDM
       LL     052        -> OPADL
       LEM
       LHD
       LLE
       RETURN
. ------------------------------------------------------------------------------------------------
. EXPAD: Add A to the FAC exponent
. With EADDV; on overflow EXPER.
. Reached from: DIVZ, MULCOM, NORM
. Goes to: EADDV, EXPER
. Workspace: FAC
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
EXPAD  HL     FAC        floating accumulator: exponent
       LBM
       CALL   EADDV      Signed byte add with overflow
       LMA
       RFC
       JMP    EXPER      Exponent out of range
. ------------------------------------------------------------------------------------------------
. EXPSB: Subtract A from the FAC exponent
. With ESUBV; on overflow EXPER.
. Reached from: DIVZ, FCMOD, HERON, NORM
. Goes to: ESUBV, EXPER
. Workspace: FAC
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
EXPSB  HL     FAC        floating accumulator: exponent
       LBA
       LAM
       CALL   ESUBV      Signed byte subtract with overflow
       LMA
       RFC
       JMP    EXPER      Exponent out of range
. ------------------------------------------------------------------------------------------------
. EXPER: Exponent out of range
. A wrapped exponent that is negative means overflow (EOVF := 1, XOVF), positive means underflow (EUNF
. := 1, XUNF). The slot is entered by a jump: a handler that returns resumes the interrupted
. operation, which continues with the wrapped exponent.
. Reached from: EXPAD, EXPSB
. Goes to: FCIX4
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
. EXPER: the error flag (EOVF or EUNF), then a jump to the slot. A handler that returns ends this
. subroutine level: the interrupted operation goes on with the wrapped exponent.
EXPER  ORA
       LB     01
       LH     027
       JFS    L11EF
       LL     0          -> EOVF
       LMB
       JMP    XOVF
L11EF  LL     01
       LMB
       JMP    XUNF
. ------------------------------------------------------------------------------------------------
. CLRER: Clear the error flags
. EOVF, EUNF and EDV0 := 0.
. Reached from: DIVZ, MULCOM, NORM
. Workspace: EOVF
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
CLRER  LE     0
       HL     EOVF       FPAK error flag: overflow
       LME
       LL     01         -> EUNF
       LME
       LL     02         -> EDV0
       LME
       RETURN
. ------------------------------------------------------------------------------------------------
. FOUT: FP to ASCII
. Six significant digits. The value is scaled by powers of ten (tables FCPWR) into a 6-digit integer
. and a decimal exponent, then printed as an integer (no point), fixed (0.1 <= |x| < 10^6, trailing
. zeros kept, no leading zero) or E form (d.dddddE[-]n). One space ends the text.
. Reached from: VFOUT
. Goes to: DECHL, ECMP, F2R1, FCIX1, FCIX4, FCMOD, FNEG, GETOP, INCHL, ISZRO, MOV5, NORM, SAVOP,
. SHRSET
. Workspace: FAC, FACM, R2, FCV, FCV+1, FCV+2, FCV+3, FCEX, FCK, FCTAB
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
. FOUT: extended mode; remember and remove the sign.
FOUT   CALL   SAVOP      Save the operand address
       CALL   FCMOD      FCON working mode
       HL     FACM       FAC mantissa, high byte
       LAM
       LL     0126       -> FCSGN
       LMA
       ORA
       JFS    L1218
       CALL   FNEG       NEGATE
L1218  XRA
       HL     FCV+3
       LMA
       CALL   ISZRO      Test the FAC mantissa for zero
       JFZ    L122E
       LA     01
       HL     FCV+3
       LMA
       JMP    L1344
L122E  XRA
       HL     FCK        FCON: table index
       LMA
L1234  HL     FAC        floating accumulator: exponent
       LBM
       LE     0152
       CALL   FCIX1      Table index
       LAM
       LDB
       LHA
       CALL   ECMP       Exponent compare
       JFS    L1268
       LE     0144
       CALL   FCIX1      Table index
       LAM
       HL     FAC        floating accumulator: exponent
       ADM
       LMA
       LE     0147
       CALL   FCIX1      Table index
       LAM
       LL     0121
       ADM
       LMA
       LE     0245
       CALL   FCIX4      Table index x4
       CALL   L1683
       JMP    L1290
L1268  XRA
       SUD
       LBA
       LAH
       CALL   ECMP       Exponent compare
       JFS    L1290
       LE     0136
       CALL   FCIX1      Table index
       LAM
       HL     FAC        floating accumulator: exponent
       ADM
       LMA
       LE     0141
       CALL   FCIX1      Table index
       LAM
       LL     0121
       ADM
       LMA
       LE     0231
       CALL   FCIX4      Table index x4
       CALL   L1683
L1290  HL     FCK        FCON: table index
       LAM
       AD     01
       CP     03
       LMA
       JTS    L1234
       CALL   NORM       Normalise and round
       HL     FAC        floating accumulator: exponent
       LAM
       AD     0206
       LLA
       LAM
       LL     0127       -> FCK
       LMA
L12AC  LBA
       LL     0121
       LAM
       SUB
       LMA
       LE     0164
       CALL   FCIX1      Table index
       LAM
       HL     FAC        floating accumulator: exponent
       ADM
       LMA
       LE     0301
       CALL   FCIX4      Table index x4
       CALL   L1683
       CALL   L16B0
       HL     FAC        floating accumulator: exponent
       LAM
       ORA
       JTS    L12DF
       JTZ    L12DF
       LA     0377
       HL     FCK        FCON: table index
       LMA
       JMP    L12AC
L12DF  LA     04
       HL     FAC        floating accumulator: exponent
       SUM
       LBA
       CALL   SHRSET     Shift FAC right by B bits
       CALL   F2R1       FAC to R1
       HL     FCTAB      FCON: exponent byte tables
       LAM
       AD     01
       ADA
       ADA
       AD     0275
       LLA
       DE     R2         register R2: exponent
       CALL   MOV5       Copy 5 bytes
       CALL   L1679
       HL     FACM       FAC mantissa, high byte
       LAM
       ND     0170
       JTZ    L1315
       HL     FCV+3
       LAM
       AD     01
       LMA
L1315  HL     FCTAB      FCON: exponent byte tables
       LAM
       LL     0121       -> FCV+3
       LBM
       LDB
       CALL   ECMP       Exponent compare
       JTS    L132D
       LA     0377
       LBD
       CALL   ECMP       Exponent compare
       JTS    L1344
L132D  HL     FCV+2
       LA     01
       LMA
       LL     0135       -> FCTAB
       LAM
       SU     02
       LL     0117       -> FCV+1
       LMA
       LB     0377
       LL     0124       -> FCDP+1
       LMB
       JMP    L1357
L1344  HL     FCV+3
       LBM
       LL     0120       -> FCV+2
       LMB
       LL     0135       -> FCTAB
       LAM
       SUB
       LL     0117       -> FCV+1
       LMA
       LL     0124       -> FCDP+1
       XRA
       LMA
L1357  HL     FCTAB      FCON: exponent byte tables
       LAM
       LL     0125       -> FCEX
       LMA
       LL     0126       -> FCSGN
       LAM
       ORA
       JFS    L136B
       LA     055
       CALL   L1462
L136B  HL     FCV+2
       LAM
       SU     01
       LMA
       JTS    L137F
       CALL   L143A
       CALL   L1462
       JMP    L136B
L137F  LL     0124
       LAM
       ORA
       JFS    L1391
       CALL   L143A
       HL     FCV        FCON: value being built (5 bytes)
       LMA
       JMP    L13B6
L1391  HL     FCV+2
       XRA
       LMA
L1397  LL     0117
       LAM
       SU     01
       LMA
       JTS    L142E
       CALL   L143A
       HL     FCV        FCON: value being built (5 bytes)
       LMA
       CP     060
       JFZ    L13B6
       LL     0120       -> FCV+2
       LAM
       AD     01
       LMA
       JMP    L1397
L13B6  LA     056
       CALL   L1462
L13BB  HL     FCV+2
       LAM
       SU     01
       LMA
       JTS    L13CE
       LA     060
       CALL   L1462
       JMP    L13BB
L13CE  HL     FCV        FCON: value being built (5 bytes)
       LAM
       CALL   L1462
L13D6  HL     FCV+1
       LAM
       SU     01
       LMA
       JTS    L13EA
       CALL   L143A
       CALL   L1462
       JMP    L13D6
L13EA  LL     0124
       LAM
       ORA
       JFS    L142E
       LA     0105
       CALL   L1462
       HL     FCV+3
       LAM
       SU     01
       LMA
       JFS    L140D
       LA     055
       CALL   L1462
       HL     FCV+3
       XRA
       SUM
       LMA
L140D  CP     012
       JTS    L1429
       LB     0
L1414  SU     012
       LCA
       LAB
       AD     01
       LBA
       LAC
       CP     012
       JFS    L1414
       LCA
       LAB
       AD     060
       CALL   L1462
       LAC
L1429  AD     060
       CALL   L1462
L142E  LA     040
       CALL   L1462
       CALL   GETOP      Fetch the operand address
       CALL   DECHL      HL := HL - 1
       RETURN
L143A  HL     FCEX       FCON: decimal exponent
       LAM
       SU     01
       LMA
       LA     060
       RTS
       HL     FACM       FAC mantissa, high byte
       LAM
       ND     0170
       CTZ    L1659
       HL     FACM       FAC mantissa, high byte
       LAM
       SRC
       SRC
       SRC
       ND     037
       LBA
       LAM
       ND     07
       LMA
       LAB
       AD     060
       RETURN
L1462  LBA
       CALL   GETOP      Fetch the operand address
       LMB
       CALL   INCHL      HL := HL + 1
       CALL   SAVOP      Save the operand address
       RETURN
. ------------------------------------------------------------------------------------------------
. FIN: ASCII to FP
. Table-driven parser (FCPAR): each state is a list of character ranges with an action routine and a
. next state; spaces and a sign, digits, a point, E with a sign and digits. Any other character ends
. the number (FCEND) or, where a number is incomplete, takes the syntax branch (FCSYN). The digits are
. accumulated in the working format and scaled by powers of ten from the tables.
. Reached from: FCJMP, FCNOP, VFIN
. Goes to: FCJMP, FCMOD, FCNOP, FCSYN, SAVOP, SYNJMP
. Workspace: FCST, FCST+1, FCJMP+1, FCJMP+2
. Call depth below this entry (static): 6
. ------------------------------------------------------------------------------------------------
. FIN: clear the value and the counters, then run the parser table from state 04470 (0938 hex).
FIN    CALL   SAVOP      Save the operand address
       CALL   FCMOD      FCON working mode
       CALL   L14CF
       LA     070
       HL     FCST       FCON parser: current state address (high, low)
       LMA
L147E  CALL   L1631
       HL     FCST+1
       LMA
       LBA
       ORA
       JTS    FCSYN      Parser action: syntax error
L148B  LL     066
       LLM
       LDM
       LAL
       AD     01
       LLA
       LCM
       LAB
       CPD
       JTS    L14B4
       LAC
       CPB
       JTS    L14B4
       LAL
       AD     01
       LLA
       LDM
       AD     01
       LLA
       LEM
       HL     FCJMP+1
       LMD
       HL     FCJMP+2
       LME
. ------------------------------------------------------------------------------------------------
. FCJMP: Parser dispatch jump
. A JMP whose address field FIN writes with the action routine of the matching table entry (initially
. a jump to itself).
. Reached from: FCDIG, FIN
. Goes to: FIN, R12F
. Call depth below this entry (static): 3
. ------------------------------------------------------------------------------------------------
FCJMP  JMP    FCJMP
L14B4  LL     066
       LAM
       AD     05
       LMA
       JMP    L148B
L14BD  CALL   R12F       R1 to FAC
. ------------------------------------------------------------------------------------------------
. FCNOP: Parser action: accept the character
. Purpose: not yet annotated.
. Reached from: FCDIG, FCEDG, FCENG, FCNEG, FIN
. Goes to: CLRFAC, FIN
. Workspace: FCST, FCV+3
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
FCNOP  HL     FCST       FCON parser: current state address (high, low)
       LAM
       AD     04
       LLA
       LAM
       LL     066        -> FCST
       LMA
       JMP    L147E
L14CF  CALL   CLRFAC     Clear FAC
       HL     FCV+3
       XRA
       LMA
       LL     0122       -> FCV+4
       LMA
       LL     0126       -> FCSGN
       LA     0377
       LMA
       LL     0123       -> FCDP
       LMA
       RETURN
. ------------------------------------------------------------------------------------------------
. FCNEG: Parser action: minus sign of the mantissa
. Purpose: not yet annotated.
. Goes to: FCNOP
. Workspace: FCSGN
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
FCNEG  HL     FCSGN      FCON: sign of the value
       XRA
       LMA
       JMP    FCNOP      Parser action: accept the character
. ------------------------------------------------------------------------------------------------
. FCFRD: Parser action: a fraction digit
. Counts the digit as a decimal place, then FCDIG.
. Workspace: FCV+3
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
FCFRD  HL     FCV+3
       LAM
       SU     01
       LMA
. ------------------------------------------------------------------------------------------------
. FCDIG: Parser action: a mantissa digit
. value := value * 10 + digit.
. Goes to: FCJMP, FCMOD, FCNOP, MOV5
. Workspace: FCST+1, FAC, R1, R2, FCV+3, FCPWR
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
FCDIG  CALL   L1659
       JFZ    L1521
       HL     FCST+1
       LAM
       SU     060
       HL     FCPWR      FCON: power-of-ten mantissas
       LMA
       LL     0225       -> W1795
       DE     R2         register R2: exponent
       CALL   MOV5       Copy 5 bytes
       HL     FAC        floating accumulator: exponent
       DE     R1         register R1: exponent
       CALL   MOV5       Copy 5 bytes
       CALL   L1679
       JMP    FCNOP      Parser action: accept the character
L1521  HL     FCV+3
       LAM
       AD     01
       LMA
       JMP    L14BD
. ------------------------------------------------------------------------------------------------
. FCENG: Parser action: minus sign of the exponent
. Purpose: not yet annotated.
. Goes to: FCNOP
. Workspace: FCDP
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
FCENG  HL     FCDP       FCON: decimal places
       XRA
       LMA
       JMP    FCNOP      Parser action: accept the character
. ------------------------------------------------------------------------------------------------
. FCEDG: Parser action: an exponent digit
. Purpose: not yet annotated.
. Goes to: EADDV, FCNOP, FCSYN
. Workspace: FCST+1, FCV+4
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
FCEDG  HL     FCST+1
       LAM
       SU     060
       LBA
       HL     FCV+4
       LAM
       SLC
       JTS    FCSYN      Parser action: syntax error
       ND     0376
       LCA
       SLC
       JTS    FCSYN      Parser action: syntax error
       SLC
       JTS    FCSYN      Parser action: syntax error
       ND     0374
       ADC
       CALL   EADDV      Signed byte add with overflow
       LMA
       JFC    FCNOP      Parser action: accept the character
       JMP    FCSYN      Parser action: syntax error
. ------------------------------------------------------------------------------------------------
. FCEND: Parser action: end of the number
. Applies the decimal exponent with the power-of-ten tables and rounds.
. Reached from: SYNJMP
. Goes to: DECHL, ECMP, FCIX1, FCIX4, FCMOD, FNEG, GETOP, RND24
. Workspace: FAC, FCDP, FCSGN, FCK, W17A5
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
FCEND  HL     FCDP       FCON: decimal places
       LAM
       ORA
       JFZ    L156B
       LL     0122       -> FCV+4
       SUM
       LMA
L156B  LL     0122
       LAM
       LL     0121
       ADM
       LMA
       HL     FAC        floating accumulator: exponent
       LA     037
       LMA
       CALL   L16A4
       HL     FCK        FCON: table index
       XRA
       LMA
L1582  LL     0121
       LBM
       LDB
       LE     0155
       CALL   FCIX1      Table index
       LAM
       LHA
       CALL   ECMP       Exponent compare
       JFS    L15B7
       LE     0136
       CALL   FCIX1      Table index
       LAM
       HL     FAC        floating accumulator: exponent
       ADM
       LMA
       LE     0141
       CALL   FCIX1      Table index
       LAM
       LL     0121
       ADM
       LMA
       LE     0231
       CALL   FCIX4      Table index x4
       CALL   L1683
       CALL   L16A4
       JMP    L15E4
L15B7  XRA
       SUD
       LBA
       LAH
       CALL   ECMP       Exponent compare
       JFS    L15E4
       LE     0144
       CALL   FCIX1      Table index
       LAM
       HL     FAC        floating accumulator: exponent
       ADM
       LMA
       LE     0147
       CALL   FCIX1      Table index
       LAM
       LL     0121
       ADM
       LMA
       DE     W17A5
       CALL   FCIX4      Table index x4
       CALL   L1683
       CALL   L16A4
L15E4  HL     FCK        FCON: table index
       LAM
       AD     01
       LMA
       CP     03
       JTS    L1582
       LL     0121       -> FCV+3
       LAM
       AD     0164
       LLA
       LBM
       LL     03         -> FAC
       LAM
       ADB
       LMA
       LL     0121       -> FCV+3
       LAM
       ADA
       ADA
       AD     0301
       LLA
       CALL   L1683
       CALL   L16A4
       CALL   RND24      Round to the stored precision
       HL     FCSGN      FCON: sign of the value
       LAM
       ORA
       CTZ    FNEG       NEGATE
       CALL   GETOP      Fetch the operand address
       CALL   DECHL      HL := HL - 1
       ND     0
L161F  RETURN
. ------------------------------------------------------------------------------------------------
. FCSYN: Parser action: syntax error
. Jumps through the syntax slot (set by VSSYN); default: return.
. Reached from: FCEDG, FIN
. Goes to: DECHL, GETOP
. Workspace: FCST+1
. Call depth below this entry (static): 1
. ------------------------------------------------------------------------------------------------
FCSYN  HL     FCST+1
       LBM
       CALL   GETOP      Fetch the operand address
       CALL   DECHL      HL := HL - 1
       OR     01
       LAB
. ------------------------------------------------------------------------------------------------
. SYNJMP: Syntax error jump
. A JMP whose address field SSYN sets; default: to the RETURN before FCSYN.
. Reached from: FIN
. Goes to: FCEND, GETOP, INCHL, SAVOP
. Call depth below this entry (static): 5
. ------------------------------------------------------------------------------------------------
SYNJMP JMP    L161F
L1631  CALL   GETOP      Fetch the operand address
       LBM
       CALL   INCHL      HL := HL + 1
       CALL   SAVOP      Save the operand address
       LAB
       RETURN
. ------------------------------------------------------------------------------------------------
. SSYN: Set the syntax slot
. Stores D:E into the address field of the jump at 162E.
. Reached from: VSSYN
. Workspace: SYNJMP+1, SYNJMP+2
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
SSYN   HL     SYNJMP+1
       LME
       HL     SYNJMP+2
       LMD
       RETURN
. ------------------------------------------------------------------------------------------------
. FCMOD: FCON working mode
. XMODE := 1 (extended), NBYT := 4, CARIN := 0.
. Reached from: FCDIG, FCEND, FIN, FOUT
. Goes to: EXPSB, F2R1, F2R2, MADD, MANTML, MOV5, NORM, SHL1
. Workspace: FAC, FACM, R3, NEGF, XMODE, NBYT, OVFL
. Call depth below this entry (static): 4
. ------------------------------------------------------------------------------------------------
FCMOD  LA     01
       HL     XMODE      precision mode: 0 stored (round), 1 extended
       LMA
       LA     04
       LL     047        -> NBYT
       LMA
       XRA
       LL     046        -> CARIN
       LMA
       RETURN
L1659  HL     FACM       FAC mantissa, high byte
       LAM
       ND     0360
       JFZ    L16AD
       CALL   F2R1       FAC to R1
       CALL   SHL1       Shift the FAC mantissa left one bit
       CALL   SHL1       Shift the FAC mantissa left one bit
       CALL   F2R2       FAC to R2
       CALL   L1679
       CALL   SHL1       Shift the FAC mantissa left one bit
       XRA
       LH     027
       RETURN
L1679  CALL   MADD       Multi-byte mantissa add
       HL     OVFL       MADD: overflow out
       XRA
       LMA
       RETURN
L1683  DE     R3         register R3: exponent
       CALL   MOV5       Copy 5 bytes
       CALL   F2R2       FAC to R2
       CALL   MANTML     Mantissa product
       HL     FAC        floating accumulator: exponent
       LAM
       AD     01
       LMA
       HL     NBYT       active mantissa width in bytes
       LA     04
       LMA
       LL     050        -> OVFL
       XRA
       LMA
       RETURN
L16A4  HL     OVFL       MADD: overflow out
       XRA
       LMA
       JMP    NORM       Normalise and round
L16AD  OR     0377
       RETURN
L16B0  HL     NEGF       NEGX: skip-normalise flag
       LA     04
       LMA
. FCON normalisation; the RTP at 16BE is the second parity site.
L16B7  HL     FACM       FAC mantissa, high byte
       LAM
       ND     0300
. FCON normalisation: the same test as in NORM, as a conditional return: RTP on the 2200, RFP on
. the 8008.
       RTP               2200: parity odd = normalised
       CALL   SHL1       Shift the FAC mantissa left one bit
       LA     01
       CALL   EXPSB      Subtract A from the FAC exponent
       HL     NEGF       NEGX: skip-normalise flag
       LAM
       SU     01
       LMA
       JFZ    L16B7
       RETURN
. ------------------------------------------------------------------------------------------------
. DECHL: HL := HL - 1
. Purpose: not yet annotated.
. Reached from: FCEND, FCSYN, FOUT
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
DECHL  LAL
       SU     01
       LLA
       LAH
       SB     0
       LHA
       RETURN
. ------------------------------------------------------------------------------------------------
. FCIX1: Table index
. L := E + FCK (byte tables).
. Reached from: FCEND, FCIX4, FOUT
. Workspace: FCK
. Call depth below this entry (static): 0
. ------------------------------------------------------------------------------------------------
FCIX1  HL     FCK        FCON: table index
       LAM
L16E1  ADE
       LLA
       RETURN
. ------------------------------------------------------------------------------------------------
. FCIX4: Table index x4
. L := E + 4*FCK (4-byte tables).
. Reached from: DIVZ, EXPER, FCEND, FOUT, SHIFT
. Goes to: FCIX1, SHIFT
. Workspace: FCK
. Call depth below this entry (static): 2
. ------------------------------------------------------------------------------------------------
FCIX4  HL     FCK        FCON: table index
       LAM
       ADA
       ADA
       JMP    L16E1
       SET    013435     171D hex
. FPAK workspace, initial values from the tape.
       DC     0,0
TOL    DC     02,0,0377,0377 TOL = 2
NTOL   DC     0375,0
       SET    013453     172B hex
SHRCL  DC     0106       CALL; its address field is written at run time
       SK     2
L172E  JMP    L0DF6
SHLCL  DC     0106       CALL; its address field is written at run time
       SK     2
L1734  JMP    L0E0B
. The FPAK error slots: each a JMP whose address field the setters replace. Default: to XRTN2 (RETURN).
XDIV0  JMP    XRTN2
XOVF   JMP    XRTN2
XUNF   JMP    XRTN2
XRTN2  RETURN
. Constants of NEGX and RND24, 5 bytes each in the working format (exponent byte, then mantissa).
KONEL  DC     0,0,0,0,01 KONEL: 00 | 00 00 00 01
KRUP   DC     0,0,0,01   KRUP: 00 | 00 00 01, 5th byte shared with KRDN
KRDN   DC     0,0377,0377,0377 KRDN: 00 | FF FF FF (and 00 from the next byte)
       SET    013535     175D hex
. FCON tables: exponent bytes (signed decimal beside them) and 4-byte power-of-ten mantissas.
FCTAB  DC     06,0255,074,024,0314,0356,0372,0120 signed: 6 -83 60 20 -52 -18 -6 80
       DC     0301,0351,065,023,07,0127,036,013 signed: -63 -23 53 19 7 87 30 11
       DC     032,012,03,0363,0367,0372,0375,01 signed: 26 10 3 -13 -9 -6 -3 1
       DC     04,07,012,016,03,03,03,03 signed: 4 7 10 14 3 3 3 3
       DC     03,02,02,02,01,01,01,0 signed: 3 2 2 2 1 1 1 0
       DC     0,0,0377,0377,0377,0377,0376,0376 signed: 0 0 -1 -1 -1 -1 -2 -2
       DC     0376,0375,0375,0375,0374,0374,0374,0 signed: -2 -3 -3 -3 -4 -4 -4 0
       DC     0,0,0,0    signed: 0 0 0 0
FCPWR  DC     0,0152,0351,034,0122,0157,05,0265 see the power-of-ten notes in the README
       DC     0235,0172,022,0,0,0172,0231,0202 see the power-of-ten notes in the README
       DC     071,0166,017,045,077,0153,0137,0312 see the power-of-ten notes in the README
       DC     0153,0150,0333,0213,0214,0101,0211,067 see the power-of-ten notes in the README
       DC     0114,0121,0353,0205,037,0146,0146,0146 see the power-of-ten notes in the README
       DC     0146,0100,0,0,0,0120,0,0 see the power-of-ten notes in the README
       DC     0,0144,0,0,0,0175,0,0 see the power-of-ten notes in the README
       DC     0,0116,040,0,0,0,0,02 see the power-of-ten notes in the README
       DC     0237,0,0,0,0103 see the power-of-ten notes in the README
       END
