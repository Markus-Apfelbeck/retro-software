# 8008 Basic

**8008 Basic** is a replica of the BASIC interpreter described in

> A. C. Weaver, M. H. Tindall, R. L. Danielson, *A BASIC language interpreter for the Intel 8008 microprocessor*,
> report UIUCDCS-R-74-658, Department of Computer Science, University of Illinois at Urbana-Champaign, June 1974
> ([archive.org: basiclanguageint658weav](https://archive.org/details/basiclanguageint658weav)).

The 1974 interpreter was designed for an Intel MCS-8 with 16 K of memory, an ASCII keyboard with a key for every
keyword, and a television that continuously shows a 2 K buffer in memory. It was written and tested on an 8008
simulator only. **None of its code survives.** This replica was written in 2026 from the report alone: its language
(appendix A), its operating system and text editor (section 2), its table-driven syntax analyser with the state
diagrams of appendix C, its lexical analyser and symbol table (section 4), its stacks (p. 11), and its floating point
format (p. 2). Where the report leaves a point open, the choice is recorded in [DESIGN-CHOICES.md](DESIGN-CHOICES.md)
with the page it relates to.

8008 Basic was suggested to the project by Steve, who contacted Alfred C. Weaver. In December 2026 Weaver confirmed
that the 1974 project existed and was carried out, and that none of its code survives.

## Status

| Part | State |
|---|---|
| Operating system: editor, BASIC and TEXT modes, run monitor, immediate statements, data page I/O, error messages | done |
| Syntax analyser (the state table of appendix C), lexical analyser, symbol table | done |
| Statements LET DIM DEF REM GOTO IF FOR NEXT GOSUB RETURN INPUT PRINT STOP END; operators; arrays; user functions | done |
| Floating point, SIN COS ATN EXP LOG SQR, ↑ | done: the original Datapoint package (below) |

## The floating point package

The report's interpreter used "the floating point arithmetic package utilized by the Datapoint 2200" (p. 20). That
package survives inside BASCAL, Datapoint's desk calculator program, on a cassette of the Dansk Datahistorisk Forening
collection. 8008 Basic links it, ported to the 8008: the same program at the same addresses, with two
parity-conditional instructions inverted. Those files (`src/50-fpak-a.asm`, `src/50p-fpak-a2.asm`, `src/52-fpak-b.asm`, `src/52k-fpak-b2.asm`, `src/53-fpak-c.asm`) are
**original work © Datapoint Corporation, 1971–72, included as a reconstruction component; they are not covered by this
package's MIT licence** (see [NOTICE](NOTICE)). [FP-INTERFACE.md](FP-INTERFACE.md) describes the
package, its interface and what 8008 Basic adds to it (a comparison, the error branches, the power operator).

## The machine

8008 Basic runs on an emulated R2E Micral N (1973), one of the first microcomputers sold, built on the 8008, with a
**replica display card** for the report's memory-mapped screen and a replica keyboard. The report's interface was
never built or documented; the card is a design in its spirit and is labelled as a replica wherever it appears. Memory
map, ports and key codes are those of the machine's contract: code from address 0, the user area at 14K–16K−1
(report p. 5).

## Files

| File | Contents |
|---|---|
| `src/00-head.asm` | the memory map, RAM variables, token codes, error numbers |
| `src/05-low.asm` | page 0: the cold start, RST 1–7, the error messages, small routines |
| `src/50-fpak-a.asm`, `src/50p-fpak-a2.asm`, `src/52-fpak-b.asm`, `src/52k-fpak-b2.asm`, `src/53-fpak-c.asm` | the original Datapoint floating point package, 8008 port (not MIT, see NOTICE) |
| `src/50h-hole.asm`, `src/51-gap.asm`, `src/52g-hole3.asm`, `src/52m-hole2.asm` | 8008 Basic code in the package's unused ranges |
| `src/60-os.asm` | the operating system (report section 2) |
| `src/61-syna.asm`, `src/62-table.asm` | the syntax analyser's driver and table (section 3, appendices B and C) |
| `src/63-lexi.asm` | LEXI and LOOKUP (section 4) |
| `src/64-sem.asm` | the semantic and execution routines e1–e44, the expression evaluator |
| `src/65-glue.asm` | 8008 Basic's side of the floating point package |
| `build/8008basic.bin` | the image, loaded at address 0 |
| `build/8008basic.lst` | its listing, with the symbol table |

## Building

The source is in the assembly language of Intel's *MCS-8* manual (Rev 4, November 1973, appendix II): the 8008's
own mnemonics (`LAB`, `LMI`, `CAL`, `JTZ` …), symbols of up to six characters, octal numbers with a `B` suffix. The
modules are assembled as one source, in file-name order (byte order):

```
LC_ALL=C; cat src/*.asm > 8008basic.asm
asm8008 8008basic.asm -o build/8008basic.bin -l build/8008basic.lst
```

`asm8008` is the project's assembler for that language. The image runs from RAM: it fills 0000–34E6 hex (13.2 KB,
the floating point package included), with RAM at 3500–37FF and the user area at 3800–3FFF.

## Running

Load `build/8008basic.bin` at address 0 of a 16 K 8008 machine with the replica display card and keyboard, and start
it at 0. On the Micral N exhibit the image is loaded before power-on.

At power-on the screen shows the cursor `@` on an empty program page, in BASIC mode. Type a program with a sequence
number on every line; each line is checked when the cursor passes its end. Press RUN to run it; the output appears on
the data page. Use the keyword keys (LET, PRINT, …) for the keywords: typed letters are names.

```
10 LET A = 6
20 PRINT A, A*2+1
RUN
```

prints

```
6               13
```

`PRINT 1/3, SQR(2), 1E6` prints `.333333         1.41421         1.00000E6`, in the package's forms.

## Licence

The code of 8008 Basic is MIT, see [LICENSE](LICENSE). The five floating point package files named above are original
work © Datapoint Corporation, 1971–72, included as a reconstruction component and not covered by the MIT licence; the
annotations in them are CC BY 4.0. [NOTICE](NOTICE) has the details. The report is not part of this package; it is cited
by page.
