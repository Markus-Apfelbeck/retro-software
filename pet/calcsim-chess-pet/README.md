# CalcSim Chess PET 2026.1

A chess program for the Commodore PET with BASIC 4 and 32 KB, written in 6502 assembly in December 2026: one program
for the 4032's 40 columns and the 8032's 80, a board of letters with Black's men in reverse video, moves typed
as `e2e4`, and seven levels by the average time a move. Its engine is LEO VII, the engine of
[CalcSim Chess C64 2026.2](../../c64/calcsim-chess-c64/README.md), assembled for the PET's memory from the same
source, [`leo/engine`](../../leo/README.md). This folder holds the source of release **2026.1** of 16 December 2026.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The start on a 4032: the board, Black's men in reverse video, and the panel](docs/images/start-4032.png)
![1.d4 d5 on an 8032's 80 columns](docs/images/game-8032.png)

## Run it

- **Machines:** a PET 4032 or a CBM 8032 (BASIC 4, 32 KB), 50 or 60 Hz, with a drive at 8 or a Datassette. The
  program reads the editor's line length at the start and draws the board for 40 or 80 columns. A PET 2001 with
  BASIC 1 or 2 cannot run it (the program needs BASIC 4's zero page and 32 KB).
- **From the disk** (`../images/calcsim-chess-pet-2026.1.d64`): `LOAD"*",8` and `RUN`.
- **From the tape** (`../images/calcsim-chess-pet-2026.1.tap`): `LOAD` and `RUN`; about 5 minutes 25 seconds of tape.
- **The program alone:** `../images/calcsim-chess-pet-2026.1.prg` loads at `$0401`; load and `RUN` it from any
  medium.
- **Playing:** you play White and type a move as four characters, from-square and to-square, and RETURN: `e2e4`.
  A promotion adds the piece (`e7e8n`; a queen when none is typed). DEL takes a character back. With an empty line:
  - `N` a new game; `T` a move back (the program then plays no side until `S`);
  - `S` the program takes the side to move; `P` it plays both sides (any key stops it);
  - `L` the next level: 2, 5, 10, 15, 30, 60 or 180 seconds a move on average (15 s at the start);
  - `V` the board turned.
- **What it shows:** the panel beside the board gives the level, the last move, and while the program thinks the depth
  and the score of its search; "BOOK MOVE" when it played from its opening table. The game ends with mate, stalemate,
  75 moves without a capture or a pawn move, or a dead position (king against king, knight or bishop).

## Take it home

| File | What | Size |
|---|---|---|
| `../images/calcsim-chess-pet-2026.1.d64` | the disk: one program, `CALCSIM CHESS` | 174,848 bytes |
| `../images/calcsim-chess-pet-2026.1.tap` | the tape, as the PET's own SAVE writes it (TAP version 1) | 724,060 bytes |
| `../images/calcsim-chess-pet-2026.1.prg` | the program alone | 17,074 bytes |

SHA-256 in `../images/SHA256SUMS`.

## How it works

- **The engine** is CalcSim Chess C64's 6510 engine at LEO VII, unchanged in its search and evaluation: alpha-beta with a
  transposition table, quiescence search with exchange evaluation, a verified null move, reverse futility pruning,
  late move reductions, an aspiration window and tuned piece-square tables (`../../c64/calcsim-chess-c64/docs/DESIGN.md`
  describes them). The 6510 code runs on the PET's 6502 as it is: the engine uses no 6510 port.
- **The memory map** (`../../leo/engine/mach/pet.a`, with the program's own part in `src/pet/map.a`): the C64
  program keeps engine data in pages the PET has elsewhere or not at all. The engine defines each such address as
  the C64 address plus a relocation per page (`RP_pp`), and the PET's map sets them, keeping the low bytes, so that every page crossing and alignment the engine relies on holds. Two
  sizes are smaller: the transposition table has 64 buckets of two slots (896 bytes; the C64: 256) and the move stack
  448 entries (the C64: 704). The program loads at `$0401` and ends at `$46B1`; the one-time start at `$4000` sets up
  the tables and is then given over to the engine's data, which fills RAM from `$5200` to `$7FFF`. The program never
  returns to BASIC.
- **The screen and the keyboard** (`src/pet/disp.a`): the board is drawn straight into the screen memory at `$8000`
  (Commodore, "CBM 8032 User's Manual"), 8 x 8 squares of three rows, three columns wide on 40 columns and six on 80
  so that they look square on both screens; the light squares are filled with the checkerboard graphic, a piece is
  its letter, White's plain and Black's in reverse. The line length is read at start-up, so one program serves both
  models. The keys are read through the operating system (GETIN), so the 4032's graphics keyboard and the 8032's
  business keyboard both work. The system's interrupt fills the key buffer and also counts the engine's clock, one
  tick per screen refresh: 60 a second, or 50 on a PET whose screen runs at 50 Hz, measured at the start. The
  system's jiffy clock cells `$8D-$8F` are the engine's, so the program's handler keeps them across the system's.
- **Two root cells:** the engine reads two cells of its root frame, FR_DEP[0] and QSPL[0], before anything writes
  them; the C64 program finds them zero by chance. On the PET the one-time start left bytes there, and one bench
  position searched one node more. The program's start now zeroes both; with that, every node count equals the C64
  engine's on the same table size.

## How it was checked

`tests/README.md` gives the details. In short:

- **The same search.** In the C64 engine's test harness, the PET memory map with the C64's table size searches the
  C64 build's trees exactly: 91,888 nodes at depth 4 and 246,936 at depth 5 over 36 positions, with the same
  fingerprints. With the product's quarter table it searches 5 % (depth 4) and 7 % (depth 5) more nodes and plays the
  C64 build's best move in all 36 positions at both depths. Perft on the 24 lines of the suite gives every count.
- **On the machine.** The bench (`build/bench-pet.prg`: eight positions at depth 4) gives the harness's node counts
  on the project's emulated 4032 and 8032 at 50 and 60 Hz, and the same counts and clock ticks on its second,
  independently written PET emulation.
- **Games.** At 2 s a move against itself, every game ended legally: on the 4032 at 60 Hz in 71 and 180 plies, at
  50 Hz in 69; on the 8032 at 60 Hz in 121 and 134, at 50 Hz in 123 and 168.
- **The media.** `LOAD"*",8` from the disk (4.5 machine seconds) and `LOAD` from the tape (325.5 s) put the program
  into memory byte for byte; `RUN` starts it.

Checked in emulation only. No report from a real PET exists yet.

## Measured

The bench, eight positions at depth 4 (32,729 nodes), the time from the machine's own clock:

| Machine | Seconds | Nodes a second |
|---|---|---|
| PET 4032, 60 Hz editor | 154.6 | 211.7 |
| PET 4032, 50 Hz editor | 153.6 | 213.1 |
| CBM 8032, 60 Hz editor | 164.4 | 199.1 |
| CBM 8032, 50 Hz editor | 161.6 | 202.5 |
| C64 PAL, CalcSim Chess C64's engine (31,319 nodes) | 150.9 | 207.6 |

At the same time per move (24 s on average), CalcSim Chess PET scored 47.4 % (95 % interval 43.0-51.7 %) in 400 games against CalcSim Chess C64 (LEO VII).

## Build it

`sh build.sh` (from anywhere) assembles the program and the bench with ACME 0.97, writes the disk with VICE's c1541
and the tape with `../../tools/cbmtap/cbmtap.py`, and checks every product byte for byte against
`../images/SHA256SUMS` and `tests/expected/builds.sha256`. Needs ACME 0.97, c1541 from VICE 3.7 or newer and
Python 3.8 or newer. `sh ../build.sh` builds every PET program.

## Layout

```
build.sh                 the build and its byte check
src/chess-pet.a          the program's top file: the engine's version (LV 70, LEO VII) and switches, the map, the shell
src/bench-pet.a          the bench's top file
src/pet/                 the PET: the program's memory map, screen and keyboard, one-time start
src/cbm/                 the shell shared with CalcSim Chess VC 20 (the same files); the bench and its positions
../../leo/engine/        the engine LEO, one source for the C64, C128, VC 20, PET and NES programs; the PET's engine
                         map is its mach/pet.a (the build reads it through ACME's search path, -I ../../leo)
tests/                   the checks (README.md) and the bench's expected hash
docs/images/             screenshots
```

## Licence and provenance

MIT, with the reference Copyright 1976 Peter Jennings benlo.com (`LICENSE`). `NOTICE` names the parts and their
terms, `PROVENANCE` where each came from.
