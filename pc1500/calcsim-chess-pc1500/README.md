# CalcSim Chess PC-1500 2026.1

A chess program for the Sharp PC-1500A pocket computer with the CE-161 16 KB RAM module, written in LH5801 machine
code. Its engine is **LEO pocket**, the reduced form of the engine LEO VII of
[CalcSim Chess C64](../../c64/calcsim-chess-c64/README.md), translated to the LH5801 routine by routine. On the same
position the PC-1500 program searches the same nodes in the same order as LEO pocket on the 6510: it was compared
node by node on 36 test positions. The game is played on the PC-1500's one line of 26 characters; with the CE-150
printer attached, the board is printed on request.

This folder holds release **2026.1** of 18 December 2026. It has been checked in emulation only. **No report from a
real PC-1500A exists yet; reports are welcome.**

Derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The line after the program's reply: its move, its score and depth, and the player's next move being typed](docs/images/calcsim-chess-pc1500-2026.1-reply.png)

*After 1. d4 Nf6 2. c4 g6 3. h4: the program answers 3... Nc6 (score −10 centipawns in its own view, depth 4), and
the player types B1C. The PC-1500's LCD in the project's emulator.*

## Run it

- **In the museum:** the library entry "CalcSim Chess PC-1500" (`pc1500.program.calcsim-chess-pc1500-2026`) starts
  the program on the PC-1500 exhibit with the CE-161 and the CE-150 fitted: it types the six BASIC lines, loads the
  program block and runs it.
- **On a PC-1500A with the CE-161:** the machine needs the program block `../images/calcsim-chess-pc1500-2026.1.bin`
  (22,000 bytes for 0200-57EF) in its RAM, 197 zero bytes at 0000-00C4, and the BASIC lines
  `../images/calcsim-chess-pc1500-2026.1.bas` (BASIC places them at 00C5 after `NEW0`). Type the lines in PRO mode
  after `NEW0`, load the block (this release ships no cassette image of it), switch to RUN mode and type `RUN`. The
  program then asks for the level.

**The game.**

- At the start: a digit 1-9 chooses the level, then `Y` gives the player White (any other key Black).
- The line shows the program's last move, its score in centipawns from the program's view and the depth it reached
  (`D7D5 -24 D4`); a move from the opening book or the only legal move is shown without them. The player types after
  it.
- A move is typed as from-square and to-square, `E2E4`; a fifth letter `Q`, `R`, `B` or `N` chooses the piece of a
  promotion (a queen without it). `ENTER` plays it; a move that is not legal shows `ILLEGAL`. `CL` clears the input.
- On an empty input: `↑` and `↓` show the board one rank at a time (`2 PP..PPP.`: White's men in capitals, Black's in
  small letters, `.` an empty square), `T` takes back the last pair of moves, `S` hands the side to move to the
  program, `N` starts a new game, `P` prints the board on the CE-150, and `CL` returns to BASIC (`RUN` continues the
  game).
- The program ends the game at checkmate, stalemate, the fifty-move rule, the third repetition of a position, and when
  neither side can mate.

![The board on the CE-150 after P](docs/images/calcsim-chess-pc1500-2026.1-print.png)

*The same game a move later, after 4. Nc3 d5, printed by the BASIC lines on the CE-150 (the project's emulation of
its plotter).*

**The levels.** Level *n* lets the program search at most 1,024 × *n* positions for a move and starts no new
iteration once half of that is spent. At about 90 positions per second that is up to about 11 s a move at level 1 and
up to about 100 s at level 9.

## How it plays

The engine is LEO VII's search and evaluation without the transposition table and without the Zobrist key: alpha-beta
with an aspiration window, the null move, late move reductions, reverse futility and futility, the staged move
generation with killers and a history table of one page, the static exchange evaluation in the quiescence search,
the check extension for checks that do not lose the checking piece, the tapered evaluation with passed pawns, the
rule of the square and the mop-up of a lone king, and an opening book. Repetitions inside the search are found from
the moves alone (the key is not kept). This form was fixed on 17 December 2026 after a test on the C64: in 400
games at the same time per move it scored 43.4 % against LEO VII, −46 Elo (95 % interval −77 to −16).

The PC-1500 takes about 2.9 times as long for the same search as the 6510 at the C64's clock rate (the 36 test
searches: the LH5801 at 1.3 MHz against the 6510 at 985,248 Hz without the video chip's stolen cycles):

| Measure | Value |
|---|---|
| Positions searched per second, the 36 test positions at depth 4 / 5 | 85.8 / 89.9 |
| The same in a game through the shell, level 1 (62 moves, 123 half-moves; interrupts on) | 91.1 |
| Node identity with LEO pocket on the 6510, 36 positions | depth 4: 101,435 nodes, depth 5: 278,837 nodes, equal |

The 62-move game (123 half-moves) of the second row, the program against itself at level 1 through its own shell, ended in
stalemate; it is in [`docs/selfplay-level1.pgn`](docs/selfplay-level1.pgn).

## The port

The 6510 program is the reference. Each of its routines was translated to the LH5801 by hand and keeps its
contract; the comparison ran both programs side by side, stopped both at every entry of the search, and compared the
ply, the depth, the window, the move just made, the side to move and the move stack's level. Before that, a recursive
check compared every move generator list, every MAKE and UNMAKE, every evaluation and every check test on 37,411
moves from the 36 positions.

The LH5801 has no zero page and no indexed absolute addressing, so the layout follows the board:

- **The board** is a page of 256 cells: a square's 0x88 number is the low byte of its address. Every off-board cell
  holds the sentinel 8 ("Black, no piece"), so a step off the board is found by what the cell holds, without a test
  of the square. The pieces' slots have a page of their own at the same index.
- **The move generator** keeps the board square in XL and the list's end in Y for the whole generation; a piece's
  from square, history class and capture term are written into the immediates of the instructions that read them,
  as the 6510 program patches its operands. One copy of each piece routine serves both colours: a colour mask turns
  Black's view into White's (the enemy codes are 9-15 for both).
- **MAKE and UNMAKE** copy the undo record (the 15 cells from the move's squares to the end-game score) with `TIN`, 7
  cycles a byte; each piece code has a 16-byte record (its value pages, its phase weight, its count, its attack kinds,
  its history class).
- **The search** keeps one 16-byte frame per ply whose first nine bytes mirror the cells ALPHA … MVHI, so the child's
  save of its parent's list cells and the parent's restore after the child are `TIN` runs. The null move's cells go
  on the stack.
- **The exchange evaluation** keeps its attacker lists as 3-byte records and its gain list in one page.

**Memory.** With the CE-161 BASIC sees one area 0000-57FF, of which 0000-00C4 is its reserve area. The program
keeps its cells there (0000-00C0; nothing reads the reserve area while it runs); the BASIC lines lie at 00C5-0187;
the engine's pages begin at 0200; the code and the opening book end at 57EF.

| Part | Bytes |
|---|---|
| Data pages and arrays (0200-228D: board, tables, move stack of 320 + 64 entries, undo records, frames, game record of 100 plies, the stack) | 8,334 |
| Engine code (with the small routines in the data pages' gaps) | 12,165 |
| Opening book | 337 |
| Shell: machine code and its texts / BASIC lines | 1,518 / 195 |
| Free | 16 at 57F0 |

## Build it

    sh pc1500/calcsim-chess-pc1500/build.sh

needs Python 3 and Node.js 22 or later and rebuilds `../images/calcsim-chess-pc1500-2026.1.bin` and `.bas` byte for
byte (`sh pc1500/build.sh` also checks them against `../images/SHA256SUMS`). The sources are `src/pk0.lh` (the cells
and the macros) to `src/pk8.lh` (the shell), `src/pk9.lh` (the layout) and `src/pkz.lh` (the generator's dispatch
pages); `tools/layout.py` moves the routines marked `;@gap` into the gaps of the data pages, `tools/lhmac.py`
expands the macros, and the museum's LH5801 assembler `tools/asm.ts` assembles.

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. `NOTICE` lists the parts and their
terms, `PROVENANCE` who wrote what.
