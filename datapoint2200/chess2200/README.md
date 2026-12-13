# CHESS2200 and CHESS2200-2026: MicroChess on the Datapoint 2200

Two editions of MicroChess (Copyright 1976 Peter Jennings benlo.com, MIT License) for the Datapoint 2200 Version
II with 16 KiB, each on its own self-loading cassette:

- **CHESS2200**: the 1976 edition, translated instruction by instruction from CHESS8080
  (`../../poly88/chess51/chess8080`). It plays the same moves as the 8080 program, with the same weaknesses of
  the 1977 algorithm: no castling outside its book, no en passant, no promotion, and no check of the player's
  moves.
- **CHESS2200-2026**: translated from CHESS8080-2026 (`../../poly88/chess51/chess8080-2026`). This edition has
  full rules (castling, en passant, promotion, draws), alpha-beta with iterative deepening, quiescence, killer
  moves, futility pruning, an opening book and a time control. It searches the same trees as the 8080 edition
  within the limits in `PORTING.md`. The speed passes in `OPTIMIZATION.md` changed no move.

`PORTING.md` describes how a program for an 8080 with a memory stack became one for a processor with only an
H:L pointer and a 16-level return stack. `OPTIMIZATION.md` holds the measured memory and speed passes.

## Run it

**Needs:** a Datapoint 2200 Version II with 16 KiB and the cassette in the left deck (deck 1).

- **In the exhibit** (the Datapoint 2200 in the project's museum): insert `build/CHESS2200.tap` or
  `build/CHESS2200-2026.tap` into deck 1 and press RESTART. The machine reads the first record of the tape, its
  boot block, and the boot block loads the rest. The title shows when the tape has loaded (within a minute).
- **On a real 2200:** the `.tap` file lists the tape's records in order. Record 1 is the boot block (page 0,
  256 bytes, as RESTART loads it). Each following record is `[page][256 bytes][check]`. The last record is
  `[FFH][start low][start high]`. Write them as 2200 cassette records, put the tape in deck 1 and press RESTART.
- **What it shows:** the board in the left window (the computer at the top, ranks and files around it) and the
  dialogue on the right, starting with "Do you want WHITE ? (Y,N)".
  - **CHESS2200:** moves in MicroChess squares, such as `64-44` RETURN. G: the computer moves. D: board.
    E: change sides. S: speed (S, B or N). R: resign. A/N: board after each move on or off.
  - **CHESS2200-2026:** moves in squares (`64-44`; `64-44M` moves without an answer) or algebraic (`e2e4`,
    `e7e8q`), and `O-O` and `O-O-O` castle. The commands are those of CHESS2200, plus B: take back a move;
    F `<fen>`: set up a position; P `<n>`: count the move tree (perft); H: help. The time per move at S, B and N
    is that of the 8080 edition (5, 15, 45 seconds), measured on the 2200's own 1 ms clock.

## Build it

**Tools (in this folder):** Python 3 (standard library only).
- `tools/dp2200asm/dp2200asm.py`: an assembler for the 2200's own instruction syntax, extended with macros,
  expressions, assertions, and a first pass that repeats until every symbol is stable.
- `tools/mktap.py`: the cassette image.
- `tools/opt/redund.py`: a check run on every 2026 build. A cell load that relies on H already holding the cell
  page must find it there on every straight-line path.

**One command:** `sh datapoint2200/chess2200/build.sh`. For each edition the script:
1. joins the parts in `src/` (the 1976 edition: `head.inc ed1976.inc boot.inc io.inc CHESS2200.asm`; the 2026
   edition: `head.inc ed2026.inc boot.inc io.inc` and the five `c26-*.asm` parts);
2. assembles them to `build/<edition>.bin` (from address 0), with listing and symbols;
3. writes the cassette image `build/<edition>.tap`.

**Verify:** `build/SHA256SUMS` holds the SHA-256 of both images and both tapes (`sha256sum -c` in `build/`), the
current revision of each edition (CHESS2200 r1, CHESS2200-2026 r2). The build has no dates or paths in it, so it is
byte-reproducible.

**Linux, macOS, Windows:** Python runs the same on all three. `build.sh` needs a POSIX shell (Windows: Git Bash
or WSL).

## How it was checked

The checks ran on the project's instruction-level model of the 2200 (`chip-dp2200`), with the 8080 editions run
beside it on an 8080 model as the reference:

- **Perft** (move generation, make and unmake): CHESS2200 to depth 3, with the generator's move list equal at
  every node. CHESS2200-2026 on 24 standard positions up to depth 4, against an independent perft.
- **The same moves:** CHESS2200 against CHESS8080 at levels S, B and N on 36 positions (36 of 36 equal).
  CHESS2200-2026 against CHESS8080-2026 at fixed depths 2 and 3 on the same 36 positions (move, score and node
  count equal), and the opening book's choice for 16 clock values at every ply of a book line.
- **The tapes:** both editions boot from their tapes. CHESS2200 shows the same screens on the instruction-level
  model and on the gate-level model of the processor board.
- **Revision r2 of CHESS2200-2026** (below) passed the same checks again: perft on the 24 positions, the 36
  positions at depths 2 and 3, the book's choice, and six self-play games at depth 3, each equal move for move to
  the 8080 edition.

## Revisions

- **CHESS2200-2026 r2, 9 December 2026.** The 1 ms clock handler could be entered again while it was running,
  which corrupted the main program's registers; it can no longer be (`PORTING.md`, "The clock handler must not run
  twice at once"). No search or evaluation changed. CHESS2200 (1976) has no clock handler; its tape is unchanged.
- **r1.** The first release of both editions. CHESS2200-2026's r1 image and tape are kept in `history/r1/`
  (pinned in `history/r1/SHA256SUMS`, with the symbols and the map), since the museum's Library pinned that tape
  until r2. Its source is this folder as imported (pull request #10, tag `chess2200-2026-final`); `build.sh` builds
  r2 only.

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. `NOTICE` lists the parts and
their terms.
