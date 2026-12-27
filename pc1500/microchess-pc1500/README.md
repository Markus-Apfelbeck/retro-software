# MicroChess for the PC-1500

MicroChess, the chess program Peter Jennings wrote in 1976 for the 1 KB of the KIM-1, on the Sharp PC-1500. The
6502 program is translated instruction by instruction to the PC-1500's LH5801: its algorithm and its data are the
1976 ones, and its data page keeps the KIM-1 zero page's layout byte for byte, so the port can be checked against the
original after every key. It runs on a PC-1500 or a PC-1500A without a memory module.

MicroChess © 1976 Peter Jennings, benlo.com, used with permission. The port of 2026 is MIT, as Jennings' page asks
of derivations (`LICENSE`).

![C, then ENTER: the computer opens with the king's pawn, 0F 13 33; the up arrow shows its first rank](docs/images/microchess-pk4.png)
![After 6343 F and ENTER: the knight from the opening book, 06 01 22](docs/images/microchess-nkb3.png)

## Run it

- **Machine:** a PC-1500 or PC-1500A, no module. The program takes 40C5-47FC, all of the RAM BASIC has after `NEW0`.
- **Loading:** `NEW0`, then `NEW &47FF` (BASIC's area moves to 47FF: MEM shows 0 and the program's RAM is protected),
  then the block `../images/microchess-pc1500-2026.1.bin` into 40C5-47FC, then `CALL &4200`. In the museum the
  start does this, after its preparation (BREAK and CL until the prompt, then PRO mode: a program still running, or
  the power-on's NEW0? :CHECK, would take the lines, and RUN mode answers NEW with ERROR 26). CL leaves MicroChess for
  BASIC with MEM 0: `NEW0` gives BASIC its RAM back. On the machine the block goes in with a monitor, a tape made by
  `CSAVE M` (a tape image follows with the museum's PC-1500 cassette), or any loader for memory blocks.
- **The line** shows what the KIM-1 showed on its six LEDs: the man, the FROM square and the TO square as two-digit
  numbers (rank and file, 0-7: 13 is rank 1, file 3). The arrow keys show one rank of the board beside it, up for
  the rank above and down for the rank below: the side to move's men in capitals, the other side's in small letters,
  `.` an empty square, the files from left to right as the 1976 board's columns 7 to 0.
- **The keys** are the KIM-1's, as the manual describes them: C sets up a game with the computer playing White,
  E exchanges the sides, a move is four digits (FROM, TO) and F, ENTER (the KIM-1's PC key) lets the computer move.
  CL returns to BASIC. FF FF FF is the computer's resignation.

## How it is built

`src/microchess.lh` is the port: the 1976 program's lines as comments (`;6502:`), the LH5801 instructions beside
them. 6502 A is A; X and Y are the LH5801's XL and YL; an indexed access goes through U, whose high byte holds the
data page's (4100) throughout (`%IX`, `%IY`, expanded by `tools/lhpp.py`). The 6502's N flag has no
LH5801 counterpart: each BMI and BPL is a carry test where the value's range allows it, else a test of bit 7. The V
flag, which MicroChess uses for "this move captures", is a cell of the data page. MicroChess's second stack (its
moves) lives in the data page below the cells. The keyboard is read through the system ROM's wait-for-key routine
(E243, which returns the key in A and clobbers X and U); the line is written straight into the LCD's display RAM in
the ROM's own font.

## How it was checked

`tests/README.md` gives the details. The same keys go to the 1976 program (its KIM-1 bytes, on a minimal
6502 interpreter, `tests/mini6502.py`) and to the port (on the museum's LH5801 core, `tests/lh5801.ts`); after the
keys, the data page (the board, the counters, the best move) is compared byte for byte. The opening book, a search
out of the book at SUPER BLITZ, 30 moves of self-play at SUPER BLITZ and 12 at NORMAL: no byte differs. On the
museum's PC-1500 with Sharp's ROM, the start, the opening moves, a reply, the rank viewer and CL back to BASIC work;
out of the book the first move at NORMAL took 194.7 s.

Checked in emulation only. No report from a real PC-1500 exists yet.

## Build it

`sh build.sh` (from anywhere) assembles the port with the project's LH5801 assembler (Python 3.8, Node.js 22.6 or
newer), checks the block against `../images/SHA256SUMS` and plays the opening moves of `tests/README.md` on both
programs, comparing the data pages.

## Layout

| Path | What |
|---|---|
| `src/microchess.lh` | the port: the program, its data page, the keyboard and display routines |
| `../../pet/microchess-pet/kim1/` | the 1976 KIM-1 blocks, the reference of the tests |
| `tools/lhpp.py` | expands the two index macros; the assembler is `../calcsim-chess-pc1500/tools/lhasm.mts` |
| `tests/` | the differential test against the 1976 program |
| `docs/images/` | the two pictures above, from the museum's PC-1500 |
| `build.sh` | the build and its check |

## Licence and provenance

MIT: Copyright 1976 Peter Jennings benlo.com, with the MIT License text (`LICENSE`); the port's own code MIT, calcsim
2026. `NOTICE` lists the parts and their terms; `PROVENANCE` how the port was made.
