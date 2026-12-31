# CalcSim Chess ZX Spectrum

A chess program for the Sinclair ZX Spectrum 48K and, on a tape of its own, the 128K. The engine is **Xaver**, the engine
of CalcSim Chess MSX, assembled for the Spectrum from the same source (`../../xaver/engine`). The program around it was
written for this machine: the board in the Spectrum's attributes, the keyboard read from its matrix, the clocks on its
50 Hz frame interrupt, and the commands of Quirkafleeg 48K.

| Image | Release | Engine | State |
|---|---|---|---|
| 48K tape, `../images/calcsim-chess-zx-2027-rc4.tap` | 2027 RC4 | Xaver V NNUE 16, with a neural network | release candidate, 30 Dec 2026; this source builds it |
| 48K tape, `../images/calcsim-chess-zx-2027-rc3.tap` | 2027 RC3 | Xaver V NNUE 16, with a neural network | release candidate, 29 Dec 2026, replaced by 2027 RC4; the build of retro-software 558f643 |
| 48K tape, `../images/calcsim-chess-zx-2027-rc1.tap` | 2027 RC1 | Xaver V NNUE 16, with a neural network | release candidate, 28 Dec 2026, replaced by 2027 RC3; the build of retro-software ab01737 |
| 48K tape, `../images/calcsim-chess-zx-2026.5.tap` | 2026.5 | Xaver IV, faster, with the cure of calcsim #5127 | released 25 Dec 2026; this source builds it |
| 128K tape, `../images/calcsim-chess-zx128-2027-rc1.tap` | 2027 RC1 | Xaver V NNUE 32, with a larger neural network | release candidate, 30 Dec 2026; this source builds it |
| 128K tape, `../images/calcsim-chess-zx128-2026.6.tap` | 2026.6 | Xaver V NN32, with a neural network | released 25 Dec 2026; this source builds it |
| 128K tape, `../images/calcsim-chess-zx128-2026.5.tap` | 2026.5 | Xaver IV, faster | released 25 Dec 2026, replaced by 2026.6; the build of retro-software 646e28d |
| Interface 2 cartridge, `../images/calcsim-chess-zx-2026.5.rom` | 2026.5 | the 48K tape's | released 25 Dec 2026; this source builds it |
| 48K tape, `../images/calcsim-chess-zx-2026.4.tap` | 2026.4 | Xaver IV | released 20 Dec 2026, replaced by 2026.5; the build of retro-software 781452c |
| 128K tape, `../images/calcsim-chess-zx128-2026.4.tap` | 2026.4 | Xaver IV with the cure of calcsim #4710 | released 23 Dec 2026, replaced by 2026.5; the build of retro-software 781452c |
| 128K tape, `../images/calcsim-chess-zx128-2026.3.tap` | 2026.3 | Xaver IV | released 20 Dec 2026, replaced by 2026.4; the build of retro-software 8425b39 |
| 48K tape, `../images/calcsim-chess-zx-2026.2-r2.tap` | 2026.2 revision 2 | Xaver III | released 20 Dec 2026; the build of retro-software c39312c |
| Interface 2 cartridge, `../images/calcsim-chess-zx-2026.4.rom` | 2026.4 | Xaver IV | released 20 Dec 2026, replaced by 2026.5; the build of retro-software 781452c |

**2027 RC4** (30 Dec 2026) is a release candidate for the 48K alone: RC3 with a network that went on learning (*The 48K tape 2027 RC4* below).
**2027 RC3** (29 Dec 2026) was RC1's engine with two more lessons for the network, quiet checks at the end of a line,
and a clock that lends no time from a shortened move.
**2027 RC1** (28 Dec 2026) was the first with a network on the 48K: its engine, **Xaver V NNUE 16**, judges positions with a small neural network,
16 sums for each side, inside the 48K. It scored 56.0 % of 1,000 games against Quirkafleeg ZX 48K 3.2 (*Strength* below).
**2026.6** (25 Dec 2026) is a release for the 128K alone: its engine, **Xaver V NN32**, judges positions with a small neural network, 32 sums
for each side, kept in two more RAM banks (*The 128K tape 2026.6* below). Against Quirkafleeg 128K 1.2 it scored 70.6 % of 977 games (*Strength*).
The 48K tape and the cartridge stay 2026.5.
**2026.5** plays 2026.4's chess in less time: the same trees with 9.7 % fewer T-states a node on the 128K and 9.1 % fewer on
the 48K (`CHANGELOG.md`).
**2026.4** (20 Dec 2026) brings Xaver IV to the 48K tape and takes every key once: the fifty-move rule inside the search, fewer T-states a node
for the same tree, and rook and king tables that know the position's pawn files (`CHANGELOG.md`). The 128K
tape 2026.4 (23 Dec 2026) takes every key once too, and bytes left in the table's banks no longer steer its search. **2026.3** is the
first release for the 128K: Xaver IV with a transposition table of 32 KB in two RAM banks, piece-square
tables chosen for the position's pawns and kings from a third, and the engine's analysis in the rows the 48K keeps for its
variables (*The 128K tape 2026.6* below; `CHANGELOG.md`). **2026.2** gave the 48K CalcSim Chess C64's 3.5 KB transposition table in
the program's RAM and the AVG levels an average-time manager, and draws the program in the screen's upper 17 rows, framed
in blue, so that the rows below hold its variables; its revision 2 corrects captures missing before the first search.
**2026.1** (`../images/calcsim-chess-zx-2026.1.tap`, commit 01e9226) had no table, used the whole screen and took an AVG
level as a limit.

![The 128K tape while the engine thinks: the analysis strip below the board](docs/shots/calcsim-chess-zx128-2026.6-thinking.png)

- **Machine:** the 48K tape: a ZX Spectrum 48K, or a 128K or +2 in its 48K memory map (the tape loads from 128
  BASIC's Tape Loader as well as from 48 BASIC; the 128K's extra RAM banks are not used). The 128K tapes: a 128K or
  +2 in 128K mode (Tape Loader); on a 48K they say so and stop. They have not been run on a +2A or +3.
- **Images:** the 48K tape 2027 RC4 (37.0 KB: a BASIC loader and two blocks), the 48K tape 2026.5 (22.4 KB: a BASIC loader, the program, the engine, the title and key pages) and the 128K tape
  (56.9 KB: the same four blocks and three more, the engine's network and the code of its value store). Each loads with `LOAD ""` (Tape Loader) and
  starts by itself; through the ROM's loader at normal speed the 48K tape 2026.5 takes about two and a half minutes, 2027 RC4 about four, the 128K
  tape 2026.6 about six (2026.5: three and three quarters), 2027 RC1 of the 128K (75.2 KB) about eight and a half. The cartridge: 16 KB for a ZX Interface 2, a file of 2026.5.
- **Licence:** MIT (`LICENSE`), with the MicroChess reference Copyright 1976 Peter Jennings; `NOTICE` lists the parts.

## Run it

**In the browser:** the ZX Spectrum 48K exhibit at exhibit.nullo.de, Library, "CalcSim Chess ZX Spectrum": Start
loads the tape and runs it; "CalcSim Chess ZX Spectrum 128K" there starts the 128K tape on the Spectrum 128 (each entry names its
release).
**On a real Spectrum:** write the .tap to a cassette (or play it from a tape-file player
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
| SPACE (no ENTER) | the engine moves at once; at INFIN it thinks until SPACE, 655 s at most | the same |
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

Keys may overlap: a key is taken once, when it goes down, whatever another key or a shift does while it is held. The
tapes 2026.2, 2026.2 revision 2 and 2026.3 take a second key there (calcsim #4611): with them, let go of the key first,
then the shift.

**Known point of the same earlier tapes: let go of one key before the next** (calcsim #4611). When two keys overlap in fast typing
and the second goes up first, the line can get a character too many or too few: "e2" becomes "e2e", "h5" becomes "h". No
move is made by it: ENTER answers "Not a move or a command". `0` takes the last character back before ENTER.

**Known point: two limits of the clock and of INFIN** (calcsim #4649, both tapes). At INFIN the engine moves by itself
after 655 s, the end of its time budget (32,767 ticks of 1/50 s). The clocks have one digit for the hours: from 10 hours
on a wrong character stands there, and after 18 h 12 min the count starts again at 0. Both were measured on the emulated
Spectrum.

**Known condition of the 128K tape 2026.3: bytes left in the table's banks** (calcsim #4710). At its start the engine
empties only the depth bytes of its table in RAM banks 4 and 6. Bytes an earlier program left there can match a position
the engine looks up; its moves are then tried in another order, so the searched tree and the time to a move can differ
from a start in empty memory, and so can the move. Every move is legal. Measured on the emulated Spectrum 128 with the
banks holding a search's own table before loading: in 5 positions the tree changed in 5 and the move in 1; with random
bytes, 8 searches showed no change. The 128K tapes from 2026.4 on
do not have the condition: a slot whose depth byte is 0 is empty, whatever its other bytes say. The 48K tape and the
cartridge empty their whole table (5B00h-68FFh) at the start.

## Levels

Each of Quirkafleeg's controls is kept by name and order, and played as follows (since 2026.2):

| Control | Xaver's time for a move |
|---|---|
| AVG10, AVG30, AVG60, AVG3M, AVG5S | an average of 10, 30, 60, 180 and 5 seconds a move, kept by an average-time manager: CalcSim Chess C64's rule (below) |
| INFIN | until SPACE, or 655 s: the engine's time budget ends there (32,767 ticks of 1/50 s) and it moves by itself |
| 40/2H, 40/1H | the time left on its clock divided by the moves to the control plus one; every 40th move adds 2 or 1 hours |
| G/60, G/10, G/5 | a thirtieth of the time left on its clock (60, 10 or 5 minutes for the game); 2027 RC4 first keeps 12.5 seconds and half a second for every move the game can still have (calcsim #5487; RC1: 5 seconds and the half seconds) |

The average-time manager (`game.asm` AVGLIM): with A the average in ticks (50 a second), a bank of the time earlier
moves saved lends an eighth of itself: the soft limit S = A + bank/8, held to 3/8 A .. 13/8 A, is where the engine stops
between iterations (half of it when the iteration's move and score are stable); the hard limit, which cuts an
iteration short, is min(2 A, 9/4 S, the slack); the bank gains A minus each move's time. Measured by self-play of the
engine on the 48K model, 10 s a move against a fixed limit of 10 s: +47.1 Elo [+23.6, +71.0] (sequential test, 95 %).
2026.1 played an AVG level as a limit of that many seconds. At least one second, at most 1,300 seconds a move; under
the countdown controls the clocks show the time left and a flag that falls ends the game ("Time").


## The screen

The 48K tape draws in the screen's upper 17 character rows and frames them in blue: the border and the seven rows below are
the same blue, so the picture is a window on the frame (the rows below hold the program's variables and the game
record; their colours are blue on blue, so nothing in them shows). The board fills the left half: squares of 16 x 16
pixels, white and cyan, the pieces in black ink, the white ones outlined and the black ones filled, so a piece never
needs a colour of its own and the Spectrum's one ink and paper per cell cannot clash; ranks and files labelled. Yellow
marks the last move's squares, red a king in check, green the cursor and magenta a piece taken by the cursor. On the
right: the name, both clocks (the side to move's highlighted), the level, who plays which side, "I ENTER: keys", the
last six moves in long algebraic notation (`Ng1-f3`, `e5xd6`, `e7-e8=Q`, `O-O-O`, with `+` and `#`), two status lines
(while the engine thinks: the depth it has completed, its best move so far and a turning bar) and the typed line. The
pieces were drawn for this program (`tools/pieces.py`); the letters are the Spectrum's own character set from its ROM.

![The key page](docs/shots/calcsim-chess-zx-2026.4-keys.png)


## The engine on the Spectrum

- **The same engine.** The Spectrum build is `../../xaver/engine` assembled with `-DMACH=1`: every address moves up
  by 8000h, so the engine's code (8100h-BFFFh) and its RAM (C000h-FFFFh) lie in the 32 KB the ULA never contends;
  nothing in the search or the evaluation changes. The program calls ENG_INIT with "keep page 2": no K+P v K bitbase
  and no opening book. Since 2026.2 it is built with `-DZXTT=1`: CalcSim Chess C64's transposition table (3.5 KB, 512 entries)
  at 5B00h-68FFh, in the program's (contended) RAM; 2026.1 had no table, as the MSX engine on an MSX with no free
  memory segment.
- **2026.5's engine**, `zx48ivs.bin`: 2026.4's options, shorter ways to the same tree, and the undo record of the 40th
  half-move below the root off the code that shows the expected line (`FUN0`, calcsim #5127). From empty memory it gives
  2026.4's move, score, depth, node count and tree fingerprint on the 36 + 1,000 test positions at 2,048 nodes, in 10,634
  T-states a node on the 1,000 against 11,703. Its strength is not measured.
- **Xaver IV on the 48K.** 2026.4's engine, `zx48ivc.bin` (`-DXV=5 -DFAVD=0 -DFRTF=1 -DFTTOB=1`), differs from 2026.3's in four ways (and has
  the cure of calcsim #4593, `FTTOB`, as the 128K's engine has it):
  - *Corrections.* Captures are in the list of legal moves before the first search as well: the engine clears at its start
    the one byte that only a search had set (`QSTG`, calcsim #4557). The fifty-move rule counts inside the search, king and two knights against king and the smaller endings
    without mating material are draws there, and the move list is guarded where it can overflow (calcsim #4519 to #4521).
  - *Speed.* 11,703 T-states a node on the 1,000 game positions against 12,992 for 2026.3, 9.9 % fewer (2,048 nodes a
    position, the engine alone), by steps that leave the searched tree unchanged.
  - *Tables that know the pawn files* (`FRTF`, `rtab.asm`). At the start of a search a rook's table takes a bonus on files
    without pawns (28 centipawns) or without pawns of its own side (12), and a king's a penalty of 20 for its file and
    each file beside it that holds no pawn of its own, in the middle game. A node costs what it did before; while the
    search opens or closes a file, the tables do not follow. The gain of these tables was measured on the MSX form of the
    engine; for the 48K's, the self-play match below is the measurement.
  - *The clock* is read every 32 nodes instead of 64 (`FPOLL`), because the new tables lead the search through longer
    stretches between two readings. Over 1,000 game positions with a limit of 10 s, the longest time between two readings and
    the longest way out of the search add up to 0.53 s; for 2026.3 it was 0.84 s.

  On the 36 + 1,000 test positions at 2,048 nodes it gives the results of the MSX build with the same options and
  table, in every column but the cycles, and passes every port gate.
- **Self-play at 30 s a move (AVG30).** The candidate 48K tape of 2026.4 (a43533bf: this engine before the cure `FTTOB`,
  the program before the key repair) played the unreleased 48K build a4f6f521 (then called 2026.3; Xaver III.1) over
  1,000 pairs of openings, fixed before the first game, each opening with both colours, on one host; a referee replayed all
  2,000 games without a mismatch. One pair is void (a game at the record limit of 400 plies), not counted and not replaced.
  Over the 999 counted pairs the candidate scored 0.562, +43 Elo with a 95 % interval of +30 to +56: a gain over 2026.3 at 30 s a move in self-play, which says nothing about its size against another program.
  Scores were seen while the match ran; the sample, the openings, the level and the stopping rule stayed as registered.
  The released tape differs from the candidate by the cure (moves, scores, nodes and T-states equal on 1,036 positions) and
  by the key repair.
- **What the 48K's engine leaves out:** the root's avoid list, for want of room, and, since 2026.4, the opening book's
  walker and the K+P v K bitbase's probe, which had neither a book nor a bitbase to read here.
  The figures in the next three points were measured with 2026.2 (Xaver III).
- **The table, measured.** With the table the Spectrum build gives, on the 36 + 1,000 test positions at 2,048 nodes,
  the move, score, depth, node count and tree fingerprint of the MSX build with the same flat table (the harness's
  flat model), and passes every port gate; it takes 0.9 % more time a node (12,941 T-states on the game positions).
  Self-play on the 48K model against 2026.1's engine: +27.4 Elo [+10.5, +44.4] at 2,048 nodes a move (1,030 games,
  sequential test, 95 %) and +40.7 [+19.1, +62.7] at 10 s a move (634 games). The 2026.2 build with the table and the
  average-time manager against the 2026.1 build at 2026.1's AVG30 (a 30 s limit): +128.0 [+99.6, +158.1] (400 games,
  sequential test stopped at H1; self-play, which overstates gains against other programs).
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

## The 48K tape 2027 RC4

![The title page of 2027 RC4](docs/shots/calcsim-chess-zx-2027-rc4-title.png)

A release candidate. Keys, screen and levels are 2026.5's; the engine is Xaver V with a network of 16 sums for each side.

- **The network** (`../../xaver/engine/data/zx48-net16u.zn`): 768 pairs of a man and a square, seen from each side's king with the board mirrored so that the king
  stands on files a to d. The sums are updated move by move and go through a table of products. Where it comes from:
  `../../xaver/NOTICE`, section 4.
- **Where it lies.** The tape has two blocks: 6200h-BFFFh, with weights, the program and the engine, and C700h-F8FFh, with weights, code in place and what runs once.
  The transposition table keeps 5B00h-61FFh, half of 2026.5's. The program's words lie in places of the weights that no search reads
  (`src/textholes.asm`), and `tools/lay48n.py` stops when a byte there is taken.
- **Quiet checks** (`../../xaver/engine/src/xnet48.asm`, FQCK): the walk that finds them is 137 bytes long and lies at D1E0h, in undo records that no search reaches.
- **The clock.** A clearly won or lost game gets a quarter of the time while a pawn is on the board; a move shortened that way books no saving. The account of the average levels also counts what a move
  costs outside the search (`src/game.asm`, JUDGE and AVL).
- **Strength of 2027 RC4.** Against Quirkafleeg ZX 48K 3.3: ahead in this match: 59.65 % of 3,000 games (+1,541 =497 -962), 95 % interval 58.05 to 61.25 %, Elo +68 [+56, +80]. The match was registered before the first game with 3,000 games: AVG10 on both, 1,500 openings of 12 half-moves with both colours, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, on emulated Spectrums. The openings are made ones, which the project's programs had not played before: eight half-moves from a free book and four more, each drawn from good moves. They are balanced positions, not openings that people usually play. By a rule written down before the match, a search for older games of the project went on for three hours after the last game; none of the 1,500 openings had to be left out. A wider count, told beside the score, also leaves out 14 openings that meet an older game or a list of openings of any program after nine or ten half-moves; it gives 59.76 % of 2,972 games [58.15, 61.36]. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match. There were 146 such games: 6 judged for CalcSim Chess, 104 level, 36 for Quirkafleeg; without them the score would be 60.67 % of 2,854 games. No game was lost on time. Mean time a move: CalcSim Chess 9.49 seconds, Quirkafleeg 10.36; the longest move of CalcSim Chess took 21.56 seconds, its highest mean of a game was 11.20. The openings of the match of 2027 RC3 were of another kind, so the two scores can't be compared. All games: https://challenge.calcsim.de/?match=1133803296
- **Strength of 2027 RC3.** Against Quirkafleeg ZX 48K 3.3: ahead in this match: 56.80 % without and 56.83 % with the 59 openings explained below; 95 % intervals 55.18 to 58.42 % in 2,882 games and 55.24 to 58.42 % in 3,000 games. The match was registered before the first game with 3,000 games: AVG10 on both, 1,500 played book lines of 12 half-moves with both colours, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, on emulated Spectrums. By a rule written down before the match, 59 openings that had already been seen in older games of the project's programs for other machines (the Amiga, the PC and the Commodore 64) were left out; CalcSim Chess ZX Spectrum 48K had played in none of those games. The figures without them: +1,417 =440 -1,025, Elo +48 [+36, +59]; with them: +1,474 =462 -1,064, Elo +48 [+37, +59]. That these openings fall under the rule was seen only after the last game: it is a decision of the project's own, taken when the interim totals were known, but before anybody had seen a figure for these openings. Where the two scores would give different words, the weaker one is used. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match. Without the 59 openings there were 102 such games: 5 judged for CalcSim Chess, 79 level, 18 for Quirkafleeg; with them 108: 5, 82 and 21. Leaving the judged games out as well, the score would be 57.28 % of 2,780 games. In the 2,882 games the mean time a move was: CalcSim Chess 9.37 seconds, Quirkafleeg 10.38 without its book moves. No game was lost on time.
- **Strength of 2027 RC1** against Quirkafleeg ZX 48K 3.2. Ahead in that match: 56.0 % (+483 =154 -363; 95 % interval 53.2 to 58.8 %) in 1,000 games, registered before the first game: AVG10 on both, 500 played book lines of 12 half-moves with both colours, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, two emulated Spectrums. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match. There were 45 such games: 6 judged for CalcSim Chess, 33 level, 6 for Quirkafleeg. Without them the score is 56.3 % of 955. Mean time a move: CalcSim Chess 9.45 seconds, Quirkafleeg 10.58 without its book moves.
- **Known limits**
  - **New Game doesn't start as after loading.** The program keeps its table of positions and what its search has learned about moves. After another board and New Game, 152 of 200 test boards were searched otherwise than on a freshly loaded tape. It is no fault in the rules of play, and in the match every game began on a freshly loaded tape. For a clean start, load the tape again.
  - **Bishops all on squares of one colour aren't called a draw** when there are two or more of them on one side, though nobody can mate. The game goes on until a repetition or the fifty-move rule ends it.
  - **Keys pressed while the program thinks are not shown, but carried out after its move.** A move typed then and ENTER is played at once, N and ENTER start a new game. Please type only when the program has moved. SPACE alone is meant for that time: it ends the search.
  - **These three are to be cured in the next version.**
  - **King, bishop and knight against a king** is seldom won: 25 of 400 won positions at 3,000 positions a move, as many as with RC3; the others were drawn. The gate asked for 4 of 40 and got 3. The network isn't asked in this ending. Queen, rook and two bishops against a king were mated in 40 of 40 each.
  - **Boards with two queens on each side:** a sum of the network can overflow there. The bar was "at no position"; it was missed, with 2 of 227,399 positions of the search. On 1 of 2,612 such boards it changed the chosen move; both moves mate. On 200 test boards, 26 of them filled with promoted men to break the sums, it happened far more often: at 94,759 of 3,556,974 positions of the search. On boards taken from games it happened at none of 276,550 positions.
  - **Late play at G/5 is weak:** with little time left the search looks about one move ahead.
  - **Two limits of the clock and of INFIN,** as in RC3: at INFIN the engine moves by itself after 655 seconds, and the clocks show the hours with one digit only.
  - **Not measured in games against other programs:** every level but AVG10, and any challenger but Quirkafleeg ZX 48K 3.3.
  - **Never run on a real Spectrum.** Every check ran on the project's emulated machine.
- **Gates:** `CHANGELOG.md`.

![A game after some moves](docs/shots/calcsim-chess-zx-2027-rc4-game.png)

## The 128K tape 2027 RC1

![The 128K tape 2027 RC1 while the engine thinks](docs/shots/calcsim-chess-zx128-2027-rc1-thinking.png)

A release candidate beside 2026.6. Keys, screen and levels are 2026.6's; the engine is Xaver V NNUE 32, `zx128z.bin` (`xaver/build.sh`, profile `zx128z`).

- **The network** (`../../xaver/engine/data/zx128-net32t.zn`): 768 pairs of a man and a square, seen from each side's king with the board mirrored so that the king
  stands on files a to d, in two sets: one for a king on his first two ranks, one beyond. Each side has 32 sums. They are updated move by move and go through one table of
  products (`../../xaver/engine/src/xnetzz.asm`). Where it comes from: `../../xaver/NOTICE`, section 4.
- **Where it lies.** Banks 1, 6 and 3 hold the network, bank 7 the transposition table (2026.6: banks 4 and 6), bank 4 the game record, 2,048 values kept by position and the
  code that keeps the sums of a view (`viewkeep.asm`). Bank 2 holds the engine, bank 0 its RAM. The tape has six blocks without headers after the program's own, and the program loads
  them itself; each block's flag byte is its bank.
- **Beside the search** (`src/fast.asm`): a short frame interrupt while the engine thinks, and squares drawn only when they changed.
- **Strength.** Against Quirkafleeg 128K 2.1: behind in this match: 47.34 % without and 47.45 % with the 307 openings explained below; 95 % intervals 45.54 to 49.14 % in 2,386 games and 45.87 to 49.03 % in 3,000 games. The match was registered before the first game with 3,000 games: AVG10 on both, 1,500 lines of 12 half-moves with both colours (330 played openings and 1,170 made ones), Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off, on emulated Spectrum 128s. By a rule written down before the match, openings that older games of the project's programs had already met are left out. The figures without them: +915 =429 -1,042; with them: +1,155 =537 -1,308. A game that stopped at Quirkafleeg's own limit of 250 half-moves was judged at its last position by Stockfish 19, by a rule fixed before the match; there were 168 such games. No game was lost on time. Mean time a move: CalcSim Chess 9.54 seconds, Quirkafleeg 10.25; the longest move of CalcSim Chess took 21.66 seconds, its highest mean of a game was 11.19. All games: https://challenge.calcsim.de/?match=1225956140

**Known limits**

- **Behind Quirkafleeg 128K 2.1** in the match above.
- **Single moves can take about 22 seconds at AVG10.** 10 seconds is an average: a move that ends early leaves its time to a later one. The bar for a test that drives every move to its limit was 12.2 seconds. It was missed: one move of four sets of eight games took 20.6 seconds. It kept to its limit; two moves before it a search had seen a mate and ended early.
- **Rare boards with several promoted pieces can be judged wrongly.** A sum of the network can leave its byte there. The bar was "at no position"; it was missed with three promoted men (3 of 272,020 positions of the search), two queens on each side (2 of 392,109), five queens (3 of 180,748) and a whole army of queens and rooks (60 of 210,695). On boards from games it happened in none of 476,956 positions.
- **With hardly any time left the program can miss a mate in one** (calcsim #5589).
- **King, bishop and knight against a king** is seldom won: 3 of 40 won positions at 3,000 positions a move; the others were drawn. Queen, rook and two bishops against a king were mated in 40 of 40 each.
- **More limits and all gates:** `CHANGELOG.md`.

![The title page of 2027 RC1 for the 128K](docs/shots/calcsim-chess-zx128-2027-rc1-title.png)

![The 128K tape 2027 RC1 after the engine's reply](docs/shots/calcsim-chess-zx128-2027-rc1-game.png)

## The 128K tape 2026.6

The 128K tape (`../images/calcsim-chess-zx128-2026.6.tap`) is this program for the ZX Spectrum 128K and +2 in 128K mode: the same
source assembled with `-DMODEL128=1` (`src/main.asm`, `src/strip.asm`) around Xaver V NN32, the engine's 128K build `zx128n.bin`, its
network `zx128n.net` and the value store's code `zx128n.b7` (`xaver/build.sh`, profile `zx128n`). Earlier tapes have Xaver IV: 2026.5
`zx128ivs.bin`, 2026.4 `zx128ive.bin`, the same trees in more time, and 2026.3 `zx128iv.bin`, that without `FTTE` (calcsim #4710). The keys, levels, board and panel are those above; the
following differs.

![The 128K tape after the engine's reply](docs/shots/calcsim-chess-zx128-2026.6-game.png)

- **The table in two RAM banks.** The engine's transposition table takes RAM banks 4 and 6 (32 KB), in the geometry
  CalcSim Chess MSX uses on an MSX2 with 128 KB (two mapper segments), instead of the 48K's 3.5 KB. A table bank is at
  C000h only inside the table's routines, which read and write nothing else while it is in; the engine's RAM (bank 0)
  is there the rest of the time. No bitbase or book is loaded.
- **The values come from a network, in banks 1 and 3.** Two views of 32 sums each, one from White's side and one from Black's, are the sums of a
  row of 32 numbers for every man on his square; a table of 256 entries turns each sum into its share of the value. The rows and tables take
  32,768 bytes. A move changes two rows of a view, a capture three, so the engine makes a value from the sums of the position before it
  (`xaver/engine/src/xnetzx.asm`), and it asks the network only when the parent's value, with the man just taken, lies within 50 centipawns of
  a bound that matters (`netev.asm`). A king alone against mating material is valued by rule, because the network was trained on games
  that end earlier.
- **Values kept by position, in bank 7.** 2,048 entries behind the game record; about a quarter of the questions to the network are answered
  there (`ncache.asm`). They change no tree.
- **The last three blocks have no headers.** The program tests the paging, then loads the network's two banks and the value cache's code itself.
  Each block's flag byte is its bank: after a tape error, winding back is enough.
- **The analysis strip.** Rows 17-23, where the 48K keeps its variables, show the engine's view while it thinks: an
  evaluation bar (White's share in white; 88 + 88 s / (|s| + 200) of its 176 pixels for a score of s centipawns from
  White's side, so even in the middle, three quarters at +2 pawns, full at a mate; a notch marks the middle) with the
  score in pawns ("+0.35"; "#3" White mates in 3, "#-3" Black does), the depth, nodes and seconds, and the principal
  variation, up to eight plies ("d5e4 d4d5 c6e5"). It is drawn after a completed iteration at most every half second
  and once more from the final result, whose variation starts with the move played; a hint's search shows there too.
  B, R and a new game clear it.
- **A tone.** When the engine has moved, the AY's channel A sounds about 1 kHz (1.7734 MHz / 16 / 111) from volume 13
  down one step a frame, a quarter of a second.

**Where the network comes from.** It was trained on positions labelled by Stockfish 19 and Rebel 17, both run as separate
programs (`../../xaver/NOTICE`). The network learned from 7,360,645 positions; 184,472 more only checked the training. They come
from games of the project's engines against themselves and each other and from games in which another program played, most of
them of the project's ranking. At least 473,361 of the positions it learned from (6.4 per cent) were taken from games in which
another program played: at least 315,627 of these from games of Quirkafleeg, and at least 112,174 from games between two other
programs, some of them with Quirkafleeg. A further 593,653 (8.1 per cent) lie one or two random moves beside a game position;
from which game was not recorded. (Corrected on 29 December 2026: before, this text did not name the ranking games, the games
between two other programs or the positions beside games.) No code and no network of another program is in it.
Its inputs are the 768 pairs of a man and a square; each sum is clipped at 48 and squared, and a table holds
the weighted square. The file is `../../xaver/engine/data/zx128-net32.zn`; `../../xaver/engine/tools/netbanks.py` makes the two banks from it.

**Strength.** 2026.6 played 1,000 games, registered before the first one, against Quirkafleeg 128K 1.2 (both programs as
shipped, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off; level AVG10 on both, an average
of 10 s a move; two emulated ZX Spectrum 128s; 500 opening lines of 12 half-moves, each with both colours). It scored
**70.6 % of 977 games** (+649 =82 -246), 95 % interval 67.7 to 73.1 %, over the 477 lines with both games scored. The other 23
games stopped at Quirkafleeg's limit of 250 half-moves and were not scored; in 14 of them CalcSim Chess was ahead in material, in 1
level, in 8 behind. With each of them counted as a draw the score is 70.2 %. In 3 of the 500 lines the position one half-move before the
start is in the network's training data with the colours exchanged; without them it is 70.5 % of 971 games, 67.6 to 73.0 %. The tape that played differs from the released one in the
title page only, which then said "Xaver V" without the NN32; engine, network and store are the same bytes.

Against 2026.5 its engine scored 65.1 % of 500 games (+303 =45 -152) at 10 s a move without a book, +108.3 Elo, 95 % interval +78.5 to
+139.8. Three of the 250 opening lines start from, or one half-move after, a position the network was trained on; without them it is 64.9 %, +106.6 Elo,
+76.7 to +138.2. That engine did not yet keep values in bank 7; the trees are the same. Self-play says little about other opponents.

**Known weakness.** The network values men too low that still stand on their first squares while one side is far ahead in material, as
hardly any game it was trained on has such positions. With White to move in `rnbqkbnr/P1ppppp1/8/7p/8/8/1PPPPPPP/RNBQKBNR` it plays
Nc3 instead of a7xb8=Q. King, bishop and knight against a king is not a mate it knows (1 of 40).

2026.5 played 1,000 games, registered before the first one, against Quirkafleeg 128K 1.2 (both programs as
shipped, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off; level AVG10 on both, an average
of 10 s a move; two emulated ZX Spectrum 128s). It scored 59.2 % of 959 games (+498 =140 -321), 95 % interval 55.6 to
61.5 % over the 459 lines with both games scored. The other 41 games stopped at Quirkafleeg's limit of 250 half-moves and were not scored. The tape played differs
from the released one in the release number on its title page only. On the lines scored in both matches, 2026.5 scored 3.9 percentage points
more than 2026.4 against the same version, 95 % interval 0.5 to 7.3 points. 2026.6 played other lines, so the difference
between 59.2 and 70.6 % is not a measured gain. Each result holds for these two versions, this
level and the emulated machine; nothing was measured on a real Spectrum.

2026.3 was measured against an older version: in a match of 1,000 games registered before the
first one, against Quirkafleeg 128K 1.0 (20 Dec 2026; both
programs as shipped, Quirkafleeg with its own opening book, CalcSim Chess without one, pondering off; level AVG10 on
both, an average of 10 s a move; two emulated ZX Spectrum 128s), 2026.3 scored 656 of 978 points (+595 =122 -261): +124 Elo,
95 % interval +103 to +147. 22 further games stopped at a program's ply limit and were not scored; with every one of them
counted as a draw the figure is +121, +100 to +142, and with every one counted as a loss for CalcSim Chess +112, +91 to
+134. Mean time a move in the scored games: 10.23 s against 10.37 s.

Against the project's own previous engine, Xaver III.1 (not a released version of this program), the match of the two 128K
tapes at AVG10 gave 61.0 % over 998 pairs of games (+1,038 =359 -599): +77.7 Elo, 95 % interval +64.1 to +91.5. It was
played with a build of Xaver IV that lacks one correction of four bytes (calcsim #4593); from an empty memory, as in the
match, both builds search the same trees.

The paging is tested at the start: on a 48K, or a 128K whose paging the menu's "48 BASIC" has locked, one RAM shows at
C000h whatever port 7FFDh says, and the program says that the tape needs a 128K and stops.

| Address (128K) | What |
|---|---|
| 4000h-5AFFh | the screen: rows 0-16 the game, rows 17-23 the analysis strip (white on blue) |
| 5B00h-5FFFh | the program's variables (BASIC's system area until the program starts; it never returns to BASIC) |
| 6000h-7AEFh | the program |
| 7AF0h-7AFFh | the engine's cells the interrupt and the table's routines need while a table bank is in: the tick counter, the shadow of port 7FFDh, the table routines' copies (`ZX2BLK`) |
| 7B00h-7E7Fh | the cold text (to 7E71h): the title and key pages and the set-up's FEN writer (the tape's fourth block) |
| 7E80h-7EFFh, 7F00h-7FFFh | the stack the engine uses while another bank is in (lowest SP over the gates 7EF0h); the program's stack |
| 8000h-80FFh | the IM 2 vector table: 256 bytes of FEh |
| 8100h-BFFFh | the engine's file: FEh, FEh, then the jump table at 8102h |
| C000h-FFFFh, bank 0 | the engine's RAM; FB00h-FE7Fh its stack; FE80h `JP IRQ`; FEFEh `JR FE80h` |
| banks 4 and 6 | the transposition table; FE80h and FEFEh as in bank 0 |
| bank 7 | C000h-C4AFh the game record, 3 bytes a ply; C500h the value cache's code; C800h-CBFFh the keys of the path; D000h-F7FFh the values kept; FE80h and FEFEh as in bank 0 |
| banks 1 and 3 | the network: sums 0-15 in bank 1, 16-31 in bank 3, each bank C000h-CFFFh the tables, D000h-FFFFh the rows; FE80h and FEFEh as in bank 0 (no man's row uses these bytes) |

The interrupt vector: with I = 80h every vector reads FEFEh, the table's FEh and the engine's first byte (8100h, FEh)
whatever the data bus holds. FEFEh lies in the switched window, so the program writes the same two jumps (a JR at
FEFEh to a JP IRQ at FE80h) into every bank that can be there with interrupts on; the engine keeps both spots free
(`ZXIM2`, `ZXIM2J` in `xaver/engine/src/vars.asm`). The interrupt touches only bank 5 and the screen; when the flag
falls or SPACE stops the search while a table bank is in, `ABORTX` pages bank 0 in for the engine's abort flag and
the shadow's bank back.

**Time a node, and contention.** Bank 5 is contended by the ULA on the 128K and +2; the engine's code, its RAM and the
table banks are not. Xaver IV keeps its stack in bank 0 and uses bank 5 only while a table bank is in. 2026.5's engine
takes 10,485 T-states a node on 1,000 positions from games at 2,048 nodes, against 11,607 for 2026.4's (9.7 % fewer). For 2026.3, on 250 positions from
games, 490,822 nodes, with the contention and the program's interrupt counted, the harness gave 11,654 T-states a node,
against 13,319 for Xaver III.1 on the same machine (12.5 % fewer). 2026.6's
engine takes 13,099 T-states a node on 149 positions from games at 3,000 nodes, where 2026.5's takes 10,248. The +2A and +3 contend banks 4-7 instead, so there the
table is contended; not measured.

## The cartridge

`../images/calcsim-chess-zx-2026.5.rom` (sha256 0f00baa21cd5...) is the 48K program on a Sinclair ZX Interface 2 ROM cartridge, a file of release 2026.5: the 48K tape's program and engine, byte for byte. Its gates ran on these bytes: 8 random fills
of the RAM, a whole game of 97 plies typed by hand rules against the 128K tape, to mate, and the program's stack. Plugged in, its
16 KB replace the Spectrum's ROM at 0000h-3FFFh, and the machine starts in it at power-on.

![The cartridge's title page, in its own character set](docs/shots/calcsim-chess-zx-2026.4-cart-title.png)

- **What is on it** (`src/cart.asm`). At 0000h, the boot: DI, a stack below the image, ZX0's standard decoder
  (68 bytes, BSD 3-clause, `third_party/zx0`). Then the 48K tape's program, engine and cold text as one image
  6900h-BFFFh (22,272 bytes), compressed by ZX0's optimal compressor to 14,744 bytes. At 3D00h-3FFFh, a character
  set (`tools/font.py`), where the program reads the ROM's; 688 bytes are spare. The boot unpacks the image and
  jumps to 6900h, the tape's own start, so the program runs unchanged.
- **The character set** was drawn for the cartridge: the Spectrum's set is in the ROM the cartridge replaces, and it
  is not this program's to copy. It is a bold face for a television picture: vertical strokes two pixels wide,
  horizontal ones one; capitals and digits in rows 1-6 of the cell, descenders in row 7.
- **Start-up**, measured on the project's 48K model from power-on:
  - unpacked at 0.63 s;
  - the title page at 0.74 s;
  - the engine's line on it, the program ready for a key, at 1.60 s (ENG_INIT builds its tables in 0.86 s).

  The title page is drawn before ENG_INIT on the tapes too.
- **The same engine, node for node.** The image the Z80 decoder leaves in RAM equals the build's image byte for byte
  (dumped at the jump to 6900h). The engine there, 8100h-BFFFh with the cold text in its free bytes, gives the
  build's results (2026.4: `zx48ivc.bin`) on the 36 + 1,000 test positions at 2,048 nodes: move, score, depth, node count, tree
  fingerprint and cycle count, every position.
- **Joysticks:** the Interface 2's sockets read as the keys 6-0 and 1-5, which name ranks here; the program has no
  joystick control.

## Memory map

The 48K tape:

| Address | What (this source; 2026.1 in brackets) |
|---|---|
| 4000h-4FFFh, 5000h-501Fh ... 5700h-571Fh | the shown rows 0-16 of the screen [the whole screen, 4000h-5AFFh] |
| 5020h-55FFh (the bytes 20h-FFh of each page) | the game record, 74 plies a page (rows 17-23 of the screen, never shown) [6000h-7EFFh] |
| 5620h-56FFh, 5720h-57FFh | the program's variables (rows 17-23 too) [5B00h-5FFFh] |
| 5800h-5AFFh | the attributes; rows 17-23 blue on blue |
| 5B00h-68FFh | the engine's transposition table (14 pages) [the variables, then free] |
| 6900h-7FAFh | the program, to the stack's first byte (to 7EFFh at most in 2026.2) [6000h-7EFFh with the record] |
| 7FB0h-7FFFh | the program's stack, 80 bytes (ENG_THINK moves to the engine's): 56 used at most over every gate run of 2026.5 (lowest SP 7FC8h; 2026.4: 58); 62 at most by the code, the interrupt included (SP >= 7FC2h), 18 to spare [7F00h-7FFFh] |
| 8000h-80FFh | the IM 2 vector table: 256 bytes of C3h |
| 8100h-BFFFh | the engine, its 16,128-byte file; the jump table at 8100h; the free bytes between its code and its key tables (`ZXGAP`, AE8Eh-AFFFh) hold most of the key page, loaded after the engine; B400h-B4FFh, the page of the book walker this build does not have, holds the rest of it, the title page's code and two messages, and is part of the engine's tape block |
| C000h-FFFFh | the engine's RAM; C3C3h holds the program's `JP IRQ` |

The interrupt vector: the I register may not point into 4000h-7FFFh (the ULA's refresh would disturb the picture),
so the table sits at 8000h. Its 256 bytes of C3h and the engine's first byte (8100h, a JP, C3h) make every vector
C3C3h, whatever the data bus holds; the engine keeps that spot free for the program (`ZXIM2` in
`xaver/engine/src/vars.asm`), and its free bytes between code and tables (`ZXGAP` in `core.asm`); the project's
harness stops on any engine write to either.


## Build it

**Tools:** sjasmplus 1.21.0 (BSD 3-clause; build it from its tag `v1.21.0`, https://github.com/z00m128/sjasmplus),
Python 3 and a C compiler (for ZX0's compressor).

**One command:** `sh zx/calcsim-chess-zx/build.sh`. It:
1. builds the engine for every machine (`sh xaver/build.sh`), which checks each binary against
   `xaver/engine/SIGNATURES`, and takes the 48K's, `zx48ivs.bin`, and its symbols;
2. generates `src/gen/engine.inc` (the jump table's address, the interrupt entry and the free room, from the symbols),
   `src/gen/version.inc` and `src/gen/pieces.inc` (`tools/pieces.py`);
3. assembles `src/main.asm` to `build/CHESSZX.BIN` (6900h) and the cold text in two pieces, `build/CHESSZX2.BIN`
   (at the engine's `ZXGAP`) and `build/CHESSZX3.BIN` (B400h, put into the engine's file: `build/engine48.bin`);
4. writes the tape `build/calcsim-chess-zx-2026.5.tap` (`tools/mktap.py`: the BASIC loader `10 CLEAR 26879: LOAD
   ""CODE: LOAD ""CODE: LOAD ""CODE: RANDOMIZE USR 26880`, the program, the engine, the cold block);
5. assembles the same source with `-DNET48=1` around the engine's `zx48n.bin` and its weights, lays the words into their places (`tools/lay48n.py`) and
   writes the 48K tape `build/calcsim-chess-zx-2027-rc4.tap`;
6. assembles the same source with `-DMODEL128=1` around the engine's `zx128n.bin` (`src/gen/engine128.inc`) to
   `build/CHESSZX128.BIN` (6000h) and `build/CHESSZX128C.BIN` (7B00h) and writes the 128K tape
   `build/calcsim-chess-zx128-2026.6.tap` (`10 CLEAR 24575`, three times `LOAD ""CODE`, `RANDOMIZE USR 24576`); its last three blocks
   have no headers and are loaded by the program: `zx128n.net`, the network for banks 1 and 3 (`xaver/engine/tools/netbanks.py`), and `zx128n.b7`
   for bank 7. A block's flag byte is its bank;
7. builds ZX0's compressor (`third_party/zx0/src`, the C compiler), writes `src/gen/font.inc` (`tools/font.py`), the
   image 6900h-BFFFh (`build/cart-payload.bin`) and its compressed form, and assembles `src/cart.asm` to the
   cartridge `build/calcsim-chess-zx-2026.5.rom`;
8. checks the tapes and the cartridge against `../images/SHA256SUMS` when it names them.

The build has no dates or paths in it: it reproduces a tape byte for byte. The released 48K tapes are
rebuilt from this folder's history: 2026.1 from commit 01e9226, 2026.2 from 9b36064, its revision 2 from c39312c; the
128K tape 2026.3 from 8425b39; the three images of 2026.4 from 781452c; the
128K tape 2026.5 from 646e28d; the 48K tape 2027 RC1 from ab01737. `tests/test_text.py` checks that
every line the program shows fits its place on the screen.

## Layout

| Path | What |
|---|---|
| `src/main.asm` | the top file: the memory map, the start, the interrupt, the keyboard, the text routines |
| `src/game.asm` | the board, the panel, the game record and its notation, the levels, the commands, the set-up, the title |
| `src/text.asm` | the words of the game screen |
| `src/textcold.asm` | the key page's first lines, the title page's code and two messages, in the engine's file at B400h (128K: in bank 0 at FB00h, the key page whole) |
| `src/textkeys.asm` | the key page from its fourth line on, in the engine's free bytes (`ZXGAP`) |
| `src/textwarm.asm` | the title page's text and the set-up's FEN writer: in the program on the 48K, with the cold text on the 128K |
| `src/start48n.asm`, `src/texttitle.asm`, `src/textname.asm`, `src/titletext.asm` | the start of 2027 RC4 and the title page, which run once in the engine's move stack |
| `src/textholes.asm` | 2027 RC4's short words, in the weights' unused places |
| `src/strip.asm` | the 128K's analysis strip and its tone |
| `src/cart.asm` | the Interface 2 cartridge: boot, decoder, the compressed image, the character set |
| `tools/font.py` | the cartridge's character set |
| `third_party/zx0/` | ZX0's compressor and Z80 decoder (BSD 3-clause, unchanged; its README says from where) |
| `tools/pieces.py` | the pieces' silhouettes and the generator of their bitmaps |
| `tools/mktap.py` | the tape writer |
| `tools/lay48n.py` | 2027 RC4's two blocks: the program and its words laid into the engine's files |
| `tests/test_text.py` | the text fits the screen (unittest, run by `../build.sh`) |
| `docs/shots/` | the pictures in this file, from the project's 48K emulator |
| `build.sh` | the whole build |

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The key convention is
Quirkafleeg 48K's (Anders Strange, 2026), credited on the title page; no part of Quirkafleeg is in this program.
`NOTICE` lists the parts.
