# CalcSim Chess ZX Spectrum – 2026.2 (in test)

A chess program for the Sinclair ZX Spectrum 48K, on one tape. The engine is **Xaver III**, the engine of
CalcSim Chess MSX 2026.5, assembled for the Spectrum from the same source (`../../xaver/engine`). The program around it
was written for this machine: the board in the Spectrum's attributes, the keyboard read from its matrix, the clocks on
its 50 Hz frame interrupt, and the commands of Quirkafleeg 48K.

**2026.2** (this source; not released: its build is being measured against 2026.1) gives the engine CalcSim Chess C64's
3.5 KB transposition table in the program's RAM and the AVG levels an average-time manager, and draws the program in
the screen's upper 17 rows, framed in blue, so that the rows below hold its variables. **2026.1**, the released tape
(`../images/calcsim-chess-zx-2026.1.tap`), is the build of commit 01e9226 (retro-software #82): no table, the whole
screen, AVG levels as limits.

![The game screen of 2026.2 while the engine thinks](docs/shots/calcsim-chess-zx-2026.2-thinking.png)

- **Machine:** a ZX Spectrum 48K, or a 128K or +2 in its 48K memory map (the tape loads from 128 BASIC's Tape
  Loader as well as from 48 BASIC). The 128K's extra RAM banks are not used.
- **Image:** `build/calcsim-chess-zx-2026.2.tap` (22.7 KB: a BASIC loader, the program, the engine, the title and key
  pages). It loads with `LOAD ""` and starts by itself; through the ROM's loader at normal speed it takes about two and
  a half minutes.
- **Licence:** MIT (`LICENSE`), with the MicroChess reference Copyright 1976 Peter Jennings; `NOTICE` lists the parts.

## Run it

**In the browser:** the ZX Spectrum 48K exhibit at exhibit.nullo.de, Library, "CalcSim Chess ZX Spectrum": Start
loads the tape and runs it. **On a real Spectrum:** write the .tap to a cassette (or play it from a tape-file player
into EAR) and type `LOAD ""`; on a 128K choose Tape Loader.

The title page names the release and the engine; a key starts a game. You play White; the computer answers.
Type a move as its from and to square and ENTER (`e2e4`), or a command letter and ENTER. `I` and ENTER (or `?`)
show every key on one page.

## Keys

The keys are those of **Quirkafleeg 48K v2.9** (Anders Strange, 2026), by the owner's decision of 19 Dec 2026, so
that a player of one program finds the other's keys where they expect them. They were taken from Quirkafleeg's
documentation and from its own screen, used as a black box; its code was neither read nor disassembled:

- the author's page, https://www.frontpoint-sport.com/quirkafleeg/zx.html, sections "How to play", "Commands",
  "Setting up a position" and "Game endings" (as fetched on 18 Dec 2026; the library pack's README quotes it);
- the key line at the foot of its own screen, read from the program running on the project's 48K emulator: "N new
  B back R fwd S swap T time / E edit H hint M 2pl C clk F flip", and its prompt "YOUR MOVE:".

| Key (then ENTER) | Quirkafleeg 48K | CalcSim Chess ZX Spectrum |
|---|---|---|
| `e2e4` | a move as from and to square; castling as the king's move (`e1g1`); promotion to a queen, `e7e8n`, `r`, `b` for another piece | the same |
| `0` | deletes a character | the same; DELETE (CAPS SHIFT 0) too |
| SPACE (no ENTER) | the engine moves at once; at INFIN it thinks until SPACE | the same |
| `N` | new game, the time control kept | a new game, the time control kept; you play White (`S` at the start: Black) |
| `B` / `R` | one move back / forward, always landing on your turn | the same |
| `S` | swap sides: the engine takes the side to move and the board turns; at the start: play Black | the same |
| `T` | the next time control: AVG10, AVG30, AVG60, AVG3M, INFIN, 40/2H, 40/1H, G/60, G/10, G/5, AVG5S; the clocks restart; AVG10 at the start | the same order and names; see *Levels* for what Xaver does with them |
| `E` | set up a position: `e4wn` (piece p n b r q k, colour w b), `e4` empties, `c` clears, `i` the initial position, `w` or `b` ends with that side to move; checked (one king each, no pawn on the first or last rank, the side not to move not in check), castling rights from kings and rooks on their home squares | the same, the same checks |
| `H` | hint: the move the engine expects you to play | a hint: the move Xaver would play for you, from a search of 1,024 nodes (about 4 s) |
| `M` | two players, the engine off; `M` again turns it on | the same; the engine then plays the side not to move |
| `C` | stop or start the clocks | the same |
| `F` | turn the board round | the same |
| `P` | pondering on or off (default on) | Xaver does not ponder: `P` says so |
| `I` or `?` | (none) | this program's key page |
| CAPS SHIFT 5-8 | (none) | cursor entry: the arrows move a marker over the board, ENTER takes the piece under it, ENTER again puts it down (a pawn reaching the last rank becomes a queen) |

Both programs end a game only by the rules: checkmate, stalemate, threefold repetition, fifty moves, insufficient
material, a flag; Quirkafleeg also at its move limit of 250 half-moves, this program at the engine's record limit of
400. Neither resigns or offers a draw. Commands are read in either case. There is no joystick input: the Sinclair
joystick's keys are digits, which name ranks here, and a Kempston port reads at random on a Spectrum without one.

## Levels

Each of Quirkafleeg's controls is kept by name and order, and played as follows (2026.2):

| Control | Xaver's time for a move |
|---|---|
| AVG10, AVG30, AVG60, AVG3M, AVG5S | an average of 10, 30, 60, 180 and 5 seconds a move, kept by an average-time manager: CalcSim Chess C64's rule (below) |
| INFIN | until SPACE |
| 40/2H, 40/1H | the time left on its clock divided by the moves to the control plus one; every 40th move adds 2 or 1 hours |
| G/60, G/10, G/5 | a thirtieth of the time left on its clock (60, 10 or 5 minutes for the game) |

The average-time manager (`game.asm` AVGLIM): with A the average in ticks (50 a second), a bank of the time earlier
moves saved lends an eighth of itself: the soft limit S = A + bank/8, held to 3/8 A .. 13/8 A, is where the engine stops
between iterations (half of it when the iteration's move and score are stable); the hard limit, which cuts an
iteration short, is min(2 A, 9/4 S, the slack); the bank gains A minus each move's time. Measured by self-play of the
engine on the 48K model, 10 s a move against a fixed limit of 10 s: +47.1 Elo [+23.6, +71.0] (sequential test, 95 %).
2026.1 played an AVG level as a limit of that many seconds. At least one second, at most 1,300 seconds a move; under
the countdown controls the clocks show the time left and a flag that falls ends the game ("Time").


## The screen

2026.2 draws in the screen's upper 17 character rows and frames them in blue: the border and the seven rows below are
the same blue, so the picture is a window on the frame (the rows below hold the program's variables and the game
record; their colours are blue on blue, so nothing in them shows). The board fills the left half: squares of 16 x 16
pixels, white and cyan, the pieces in black ink, the white ones outlined and the black ones filled, so a piece never
needs a colour of its own and the Spectrum's one ink and paper per cell cannot clash; ranks and files labelled. Yellow
marks the last move's squares, red a king in check, green the cursor and magenta a piece taken by the cursor. On the
right: the name, both clocks (the side to move's highlighted), the level, who plays which side, "I ENTER: keys", the
last six moves in long algebraic notation (`Ng1-f3`, `e5xd6`, `e7-e8=Q`, `O-O-O`, with `+` and `#`), two status lines
(while the engine thinks: the depth it has completed, its best move so far and a turning bar) and the typed line. The
pieces were drawn for this program (`tools/pieces.py`); the letters are the Spectrum's own character set from its ROM.

![The key page](docs/shots/calcsim-chess-zx-2026.2-keys.png)


## The engine on the Spectrum

- **The same engine.** The Spectrum build is `../../xaver/engine` assembled with `-DMACH=1`: every address moves up
  by 8000h, so the engine's code (8100h-BFFFh) and its RAM (C000h-FFFFh) lie in the 32 KB the ULA never contends;
  nothing in the search or the evaluation changes. The program calls ENG_INIT with "keep page 2": no K+P v K bitbase
  and no opening book. 2026.2 builds it with `-DZXTT=1`: CalcSim Chess C64's transposition table (3.5 KB, 512 entries)
  at 5B00h-68FFh, in the program's (contended) RAM; 2026.1 had no table, as the MSX engine on an MSX with no free
  memory segment.
- **The table, measured.** With the table the Spectrum build gives, on the 36 + 1,000 test positions at 2,048 nodes,
  the move, score, depth, node count and tree fingerprint of the MSX build with the same flat table (the harness's
  flat model), and passes every port gate; it takes 0.9 % more time a node (12,941 T-states on the game positions).
  Self-play on the 48K model against 2026.1's engine: +27.4 Elo [+10.5, +44.4] at 2,048 nodes a move (1,030 games,
  sequential test, 95 %); the test at equal time is running.
- **Checked node for node.** On the Xaver lanes' test sets, 36 positions and 1,000 positions from games, 2,048 nodes
  each, the Spectrum build gives the MSX build's (table off) move, score, depth, node count and tree fingerprint (at
  every SEARCH entry the key, ply, depth, window and move) on every position; perft, the incremental key and score
  checks, the depth-2 to depth-4 searches, the mate sets, undo, repetition and the soft stop agree too. The
  project's harness checks on every memory access that the Spectrum build touches nothing below 8000h but what the
  program lends it (the caller's stack, the FEN buffer) and never writes the program's interrupt entry.
- **Time a node.** On the project's ZX Spectrum 48K model (the exhibit's Z80 and ULA, timing checked against MAME
  as a black box), the engine alone takes 12,645 T-states a node on the 36 positions at 2,048 nodes (3.5 MHz: 277
  nodes a second); the MSX build with the table off takes 14,438 on the MSX2's Z80, whose every M1 cycle carries a
  wait state the Spectrum's uncontended RAM does not have (12.4 % fewer T-states on the Spectrum).
- **Contention.** The engine's code, data and stack are all above 8000h, so the ULA's contention never stretches an
  engine cycle (as a test, the same search from the start position with the I register pointing into the contended range cost 1.1 % more). What the
  Spectrum adds is the program's frame interrupt, which runs in the contended RAM: about 1,550 T-states a frame
  (keyboard, clocks, the thinking bar), 2.2 % of the machine's time while the engine thinks; the status line after
  each iteration takes another 0.6 %.

What the 48K lacks next to an MSX2 with 128 KB: the transposition table, the bitbase and the opening book. At the
same number of nodes the Spectrum therefore searches other trees than CalcSim Chess MSX on such a machine.

## Memory map

| Address | What (2026.2; 2026.1 in brackets) |
|---|---|
| 4000h-4FFFh, 5000h-501Fh ... 5700h-571Fh | the shown rows 0-16 of the screen [the whole screen, 4000h-5AFFh] |
| 5020h-55FFh (the bytes 20h-FFh of each page) | the game record, 74 plies a page (rows 17-23 of the screen, never shown) [6000h-7EFFh] |
| 5620h-56FFh, 5720h-57FFh | the program's variables (rows 17-23 too) [5B00h-5FFFh] |
| 5800h-5AFFh | the attributes; rows 17-23 blue on blue |
| 5B00h-68FFh | the engine's transposition table (14 pages) [the variables, then free] |
| 6900h-7EFFh | the program [6000h-7EFFh with the record] |
| 7F00h-7FFFh | the program's stack (ENG_THINK moves to the engine's) |
| 8000h-80FFh | the IM 2 vector table: 256 bytes of C3h |
| 8100h-BFFFh | the engine, its 16,128-byte file; the jump table at 8100h; the free bytes between its code and its key tables (`ZXGAP`, ACxxh-AFFFh) hold the title and key pages and the set-up's FEN writer, loaded after the engine |
| C000h-FFFFh | the engine's RAM; C3C3h holds the program's `JP IRQ` |

The interrupt vector: the I register may not point into 4000h-7FFFh (the ULA's refresh would disturb the picture),
so the table sits at 8000h. Its 256 bytes of C3h and the engine's first byte (8100h, a JP, C3h) make every vector
C3C3h, whatever the data bus holds; the engine keeps that spot free for the program (`ZXIM2` in
`xaver/engine/src/vars.asm`), and its free bytes between code and tables (`ZXGAP` in `core.asm`); the project's
harness stops on any engine write to either.


## Build it

**Tools:** sjasmplus 1.21.0 (BSD 3-clause; build it from its tag `v1.21.0`, https://github.com/z00m128/sjasmplus) and
Python 3.

**One command:** `sh zx/calcsim-chess-zx/build.sh`. It:
1. builds the engine for every machine (`sh xaver/build.sh`), which checks each binary against
   `xaver/engine/SIGNATURES`, and takes the Spectrum's with the table, `zx48t.bin`, and its symbols;
2. generates `src/gen/engine.inc` (the jump table's address and the interrupt entry, from the symbols),
   `src/gen/version.inc` and `src/gen/pieces.inc` (`tools/pieces.py`);
3. assembles `src/main.asm` to `build/CHESSZX.BIN` (6900h) and `build/CHESSZX2.BIN` (the title and key pages and the
   FEN writer, at the engine's `ZXGAP`);
4. writes the tape `build/calcsim-chess-zx-2026.2.tap` (`tools/mktap.py`: the BASIC loader `10 CLEAR 26879: LOAD
   ""CODE: LOAD ""CODE: LOAD ""CODE: RANDOMIZE USR 26880`, the program, the engine, the cold block);
5. checks the tape against `../images/SHA256SUMS`.

The build has no dates or paths in it: it reproduces a tape byte for byte. The released 2026.1 tape is rebuilt from
commit 01e9226 (this folder's history). `tests/test_text.py` checks that
every line the program shows fits its place on the screen.

## Layout

| Path | What |
|---|---|
| `src/main.asm` | the top file: the memory map, the start, the interrupt, the keyboard, the text routines |
| `src/game.asm` | the board, the panel, the game record and its notation, the levels, the commands, the set-up, the title |
| `src/text.asm` | the words of the game screen |
| `src/textcold.asm` | the title and key pages and the set-up's FEN writer, in the engine's free bytes |
| `tools/pieces.py` | the pieces' silhouettes and the generator of their bitmaps |
| `tools/mktap.py` | the tape writer |
| `tests/test_text.py` | the text fits the screen (unittest, run by `../build.sh`) |
| `docs/shots/` | the pictures in this file, from the project's 48K emulator |
| `build.sh` | the whole build |

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The key convention is
Quirkafleeg 48K's (Anders Strange, 2026), credited on the title page; no part of Quirkafleeg is in this program.
`NOTICE` lists the parts.
