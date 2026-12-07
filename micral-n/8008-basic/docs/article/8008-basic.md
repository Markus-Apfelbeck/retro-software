# 8008 Basic: a 1974 BASIC for the Intel 8008, rebuilt on a Micral N

**How the museum is reconstructing an 8008 BASIC of which only a design report and its bought-in floating-point package survive, and the machine for it to run on.**

*A living article: it grows with the work. This version covers the method, the report, the 8008 processor, the toolchain, the Micral N and the replica display card. The interpreter, its floating point and the results follow as they are built.*

In 1974 three members of a minicomputer seminar at the University of Illinois designed a BASIC interpreter for the Intel 8008. That was a year before the first BASIC for the Altair 8800, on a processor with seven registers, an eight-level internal stack, and 16 K of address space. Their report survives: Alfred C. Weaver, Michael H. Tindall and Ronald L. Danielson, *A BASIC language interpreter for the Intel 8008 microprocessor*, Department of Computer Science, University of Illinois at Urbana-Champaign, report UIUCDCS-R-74-658, June 1974. The interpreter's code does not survive: it ran only on an 8008 simulator on the university's IBM 360/75.

8008 Basic was suggested to the project by Steve, who contacted Alfred C. Weaver. In December 2026 Weaver confirmed that the 1974 project existed and was carried out, and that none of its code survives.

The museum is reconstructing the interpreter from the report. Original material is used wherever it survives: the floating point is the original Datapoint package the report bought. New code fills only the gaps, and is labelled as the project's. It will run on an emulated **R2E Micral N**, the French 8008 microcomputer of 1973. No code of the 1974 interpreter itself survives, so its own code is new, written to the report's design.

## 1. Method

The work follows four rules.

- **Original material wherever it survives.** Where an original survives, it is used: the Datapoint floating-point package, Intel's sample routines. Everything else is written from published documents: the report, Intel's MCS-8 manuals, R2E's *MICRAL Users Manual*. No other emulator's source is read. Where a document is silent, the choice is written down and marked as the project's, not passed off as history.
- **Tested against the documents' own examples.** Each part is checked against what its documents print: Intel's instruction tables and start-up examples, Intel's own sample program, the report's screens. Each test names the page it comes from.
- **New code only for the gaps, and labelled.** Two parts have no surviving original: the interpreter's own code and the report's television interface. They are designed by the project and say so wherever they appear.
- **One step at a time, on a contract.** The processor, the toolchain and the machine come first. A written machine contract fixes the memory map, the I/O ports and the display card. The interpreter is then built against that contract on a headless harness, long before the machine has a face in the museum.

## 2. The report and what it fixes

The report is a design report, 48 pages. It has no program listing and no user manual. What it fixes is enough to rebuild the language and the architecture.

**The machine it assumed** (p. 1–2):
- an Intel MCS-8 system with 16 K bytes of memory;
- an ASCII keyboard;
- a black-and-white television;
- "a custom-designed hardware interface which continuously displays the contents of a 2K buffer in Intel memory", designed by another group.

The processor's speed is "20 microseconds average" per instruction, which is an 8008 at 500 kHz.

**The language** (p. 2, Appendix A):
- **Statements:** LET, DIM, DEF, REM, GOTO, IF … THEN, FOR … TO … STEP, NEXT, GOSUB, RETURN, INPUT, PRINT, STOP, END.
- **Arithmetic** in floating point "with 5 byte operands (4 byte mantissa, 1 byte exponent) with results rounded to 4 bytes".
- **Six functions:** SIN, COS, ATN, EXP, LOG and SQR.
- **26 user functions** FNA … FNZ, nested five deep.
- **Up to 26 arrays** of three dimensions.
- **Strings** only as literals in PRINT.
- **Program lines** numbered 0 to 999, one statement each.

**The keyboard** has a key for every keyword: LET is one key with code 129, THEN one key with code 146. With those, the grammar can be parsed one symbol at a time (p. 2). The report's token table (pp. 15–16) gives every code.

**The operating system** is a screen editor, about 3000 bytes (p. 9):
- **The program text lives in the display buffer itself.** The cursor is a character in the text, and inserting a character moves everything after it by one byte (pp. 4–6).
- **Every line is checked as it is typed.** When the cursor moves right over an end of line, the line is parsed. When it moves back, the parse is undone, so FOR nesting and array definitions stay right while a program is edited (pp. 6, 12–13).
- **RUN** points the screen at a separate data page and runs the program line by line (p. 7).

**The interpreter** is a table-driven push-down automaton, specified state by state in Appendices B and C:
- the table's entries are HEADER, VALUE, CONTROL and ERROR;
- a CONTROL entry is 18 bits.

**The memory map.** The user's program and data occupy "addresses 14K through 16K-1" (p. 5). The interpreter has 14 K for itself.

**What the report does not fix:**
- the semantic routines;
- the error messages (it numbers 17 of them);
- the layout of the display;
- the codes of the editing keys;
- the floating-point format beyond its byte counts.

**The floating point** was bought from Datapoint. The report says the package was "purchased" from the Datapoint 2200 (p. 20). The Datapoint Software Catalog of October 1972 lists it: FPAK 2.2, with FTRANS 1.2 for SIN, COS, EXP, LOG, SQRT and ATAN, and FCON 1.5 for the conversions. Their lists of operations match the report's exactly. **The package survives**: it is inside BASCAL, the Datapoint desk calculator the same catalogue says is built on FPAK and FCON, on a cassette preserved by the Danish Data Historical Society (cassette 0000435, side A). The code carries no name string, so it is very probably FPAK 2.2 and FCON 1.5. It has the full arithmetic, the six functions and the conversions, in the report's exact 5-byte format. 8008 Basic uses this original package, ported to the 8008 with two instruction changes (§8).

## 3. The 8008 processor

The 8008 is modelled from Intel's *8008 8-Bit Parallel Central Processor Unit* (the MCS-8 user's manual, Rev 4, November 1973).

**What is modelled:**
- **All 48 instructions,** with their encodings and their states.
- **The address stack.** The 8008 has no stack pointer and no stack in memory. It keeps eight 14-bit registers on the chip, and the one the pointer selects *is* the program counter (p. 7). Calls therefore nest seven deep, and an eighth call wraps the pointer round and destroys the oldest return address. The model keeps exactly that, and a test drives it eight calls deep.
- **The flags.** Loads leave the flags alone; increments set all but carry; logical operations clear carry; rotates touch only carry (pp. 8, 11–13). The flags cannot be stored by a program. They appear on the bus once, at T4 of an input instruction, as S, Z, P, C on four data lines (p. 17, note 16).
- **Interrupts and start-up.** The 8008 has one interrupt input and no way to disable it. An interrupt turns the next instruction fetch into a T1I cycle that does not advance the program counter. External logic can then put an instruction on the bus, normally a one-byte call, RST (pp. 19–20). At power-on the chip clears its registers and stops, and only an interrupt starts it (p. 19). The model follows the manual's two start-up examples, one of which fetches the same address twice.
- **Timing.** A state is two clock periods. At 500 kHz a register instruction takes 5 states, 20 µs; a jump takes 11 states, 44 µs (pp. 3, 8–9). The 8008-1 runs at 800 kHz.

**Tests.** Every instruction class, the flags, the stack wrap, the I/O instructions, HLT, the interrupt and the start-up examples are tested against the manual's pages: 33 tests, 7 December 2026. One test runs all 256 opcodes and checks the states each takes against Intel's table.

**Choices.** Six opcodes are undefined by the manual. They run as five-state no-ops; this is recorded as an assumption, to be settled by a document or a measurement on a real chip.

## 4. The toolchain

### An assembler in Intel's 1973 language

The interpreter is written in 8008 assembly, in the language of the MCS-8 manual's own assembler (Appendix II, pp. 71–83):
- the mnemonics: `LAB` loads A from B, `LMI` loads memory immediate, `JTZ` jumps if zero is true, `CFC` calls if carry is false;
- the pseudo operations ORG, EQU, DEF, DAD and END;
- octal numbers written as `377B`;
- the manual's listing columns and error messages.

The assembler is tested with the manual's sample program assembly (pp. 82–83): signed and unsigned multiply and divide, and a double-precision negate. Assembled from the source, it gives the printed object code **byte for byte**, all 140 bytes, and the printed symbol table.

**Where the manual contradicts itself.** Two of its own examples break its rules:
- the ORG example defines constants above the one-byte limit;
- the EQU example uses `CALL` (not an opcode) and an output port below the legal range.

The assembler follows the rules and reports both, as the manual's assembler would have.

### The floating point: from a model to the original

Before the original package was found, the project specified a floating point of its own as a reference model, to
the report's byte counts. That step is superseded and kept only as a record. 8008 Basic uses the original package
itself (§8).

## 5. The Micral N

The R2E Micral N (1973) was a French microcomputer built around the 8008 and sold assembled. It is modelled from R2E's *MICRAL Users Manual* of January 1974.

**The Pluribus.** The backplane is a printed bus with eleven 74-pin connectors that "can accept any of the cards … at random" (p. 3). There is no central decoder: every card compares the address with its jumpers and answers (§I.5).
- **Memory** cards answer to a 2 K, 4 K or 8 K span.
- **Inputs** are addressed in two steps. The 8008's input instruction names one of eight **groups**, and the accumulator, loaded just before, selects one of 256 **channels** in it. The Micral thus reaches 1792 input bytes through an instruction set with eight input ports (pp. 30, 45).
- **Outputs** are 24 bytes. Output 23 is the processor card's interrupt-enable register (p. 31).

**The processor card M1100** adds what the 8008 lacks:
- **Eight interrupt levels.** Level 0, INIT, cannot be masked. Levels 1 to 7 are enabled one by one and masked as a whole (pp. 13, 33–35).
- **Three instructions of its own,** decoded as the 8008 fetches them (Fig. 2.22, p. 28). MAS masks the interrupts; DMS unmasks them; REI returns and unmasks. To the 8008 they are LCC, LLL and RET, two of them no-ops.
- **A real-time clock** of 10 ms on level 7 (p. 37).
- **An automatic start.** At power-on it raises INIT, so the program starts at address zero (p. 16).

**The TTY coupler** connects an ASR-33 teletype at 110 baud, wired as R2E's MIC 01 monitor expects it (p. 80).

**The configuration for 8008 Basic.**
- Two 8 K RAM cards fill the 8008's whole address space.
- The MIC 01 monitor ROM is not fitted: it would sit exactly in the report's user area, 14 K to 16 K.
- A real Micral N of 1974 carried a screen-and-keyboard terminal on a serial line. Its documentation is not public.

**Tests.** The machine is tested against the manual's pages: the automatic start, the clock's period and phase, MAS against INIT, the watch-dog lamp, the speed.

**Intel's 1973 sample program, run on the Micral N.** The multiply and divide routines of the MCS-8 manual's sample assembly run unchanged on the model. They are appended to a short driver that multiplies 12 by 11 with MUL, converts the product to decimal with UDIV, and writes it to the screen.

![Intel's 1973 sample routines MUL and UDIV (MCS-8 user's manual, pp. 82–83), assembled with the project's assembler and run on the Micral N model: 12 × 11 on the replica display card. The top rows of the card's raster, drawn by its Signetics 2513 character generator](shots/muldemo.png)

**The listing's timing lines.** Intel's listing states the time each routine takes "(8008)". The states the model counts, from each routine's first instruction to its return inclusive, for the operands tried, compare as follows:

| Routine | States counted | at 4 µs a state (500 kHz, p. 3) | Intel's listing |
|---|---|---|---|
| DNEG | 38 | 152 µs | 76 µs |
| UMUL | 521–545 | 2084–2180 µs | 890–1130 µs |
| MUL | 606–672 | 2424–2688 µs | 1074–1490 µs |
| UDIV | 572–684 | 2288–2736 µs | 724–1298 µs |
| DIV | 749–874 | 2996–3496 µs | 922–1416 µs |

DNEG is a straight line of seven instructions, and its 38 states are Intel's 76 µs exactly at 2 µs a state, half the 4 µs the same manual gives for the 8008. At that factor MUL and UMUL fall inside the printed ranges. The maxima of UDIV and DIV come out above them. Why the listing counts 2 µs a state, and how its loop estimates were made, is an open question for this article.

## 6. The replica display card

The report's operating system needs a memory-mapped screen: the program text is edited in place, and RUN switches the screen to the data page (p. 7). The interface the report relied on was designed by another group and is not documented. It is replaced here by a **replica display card**: a Pluribus card designed by the project in 2026 to do what the report describes. It is not an R2E product. It is labelled "Replica display card (8008 Basic, 2026)" in the machine, its documentation and its exhibit.

**What it does:**
- **The screen** is 16 rows of 64 characters, upper case: a raster of 384 dots by 192 lines, what a black-and-white television of the time could show. The report's scroll keys move by 1 or 8 lines, half a screen.
- **The character generator** is a Signetics 2513, the standard character-generator ROM of the early 1970s: 64 upper-case characters of 5 × 7 dots. Its glyphs are read off the font chart of the Signetics *MOS* data book (1972, p. 71) and tested against the datasheet's own example, the letter S (p. 66). The 2513 is the replica card's choice, not a historical fact about the report's interface. If documents of R2E's own terminal font turn up, that font can be reconstructed as an alternative.
- **The card has no memory of its own.** It reads up to 2048 bytes of the Micral's RAM from a base address the program sets through two output bytes. At power-on the base is the start of the report's user area.
- **Layout.** The report's end-of-line code (92) ends a row. The report's keyword tokens are drawn as their words, so the single byte 129 is drawn as LET. A small range of codes is reserved for the editor's markers and draws nothing.
- **The keyboard** is read through the same card: one byte of buffer and a strobe, polled by the program, as in the report ("a single one-byte hardware buffer", p. 6).

**A screen from the report, recreated.** The report's Appendix D shows the editor's screens as the authors simulated them. A small test program, which only types the keys into the user area, shows that the card draws them the same way. The keys LET, A, =, 6, END OF LINE, IF, A, =, 7, THEN, P, =, Q, @ give the third screen of p. 39.

![The replica display card showing a screen of the report's Appendix D (p. 39): the keyword keys LET, IF and THEN are single bytes in memory, drawn as words; @ is the editor's cursor. The test program only types the keys into the user area; the 8008 Basic editor is not written yet. The top rows of the card's raster, drawn by its Signetics 2513](shots/appendix-d-p39.png)

**The machine contract** fixes the card's ports, its layout rules, the keyboard's codes and the headless harness. It is published with this article. The harness boots an 8008 binary, types keys, and prints the screen. It runs as a native program and in WebAssembly with identical output.

## 7. The interpreter

*In progress.* The interpreter is being written in 8008 assembly against the machine contract.

## 8. Floating point on the 8008

The project's rule for the whole reconstruction is: original material wherever it survives, new code only for the
gaps, and the new code labelled.

### What survives

The Illinois team did not write its own floating point: it bought the package Datapoint sold for the 2200
(report, p. 20). Datapoint's 1972 catalogue lists three such packages, all with listings "available": FPAK for the
arithmetic, FTRANS for the functions and FCON for decimal conversion. No listing of any of them is known today.

The code survives anyway. The Danish Data Historical Society (Dansk Datahistorisk Forening) holds a demonstration
cassette, mirrored on bitsavers: cassette 0000435, side A. On it is BASCAL, Datapoint's BASIC-style desk calculator,
which the catalogue says was built on FPAK and FCON. BASCAL contains a complete floating-point package:
- the four operations, FIX and FLOAT, and error branches;
- sine, cosine, exponential, logarithm, square root and arctangent;
- conversion to and from decimal text.

It carries no name or version string, so it is very probably, not provably, FPAK 2.2 and FCON 1.5. Every function
of the catalogue entries is present, and every property the report states matches: five-byte operands, results
rounded to four bytes, a four-byte-wide expression stack, the six functions, two-way conversion.

**The format.** A number is an exponent byte followed by a four-byte mantissa. The exponent is two's complement and
comes first. The mantissa is a two's-complement fraction, normalised so that its top two bits differ. Zero has the
exponent byte 80 hex. Stored values drop the fifth byte, after rounding.

**How the functions are computed.** Each reduces its argument and then sums a short series:
- the exponential through powers of two;
- the logarithm through an inverse-hyperbolic series;
- the sine in quarter turns;
- the arctangent after a reduction by π/8;
- the square root by exactly three Newton steps, with no convergence test.

**Its habits, kept on purpose:**
- negative results lean slightly toward minus infinity;
- an argument below 2⁻⁸ (in units of ln 2) gives EXP exactly 1;
- an argument below 2⁻¹⁸ comes back from SIN unchanged;
- FIX rounds toward minus infinity and wraps when out of range;
- the default error handlers let an exponent wrap around;
- printed numbers keep their trailing zeros, as in `3.25000`, and end with a space.

**A second Datapoint package** also survives: the one in Datapoint's own BASIC of 1974, on two identical cassettes of
the same collection. It uses a four-byte format with an implied leading bit and no five-byte working form. That
confirms that Illinois bought the older five-byte FPAK family.

### The port to the 8008

The Datapoint 2200's instruction set is the ancestor of the Intel 8008's, and the package runs on an 8008 with
exactly two changes. Both are conditional instructions on the parity flag: the 2200 sets it for odd parity, the 8008
for even. The functions then need all seven of the 8008's call levels, so the interpreter may call them only from its
top level.

**8008 Basic uses the original package, ported in exactly those two places** (© Datapoint Corporation, 1971–72), just
as the Illinois team meant to use it in 1974. **8008 Basic's own code adds only the glue and a compare routine:** the
package has a tolerance setter for comparisons, but its compare routine is not in this build, so 8008 Basic's
compare is the project's own and labelled so.

### The Datapoint floating-point package, annotated

*Original work © Datapoint Corporation, 1971–72; reproduced and annotated as a scientific analysis.*

The package is published as an annotated listing, as a scientific analysis of a historic work, in two forms. Both
reassemble to the original bytes.
- **In the Datapoint 2200's own assembler syntax,** as its 1971 Programmers' Manual defines it.
- **As an Intel 8008 port,** which differs only in the two parity tests.

It has one floating accumulator; the second operand sits in memory at the address in H and L. There are two jump
tables, one for the arithmetic and conversions and one for the functions. The error branches are jump instructions in
memory whose addresses a program can replace. The whole package is written without increment instructions, which the
2200 lacks.

Three short excerpts, in the 2200 syntax:

1. The normalisation test, where the 2200 and the 8008 part ways:

```
L108C  HL     FACM       FAC mantissa, high byte
       LAM
       ND     0300       keep the sign bit and bit 30
       JTP    L10B3      2200: parity odd = normalised    (8008 port: JFP)
       CALL   SHL1       shift the mantissa left one bit
       LA     01
       CALL   EXPSB      exponent - 1
       JMP    L108C
```

2. The square root's three Heron steps, with no convergence test:

```
       HL     TA
       CALL   STO5
       CALL   HERON
       CALL   HERON
       CALL   HERON
       CALL   RND24
```

3. A decoded constant, the first coefficient of the exponential, ln 2:

```
KE1    DC     0,0130,0271,013,0374 = 0.693147180602  (EXP c1 (ln 2))
```

*The full chapter, with the arithmetic's exact rules, the function methods and their coefficients, the error
behaviour and the port, follows as the package is linked into 8008 Basic.*

## 9. Results

*To come:*
- the answer to the 16 K question: whether the interpreter fits in the report's 14 K, measured on the real code.
  A yardstick: Datapoint's own BASIC of 1974 takes 12,660 bytes of a 16 K Datapoint 2200, about 4 K of it
  arithmetic, and leaves at most about 3.7 K for programs. The Illinois plan of about 3 K of system and editor and
  2 K for the user, in 16 K, was realistic;
- the speed of BASIC on a 500 kHz 8008;
- the editor and the report's screens.

## Sources

- **The report.** A. C. Weaver, M. H. Tindall, R. L. Danielson, *A BASIC language interpreter for the Intel 8008 microprocessor*, report UIUCDCS-R-74-658, Department of Computer Science, University of Illinois at Urbana-Champaign, June 1974. Digitised by the University of Illinois library; Internet Archive item `basiclanguageint658weav`.
- **The processor.** Intel, *8008 8-Bit Parallel Central Processor Unit* (MCS-8 user's manual), Rev 4, November 1973, and Rev 2, November 1972. Intel, *MCS-8 Assembly Language Programming Manual*, preliminary edition, November 1973.
- **The machine.** R2E, *MICRAL Users Manual*, January 1974.
- **The character generator.** Signetics, *MOS* data book, 1972: the 2513 character generator, pp. 65–71.
- **The floating point.** Datapoint Corporation, *Datapoint Software Catalog*, October 1972, pp. 24–25 and 33; *Program Catalog*, February 1975.
- **The original package.** BASCAL on cassette 0000435 side A, and Datapoint 2200 BASIC release 2.2 on cassettes 0000416 A and 0000417 A; Dansk Datahistorisk Forening (DDHF), mirrored on bitsavers. Datapoint Corporation, *Datapoint 2200 Programmers' Manual* (1971) and *Cassette Tape Operating System* (May 1972).

*The museum's work in progress, 7 December 2026. 8008 Basic is a reconstruction: its floating point is the original Datapoint package, ported to the 8008. The interpreter and its display card are new designs following the 1974 report, labelled as such. The processor and the Micral N are modelled from their manuals.*
