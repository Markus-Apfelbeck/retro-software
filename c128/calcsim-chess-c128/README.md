# CalcSim Chess C128 2026.2

A chess program for the Commodore 128 in C128 mode, written in 6502 assembly in December 2026. It draws on the
80-column screen and runs the 8502 at 2 MHz all the time. Its engine is LEO VII.2, the engine of
[CalcSim Chess C64 2026.4](../../c64/calcsim-chess-c64/README.md), assembled for the C128 from the same source,
[`leo/engine`](../../leo/README.md); the C128 gives its transposition table the second 64 KB bank: 4,096 entries,
eight times the C64's 512. This folder holds the source of release **2026.2** of 20 December 2026.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The start on a PAL C128: the board, level 3, both clocks](docs/images/start-pal.png)
![1.e4 e5 2.d4 d5: the first reply from the line book, the second searched](docs/images/game-pal.png)

## Run it

- **Boot:** switch the C128 on with `../images/calcsim-chess-c128-2026.2.d64` in drive 8 (a 1571 or a 1541). The
  machine boots it ("BOOTING CALCSIM CHESS C128...") and the board appears, about 70 seconds later on the serial
  bus's slow protocol.
- **Without the boot sector:** `LOAD"CHESS128",8` and `RUN`.
- **Display:** an 80-column monitor on the RGBI port. The 40-column screen is black: at 2 MHz the VIC-IIe
  gives no picture, and the program sets its border to black.

| Key | Effect |
|---|---|
| `E2E4`, RETURN | play a move: from-square and to-square. Castling is the king's move (`E1G1`). A promotion takes a piece letter (`E7E8N`); without one it is a queen. DEL corrects |
| F1 | the program plays the side to move; the visitor plays the other side |
| F3 | the program plays both sides. F3 during its move hands the side then to move back |
| O | two players at the keyboard, no program |
| F5 | the level |
| F7 | a new game |
| `-` | a move back. With the program playing, it goes back to the visitor's last move |
| SPACE | while the program thinks: move now |

The levels are the average time a move over the game (the program may spend more on one move and less on another,
up to the limit): 1: 2 s (limit 5 s), 2: 5 s (12.5 s), 3, the start: 10 s (25 s), 4: 24 s (60 s), 5: 1 min (2.5 min),
6: 3 min (7.5 min), 7: depth 5 with no book and no clock. A game ends at checkmate or stalemate, the third
occurrence of a position, the 50-move rule, too little material to mate, or 400 plies.

## How it works

- **The engine** is LEO VII.2, CalcSim Chess C64 2026.4's search and evaluation, assembled for the C128 as LEO's
  machine 1 (`MACH 1`, `../../leo/engine/mach/c128.a`). It runs in RAM bank 0 at the addresses it has on the C64 and
  never touches the C128's I/O block or the MMU outside its own windows; with the table in bank 0 it is the C64's
  test core byte for byte. The program does not think on the visitor's time. Its opening book is the C64 program's small line book (the 20 lines of CalcSim Chess
  Poly-88).
- **The table in bank 1** (TT128): 8 banks of 512 entries at `$4000-$BFFF` of the second 64 KB bank. Every access
  opens a window into bank 1 through the MMU's preset configurations (a store to `$FF02`, then `$FF01` back: 4
  cycles each, no register), and the engine's code that runs inside a window lies in the 16 KB the two banks share.
- **The program** (`src/shell/shell.a`) is new code for the C128: the 80-column board of 7 x 3 character squares
  (White's pieces as outlines, Black's as silhouettes, the last move marked), the panel with both clocks, the status,
  the last eight moves and the search's depth, evaluation, nodes and time, the keyboard and the game's rules for its
  end. It lives in RAM the engine never uses (`$C000-$C7FF`, `$E000-$FDFF`) and calls the engine as the engine's test
  harness does. The KERNAL is switched off once the program runs; the 8502 runs at 2 MHz from the start, and the
  interrupt (CIA 1's timer A, 1/60 s of the 1 MHz clock on PAL and NTSC) enters through common RAM, so that it may
  come while the engine has bank 1 selected.
- **The loader** (`src/shell/boot.a`) is the disk's boot sector and the program `CHESS128`: it loads the shell to
  bank 0 and the engine to bank 1, where the KERNAL's own work areas are not in the way, and the shell copies the
  engine into bank 0.

## How it was checked

All in emulation, in the museum's C128 (the PAL and NTSC machines) and in the project's test harness, whose model
of the C128's memory is written independently; no report from a real C128 yet. `tests/README.md` has the details.

- **The table.** A self-play test at 24 s a move on average, C128 against C128, the table in bank 1 against the C64's
  table, both with LEO VII: +35.5 Elo [+20.8, +50.4] (95 %) after 1,168 games (a sequential test, decided for the
  larger table). The larger opening book was tested the same way and lost, -22.9 Elo [-35.8, -10.0] after 1,690
  games, so this program keeps the line book. LEO VII.1's corrections were measured on the C64 for a loss and showed
  none (+0.1 Elo [-6.0, +6.1] in 6,698 games).
- **LEO VII.2 on the C128.** On 1,036 positions at depth 4 the engine without its corrections gives LEO VII.1's move, score
  and node count on every one, in 3.8 % (36 test positions) and 5.7 % (1,000 positions from games) less machine time. The
  corrections, the fifty-move rule and dead material in the search, change 1 of the 36 and 15 of the 1,000, as on the C64. No
  game was played between 2026.2 and 2026.1 on the C128; the C64's match results are in its README.
- **The same engine.** Built at LEO VII, the engine file of this program is the core of that self-play test byte for
  byte. At LEO VII.2, on the 36 test positions at depth 5, the table in bank 1 searches 239,486 nodes in 483.3 machine
  seconds (2026.1: 239,489 in 500.8 s).
- **Power-on RAM.** A real machine does not start with zeroed RAM. From the same machine state at the boot sector's first
  instruction, with every cell that nothing had written by then filled (133,901 cells of the main RAM, the 80-column chip's
  RAM and the colour RAM), the program ran through a game, take-backs, searches, the mate and the book with its clock
  running: every checkpoint came at the same cycle, with the same record, search results and picture, under six fills in
  PAL and in NTSC, three of them random. The same program without the four settings fails this test. Before the program
  runs, the C128's own start depends on its RAM: the KERNAL counts a cell down that nothing has set, so the program starts
  some milliseconds earlier or later, and with that picks another opening move.
- **The picture.** Six played sequences with all take-backs, among them castling on both wings, en passant and promotion:
  after each of 167 positions the square colours and the pieces on the 80-column screen were compared with a board kept by
  the test, PAL and NTSC; no square was wrong. A build that leaves one rook undrawn fails the test.
- **Starting.** The disk boots from power-on, PAL and NTSC, to the board in 72.1 machine seconds; `LOAD"CHESS128",8`
  and `RUN` start it from a disk without the boot sector.
- **Typed play.** An illegal move is refused; the Opera game (Morphy, Paris 1858) typed move by move ends in "CHECKMATE:
  WHITE WINS", and after a move back the mate is typed again.
- **The program against itself** at level 1 played a game to its end (a draw by repetition).
- **The same search as the engine alone.** At level 7 the program's search after 1.e4 visits 8,459 nodes; the engine
  alone, given the same calls in the same order, visits the same 8,459. The program's interrupt costs that search
  0.37 % on PAL (1,025 ticks against the engine's 17.021 s).

## Build it

`sh build.sh` (from this folder or anywhere) assembles the engine from `../../leo/engine`, the shell and the loader,
writes the disk and compares the disk with `../images/SHA256SUMS` and every other product with
`tests/expected/builds.sha256`; then it does the same for release 2026.1, which the same sources give at LEO VII.1
(`-DLV=71`). It needs ACME 0.97 and Python 3.8 or newer; with Pillow it also draws the piece set
again and compares it. `sh ../build.sh` builds every C128 program.

## Layout

```
build.sh                 the build and its byte check
src/chess128-core.a      the engine file: LEO's C128 core at LEO VII.2 (../../leo/engine/cores/c128.a)
src/shell/shell.a        the 80-column program
src/shell/boot.a         the loader: the boot sector and the program CHESS128
art/pieces-7x3.bin       the piece set (tools/pieces.py draws it)
tools/                   pieces.py, mkglyphs.py (the piece set as ACME source), mkd64.py (the disk)
tests/                   the checks (README.md) and the products' expected hashes
docs/images/             screenshots (the museum's C128, PAL)
```

## Licence and provenance

MIT, with the reference Copyright 1976 Peter Jennings benlo.com (`LICENSE`). `NOTICE` names the parts and their
terms, `PROVENANCE` where each came from.
