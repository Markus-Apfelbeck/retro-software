# asm6309, an assembler and cycle counter for the MC6809 and the HD6309

`asm6309.py` is the project's own two-pass assembler (Python 3, no dependencies) for the Motorola MC6809 and the
Hitachi HD6309, written for the chess engine of the Tandy Color Computer 3 (`chess6309/`). The head of the file
describes the source format. It also counts: `--cycles` prints the clocks of marked fragments of code, once as MC6809
(the HD6309 takes the same in emulation mode) and once as HD6309 in native mode.

```
python3 tools/asm6309/asm6309.py SOURCE.asm -o image.bin -l listing.txt
python3 tools/asm6309/asm6309.py SOURCE.asm --cycles
python3 -I -m unittest discover -s tools/asm6309
```

A count is a calculation from printed tables. It is not a measurement: only a run on a model of the processor, or on
the processor, gives a measured figure.

## Where the table comes from

`opcodes.tsv` has one row per opcode: mnemonic, addressing mode, processor, bytes, clocks as MC6809 or in emulation
mode, clocks in native mode. Indexed rows are without the index mode's own bytes and clocks, stack rows without the
clock per byte, TFM without its 3 clocks per byte.

| | Source | Used for |
|---|---|---|
| H | Hitachi, *HD63B09E, HD63C09E CMOS MPU*, data sheet, Table 10 | every MC6809 opcode, length and count: the only manufacturer's table |
| B | C. Burke, *The 6309 Book* (Burke & Burke, 1992, 1993), Appendix A | all opcodes, both modes |
| S | C. Simpson and A. DeKok, *HD63B09EP Technical Reference Guide* (1994), opcode table | all opcodes, both modes |
| O | "63C09の拡張機能をさぐる", *Oh!FM*, April 1988, 72-77, figure 3 | all opcodes, both modes |
| L | T. Lindner, *Addendum to The 6309 Book* (2003), Appendix A-12a to A-12d | the index modes, both modes |
| A | D. Atkinson, *Motorola 6809 and Hitachi 6309 Programmers Reference* (2009) | all opcodes, both modes |

Hitachi's data sheet documents the MC6809's instructions only. Everything about the HD6309's own registers,
instructions and native mode comes from B, S, O, L and A, which are not the manufacturer's. The table was compared
with B, S and A by program, with O by eye for the rows in which B and S differ; `test_asm6309.py` compares the MC6809
part with a second typing of H. A third reading of the same documents is the project's processor model, `chip-mc6809`
(calcsim-native): its decoder and this table agree on every legal opcode, its length and its clocks in both modes, and
`chess6309/tools/allops.py` runs every instruction in every addressing mode alone on the model and compares again.

## Where the sources disagree

The count of the majority is used, or the higher one where there is none. The `note` column names the row's case.

| Note | Instruction | The sources | Used |
|---|---|---|---|
| a | SEXW | B 2/1; S, O, A 4 | 4 |
| b | EIM indexed | B 6+; S, O, A 7+ | 7+ |
| c | TIM direct, indexed, extended | O 4, 5+, 5; A 6, 7+, 7; B 6, 7+, 5; S 6, 7+, 7 in one table and 5 in the other | 6, 7+, 7 (open) |
| d | inherent instructions on D, W, E, F | B 2/1 for D and 2/2 for E and F; S, O, A 3/2 | 3/2 |
| e | ORCC native | B, S, O 2; A 3 | 3 (open) |
| | RTS native | S 1 in its opcode table; B, O, A 4 | 4 |
| | DIVQ immediate | S 36; B, O, A 34 | 34 |
| | NEGW, ASRW, ASLW | B lists them; S, O, A say they do not exist | not assembled |
| | W,R and the W steps in emulation mode | L 4 and 3, S 4 and 3, A 1 | 4 and 3; native mode is 1 in all |
| | n,PCR indirect; D,R indirect; ,R++ indirect | B 8, 7, 6 (emulation only); L native 6, 5, 5 | L |
| | [n,R] with 16 bits; [n] | native: L 7 and 5, A 6 and 4 | 6 and 4: the later document, and the processor model's choice (chip-mc6809, DOCUMENT_CHOICES 44); open |

## What no source settles

- The clocks of the trap (illegal instruction, division by zero): B gives none, L gives
  20/19 for an illegal post-byte, the others no figure.
- What DIVD and DIVQ leave behind on overflow: B contradicts itself between its instruction page and its chapter 4
  about DIVD's result registers; A describes two kinds of overflow in detail. Code in this repository must check the
  range before it divides.
- Whether TFM can read through the zero register: S says it reads address $0000; B and A allow D, X, Y, U and S only.
  The assembler refuses it.
