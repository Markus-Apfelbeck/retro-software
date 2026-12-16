# CHESS8008 and CHESS8008-2026: MicroChess on the R2E Micral N (Intel 8008)

Two editions of MicroChess (Copyright 1976 Peter Jennings benlo.com, MIT License) for the R2E Micral N with 16 K of
RAM and the replica display card and keyboard of the 8008 Basic machine contract 1.2:

- **CHESS8008**: the 1976 edition, translated from CHESS2200 (`../../datapoint2200/chess2200`).
  - It plays the same moves as CHESS2200 and the Poly-88's CHESS8080.
  - It keeps the weaknesses of the 1977 algorithm: no castling outside its book, no en passant, no promotion, and no
    check of the player's moves.
- **CHESS8008-2026**: translated from CHESS2200-2026.
  - It has full rules (castling, en passant, promotion, draws).
  - It searches with alpha-beta and iterative deepening, quiescence, killer moves and futility pruning.
  - It has an opening book and a time control.
  - It searches the same trees as the 2200 and 8080 editions.

The Datapoint 2200's instruction set became the Intel 8008's: the port changes only what the two processors do
differently. `PORTING.md` describes it: the recursion without a readable return stack, the console on a
memory-mapped screen, and the clock.

## Run it

**Needs:** a Micral N with 16 K of RAM and the replica display card and keyboard (contract 1.2).
- The image is loaded at 0000 before power-on (contract, section 8).
- Power-on (INIT) starts it.

**In the exhibit** (the Micral N in the project's museum):
- Put `build/CHESS8008.bin` or `build/CHESS8008-2026.bin` into the slot *Program*, or start the program's pack from
  the Library.
- The pack switches the keyword helper off. The helper turns typed BASIC words into keyword keys, which a chess
  program does not want.

**What it shows:** the board in the left window, the dialogue on the right, starting with "Do you want WHITE ? (Y,N)".

**CHESS8008:**
- Moves are MicroChess squares, such as `64-44` and END OF LINE (the Enter key).
- G: the computer moves. D: the board. E: change sides. S: the level (S, B or N). R: resign. A/N: the board after
  each move on or off.

**CHESS8008-2026:**
- Moves are squares (`64-44`; `64-44M` moves without an answer) or algebraic (`E2E4`, `E7E8Q`). `O-O` and `O-O-O`
  castle.
- The commands are those of CHESS8008, plus:
  - B: take back a move.
  - F `<fen>`: set up a position.
  - P `<n>`: count the move tree (perft).
  - H: help.
- The keyboard has capitals only. In a FEN a period makes the next piece black: `.R.N.B.Q.K.B.N.R` is black's back
  rank, and `KQ.K.Q` are both sides' castling rights.
- S chooses the time per move: S 5 s, B 15 s, N 45 s (the earlier editions' levels), L 2 minutes, X 5 minutes.

**Speed** (machine time at 500 kHz, measured on the gate positions):
- **CHESS8008-2026** searches about 12 nodes a second, a tenth of the Poly-88's. Depth 2 takes 5 seconds to
  4 minutes; depth 3 takes 4 to 16 minutes in a middlegame, so X completes it only in the simpler positions.
- **CHESS8008** takes a median of about 9 minutes a move at each of its levels, and up to 28 minutes at B and N
  (after the speed pass in `OPTIMIZATION.md`; the first translation took 20 minutes).

## Build it

**Tools:**
- Python 3 (standard library only): `tools/dp2200asm/dp2200asm.py`, the 2200 assembler with its 8008 target, and
  `tools/redund.py`.
- asm8008 (`../../tools/asm8008`, Rust): the cross-check.

**One command:** `sh micral-n/chess8008/build.sh` (it builds asm8008 with cargo, or takes `ASM8008=<path>`). For each edition the script:
1. joins the parts in `src/`:
   - CHESS8008: `head.inc ed1976.inc micral.inc CHESS2200.asm`;
   - CHESS8008-2026: `head.inc ed2026.inc micral.inc` and the five `c26-*.asm` parts;
2. assembles them for the 8008 to `build/<edition>.bin` (from address 0), with the symbols;
3. writes the program again in the MCS-8 manual's syntax and assembles that with asm8008; the two images must be
   byte-identical.

**Verify:** `build/SHA256SUMS` (`sha256sum -c` in `build/`). The build has no dates or paths in it, so it is
byte-reproducible.

## How it was checked

The checks ran on the project's 8008 (`chip-i8008`, clock-exact from Intel's MCS-8 manual), with the 8080 editions
beside it on the project's 8080 as the reference. The harness follows the 8008's seven-level return stack and stops
at an eighth return address. The editions hold at most 5 (CHESS8008) and 6 (CHESS8008-2026), the harness's entry
included.

- **Perft:**
  - CHESS8008-2026: 24 standard positions up to depth 4, equal to the 8080 edition and to an independent perft.
  - CHESS8008: the 1976 generator's move list equal to the 8080's at every node, to depth 4.
- **The same moves:**
  - CHESS8008-2026: THINK at fixed depths 2 and 3, clock frozen and book off, on 36 positions. The move, score and
    node count are equal to CHESS8080-2026's, as CHESS2200-2026's are.
  - CHESS8008: GO at levels S, B and N on the same 36 positions, 36 of 36 equal to CHESS8080, before and after the
    speed pass.
- **The book:** the choice for 16 clock values at every ply of a book line equals the 8080 edition's.
- **Whole games:** four self-play games at depth 2 (25 to 97 plies) are move for move those of CHESS2200-2026.
- **The machine:** both editions start in the Micral N exhibit and play (screenshots in the library packs).

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. `NOTICE` lists the parts and
their terms.
