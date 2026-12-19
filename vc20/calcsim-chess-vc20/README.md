# CalcSim Chess VC 20 2026.1

A chess program for the Commodore VC 20 (VIC-20) with 32 KB of expansion memory, PAL or NTSC, written in 6502
assembly in December 2026: a board of multicolour characters with the program's own figurines, moves typed as
`e2e4`, and seven levels by the average time a move. Its engine is LEO VII, the engine of
[CalcSim Chess C64 2026.2](../../c64/calcsim-chess-c64/README.md), assembled for the VC 20's memory from the same
source, [`leo/engine`](../../leo/README.md); it searches the C64 engine's trees node for node. This folder holds the source of release **2026.1** of
16 December 2026.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The start on a PAL VC 20: the board and the panel](docs/images/start-pal.png)
![1.e4 Nf6 from the opening table](docs/images/game-pal.png)

## Run it

- **Machines:** a VC 20 or VIC-20, PAL or NTSC, with RAM in blocks 1, 2 and 3 (`$2000-$7FFF`) and block 5
  (`$A000-$BFFF`): 32 KB of expansion, no cartridge at `$A000`. With 8 KB or more in block 1 the KERNAL puts BASIC
  at `$1201` and the screen at `$1000`, where the program expects them. An unexpanded VC 20 cannot run it.
- **From the disk** (`../images/calcsim-chess-vc20-2026.1.d64`): `LOAD"*",8` and `RUN`; about 48 seconds with a 1541.
- **From the tape** (`../images/calcsim-chess-vc20-2026.1.tap`): `LOAD` and `RUN`; about 5 minutes 10 seconds of tape
  on a PAL machine, 5 minutes 37 seconds on NTSC.
- **The program alone:** `../images/calcsim-chess-vc20-2026.1.prg` loads at `$1201`; load and `RUN` it from any
  medium.
- **Playing:** you play White and type a move as four characters, from-square and to-square, and RETURN: `e2e4`.
  A promotion adds the piece (`e7e8n`; a queen when none is typed). DEL takes a character back. With an empty line:
  - `N` a new game; `T` a move back (the program then plays no side until `S`);
  - `S` the program takes the side to move; `P` it plays both sides (any key stops it);
  - `L` the next level: 2, 5, 10, 15, 30, 60 or 180 seconds a move on average (15 s at the start);
  - `V` the board turned.
- **What it shows:** the panel under the board gives the level, the last move, and while the program thinks the
  depth and the score of its search; "BOOK MOVE" when it played from its opening table. The game ends with mate,
  stalemate, 75 moves without a capture or a pawn move, or a dead position (king against king, knight or bishop).

## Take it home

| File | What | Size |
|---|---|---|
| `../images/calcsim-chess-vc20-2026.1.d64` | the disk: one program, `CALCSIM CHESS` | 174,848 bytes |
| `../images/calcsim-chess-vc20-2026.1.tap` | the tape, as the VC 20's own SAVE writes it (TAP version 1) | 778,182 bytes |
| `../images/calcsim-chess-vc20-2026.1.prg` | the program alone | 18,427 bytes |

SHA-256 in `../images/SHA256SUMS`.

## How it works

- **The engine** is CalcSim Chess C64's 6510 engine at LEO VII, unchanged in its search and evaluation: alpha-beta
  with a transposition table, quiescence search with exchange evaluation, a verified null move, reverse futility
  pruning, late move reductions, an aspiration window and tuned piece-square tables
  (`../../c64/calcsim-chess-c64/docs/DESIGN.md` describes them). The 6510 code runs on the VC 20's 6502 as it is.
- **The memory map** (`../../leo/engine/mach/vc20.a`, with the program's own part in `src/vc20/map.a`): the C64
  program keeps engine data in pages the VC 20 has elsewhere. The engine defines each such address as the C64
  address plus a relocation per page (`RP_pp`), and the VC 20's map sets them, keeping the low bytes, so that every page crossing and alignment the engine relies on holds. With block 5
  the transposition table, the null move's cells and the exchange evaluation's arrays keep their C64 addresses, and
  the table and the move stack keep their C64 sizes. The VIC sees only the unexpanded 5 KB and the character ROM, so
  the screen (`$1000`) and the program's characters (`$1C00`) stay there (Commodore, "VIC-20 Programmer's Reference
  Guide", 1982, chapter 3 and the memory maps of its appendix). The program loads at `$1201`; its one-time start at
  `$5200` sets up the tables and is then given over to the engine's data.
- **The screen** (`src/vc20/disp.a`, `src/vc20/glyphs.a`): 22 columns by 23 rows. The board is 8 x 8 squares of 2 x 2
  characters in the VIC's multicolour mode: the square's colour (yellow or green) from colour RAM, White's pieces in
  the auxiliary colour (white), Black's in the border colour (black). The 49 characters are drawn as dot patterns in
  `tools/vcglyph.py`. The text uses the character ROM's capitals.
- **The keyboard and the clock:** the keys are read through the KERNAL (GETIN). The KERNAL sets VIA 2's timer 1 to
  about 60 interrupts a second on PAL and NTSC machines alike (the KERNAL's latch values `$4826` PAL and `$4289`
  NTSC); the program's interrupt handler counts the engine's clock there and goes on to the KERNAL's.
- **Two root cells:** the engine reads two cells of its root frame, FR_DEP[0] and QSPL[0], before anything writes
  them; the C64 program finds them zero by chance. The program's start zeroes both, so the search never depends on
  what the memory held before.

## How it was checked

`tests/README.md` gives the details. In short:

- **The same search.** In the C64 engine's test harness, the VC 20 build searches the C64 build's trees exactly:
  91,888 nodes at depth 4 and 246,936 at depth 5 over 36 positions, with the same fingerprints and the same best
  moves. Perft on the 24 lines of the suite gives every count.
- **On the machine.** The bench (`build/bench-vc20.prg`: eight positions at depth 4) gives the C64 engine's node
  count for every position on the project's emulated VC 20, PAL and NTSC, and the same counts and clock ticks on its
  second, independently written VC 20 emulation.
- **Games.** At 2 s a move against itself, every game ended legally: on PAL in 88 plies (Black mates) and 174 plies
  (a dead position), on NTSC in 153 plies (White mates).
- **The media.** `LOAD"*",8` from the disk (48.0 machine seconds on PAL, 47.5 on NTSC) and `LOAD` from the tape
  (310.5 s PAL, 336.5 s NTSC) put the program into memory byte for byte; `RUN` starts it.

Checked in emulation only. No report from a real VC 20 exists yet.

## Measured

The bench, eight positions at depth 4 (31,319 nodes, the C64 engine's count), the time from the machine's own clock:

| Machine | Seconds | Nodes a second |
|---|---|---|
| VC 20, PAL | 127.5 | 245.6 |
| VIC-20, NTSC | 138.3 | 226.4 |
| C64 PAL, CalcSim Chess C64's engine | 150.9 | 207.6 |

The VIC reads memory in the half of each clock cycle that the 6502 leaves free and takes no cycles from it; the C64's
VIC-II takes some for its character and sprite fetches.

## Build it

`sh build.sh` (from anywhere) assembles the program and the bench with ACME 0.97, writes the disk with VICE's c1541
and the tape with `../../tools/cbmtap/cbmtap.py`, regenerates the piece characters and compares them, and checks every
product byte for byte against `../images/SHA256SUMS` and `tests/expected/builds.sha256`. Needs ACME 0.97, c1541 from
VICE 3.7 or newer and Python 3.8 or newer. `sh ../build.sh` builds every VC 20 program.

## Layout

```
build.sh                 the build and its byte check
src/chess-vc20.a         the program's top file: the engine's version (LV 70, LEO VII) and switches, the map, the shell
src/bench-vc20.a         the bench's top file
src/vc20/                the VC 20: the program's memory map, screen, keyboard and clock, piece characters, one-time start
src/cbm/                 the shell shared with CalcSim Chess PET; the bench and its positions
../../leo/engine/        the engine LEO, one source for the C64, C128, VC 20, PET and NES programs; the VC 20's
                         engine map is its mach/vc20.a (the build reads it through ACME's search path, -I ../../leo)
tools/vcglyph.py         the piece characters' generator
tests/                   the checks (README.md) and the bench's expected hash
docs/images/             screenshots
```

## Licence and provenance

MIT, with the reference Copyright 1976 Peter Jennings benlo.com (`LICENSE`). `NOTICE` names the parts and their
terms, `PROVENANCE` where each came from.
