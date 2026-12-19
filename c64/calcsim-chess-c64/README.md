# CalcSim Chess C64 2026.3

A chess program for a stock Commodore 64, PAL or NTSC, written in 6510 assembly in December 2026: a hires board in
the style of the diagrams in the FIDE Laws of Chess, its own figurines, captured pieces in trays beside the board, a
move list in figurine notation, two clocks, moves typed in standard notation or made with the cursor or a joystick,
and pondering on the visitor's time. No memory expansion, no cartridge, no fast loader: the machine as it left the
shop, with one 1541. This folder holds the source of release **2026.3** of 19 December 2026, whose engine is
**LEO VII.1**.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.
The key layout follows the convention of Quirkafleeg (Anders Strange, 2026), so that its players feel at home.

![The board at the start, the visitor to move (PAL)](docs/images/board-start-pal.png)
![The help screen with the keys and the credit for the key convention](docs/images/help-pal.png)

## Run it

- **In the museum:** <https://exhibit.nullo.de/exhibit/c64-rust?software=c64.software.chess64-2026> opens the public
  C64 exhibit with the program loaded; the title screen appears, then the board. The museum's library entry
  "CalcSim Chess C64 (calcsim, 2026)" offers the same disk.
- **On a real C64:** write the play disk (`../images/calcsim-chess-c64-2026.3.d64`) to a 5.25" disk, put it in the
  1541 and type `LOAD"CHESS64",8` (or `LOAD"*",8`) and `RUN`. The title screen asks for your name (RETURN skips),
  then loads the program from the same drive with the KERNAL and starts it (`docs/images/title-loading-pal.png`).
- **The program alone:** `../images/calcsim-chess-c64-2026.3.prg` is the main program (on the disk it is the file
  `CHESS64.MAIN`). Load and `RUN` it from any medium. It plays without the disk; only the statistics after a game and
  the score file are loaded from the play disk, and without it the program says "insert the CHESS64 disk".
- **What it shows:** you play White; the program answers. The keys are on the help screen (F8):
  - F1 the computer plays the side to move, F2 the opening book on or off, F5 the level (before the first move),
    F6 the statistics at the end of a game, F7 a new game, F8 help;
  - `?` a hint (RETURN plays it), `-` and `+` one move back or forward, SPACE "move now", `p` pondering on or off,
    `m` sound, `=` claim a draw;
  - moves: `e4`, `Nf3`, `exd5`, `0-0`, `e8=Q`, or `g1f3`, or a square and RETURN twice; the cursor keys or a joystick
    in port 2 move a cursor over the board.
- **Levels (F5):** 5, 15 (the default) and 60 seconds a move, where 15 s is an average (14.0 s of credit a move, at
  most 32 s for one move, at most 14.8 s a move of machine time on average); and the clock levels 5 minutes, 15
  minutes + 10 seconds, 60 minutes, and 40 moves in 2 hours then 20 an hour. The time is the machine's own, PAL or
  NTSC.

## Take it home

| File | What | Size |
|---|---|---|
| `../images/calcsim-chess-c64-2026.3.d64` | the play disk: `CHESS64` (the loader and title), `CHESS64.MAIN`, `CHESS64.SAV`, `CHESS64.STA` | 174,848 bytes |
| `../images/calcsim-chess-c64-2026.3.prg` | the main program alone (= `CHESS64.MAIN`) | 29,784 bytes |

The images of releases 2026.1 (engine LEO VI.1) and 2026.2 (engine LEO VII) stay beside them,
`../images/calcsim-chess-c64-2026.1.*` and `../images/calcsim-chess-c64-2026.2.*`.

Their SHA-256 are in `../images/SHA256SUMS`; the museum offers the same two files for download, with the same
hashes. The bot and match forms of the program (below) are built by `build.sh` and pinned in
`tests/expected/builds.sha256`.

## How it works

The engine is MicroChess's descendant in the fourth generation. Peter Jennings's MicroChess (KIM-1, 1976) was
carried to the 8080 in the 1970s; the project restored that line on the PolyMorphic Poly-88 as MicroChess for the
Poly-88 and completed it in 2026 as CalcSim Chess Poly-88 (`../../poly88/calcsim-chess-poly88/`): full FIDE rules,
alpha-beta, iterative deepening, quiescence, killers, futility pruning. CalcSim Chess C64 began on 9 December 2026
as a native 6510 rewrite of CalcSim Chess Poly-88, not a translation, and its first engine had to search the 8080's
trees exactly: the same move, score and node count on 36 test positions. From there it grew a modern search one
feature at a time, each kept only when it won a sequential probability ratio test (SPRT) in self-play. The releases
of that line are LEO I to LEO VII.1 (`CHANGELOG.md`).

LEO VII.1 searches with iterative deepening and a root aspiration window, a two-tier transposition table (14 pages),
null-move pruning (R = 2), reverse futility pruning, late-move reductions from a logarithmic table, staged move
generation (captures first), killers and history, a check extension limited to checks that cannot simply be won, no
reduction for a quiet move that threatens a winning capture, and a quiescence search with delta pruning, static
exchange evaluation and the checks at its frontier. It evaluates with Texel-tuned piece-square tables in two sets,
middle game and end game, blended by the material on the board, plus passed pawns with the kings' distances to their
path, pawn endings by the pawn count and the rule of the square, the mop-up of a lone king and a pressure against
the 50-move rule. Repetitions in the search are draws. The program around it (the "shell") draws the board on the
hires bitmap and moves the pieces with sprites, keeps the visitor's keys in an interrupt-driven queue, and thinks on
the visitor's time.

The 64 KB are used to the last page: the board, the move stack, the undo records and the search frames sit on
page-aligned tables between $6000 and $C000; the transposition table and the history under the BASIC ROM; the font
and the opening books under the I/O area; the one-time start-up code and the cold input routines run from places
that are free only at those times. `tools/memmap.txt` declares every range and its live time, and the build fails
on any overlap. `docs/DESIGN.md` has the whole design: board, move generation, search, evaluation, memory map.

## How it was checked

- **Perft:** 24 counts on 7 standard positions, en passant, promotions and castling rights included, equal to the
  published ones on the 6510 engine; `tests/perft.py`, an independent perft in Python, reproduces them too.
- **The node-identity bench:** 36 positions at depth 4, the clock frozen and the book off: move, score and node count
  of each (91,804 nodes in all; `tests/expected/bench-d4.txt`). A change meant only to make the engine faster must
  leave it unchanged.
- **Mate sets:** 30 mates in 2 or 3 from the engine's own games, at depths 4 and 5 (21 and 27 found;
  `tests/expected/mates-d*.txt`).
- **The tactical set:** the 14 decisive mistakes of LEO III in a 40-game match, at 15 s a move; LEO VII.1 still
  plays 9 of the 14 losing moves (`tests/expected/tactical-15s.txt`). They are mostly depth: the losing line lies
  beyond what 15 seconds reach on a 1 MHz machine.
- **The released program:** 10 boots each on PAL and NTSC from the play disk (title, load, the first reply); the
  tables at start; every key; a reference game played through the interface; the captured-pieces trays; the 506-ply
  game that fills the game record twice; pondering with hits and misses; the score file and statistics overlays, also
  with a full, write-protected or missing disk, and with the disk taken out during the game (the note "insert the
  CHESS64 disk" at its end, then F7 a new game; checked on the museum's emulator, PAL, from the exhibit's own Eject;
  an older test tool's 1541 model had hung there on PAL, calcsim #4449); the screen borders while thinking; and two 6-game matches at the 15 s
  level, one on each video standard, all to a FIDE end: own clock 13.65 s a move on average (PAL), 13.60 s (NTSC), at
  most 31.82 s; in machine time the running mean stayed at most 14.65 s (PAL) and 14.70 s (NTSC).

`tests/README.md` says how each test is run. The emulator-free ones run with `sh tests/run.sh` (and in `build.sh`).

## Measured

| What | Result | Method |
|---|---|---|
| LEO VII.1 against Quirkafleeg C64 v1.0.4 | 167 of 300 (+140 =54 −106), +40 Elo [+4, +76] | a 300-game match on 18 Dec 2026: 150 set openings of 8 moves, each with both colours; 15 min + 10 s; books and pondering on; emulated PAL C64s with a 1541, machine time (the match form); 95 % interval. One measurement at one time control; the lower bound lies near zero |
| LEO VII.1 against LEO VII | −6.5 Elo [−12.8, −0.3] and +0.1 [−6.0, +6.1] | two self-play runs of 6,698 games each, two seeds, at 24 s a move; 95 % intervals. No difference in strength is claimed: the two corrections are kept for correctness |
| LEO VI.1 against LEO VI | +13.2 Elo [+4.8, +21.5] | self-play SPRT, 4,332 games, at a time control like the match's, 95 % interval |
| LEO VI against Quirkafleeg beta 11 | 44 of 100, −42 Elo [−108, +21] | a 100-game rehearsal on 12 Dec 2026: 50 set openings of 8 moves, each with both colours; 15 min + 10 s; books and pondering on; emulated PAL C64s with a 1541, machine time (the match form) |
| Engine speed | 242 nodes a second (LEO VI.1: 239) | the bench at depth 4 on the bare engine (`chess64-core.prg`), machine time of the 0.985 MHz PAL 6510; the program gives part of that to its display (about a fifth, measured on LEO I) |
| Depth at 15 s | 3.1 plies on average (LEO VI.1: 3.4) | the tactical set's 14 middle-game positions, on the bare engine |

The strength of each engine version against its predecessor is in `CHANGELOG.md` and `docs/HISTORY.md`.

## Build it

**Tools:** ACME 0.97 (a free 6502 cross-assembler; the build refuses another release), `c1541` from VICE 3.7 or
newer, and Python 3. Pillow is needed only to regenerate the figurines for the check in step 4.

**One command:** `sh c64/calcsim-chess-c64/build.sh` (from the repository root; `sh c64/build.sh` runs it with the
machine's other programs). It assembles the three forms of the program, the boot loader and the engine alone; checks
each program form's memory map; cuts the two disk overlays from a build of the exhibit that carries them at its end;
writes the play disk with `c1541`; regenerates the opening books, the title screen and the figurines from their
generators and compares them with `src/`; runs the emulator-free tests; and compares every product with its published
SHA-256:

| Product | SHA-256 |
|---|---|
| `calcsim-chess-c64-2026.3.d64` (play disk) | `4718d60c929a19bc4ab0e0be5a360d609bcb2344f3267daf450b27ded2d540c4` |
| `calcsim-chess-c64-2026.3.prg` (exhibit, `CHESS64.MAIN`) | `ef2b2e8077db917e3296d7cdab62997315e69d06f930b55c2d53d8dc26cae931` |
| `chess64-bot.prg` (bot form) | `3e1856d046108e4578ad6b01aac6d54e0d75a85362e028ef9727b21e45cd65e7` |
| `chess64-match.prg` (match form) | `82c4f8fec89773f5e320d79e2a1a36f7a1f4b1b028462f67b27622815fc8a0e8` |

The build is byte-reproducible: nothing in it reads the clock or the path, and `SOURCE_DATE_EPOCH` is set to the
release date for any tool that would look. The program carries a build id of four bytes, the development commit it
was cut from (`8f555b0`); `build.sh` passes it to the assembler. `docs/BUILD-NOTE.md` describes every step, the
three forms and their switches.

**The three forms.** One source, three programs, chosen by the build file in `src/`:

| Form | Build file | What differs |
|---|---|---|
| exhibit | `chess64-exhibit.a` | the museum's program: score file, statistics overlay, the visitor texts without the co-processor |
| bot | `chess64-bot.a` | for online play through a relay: no score file or statistics overlay; the opponent's flag on the program's clock does not end the game; the attack rays as loops (room) |
| match | `chess64-match.a` | for matches under an arbiter at 15 min + 10 s: the increment level and its late allotment from move 40, the arbiter's clock and draws, no 16-bit game keys, the ponder move from the transposition table |

The engine's search is the same in all three.

## Layout

| Path | What |
|---|---|
| `src/chess64.a` | the program's top file: the engine's switches, the memory layout, the order of the segments |
| `src/chess64-exhibit.a`, `chess64-bot.a`, `chess64-match.a` | the three forms (build files) |
| `src/chess64-boot.a` | the boot loader: the title screen and the KERNAL load of `CHESS64.MAIN` |
| `src/chess64-core.a` | the engine alone, for the test harness |
| `../../leo/engine/` | the engine LEO, one source for this program and the C128, VC 20, PET and NES programs (`../../leo/README.md`): `engine.a` (search, move generation, make and unmake, evaluation, the book walker), `vars.a` (the memory map), the tables and the tuned piece-square sets, and the SAN module (`san.a`: move text and the typed-move parser). The build assembles it at LV 71 (LEO VII.1) through ACME's search path (`-I ../../leo`) |
| `src/program/` | the program around the engine: display, input, clocks, statistics, score file, the overlays; `gfx/` the figurines |
| `src/book/` | the opening books: the line files and the generated `book2.a` |
| `tools/` | the generators the build checks (books, figurines, title screen), the memory-map check, the overlay cutter, the evaluation tables' range check |
| `tests/` | positions, expected results, `run.sh`, `perft.py` |
| `docs/` | `DESIGN.md`, `HISTORY.md`, `LESSONS.md`, `BUILD-NOTE.md`, `images/` |

## Licence and provenance

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The opening books' lines come from
lichess-org/chess-openings (CC0-1.0); `NOTICE` lists the parts and the credits. `PROVENANCE` says who wrote what,
when, and from which sources.
