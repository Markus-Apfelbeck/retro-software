# asm8008: the syntax it supports

**Source.** Intel, *8008 8-Bit Parallel Central Processor Unit* (MCS-8 user's manual), Rev 4, November 1973,
Appendix II "MCS-8 Software Package — Assembler". Page numbers are the printed ones.

**Mnemonics.** The language is the manual's, with Intel's original 8008 mnemonics: the "move statements" `Lr1r2`,
`LrI`, `LMI` and so on. It does not use the later 8080-style forms (`MOV`, `MVI`, `JNZ` …), which do not appear in
this manual.

**Test.** The manual's own sample program assembly (pp. 82–83: MUL, UMUL, DIV, UDIV, DNEG) assembles byte for
byte to the printed object code: `tests/data/mcs8-sample-p82.*`, `tests/manual.rs`.

## Usage

```
asm8008 SOURCE [-o OUT.bin] [-l OUT.lst] [--trim]
```

- `-o` writes the binary from address 0 to the last assembled byte, with gaps zero. With `--trim` it starts at the
  first assembled byte, and the start address is printed.
- `-l` writes the listing (§6.3); without `-l` the listing goes to stdout.
- Errors go to stderr as `file:line: $ERROR$ message`. The exit status is 1 if there were any.
- Library: `asm8008::assemble(&str) -> Assembly` (image, symbols, listing, errors).

## Statements (§2.0, p. 71)

| Field | Rule | Manual |
|---|---|---|
| Location | A symbol starting in column 1; a blank column 1 means no label. An `*` in column 1 makes the line a comment. | §2.4, p. 72 |
| Operation | A mnemonic or pseudo operation, after one or more blanks | §2.5 |
| Operand | Only for operations that take one; ends at the next blank. A DEF literal may contain blanks. | §2.6, p. 73 |
| Comment | Everything after the operand, or after the operation if it takes no operand | §2.7 |

- **Symbols**: 1–6 characters A–Z and 0–9, first alphabetic. `*` is the location of the current instruction's
  first byte (§2.1).
- **Numbers**: decimal 0–16383, or octal digits followed by `B`, 0–37777B (§2.2). A leading `-` gives the
  complement within the field (see the choices below).
- **Expressions**: terms joined by `+` and `-`, evaluated left to right, no parentheses or blanks (§2.3).
  - Forward references are resolved in the second pass.
  - Symbols in `ORG` and `EQU` operands must be defined earlier (§4.1, §4.2).

## Machine operations (§3, pp. 73–77)

| Statement | Operand | Bytes |
|---|---|---|
| `Lr1r2`, r1 and r2 in A B C D E H L M, not `LMM` | — | 1 |
| `LrI`, `LMI` | data (0–377B) | 2 |
| `ADr ACr SUr SBr NDr XRr ORr CPr`, r in A B C D E H L M | — | 1 |
| `ADI ACI SUI SBI NDI XRI ORI CPI` | data | 2 |
| `RLC RRC RAL RAR` | — | 1 |
| `CAL`, `CTc`, `CFc` (c in C Z S P) | address (0–37777B), low byte first | 3 |
| `JMP`, `JTc`, `JFc` | address | 3 |
| `RET`, `RTc`, `RFc` | — | 1 |
| `INP` | device 0–7 | 1 |
| `OUT` | device 10B–37B | 1 |
| `INr`, `DCr`, r in B C D E H L | — | 1 |
| `HLT` | — | 1 (code 000) |
| `RST` | start 0–7, giving address start × 10B | 1 |
| `SHL` | address; assembles to `LHI` high six bits, then `LLI` low eight bits | 4 |

## Pseudo operations (§4, pp. 77–79)

| Pseudo operation | Rule |
|---|---|
| `ORG n` | Sets the location. No label allowed. Moving backwards is an error. The origin is 0 if there is no ORG. |
| `sym EQU n` | The label is required. |
| `DEF list` | Terms separated by commas: numbers, symbols or expressions, one byte each, 0–377B; minus numbers are stored as two's complements. Literals `'…'` give one byte per character. |
| `DAD list` | Symbols only, two bytes each, least significant first. |
| `END` | Ends the source. No label allowed. |
| `ASB format` | Accepted and ignored: paper-tape formats are not produced. |

## Listing (§6.3, p. 81)

- Columns 1–5 hold the location (octal). Columns 8–10, 12–14, 16–18 and 20–22 hold up to four bytes (octal).
  Columns 25–72 hold the first 48 characters of the statement, and characters 49–80 go on the next line (§2.7).
- A statement of more than four bytes (DEF, DAD) continues on lines that hold only a location and four bytes.
- Errors follow their statement as `$ERROR$ …`, worded as on p. 80.
- The symbol table follows the listing, numbered as in the sample on p. 82.

## Error messages implemented (p. 80)

- `ILLEGAL CHARACTER X`
- `MULTIPLY DEFINED SYMBOL X`
- `UNDEFINED SYMBOL X`
- `ILLEGAL NUMERIC CONTAINS CHARACTER X`
- `ILLEGAL OPCODE X`
- `MISSING OPERAND FIELD`
- `ILLEGAL VALUE = Y, MAXIMUM = X`
- `ILLEGAL SYMBOL`
- `MISSING LABEL`
- `ERRONEOUS LABEL`
- `ILLEGAL ORIGIN`
- `ILLEGAL OPERAND`

The 1973 assembler's own limits are not imposed. These are `SYMBOL TABLE OVERFLOW` and `LINE OVERFLOW` (48 columns
for the instruction).

## Choices where the manual is silent or contradicts itself

| # | Point | Choice |
|---|---|---|
| 1 | **HLT code.** The CPU accepts `00 000 00x` and `11 111 111` (p. 9). The assembler section gives no code. | `000`, the first listed (assumed). |
| 2 | **XXX "don't care" bits** of `JMP`, `CAL` and `RET` (p. 9) | 000, as in the sample's object code: `JMP` 104, `CAL` 106, `RET` 007 (pp. 82–83). |
| 3 | **Minus numbers.** §2.2 says "the complement of the binary equivalent"; §4.3 says "Two's complements are stored". | Two's complement in the field's width (8 bits for data, 14 for addresses), so `LAI -1` gives 377. |
| 4 | **Literal codes.** DEF literals are stored as "internal BCD 8 bit codes" (§4.3). | 7-bit ASCII with bit 7 clear (assumed; the 8008 systems' terminals were ASCII). |
| 5 | **ORG example.** The example on p. 78 writes `DEF 1, 4, 777B, 7000B`, beyond the 377B limit of §4.3. | §4.3 is followed: an ILLEGAL VALUE error (tested). |
| 6 | **EQU example.** The example on p. 78 writes `CALL SAM` and `OUT MAGT2` with MAGT2 = 2. | `CALL` is not an opcode and OUT needs 10B–37B (§3.7), so both are errors (tested). |
| 7 | **Spacing.** "Fields are delimited by one or more blanks" (§2.0), and the DEF example shows blanks after commas. | Data lists are written without blanks after commas, as §4.3 says ("no embedded blanks"). |
| 8 | **Extensions** | Tabs count as blanks (the Tymshare PDP-10 version, p. 81), and lower-case letters are accepted outside literals. |
| 9 | **Comment-only text after an operation without operand.** For example, `XRA 1) COUNT AND NEGATE` in the sample. | Treated as a comment, as the sample requires. |
