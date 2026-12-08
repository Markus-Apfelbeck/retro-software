# The Datapoint 2200 floating-point package: annotated listing and Intel 8008 port

Original work © Datapoint Corporation, 1971–72; reproduced and annotated as a scientific analysis of a historic work.
Analysis, comments and 8008 port: the calcsim project, December 2026.

## What it is

Datapoint sold three floating-point packages for the Datapoint 2200, listed in its Software Catalog of October 1972:
- FPAK 2.2: arithmetic, range 10^-38 to 10^37;
- FTRANS 1.2: SIN, COS, EXP, LOG, SQRT, ATAN;
- FCON 1.5: decimal and E-format conversion.

No listing of them is known. The code survives inside **BASCAL**, Datapoint's BASIC-style desk calculator, which the
catalogue says was built on FPAK and FCON. This directory holds that code as source:

| File | What |
|---|---|
| `fp-package.asm` | The annotated listing in Datapoint 2200 assembler syntax (Programmers' Manual, August 1971, Section 4, pp. 4-1 to 4-4). Routine headers, block comments, decoded constant tables. It reassembles to the original bytes. |
| `fp-package-8008.asm` | The same program in Intel MCS-8 assembler syntax (this repository's `tools/asm8008`, a pinned copy of the project's assembler). It assembles to the original bytes except two parity-conditional instructions (below). |
| `xref.txt` | Every label with its address and the addresses that refer to it |
| `tools/dp2200asm.py` | A two-pass Datapoint 2200 assembler, written from the Programmers' Manual for this analysis |
| `tools/mkasm.py`, `tools/annotations.py`, `tools/header*.txt` | The generator of both sources from BASCAL's load image, and the names and comments it uses |
| `tools/arith_model.py` | Bit-exact models of ADD, SUB, MUL and DIV in stored mode, written from the code and checked against the original |
| `tests/test_roundtrip.py` | The round-trip proof (below) |

**Provenance.**
- BASCAL is CTOS file 7 on the DDHF collection's (Dansk Datahistorisk Forening) cassette 0000435, side A ("Demo").
- The tape image is from bitsavers `bits/Datapoint/cassetteDumps_DDHF/`, SHA-256
  `ab25800e57b26f961a5c0d6bb019526b69f1245d1426dddb72843d5e9a200149`.
- The tape image itself is not part of this directory. The listing covers the package's bytes as the tape loads
  them: 5164 bytes in 0200–17DD hex.
- BASCAL's own code at 0C1F–0D01 hex, and BASCAL outside 0200–17DD, are not included.

**Identification.** The code carries no name or version string. Every function the catalogue lists for the three
packages is present, the range matches, and the catalogue says BASCAL was built on FPAK and FCON. The University of
Illinois 8008 BASIC report (UIUCDCS-R-74-658, 1974) says it bought the Datapoint 2200's floating-point package. Its
description ("5 byte operands (4 byte mantissa, 1 byte exponent) with results rounded to 4 bytes") is this package's.

## The package in brief

- **Number format.**
  - Working values are 5 bytes: the exponent first (two's complement), then a 4-byte two's-complement mantissa with
    the binary point after the sign bit.
  - Normalised means the sign bit and bit 30 differ.
  - Stored values are 4 bytes; a load reads 5 bytes and clears the fifth.
  - Zero has the exponent 200 octal.
- **Interface.**
  - One floating accumulator (FAC, 1703 hex); the second operand is in memory at H:L.
  - Vectors at 0900 hex (arithmetic and conversion) and 0200 hex (functions).
  - Error branches are settable jump slots entered from inside the operation. The default handlers return, and the
    operation then continues with a wrapped exponent.
- **Rounding (RND24).** The guard byte is dropped (rounding toward −∞ on two's complement). If it was ≥ 200 octal,
  one unit is added for a positive mantissa and **subtracted** for a negative one. An overflow is re-normalised and
  rounded again.
- **ADD/SUB.** An exponent difference of 26 or more ignores the smaller operand. Otherwise it is shifted right
  (floor) and the two are added over 4 bytes.
- **MUL.** A negative multiplier negates both factors. Then shift-and-add over the multiplier's bytes from the
  lowest, adding only the top k+1 bytes of the multiplicand for byte k, and halving after every bit.
- **DIV.**
  - The dividend is shifted right one bit over its 3 high mantissa bytes, so its lowest stored bit is lost.
  - Restoring division: the divisor, negated when the signs agree, is added; the quotient bit is 1 when the sum keeps
    the dividend's sign.
  - 4 quotient bytes, working over 4, 3, 2 and 1 high bytes.
  - A negative quotient is negated at the end.
- **The functions.**
  - EXP: 2^f by an 8-term series, f = frac(x·log₂e). |x·log₂e| < 2^−8 gives exactly 1.
  - LOG: an atanh series in z = (m−1)/(m+1), with no √2 centring.
  - SIN and COS: an odd series to t^13 in quarter turns. |x| < 2^−18 returns x; |x| ≥ 128 is an error.
  - ATAN2: a series to t^15 after a tan(π/8) reduction.
  - SQRT: a seed plus exactly three Heron steps.
  - All work in extended (32-bit) mode and round once at the end.
- **FCON.**
  - Input is table-driven: a parser of 8 states, each a list of character ranges with an action and a next state.
  - Output has six significant digits, in integer, fixed (trailing zeros kept) or E form.

A full description is in the findings of the 8008 Basic project: number format, exact rules, errors, function
coefficients and text formats.

## The Datapoint 2200 and the Intel 8008: the parity flag

- The 2200's instruction set is the ancestor of the 8008's. Every instruction this package uses has the same
  encoding and the same effect on both, with one exception: the parity flag.
- The 2200 sets it when the accumulator holds an **odd** number of one bits (Reference Manual, pp. 2-3 and 3-3).
  The 8008 sets it for an **even** number (MCS-8 manual, p. 8).
- The package tests parity in exactly two places, both normalisation tests after `ND 0300`:
  - 1093 hex: `JTP` (170) on the 2200 becomes `JFP` (130) on the 8008;
  - 16BE hex: `RTP` (073) on the 2200 becomes `RFP` (033) on the 8008.
- Without the change, normalisation never ends on an 8008. The package uses no Version II instruction, no I/O and
  no CTOS routine.
- On an 8008 its functions need all seven call levels, counting the caller's own `CAL`.

## Round trip

`python3 tests/test_roundtrip.py` (or `pytest tests/`; set `ASM8008` to the asm8008 binary for the second test):

| Source | Assembler | Result |
|---|---|---|
| `fp-package.asm` | `tools/dp2200asm.py` | the 5164 original bytes, SHA-256 `94cddf254f6eb8315b78f7db820a2374030a60c1b4ab7a1f16bfad8adb05c197` |
| `fp-package-8008.asm` | `asm8008` | the same ranges with exactly the two parity bytes changed, SHA-256 `1bd09132f7683a6337c3a7fe4d7296407300aa27474bb69329fab358a0640f6e` |

**Behaviour check on chip-i8008.**
- The assembled 8008 port gives the same results as the original bytes with the two changes, run on the project's
  Intel 8008 model, chip-i8008: 1035 cases replayed, and 43,064 arithmetic, function and conversion operations through the oracle (43,063 identical; the exception is below).
- The original bytes with the two changes in turn give the same bytes as a Datapoint 2200 processor model, on all
  1035 cases.
- One exception: output conversion below 10^−38 reads past the package's tables into BASCAL's memory. That case is
  a defect of the original, and the port's text there differs.

## Load address for 8008 Basic

The port keeps the tape's addresses.

**Package bytes:** 0200–17DD hex.

**RAM the package reads and writes** (measured on chip-i8008 over all tests):
- 0224–0244: function temporaries;
- 0936–0937: the FCON parser state;
- 1700–171C, 1725–172A, 172C–172D, 1732–1733 and 174E–1757: page 17 workspace, beside the initialised cells and
  tables of the source.

**Unused**, with no reference and no access:
- 08A8–08FF;
- 0C1F–0D01 (BASCAL's code in the original);
- 0D63–0D6A;
- 1069–106C;
- 16EE–16FF.

Text output of a value below 10^−38 (the defect) reads 17FD–1801 hex.
