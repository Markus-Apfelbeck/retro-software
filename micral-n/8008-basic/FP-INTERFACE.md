# 8008 Basic: the floating point package and its interface

The report says the 1974 interpreter used a floating point package bought from Datapoint: "the floating point
arithmetic package utilized by the Datapoint 2200" (p. 20). A copy of that package survives inside BASCAL, Datapoint's
BASIC-style desk calculator (CTOS file 7 on cassette 0000435 side A of the Dansk Datahistorisk Forening collection,
mirrored on bitsavers). By project decision 8008 Basic links **the original package**, ported to the 8008: the same
program, at the same addresses, with two parity-conditional instructions inverted (the 2200 sets its parity flag for
odd parity, the 8008 for even). The port is `src/50-fpak-a.asm`, `src/50p-fpak-a2.asm`, `src/52-fpak-b.asm`, `src/52k-fpak-b2.asm`, `src/53-fpak-c.asm`;
their headers carry the original's copyright notice (see NOTICE). This file describes the interface 8008 Basic uses and what it
adds.

**Sources.** The report (A. C. Weaver, M. H. Tindall, R. L. Danielson, UIUCDCS-R-74-658, University of Illinois, June
1974), cited by printed page; the Datapoint *Software Catalog* of October 1972 (FPAK 2.2, FTRANS 1.2, FCON 1.5,
pp. 24–25); the package itself.

## 1. The report and the package

| Report | The package |
|---|---|
| p. 2: "5 byte operands (4 byte mantissa, 1 byte exponent) with results rounded to 4 bytes" | A 5-byte accumulator FAC (exponent, then a 4-byte mantissa); 4-byte stored values (exponent, 3 mantissa bytes) |
| p. 3: "add, subtract, multiply, divide, fix, float, compare, load, store, and error branching" | All present except compare: this copy has only the compare tolerance setting |
| p. 3: "sine, cosine, log, exponential, arctangent, and square root" | FTRANS: SIN, COS, EXP, LOG, SQRT, ATAN2 (two arguments) |
| p. 9, p. 20: two-way ASCII conversion, "FORTRAN I, F, or E format" | FCON: integers without a point, fixed point for 0.1 ≤ \|x\| < 10^6 (`3.25000`, `.333333`), else `d.dddddE±n` (`1.00000E6`, `1.50000E-5`); one space after every number |
| p. 11: the expression stack is 4 bytes wide | Stored values are 4 bytes |

## 2. Format

| Item | Value |
|---|---|
| Stored value | 4 bytes: the exponent (two's complement), then the 3 high mantissa bytes |
| FAC | 5 bytes at 1703 hex: the exponent, then a 4-byte two's complement mantissa, the binary point after the sign bit, normalised so that bits 31 and 30 differ |
| Value | mantissa × 2^exponent |
| Zero | exponent 80 hex, mantissa 0 |
| Rounding | to the stored precision after each public operation; negative results lean toward −∞ by up to 2 units in the last place (a property of the original) |
| Overflow, underflow | an error branch, then the exponent wraps |

## 3. Entries 8008 Basic calls (all from the package)

| Entry | Effect |
|---|---|
| `FLOAD`, `FSTO4` | FAC := (H:L) / (H:L) := FAC, 4 bytes |
| `FADD` `FSUB` `FMUL` `FDIV` | FAC := FAC op (H:L) |
| `FNEG` | FAC := −FAC |
| `FIX` | (H:L) := FAC as a 16-bit integer, high byte first; rounds down; wraps |
| `FLOAT` | FAC := the 16-bit integer at (H:L) |
| `FIN` | FAC := the number at (H:L); H:L is left on the character that ends it |
| `FOUT` | the text of FAC at (H:L), ended by a space |
| `SIN` `COS` `EXP` `LOG` `SQRT` | FAC := f(FAC) |
| `ATAN2` | FAC := the angle of the point (FAC, (H:L)); BASIC's ATN(x) is ATAN2(1, x) |
| `VSOVF` `VSUNF` `VSDV0` `VSSYN`, `VEATN` `VESC` `VESC2` `VEEXP` `VELOG` `VESQR` | set an error branch to the handler at D:E |

**Call depth.** The arithmetic and the conversions need six of the 8008's seven call levels, the functions all seven,
counting the caller's call. 8008 Basic calls the arithmetic from at most one level of its own, and the functions only
from the top level of the statement routines (DESIGN-CHOICES.MD #34).

## 4. What 8008 Basic adds (`src/05-low.asm`, `src/50h-hole.asm`, `src/51-gap.asm`, `src/52g-hole3.asm`, `src/52m-hole2.asm`, `src/65-glue.asm`)

| Routine | Purpose |
|---|---|
| `FCMPS` | **The replica's own comparison** (the package has none): the stored values at D:E and H:L, exactly, on their values. Used by the relational operators and by NEXT. |
| `FTEST`, `FNEGM`, `FSZERO`, `FMOVE` | a stored value's class (zero, positive, negative); negation in memory (with the package's NEG); a stored zero; a 4-byte move |
| `FINIT` | the constant 1, and the error branches: overflow → error 18, underflow → 37, division by zero → 19, a bad number → 21, the functions' domain and range branches → 36, EXP's overflow → 18. While INPUT reads a number the branches only note the error and return, so that the package completes and INPUT asks again. |
| `NOUT` | PRINT's number: the package's FOUT into a buffer, then onto the data page |
| `POWER` | the operator ↑ as BASCAL computes it with the package: EXP(b · LOG a) |
| `NFAST` | a number of up to four digits without a point (every sequence number) is converted with the package's FLOAT instead of its slower FIN: for 0–32767 the two give the same bytes (checked for every value) |

The package's output routine reads past its tables, anywhere in 17DE–1801 hex, for some values (all with the
exponents −123, −100, 103 and 126, a quarter of those with −128; 1E31 is one), which then print wrong digits: a defect
of the original. 8008 Basic puts none of its code there: 17DE–1801 hold the bytes a real Datapoint 2200 holds there
after loading BASCAL, taken from a live 2200's memory (17DE–17FF the end of the tape's boot block, data left over from
loading; 1800–1801 two blanks of BASCAL). These bytes are not part of the package.

With them, every value with the exponents −123, −100, 103 or 126 prints exactly as BASCAL prints it on a 2200 (all
1,024 values of a sweep; `PRINT 5E-38` gives `0.00002E-48`). Values with the exponent −128 (below 2^−128, about
1.5–2.9 × 10^−39) are different: there the routine also reads its own workspace and the caller's buffer, so even BASCAL
prints 2,817 of 4,096 such values differently depending on its run-time state. No single 2200 output exists for them;
8008 Basic gives what the package gives in its own state (or error 37 where the package takes its underflow branch).

## 5. Verification

The project's test harness runs the package inside the 8008 Basic image against the results of the
original package run on its own image (6,827 operations: add, subtract, multiply, divide, load, negate, absolute value,
FIX, FLOAT, both conversions, the six functions, every error branch). All are identical, byte for byte and branch for
branch.
