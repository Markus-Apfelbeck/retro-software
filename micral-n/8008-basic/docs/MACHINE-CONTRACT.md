# 8008 Basic: the machine contract

**Version 1.2, 7 December 2026.** This contract describes the machine the 8008 Basic interpreter runs on: the
emulated R2E Micral N in its 8008 Basic configuration. The interpreter is built against it. The emulated machine and
its headless harness implement it.

**Sources.**
- The R2E *MICRAL Users Manual* (January 1974), cited as "Micral" with its printed page.
- Intel's MCS-8 user's manual *8008 8-Bit Parallel Central Processor Unit* (Rev 4, November 1973), cited as "MCS-8".
- A. C. Weaver, M. H. Tindall, R. L. Danielson, *A BASIC language interpreter for the Intel 8008 microprocessor*,
  University of Illinois, UIUCDCS-R-74-658 (1974), cited as "the report".

**8008 Basic** is a replica of the interpreter that report describes. The original was designed for an MCS-8 system
with an ASCII keyboard and a memory-mapped television display. It ran only on a simulator, and none of its code
survives.

**Credit.** 8008 Basic was suggested to the project by Steve, who contacted Alfred C. Weaver. In December 2026
Weaver confirmed that the 1974 project existed and was carried out, and that none of its code survives.

**Sections.**
- **Documented**: the Micral N as R2E's manual describes it. It does not change.
- **Replica**: the display card and keyboard. They are a project design in the spirit of the report's interface,
  which was never built or documented, and are labelled as a replica wherever they appear.
- **Configuration**: the project's choices for this machine, such as port assignments. The interpreter may rely on
  them; they change only with a new version of this contract.

---

## 1. Processor (documented)

- **CPU.** An Intel 8008 at 500 kHz. One state is two clock periods, 4 µs. A five-state instruction takes 20 µs
  (MCS-8 p. 3; Micral p. 14, "SYNC/ period … 4 micro-seconds"). The report assumes the same speed (p. 1, "20
  microseconds average").
- **Address space.** 14 bits, 16 384 bytes. Memory is reached only through H:L, and H's bits 6 and 7 are ignored
  (MCS-8 p. 7).
- **Call depth.** The address stack holds **7 nested calls**. An 8th call silently destroys the oldest return
  address (MCS-8 p. 7). Interrupts use the same stack: an interrupt arriving at depth 7 destroys one. The interpreter
  must keep its own deeper stacks in RAM, as the report's does (p. 11).
- **Flags.** They are not readable as a byte, and there is no PUSH/POP.

## 2. Memory map (configuration)

| Address (hex) | Address (octal) | Size | Use |
|---|---|---|---|
| `0000`–`003F` | `000000`–`000077` | 64 | Interrupt and restart entries: 8 slots of 8 bytes. `0000` is the cold-start entry, `0038` the real-time clock (§5). |
| `0040`–`37FF` | `000100`–`033777` | 14 272 | The interpreter: code, tables and working RAM (symbol table, stacks, FP accumulators) |
| `3800`–`3FFF` | `034000`–`037777` | 2 048 | The **user area**: source text, output (data) page and arrays. These are the report's "addresses 14K through 16K−1" (p. 5). |

- **RAM everywhere.** All 16 K is RAM. The whole image is loaded before power-on (§8); nothing is in ROM. On a real
  Micral N this is two M1202 RAM cards of 8 K, loaded through a loader card (Micral ch. III).
- **No monitor.** The MIC 01 monitor, whose ROM sits at `3800`–`3FFF` (Micral p. 78), is **not fitted**. Its
  addresses are the report's user area.
- **Inside the 0–14 K area,** the interpreter decides its own layout. This contract fixes only the entry points and
  the user area.

## 3. Input and output (documented mechanism, configured addresses)

The 8008 has two I/O instructions (MCS-8 p. 14).

**Input, `INP g` (g = 0…7).** The Micral uses the port number as a **group** and the accumulator, loaded before the
INP, as the **channel** within it (0–255; Micral p. 30, p. 45). The pattern is:

```
LAI ch      ; the channel
INP g       ; the group; the byte arrives in A
```

**Output, `OUT p` (p = 8…31,** octal `10`–`37`). It writes A to output byte p. Output 23 (`27` octal) is the Micral's
interrupt-enable register (Micral pp. 30–31).

### 3.1 The assignments

| Direction | Group or port | Channel (A) | Device | Meaning |
|---|---|---|---|---|
| in | group 0 | 0 | TTY coupler | received character (7 bits; bit 7 is 0) |
| in | group 0 | 1 | TTY coupler | status: bit 0 input ready, bit 4 stop-bit error, bit 5 parity error, bit 6 framing error, bit 7 output ready (the MIC 01 assignment, Micral p. 80) |
| in | group 1 | 0 | replica keyboard | key code (§6.2); reading clears the strobe |
| in | group 1 | 1 | replica keyboard | status: bit 0 = a key is waiting (the report's "keyboard strobe", p. 7) |
| in | group 1 | 2 | replica display card | the display base address, low byte (read back) |
| in | group 1 | 3 | replica display card | the display base address, high six bits (read back) |
| out | 8 (`10`) | — | TTY coupler | character to send |
| out | 24 (`30`) | — | replica display card | display base address, low byte |
| out | 25 (`31`) | — | replica display card | display base address, high six bits. Takes effect at once and latches both bytes. |
| out | 26 (`32`) | — | replica display card | control: bit 0 shows end-of-line marks, bit 1 blanks the display; 0 at power-on |
| out | 23 (`27`) | — | processor card | interrupt enable: bit n enables level n (1–7), bit 0 is the watch-dog lamp (Micral p. 31) |

**Other values:**
- **Unassigned inputs** read `000`.
- **Unassigned outputs** are ignored.
- **The TTY.** It is an ASR-33 class terminal at 110 baud: 10 characters per second, so 100 ms per character. The
  harness can run it faster (§8). Output ready drops for one character time after each OUT 8.

## 4. Processor-card instructions (documented)

The Micral's processor card decodes three opcodes of its own as the 8008 fetches them (Micral p. 28, Fig. 2.22;
pp. 30, 33–35):

| Mnemonic | Code (hex / octal) | The 8008 executes | The card adds |
|---|---|---|---|
| MAS | `D2` / `322` | LCC (a no-op) | masks all interrupt levels except 0 |
| DMS | `F6` / `366` | LLL (a no-op) | unmasks the enabled levels |
| REI | `1F` / `037` | RET | unmasks: a return from an interrupt |

The assembler accepts them as the plain 8008 instructions (`LCC`, `LLL`, `RET` with XXX = 011). A `DEF 322B` also
works.

## 5. Interrupts (documented; configuration in bold)

- **Eight levels** (Micral pp. 13, 33–35):
  - level 0 (INIT) cannot be masked or disabled;
  - levels 1–7 are enabled by OUT 23 and masked and unmasked as a whole by MAS and DMS;
  - priority goes 7 > … > 1 > 0 at recognition.
- **Vectors.** Level n is entered with RST n, at address `8n` (`00`, `08` … `38`). Each slot holds 8 bytes. Its
  first instruction cannot be interrupted; it should be a MAS or a JMP.
- **Real-time clock.** Level 7, 10 ms (Micral p. 37).
- **At power-on: all levels 1–7 disabled and masked.** The interpreter needs no interrupt. The report's operating
  system polls the keyboard (p. 4, p. 7), and so does 8008 Basic: **no device in this configuration raises levels
  1–6.**
- **Cold start.** Power-on and the INIT key raise level 0: RST 0, so execution starts at **`0000`** (Micral p. 16,
  "Automatic start"). The stack pointer is wherever it was. After a cold start the interpreter should treat its
  return stack as empty and must not return from the entry.

## 6. The replica display card and keyboard (replica)

> **Replica.** This card is not an R2E product and no 1974 drawing of it exists. It is the project's design of the
> interface the report assumes: "a custom-designed hardware interface which continuously displays the contents of a
> 2K buffer in Intel memory" (p. 1), whose display base the operating system can switch between the program page and
> the data page (p. 7). It is labelled "Replica display card (8008 Basic, 2026)" in the machine, its documentation
> and its exhibit.

### 6.1 The display

| Property | Value |
|---|---|
| Screen | 16 rows × 64 columns, upper case, white on black: the raster a black-and-white television can show (192 lines) |
| Memory | No memory of its own: the card reads the system RAM. It scans up to **2048 bytes** starting at the **display base address**, wrapping from `3FFF` to `0000`. |
| Base address | 14 bits, set through OUT 24 (low) then OUT 25 (high; this latches). At power-on it is `3800`, the start of the user area. |
| Refresh | Continuous: what the interpreter writes is visible at the next frame (60 frames a second). |
| Character generator | A **Signetics 2513** (2513NX/CM2140 ASCII font, 5 × 7 in 8 rows), the replica card's choice (project decision): the glyphs of the Signetics *MOS* data book (1972), p. 71. A cell is 6 dots × 12 lines, so the raster is 384 × 192. |

**Layout rules, applied in order from the base address.** The card stops when the 2048 bytes are scanned or row 16
is full.

1. **`134` octal (`5C`, `\`)** is the report's end-of-line code (token table, p. 17). It ends the row; the rest of
   the row is blank. It is drawn as a visible mark only when control bit 0 is set.
2. **`201`–`246` octal (`81`–`A6`)**, the report's keyword and operator tokens (pp. 15–16), are drawn as their text,
   exactly as in the report's token table and without added spaces (§6.3). A token that does not fit at the end of a
   row continues on the next row. The unused codes in that range are drawn as nothing.
3. **`247`–`257` octal (`A7`–`AF`)** draw nothing and take no column. They are **reserved for markers** the
   interpreter may use: begin-of-text, end-of-text, end-of-memory and so on. The report's figure on p. 5 shows `[`
   and `]` for them.
4. **`040`–`137` octal (`20`–`5F`)**: the 64-character upper-case ASCII set, drawn as itself. `@` (`100` octal) is the
   report's cursor (p. 4) and is drawn as `@`.
5. **Lower-case `140`–`177`** are drawn as their upper-case letters. Every other code is drawn as a blank.
6. **A row wraps** after column 64.

**Rule 1 is the card's own.** The report's "end-of-line" is a stored character, and its screens (Appendix D) show
each statement on its own row. The card therefore performs the line break, so that the interpreter's insert and
delete need move only the stored text (p. 5).

### 6.2 The keyboard

The keyboard is an ASCII keyboard with the report's single-key keywords and editing keys (p. 2, pp. 4–8). One key
code waits in a one-byte buffer, as in the report: "a single one-byte hardware buffer" (p. 6). A new key overwrites
the waiting one if it was not read, and the harness reports that as an overrun.

| Codes (octal) | Keys |
|---|---|
| `040`–`137` | The upper-case ASCII set: letters, digits, punctuation, space |
| `134` | END OF LINE (the host's Enter or Return key) |
| `201`–`246` | The keyword and operator keys, with the codes of the report's token table (§6.3) |
| `260` | → cursor right |
| `261` | ← cursor left |
| `262` | ↑ cursor up (to the beginning of the line, or of the previous line, p. 4) |
| `263` | ↓ cursor down |
| `264` | SCROLL UP 1 |
| `265` | SCROLL DOWN 1 |
| `266` | SCROLL UP 8 |
| `267` | SCROLL DOWN 8 |
| `270` | DELETE CHARACTER |
| `271` | DELETE LINE |
| `272` | REPLACE (the next character replaces, p. 4) |
| `300` | RUN |
| `301` | STOP IMMEDIATE |
| `302` | EXECUTE IMMEDIATE |
| `303` | RESTART |
| `304` | BASIC mode |
| `305` | TEXT mode |
| `306` | PROGRAM PAGE |
| `307` | DATA PAGE |
| `310`–`312` | reserved, not implemented, as in the report (p. 6): FILE SCREEN TO TAPE, MOVE TAPE TO SCREEN, SORT SCREEN BY SEQUENCE NUMBERS |

**Assignment.** The report gives the keys but not their codes. Codes `201`–`246` follow its token table; all the
others above `177` are this contract's assignment.

### 6.3 Token codes (from the report, pp. 15–16)

| Octal | Decimal | Text |
|---|---|---|
| 201 | 129 | LET |
| 202 | 130 | DIM |
| 203 | 131 | DEF |
| 204 | 132 | REM |
| 205 | 133 | GOTO |
| 206 | 134 | IF |
| 207 | 135 | FOR |
| 210 | 136 | TO |
| 212 | 138 | NEXT |
| 213 | 139 | GOSUB |
| 214 | 140 | RETURN |
| 215 | 141 | INPUT |
| 216 | 142 | PRINT |
| 217 | 143 | STOP |
| 220 | 144 | END |
| 221 | 145 | STEP |
| 222 | 146 | THEN |
| 223 | 147 | NOT |
| 224 | 148 | AND |
| 225 | 149 | OR |
| 232 | 154 | FN |
| 233 | 155 | SIN |
| 234 | 156 | ATN |
| 235 | 157 | COS |
| 236 | 158 | EXP |
| 237 | 159 | LOG |
| 240 | 160 | SQR |
| 241 | 161 | `<` |
| 242 | 162 | `<=` |
| 243 | 163 | `>` |
| 244 | 164 | `>=` |
| 245 | 165 | `=` |
| 246 | 166 | `#` (not equal) |

Unused in the range: 211 (137) and 226–231 (150–153), drawn as nothing.

**Single-character operators.** `+ - * / ↑ ( ) " ,` are their ASCII codes (p. 16): `↑` is `^` (`136`). A typed `#` is `043`;
the not-equal key gives the token `246`.

## 7. Speed and timing (documented)

| Item | Time |
|---|---|
| Register instruction (5 states) | 20 µs |
| Memory-reference instruction (8 states) | 32 µs |
| JMP / CAL (11 states) | 44 µs |
| RET (5 states) | 20 µs |
| INP | 32 µs |
| OUT | 24 µs |

The report's insertion estimate on p. 6, (50 + 20n) × 20 µs, is reproduced at this speed.

## 8. The headless harness (configuration)

**Command.**

```
micral-run IMAGE.bin [options]
```

**What it does.**
1. Loads `IMAGE.bin` at `0000`; the rest of memory is zero.
2. Powers on, which is INIT (§5).
3. Runs until a stop condition.
4. Prints the screen as 16 lines of text, then the registers and the reason it stopped.

**Options.**

| Option | Meaning |
|---|---|
| `--keys TEXT` | Keys to type. The first is offered after 20 ms of machine time; each next one 20 ms after the previous one was read. That is the report's 10 characters a second burst, with margin. Escapes: `\n` END OF LINE (`134`); `{LET}` … `{SQR}` the keyword keys (by their text: `{GOTO}`, `{FN}` …); `{LT} {LE} {GT} {GE} {EQ} {NE}` the relational keys; `{RUN} {STOPIMM} {EXEC} {RESTART} {BASIC} {TEXT} {PROG} {DATA} {RIGHT} {LEFT} {UP} {DOWN} {SUP1} {SDN1} {SUP8} {SDN8} {DEL} {DELLINE} {REPL}` the command keys; `{ddd}` any octal code; `\{` and `\\` for the characters themselves. |
| `--keys-file FILE` | The same, from a file |
| `--tty-in TEXT` | Characters for the TTY coupler's input |
| `--max-states N` | Stop after N states (default 250 000 000, 1000 s of machine time) |
| `--until-halt` | Stop at HLT with levels 1–7 disabled (the default stop condition) |
| `--until-idle MS` | Stop when every key has been typed and read, and MS ms of machine time have passed since |
| `--fast-tty` | The TTY takes no time |
| `--screen FILE` | Write the screen dump to FILE as UTF-8 text |
| `--trace FILE` | Write one line per instruction (address, opcode, registers, states) |
| `--pgm FILE` | Write the raster through the 2513 as a binary PGM (P5), 384 × 192 |
| `--json` | Print the final state as JSON: registers, stack, states, keyboard overruns, TTY output, screen rows |

**Exit status.** 0 for HLT or idle, 1 for `--max-states` reached, 2 for a load error.

**Builds.** The same harness exists as a native binary and as a Node script over the WebAssembly build, with the same
options and the same output.

## 9. What the interpreter must provide

- A cold-start entry at `0000`: a JMP within the first 8 bytes, because level 1's slot starts at `0008`.
- Its own handling of the user area `3800`–`3FFF`, including the markers.
- It must not rely on any register or memory value at power-on except the loaded image. The 8008 clears its
  registers at power-on, but a warm restart from INIT does not.
- It must use at most **7 levels of CAL/RST** at any moment. A level-0 INIT can arrive at any time and needs none:
  it restarts.
- **The floating point is the original Datapoint package, ported to the 8008** (two parity tests inverted;
  © Datapoint Corporation, 1971–72).
  - Its functions need all seven call levels, counting the caller's own call, so they may be called only from the
    interpreter's top level.
  - Its arithmetic needs 5–6 levels, its conversions 6.
  - Its error branches are jumps in RAM, which the interpreter sets to its own handlers. The defaults let exponents
    wrap silently.

## 10. Versions

- **1.0, 7 December 2026.** First version.
- **1.1, 7 December 2026.**
  - The screen is 16 rows of 64 (it was 32): the 2 K buffer scrolls through a television's raster. The report's scroll keys move by 1 or 8 lines, half a screen.
  - The character generator is the Signetics 2513.
  - The harness has `--pgm`.
- **1.2, 7 December 2026.** §9: the original floating-point package and its call-depth needs.
