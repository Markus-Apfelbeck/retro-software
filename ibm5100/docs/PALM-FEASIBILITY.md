# Machine code on a stock IBM 5100: a feasibility study

Date: 8 December 2026. Question: how can an unmodified IBM 5100 (no extra feature cards, no modern hardware) load and
run user-written PALM machine code? This decides whether part 3 of the 5100 CHESS project (a chess program in the
5100's own PALM machine code) can be honest about running "on a stock 5100".

## Verdict

**Feasible, by IBM-documented means.** The 5100's executable ROS contains the service program DCP1 (Diagnostic
Control Program 1). The 5100 Maintenance Information Manual documents three DCP1 functions that, used together, load,
save and start a machine-code program:

1. **Alter** (DCP1 normal mode) writes hexadecimal data into any read/write storage location. IBM's text says this
   option "allows you to enter a program that can be executed immediately".
2. **Branch** (DCP1 diagnostic mode), `BR MEM@ xxxx`, starts execution at a read/write storage address.
3. **Storage dump to tape** (`C CMD 9`) writes a storage range to a tape file. **Tape to storage** (`C CMD 8`) loads a
   tape file into storage at a chosen address.

All three were run on the project's IBM 5100 model with IBM's ROS: a 22-byte PALM program was keyed in with Alter and
started with BR; it was then dumped to a tape file with C CMD 9, the machine was restarted, the file was loaded back
with C CMD 8 and started again. Both runs put the text `CHESS 5100` on the screen (evidence below).

A machine-code chess program can therefore be distributed the way IBM distributed its own diagnostics: as a tape
file, loaded with C CMD 8 and started with BR. The session is a service-mode session (DCP1 diagnostic mode). Once it
is entered, "control of the 5100 cannot be returned to the customer program", so the user restarts the machine with
RESTART afterwards. That limitation is IBM's, and the program's instructions must say so.

## The documented procedure (MIM5100, SY31-0405-3, Oct 1979)

Page numbers are the manual's printed page numbers.

| Step | Keys | Source |
|---|---|---|
| Enter DCP1 normal mode | hold CMD, press HOLD; hold CMD, press - (numeric minus) | p. 3-17 (chart "To Load DCP1 Normal Mode"), p. 3-18 |
| Alter storage | A, the four-digit address, then hexadecimal data; 16 bytes per line, EXECUTE or the 16th byte enters the line; SPACE ends | p. 3-20 ("This option allows you to enter a program that can be executed immediately.") |
| Return to the customer's job (normal mode only) | hold CMD, press + (numeric plus) | p. 3-17, p. 3-18 |
| Enter DCP1 diagnostic mode | hold CMD, press x (numeric multiply) | p. 3-21 |
| Branch to read/write storage | B R, address, EXECUTE (`BR MEM@ xxxx`); `BH` = branch and halt at an address; `BE` = branch into executable ROS | p. 3-21 ("Branch exits DCP1 diagnostic mode to execute code located in executable ROS or in read/write storage.") |
| Storage dump to tape | C, hold CMD + 9; MEM@, END@, FILE#, TYPE (0048 = storage dump, 0011 = tape copy), SELT 0000 (read/write storage), EXECUTE | p. 3-26 |
| Tape to storage | C, hold CMD + 8; MEM@, FILE#, SELT 0000, EXECUTE | p. 3-26 (also how DCP2 is loaded: MEM@ 0800, file 1, then BR 0800) |
| Leave diagnostic mode | RESTART | p. 3-21 |

The tape must be marked first (BASIC `MARK`, APL `)MARK`). CMD 9 writes the file header's type byte as entered:
the header format and the file-type table (header X'81', type 16 = patch, 17 = diagnostic, 72 = X'48' storage
dump) are on pp. 4-34 and 4-35.

## Other candidate paths, and why they are not the first choice

| Candidate | Finding |
|---|---|
| BASIC statements | 5100 BASIC (SA21-9217-3) has no PEEK, POKE, CALL or USR. Hexadecimal constants (`X'..'`) only fill character variables. No path to machine code. |
| APL | 5100 APL has no storage access primitives. The shared-variable processors (tape, printer; IBM 5100 Shared Variable Primer, Apr 1976) move data, not code. No path. |
| `PATCH` (BASIC) / `)PATCH` (APL) | Loads file 1 of the customer support cartridge (file type 16, "patch") and runs it. The program offers IMF loading, including "key-enter IMF", tape recovery and tape copy (SA21-9217-3 pp. 25-28; MIM5100 p. 6-25). The ROS thus executes a tape file type from a language command, which would make a one-command start possible. Its entry convention (load address, header fields) is not documented and would need the ROS's PATCH loader analysed as data. Kept as a later refinement, not needed for feasibility. |
| Communications / serial I/O adapter load file (file type 18) | A microprogram for an optional feature. Not a stock machine. |
| Hardware (front panel, step mode) | DISPLAY REGISTERS shows registers; there is no deposit switch. BH plus step mode is a debugging aid, not a loader. |

## Constraints for a PALM chess program under DCP1

- **Where to load.** The demonstration loaded at X'1000'. Low storage holds the four register sets
  (X'0000'-X'007F'), the ROS work areas and the display buffer (X'0200'-X'05FF', 64 x 16 characters, one byte each).
  DCP2 itself is loaded at X'0800'. A program at X'1000' and above stays clear of the display, of DCP1, and of a
  later DCP2 load. On a 16 KiB machine storage ends at X'3FFF', so 12 KiB are free for code and tables.
- **Display.** The program writes 5100 display codes straight into X'0200'-X'05FF'. Measured on the model from the
  buffer after a BASIC PRINT: A-Z = X'01'-X'1A', space X'00', 0-9 = X'1B'-X'24', '-' X'52', '*' X'3C', '.' X'2C',
  quote X'37'. Bit 7 underlines.
- **Keyboard.** The keyboard interrupts on level 3, whose I cycles always run from executable ROS (the ROS keyboard
  handler). A user program can poll the key code the way DCP1 and the languages do (device address 4, GETRB; MIM5100
  p. 2-44 keyboard codes, Appendix C). CMD + ATTN returns to DCP1 diagnostic mode, as after a DCP1 branch.
- **Speed.** One PALM microinstruction takes an I phase of 14 MCC (66.2 ns each) plus one to five E cycles, about 1 to
  2 microseconds: roughly half a million to a million microinstructions a second. The BASIC program manages about 60
  BASIC statements a second, about 10,000 microinstructions per statement inside IBM's interpreter. The same search in
  PALM should be two to three orders of magnitude faster.
- **Tools.** The project already has a PALM disassembler with IBM's mnemonics (after MIM5100
  Appendix C). An assembler that inverts it (same mnemonics,
  same operand forms) is the missing piece. No third-party 5100 tools are used (clean room).

## Evidence (project emulator, IBM's ROS, 32 KiB 5100, BASIC switch position)

- Driver: a headless script driver of the project's 5100 emulator (keys, screen text, tape images).
- `evidence/dcp1-alter-branch.script` / `.log`: CMD+HOLD, CMD+minus shows the `DCP1` header. `A 1000` and 42 hex digits
  (the program and its text) go in. SPACE, then CMD+multiply shows `DIAG DCP1`. `BR MEM@ 1000`, EXECUTE, and the top
  line reads `CHESS 5100`.
- `evidence/dcp1-cmd9-cmd8-roundtrip.script` / `.log`: BASIC `MARK 2,1,1` on a blank cartridge. The program goes in by
  Alter, then `C DUMP MEM@ 1000 END@ 10FF FILE# 0001 TYPE 0048 SELT 0000`, EXECUTE. RESTART follows, then DCP1
  diagnostic mode, `C LOAD MEM@ 1000 FILE# 0001 SELT 0000`, EXECUTE, and `BR MEM@ 1000`: the top line reads
  `CHESS 5100`. Storage X'1000'-X'1029' after the load equals what was keyed in.
- `evidence/hello-cmd9.tape`: the cartridge image written by CMD 9.
- `evidence/hello.bin` and its listing (project disassembler):

```
1000  D401  LDHI R4,R0,+2     ; R4 = X'0200' (the display buffer), skip the data word
1002  0200
1004  D501  LDHI R5,R0,+2     ; R5 = X'1020' (the text)
1006  1020
1008  860A  EMIT R6,X'0A'     ; 10 characters
100A  6750  LDBI R7,R5,+1     ; next character
100C  7740  STBI R7,R4,+1     ; onto the screen
100E  F600  SUBI R6,X'00'     ; count - 1
1010  C603  JNO R6            ; zero: skip the jump back
1012  F009  SUBI R0,X'09'     ; R0 - 10: back to 100A
1014  F001  SUBI R0,X'01'     ; R0 - 2: stay here
1020  0308 0513 1300 201C 1B1B   ; C H E S S _ 5 1 0 0 in 5100 display codes
```

## Result

The proposal below was carried out on 8 Dec 2026. `../calcsim-chess-ibm5100/palm` is the chess engine in PALM, built
with the project's assembler. It is file 3 of the cartridge, a DCP1 storage dump, and runs on a 16 KiB 5100 after C
CMD 8 and Branch. Its keyboard path is described in `../calcsim-chess-ibm5100/palm/DESIGN.md`. In DCP1's branch
state a key halts level 0, so the program first puts the ROS keyboard routine into BASIC's state and then reads the
key codes the routine leaves at X'00A1'.

## Proposal for part 3

1. A PALM assembler beside the project's disassembler.
   It uses IBM's mnemonics and operand forms and is tested by a round trip with the disassembler over all 65,536
   halfwords.
2. The chess engine in PALM with the same design as the BASIC program (10x12 board, piece lists, alpha-beta, the same
   evaluation), keyboard polling and direct display writes. Built with the assembler, verified by perft on the model
   (the program's own perft command against the published counts).
3. Distribution: a cartridge whose file holds the program as a CMD 9 storage dump (type X'48'). The start procedure
   is IBM's: DCP1, C CMD 8, BR. It is labelled "machine code, started through the IBM service program DCP1
   (MIM5100 pp. 3-17 to 3-26)". No modern loader cartridge is needed.
4. Later: analyse the ROS PATCH loader. If a type-16 file can carry the program, `PATCH` from BASIC would start it
   in one command.
