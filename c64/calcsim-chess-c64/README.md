# CalcSim Chess C64 2026.9, 2026.10 and 2026.11

A chess program for a stock Commodore 64, PAL or NTSC, written in 6510 assembly in December 2026: a hires board in
the style of the diagrams in the FIDE Laws of Chess, its own figurines, captured pieces in trays beside the board, a
move list in figurine notation, two clocks, moves typed in standard notation or made with the cursor or a joystick,
and pondering on the visitor's time. No memory expansion, no cartridge, no fast loader: the machine as it left the
shop, with one 1541. This folder holds the source of release **2026.9** of 26 Dec 2026. Its match form
plays with the engine **LEO VIII.1 NN8**, in which a small neural network judges the position, computed by the 6510 itself
(`../../leo/net/README.md` says where it comes from). It comes as one file, on a disk and on a tape. Release **2026.9.1**, of the same day, is the bot form with
the same engine; it is for online play through a relay, not for playing at the machine. The exhibit, its play disk and its PRG are 2026.5's, with
**LEO VII.2**, all byte for byte. The later engines do not yet fit the exhibit's memory (calcsim #4757).

**2026.11** (29 Dec 2026) is the newest release of the match form. Its engine, **LEO VIII.3**, has the network and the search of LEO VIII.2 and is a little faster; the version repairs what 2026.10 left open: the turn marker
after a guessed move, a mate in one with little time, and the clock in very long games at 60 minutes. It is not claimed to be stronger. `CHANGELOG.md` has the checks and the limits.

**2026.10** (29 Dec 2026) brought the engine **LEO VIII.2**, which judges positions with a larger neural network, 16 sums for each
side, fitted by games of the engine against itself (`../../leo/net/CD00A680-ORIGIN.md`). `CHANGELOG.md` says what is new, how the levels keep their time and what its
limits are; against 2026.9 it scored 74.65 % in a match of 2,000 games. That is self-play of one
family; it says little about other programs.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.
The key layout follows the convention of Quirkafleeg (Anders Strange, 2026), so that its players feel at home.

![The board at the start, the visitor to move (PAL)](docs/images/board-start-pal.png)
![The help screen with the keys and the credit for the key convention](docs/images/help-pal.png)
![2026.11: the title screen while it loads (PAL)](docs/images/title-2026.11-pal.png)
![2026.11: the program thinks (PAL)](docs/images/game-2026.11-pal.png)

## Run it

- **In the museum:** <https://exhibit.nullo.de/exhibit/c64-rust?software=c64.software.chess64-2026> opens the public
  C64 exhibit and loads the match form from its play disk; the title screen appears, then the board. The museum's library entry
  "CalcSim Chess C64" names the version it starts and offers its disk. It may be the version before this one for a short time after a release.
- **2026.11, LEO VIII.3:** write `../images/calcsim-chess-c64-2026.11.d64` to a disk, put it in the 1541 and type `LOAD"CHESS64",8` and `RUN`. The title screen
  appears at once and the board stands about 90 seconds later. From tape (`../images/calcsim-chess-c64-2026.11.tap`): `LOAD` and `RUN`, about 10 minutes. The file
  `../images/calcsim-chess-c64-2026.11.prg` starts alone from any medium. This form writes nothing to the disk. Checked in emulation only. The same three files of
  2026.10, with LEO VIII.2, stay beside them.
- **LEO VIII.1 NN8 on a real C64:** write `../images/calcsim-chess-c64-2026.9.d64` to a disk, put it in the 1541 and type
  `LOAD"CHESS64",8` and `RUN`; the board stands after about 74 seconds (PAL). From tape
  (`../images/calcsim-chess-c64-2026.9.tap`): `LOAD` and `RUN`, about 8 minutes. The file
  `../images/calcsim-chess-c64-2026.9.prg` starts alone from any medium. This form writes nothing to the disk, and no
  flag ends a game; its keys are those below.
- **The exhibit's program on a real C64:** write the play disk (`../images/calcsim-chess-c64-2026.5.d64`) to a 5.25" disk, put it in the
  1541 and type `LOAD"CHESS64",8` (or `LOAD"*",8`) and `RUN`. The title screen asks for your name (RETURN skips),
  then loads the program from the same drive with the KERNAL and starts it (`docs/images/title-loading-pal.png`).
- **The program alone:** `../images/calcsim-chess-c64-2026.5.prg` is the main program (on the disk it is the file
  `CHESS64.MAIN`). Load and `RUN` it from any medium. It plays without the disk; only the statistics after a game and
  the score file are loaded from the play disk, and without it the program says "insert the CHESS64 disk".
- **The disk while it saves.** After each game the program writes the game and its counter to the play disk. Do not
  change the disk while the drive's light is on: no program can tell a disk changed while a file is open for
  writing, and the 1541 then writes the old disk's directory onto the new one. A disk changed between two files is
  caught: before each file the program reads the drive's own record of a disk change and says "disk error" instead
  of writing. A disk that cannot be read ends a load after about half a minute with the same note; the game goes on.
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
  NTSC. 2026.10 and 2026.11 have the same levels: at 15 s a move the mean of 2026.10 is 14.95 s (PAL) and 14.80 s (NTSC), with 32 s at most for one move, and at game in 5 min both keep their time for about 150 moves.

## Take it home

| File | What | Size |
|---|---|---|
| `../images/calcsim-chess-c64-2026.5.d64` | the play disk: `CHESS64` (the loader and title), `CHESS64.MAIN`, `CHESS64.SAV`, `CHESS64.STA` | 174,848 bytes |
| `../images/calcsim-chess-c64-2026.5.prg` | the main program alone (= `CHESS64.MAIN`) | 29,899 bytes |

The images of releases 2026.1 (engine LEO VI.1), 2026.2 (engine LEO VII), 2026.3 (engine LEO VII.1) and 2026.4
(engine LEO VII.2 with the older disk code) stay beside them, `../images/calcsim-chess-c64-2026.1.*` to `-2026.4.*`,
and so do the match and bot forms of 2026.6 (engine LEO VII.4), `../images/calcsim-chess-c64-2026.6-*.prg`.

The match and bot forms of 2026.7 (below), with the engine LEO VII.5, are images of their own; they are not on the
play disk:

| File | What | Size |
|---|---|---|
| `../images/calcsim-chess-c64-2026.7-match.prg` | the match form (`chess64-match.prg`) | 32,276 bytes |
| `../images/calcsim-chess-c64-2026.7-bot.prg` | the bot form (`chess64-bot.prg`) | 31,724 bytes |

The bot form of 2026.9.1, with LEO VIII.1 NN8, is `../images/calcsim-chess-c64-2026.9.1-bot.prg` (`chess64-bot.a` at `-DLV=81`), 45,057 bytes, not packed. That of 2026.8.1, with LEO VIII NN8, is `../images/calcsim-chess-c64-2026.8.1-bot.prg` (`chess64-bot.a` at `-DLV=80`), 45,057 bytes, not packed.

Their SHA-256 are in `../images/SHA256SUMS`; the files the museum's library entry offers for download, 2026.5's and
those of the version it starts, have the same hashes. Every form of the program is built by `build.sh` and pinned in `tests/expected/builds.sha256`.

## How it works

The engine is MicroChess's descendant in the fourth generation. Peter Jennings's MicroChess (KIM-1, 1976) was
carried to the 8080 in the 1970s; the project restored that line on the PolyMorphic Poly-88 as MicroChess for the
Poly-88 and completed it in 2026 as CalcSim Chess Poly-88 (`../../poly88/calcsim-chess-poly88/`): full FIDE rules,
alpha-beta, iterative deepening, quiescence, killers, futility pruning. CalcSim Chess C64 began on 9 December 2026
as a native 6510 rewrite of CalcSim Chess Poly-88, not a translation, and its first engine had to search the 8080's
trees exactly: the same move, score and node count on 36 test positions. From there it grew a modern search one
feature at a time, each kept only when it won a sequential probability ratio test (SPRT) in self-play. The releases
of that line are LEO I to LEO VII.5 (`CHANGELOG.md`).

LEO VII.2 searches with iterative deepening and a root aspiration window, a two-tier transposition table (14 pages),
null-move pruning (R = 2), reverse futility pruning, late-move reductions from a logarithmic table, staged move
generation (captures first), killers and history, a check extension limited to checks that cannot simply be won, no
reduction for a quiet move that threatens a winning capture, and a quiescence search with delta pruning, static
exchange evaluation and the checks at its frontier. It evaluates with Texel-tuned piece-square tables in two sets,
middle game and end game, blended by the material on the board, plus passed pawns with the kings' distances to their
path, pawn endings by the pawn count and the rule of the square, the mop-up of a lone king and a pressure against
the 50-move rule. Repetitions in the search are draws. The program around it (the "shell") draws the board on the
hires bitmap and moves the pieces with sprites, keeps the visitor's keys in an interrupt-driven queue, and thinks on
the visitor's time. LEO VII.2 searches LEO VII.1's trees in less time: its speed parts change how many cycles a node
takes, never which nodes are searched. Three corrections change the search where they apply and nowhere else: pondering
sees the repetitions of the game, the search knows the fifty-move rule, and positions without mating material are
draws. The online bot's form also carries a short list
of moves not to repeat in positions where the bot lost more than once (`../../leo/engine/avoid.a`).

LEO VII.4, in the match and bot forms of 2026.6, added three steps to LEO VII.2: a capture whose exchange loses waits
until the quiet moves have been searched; the transposition table has twice the entries (1,024), its second bank in
pages the forms free by keeping the move record one byte a ply; and before each search the knight's, bishop's, rook's
and queen's tables are made anew from what the root's pawns and kings leave each piece (the squares it reaches past
the pawns, the squares near the enemy king, outposts). LEO VII.5, in the match and bot forms of 2026.7, is the same code with
other data: the piece-square tables, the piece values and the weights of the tables made at the root were refitted
together on positions from LEO VII.4's own games. `CHANGELOG.md` has the details.

The 64 KB are used to the last page: the board, the move stack, the undo records and the search frames sit on
page-aligned tables between $6000 and $C000; the transposition table and the history under the BASIC ROM; the font
and the opening books under the I/O area; the one-time start-up code and the cold input routines run from places
that are free only at those times. `tools/memmap.txt` declares every range and its live time, and the build fails
on any overlap. `docs/DESIGN.md` has the whole design: board, move generation, search, evaluation, memory map.

## How it was checked

- **Perft:** 24 counts on 7 standard positions, en passant, promotions and castling rights included, equal to the
  published ones on the 6510 engine; `tests/perft.py`, an independent perft in Python, reproduces them too.
- **The node-identity bench:** 36 positions at depth 4, the clock frozen and the book off: move, score and node count
  of each (91,833 nodes in all; `tests/expected/bench-d4.txt`). A change meant only to make the engine faster must
  leave it unchanged.
- **Mate sets:** 30 mates in 2 or 3 from the engine's own games, at depths 4 and 5 (21 and 27 found;
  `tests/expected/mates-d*.txt`).
- **The tactical set:** the 14 decisive mistakes of LEO III in a 40-game match, at 15 s a move; LEO VII.2 still plays
  9 of the 14 losing moves, the same 14 moves as LEO VII.1 (`tests/expected/tactical-15s.txt`). They are mostly depth:
  the losing line lies beyond what 15 seconds reach on a 1 MHz machine.
- **The released program:** 10 boots each on PAL and NTSC from the play disk (title, load, the first reply); the
  tables at start and after a search (byte for byte LEO VII.1's); every key; a reference game played through the
  interface; the captured-pieces trays; the 506-ply game that fills the game record twice; pondering with hits and
  misses; the score file with a full, write-protected or missing disk; the statistics overlay shown, with another
  build's file and with none (the note "insert the CHESS64 disk", then F7 a new game); the screen borders while
  thinking; and two matches at the 15 s level, one on each video standard, of 6 games each (3 distinct games, each
  played with both colours), all to a FIDE end: own clock 13.53 s a move on average (PAL), 13.29 s (NTSC), at most
  31.82 s; in machine time the running mean stayed at most 14.65 s (PAL) and 14.69 s (NTSC). With the disk taken out
  before the last move, all eight cases (four moments, PAL and NTSC) pass on the exhibit's machine with its 1541
  correction (calcsim #4509). They pass on the machine without it as well, there by the timing of this build.
- **The disk (2026.5, calcsim #4674):** 147 cases each for 2026.4 and 2026.5 on the exhibit's machine with a true
  1541: copies of the play disk with one fault each, and the disk changed for a foreign one (another ID, the same
  ID) or a second play disk at fixed moments of the save, counted from its first OPEN, on PAL and on NTSC. Harmed
  disks: 42 against 20 on PAL, 45 against 22 on NTSC; hangs 1 against 0 and 2 against 0. In no case does 2026.5
  harm a disk that 2026.4 left alone, nor at any of 244 moments 0.2 s apart on PAL. On the measuring tool as first
  published, whose moments lay 32 frames apart between the builds (calcsim #4746), it does so in 4 of the 294 runs,
  each with the disk changed while a file was open for writing and the drive's light on: the one gap no program
  can close. The hung loads of a disk with an
  unreadable block in `CHESS64.SAV` now end with the disk note. `CHANGELOG.md` gives the table by the phase of the
  save, and the first form of 2026.5, held for 7 cases in which it was worse than 2026.4.

`tests/README.md` says how each test is run. The emulator-free ones run with `sh tests/run.sh` (and in `build.sh`).

## Measured

| What | Result | Method |
|---|---|---|
| LEO VII.5 against LEO VII.4 | 1,076/1,978 (+855 =442 −681), +30.6 Elo [+17.1, +44.3] | self-play, 989 pairs of games (each opening with both colours), on opening lines no LEO version had played; pre-registered pentanomial sequential test (SPRT [0, 5]), stopped at its verdict (H1); all 1,472 pairs delivered: +29.8 [+18.6, +41.1]. The level, pondering, books and openings as in the next row; 95 % interval |
| LEO VII.5 and LEO VII.4 against Willi III.2 | LEO VII.5 2,177.5/4,000 (+1,834 =687 −1,479), LEO VII.4 2,094.5/4,000 (+1,779 =631 −1,590); difference +14.5 Elo [+1.4, +27.6] | each version 4,000 games on the same 2,000 opening lines, both colours; Willi III.2, the project's 68000 engine, at 3,300 nodes a move, without pondering; LEO at an average of 840 ticks (14 s) a move, at most 1,860 (31 s), without pondering, books off; pre-registered with a fixed length; the difference paired by opening line, 95 % interval. One opponent, from the same project |
| LEO VII.4 against LEO VII.3 | 696.5/1,228 (+563 =267 −398), +47.0 Elo [+29.8, +64.4] | self-play, 614 pairs of games (each opening with both colours), pre-registered pentanomial sequential test (SPRT [0, 5]), stopped at its verdict (H1); an average of 1,440 ticks a move (24 s), at most 3,600 (60 s) for one, pondering on both sides in lockstep, books off, openings of eight moves; the match form's engine on both sides; 95 % interval. LEO VII.3 was not released; it is LEO VII.2 with the first two of VII.4's three steps |
| LEO VII.3 against LEO VII.2 | 3,132.5/6,000 (+2,426 =1,413 −2,161), +15.4 Elo [+8.1, +22.6] | self-play, 6,000 games (3,000 openings, both colours), pre-registered with a fixed length, the same level, the match form's engine on both sides; 95 % interval |
| LEO VII.2 against LEO VII.1 | 1,039/2,000 (+755 =568 −677), +13.6 Elo [+1.9, +25.2] | self-play, 2,000 games (1,000 openings, both colours), pre-registered with a fixed length; the interval lies above 0; at the 15 s level (an average of 14.0 s of credit a move, at most 31 s for one), both programs with the same emulated time, pondering on, books off, openings from the CC0 ECO list each played with both colours, the bot form's engine on both sides, LEO VII.2's with the bot's avoid list; 95 % interval. Measured before the three corrections were added; see the third row. 2026.4 as released has not been played against 2026.3 |
| LEO VII.2 against LEO VII | 517.5/1,000 (+378 =279 −343), +12.2 Elo [−4.1, +28.5] | self-play, 1,000 games (500 openings, both colours), the same conditions; 95 % interval. It holds 0: no difference is shown at this length. Measured before the three corrections were added |
| LEO VII.2 with the three corrections against LEO VII.2 without them | 2,020/4,000 (+1,465 =1,110 −1,425), +3.5 Elo [−3.6, +10.6] | self-play, 4,000 games (2,000 openings, both colours), pre-registered with a fixed length as a test against a loss; the same level and time, pondering on, books off, the match form's engine on both sides; 95 % interval. The interval holds 0 and excludes a loss of 10 Elo, the bound set before the match |
| LEO VII.1 against Quirkafleeg C64 v1.0.4 | 167 of 300 (+140 =54 −106), +40 Elo [+4, +76] | a 300-game match on 18 Dec 2026: 150 set openings of 8 moves, each with both colours; 15 min + 10 s; books and pondering on; emulated PAL C64s with a 1541, machine time (the match form); 95 % interval. One measurement at one time control. **Correction, 20 December 2026:** both programs were to think on their opponent's time. A fault in the project's match program gave Quirkafleeg only about three quarters of that time (share 0.77; CalcSim Chess 0.99). The result favours CalcSim Chess by an unknown amount and does not show which program is stronger. The games stay public. Follow-up, 20 December 2026: a repeat of a shorter series with the fault repaired (198 scored games of 200, two void, at 15 s per move, LEO VII against Quirkafleeg v1.0.4) scored 0.075 points a game less for CalcSim Chess than with the fault (95 % interval: 0.161 less to 0.011 more); this series has not been repeated. |
| LEO VII.1 against LEO VII | −6.5 Elo [−12.8, −0.3] and +0.1 [−6.0, +6.1] | two self-play runs of 6,698 games each, two seeds, at 24 s a move; 95 % intervals. No difference in strength is claimed: the two corrections are kept for correctness |
| LEO VI.1 against LEO VI | +13.2 Elo [+4.8, +21.5] | self-play SPRT, 4,332 games, at a time control like the match's, 95 % interval |
| LEO VI against Quirkafleeg beta 11 | 44 of 100, −42 Elo [−108, +21] | a 100-game rehearsal on 12 Dec 2026: 50 set openings of 8 moves, each with both colours; 15 min + 10 s; books and pondering on; emulated PAL C64s with a 1541, machine time (the match form). **Correction, 20 December 2026:** both programs were to think on their opponent's time. A fault in the project's match program gave Quirkafleeg only about three quarters of that time (share 0.78; CalcSim Chess 0.99). The result favours CalcSim Chess by an unknown amount and does not show which program is stronger. The games stay public. Follow-up, 20 December 2026: a repeat of a shorter series with the fault repaired (198 scored games of 200, two void, at 15 s per move, LEO VII against Quirkafleeg v1.0.4) scored 0.075 points a game less for CalcSim Chess than with the fault (95 % interval: 0.161 less to 0.011 more); this series has not been repeated. |
| Engine speed | 252 nodes a second (LEO VII.1: 242) | the bench at depth 4 on the bare engine (`chess64-core.prg`), machine time of the 0.985 MHz PAL 6510; the program gives part of that to its display (about a fifth, measured on LEO I) |
| Depth at 15 s | 3.3 plies on average (LEO VII.1: 3.1) | the tactical set's 14 middle-game positions, on the bare engine |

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
| `calcsim-chess-c64-2026.11.prg` (match form with LEO VIII.3, packed) | `a3e09d220f961fc13ad017bf1158a1435e889b6eb23a5601a253a6cbaaf7d34a` |
| `calcsim-chess-c64-2026.11.d64` (its play disk) | `b1239ffc3f7282f976a631da9347a9f475b710d9473d4327ac1904c86e973098` |
| `calcsim-chess-c64-2026.11.tap` (its tape) | `faa2aa8c9c62f53af9af1ebae4d88b3dc8a5140bfcc99273fe4433f469f6cf60` |
| `calcsim-chess-c64-2026.10.prg` (match form with LEO VIII.2, packed) | `fdcff4f2ee7c10d5f375be26f04fc34fd9332618f608a9a9d0d51e5659e582ea` |
| `calcsim-chess-c64-2026.10.d64` (its play disk) | `84e9b11c4ce902ac6b8d676a1e116b5f50a563887991d05e6a90be0481439326` |
| `calcsim-chess-c64-2026.10.tap` (its tape) | `b421e2241f4d54d94800a9229528c5862a018b44b592661cb021ba5107b6442a` |
| `calcsim-chess-c64-2026.9.prg` (match form with LEO VIII.1, packed) | `3c124f51cf1573cbaf7d160dc1abf7c180f81e11c08a9d4807281bc28db04ed3` |
| `calcsim-chess-c64-2026.9.d64` (its play disk) | `d58267f09072006a403a527c12c07e1e8cc292dff946c0713db1eee438073559` |
| `calcsim-chess-c64-2026.9.tap` (its tape) | `37a7b563547b5bce54b216171c3c559f0e7f6cb236b871bf4b6d806b203101c6` |
| `calcsim-chess-c64-2026.5.d64` (play disk) | `f34e1289b1556c60ea004e9eabd08b81b3b436dcac4d5562efb67da29d80c1e2` |
| `calcsim-chess-c64-2026.5.prg` (exhibit, `CHESS64.MAIN`) | `73594a217107ab84190839c10c3195b75601761eee2448412d3f4fdce46eaee7` |
| `calcsim-chess-c64-2026.7-bot.prg` (bot form, `chess64-bot.prg`) | `9e7b15f12307c29981e1e247c5773c5426721195e90bdf1394ae3691b5d765b5` |
| `calcsim-chess-c64-2026.9.1-bot.prg` (bot form with LEO VIII.1, `chess64-bot-viii1.prg`) | `5e0112aa6996a72de555cb656fbd67008d3b99817482d17733cc6df270500161` |
| `calcsim-chess-c64-2026.8.1-bot.prg` (bot form with LEO VIII, `chess64-bot-viii.prg`) | `7d0a5b61d34de0e674b50af9b58c68bce796d0d6edece29b266eb028b81f427e` |
| `calcsim-chess-c64-2026.7-match.prg` (match form, `chess64-match.prg`) | `2d349885d5e85a8cd675e9252521160389d4ce06137dc6cec1d602cde1e4ddf1` |

The build is byte-reproducible: nothing in it reads the clock or the path, and `SOURCE_DATE_EPOCH` is set to the
release date for any tool that would look. The program carries a build id of four bytes, the development commit it
was cut from: `4e4ed91` for the match and bot forms and the engine alone of 2026.7 (2026.6: `9fae9e3`), `373ca1c` for the exhibit and
the boot loader (kept by 2026.5, whose change was made here); `build.sh` passes it to the assembler. `docs/BUILD-NOTE.md` describes every step, the
three forms and their switches.

**The three forms.** One source, three programs, chosen by the build file in `src/`:

| Form | Build file | What differs |
|---|---|---|
| exhibit | `chess64-exhibit.a` | the museum's program: score file, statistics overlay, the visitor texts without the co-processor |
| bot | `chess64-bot.a` | for online play through a relay: no score file or statistics overlay; the opponent's flag on the program's clock does not end the game; the list of moves not to repeat (`../../leo/engine/avoid.a`); only the rooks' attack rays unrolled (room) |
| match | `chess64-match.a` | for matches under an arbiter at 15 min + 10 s: the increment level and its late allotment from move 40, the arbiter's clock and draws, no 16-bit game keys, the ponder move from the transposition table |

In 2026.7 the match and bot forms search with LEO VII.5 (LV 75) and the exhibit with LEO VII.2 (LV 72). The two
forms of LEO VII.5 search alike; they differ in speed options that cost bytes (`docs/BUILD-NOTE.md`, section 3), and
the bot alone takes the avoid list's moves out of the root list in their 17 positions. The bot forms of 2026.8.1 and 2026.9.1 have the match
forms' engines of 2026.8 (LV 80) and 2026.9 (LV 81) and the same 17 positions.

## Layout

| Path | What |
|---|---|
| `src/chess64.a` | the program's top file: the engine's switches, the memory layout, the order of the segments |
| `src/chess64-exhibit.a`, `chess64-bot.a`, `chess64-match.a` | the three forms (build files) |
| `src/chess64-boot.a` | the boot loader: the title screen and the KERNAL load of `CHESS64.MAIN` |
| `src/chess64-core.a` | the engine alone, for the test harness |
| `../../leo/engine/` | the engine LEO, one source for this program and the C128, VC 20, PET and NES programs (`../../leo/README.md`): `engine.a` (search, move generation, make and unmake, evaluation, the book walker), `vars.a` (the memory map), `avoid.a` and `avoid-c64.a` (the bot's avoid list), `kdt.a` (the king distance table), the tables and the tuned piece-square sets, and the SAN module (`san.a`: move text, `sanmv.a`, and the typed-move parser, `sanpr.a`). The build assembles the match and bot forms and the engine alone at LV 75 (LEO VII.5; at 74, LEO VII.4, for the check of 2026.6), the exhibit at LV 72 (LEO VII.2; every form at 72 for the check of 2026.5 and 2026.4, at 71, LEO VII.1, for 2026.3) through ACME's search path (`-I ../../leo`) |
| `src/program/` | the program around the engine: display, input, clocks, statistics, score file, the overlays; `gfx/` the figurines |
| `src/book/` | the opening books: the line files and the generated `book2.a` |
| `tools/` | the generators the build checks (books, figurines, title screen), the memory-map check, the overlay cutter, the evaluation tables' range check |
| `tests/` | positions, expected results, `run.sh`, `perft.py` |
| `docs/` | `DESIGN.md`, `HISTORY.md`, `LESSONS.md`, `BUILD-NOTE.md`, `images/` |

## Licence and provenance

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The network of LEO VIII.2 and LEO VIII.3 is under CC BY 4.0 (`NOTICE`). The opening books' lines come from
lichess-org/chess-openings (CC0-1.0); `NOTICE` lists the parts and the credits. `PROVENANCE` says who wrote what,
when, and from which sources.
