# CalcSim Chess MSX – 2026.10

A chess program for the MSX2, the MSX2+ and the MSX turbo R, written in Z80 assembly in December 2026. One program
serves every machine, on a 720 KB disk, on a ROM cartridge or as a single file to BLOAD. On a turbo R the same
engine code runs on the R800 at 7.16 MHz, chosen by the program at start, or on the Z80 at 3.58 MHz, and F10
switches between them during a game. This folder holds the source of
**2026.10** of 29 Dec 2026.

**2026.10: one disk, two strengths.** With 128 KB of mapped RAM or more, the engine is **Xaver V NNUE 32**, with a small neural network, the
one of 2026.9 (there named Xaver V NN32). With 64 KB it is **Xaver IV**, without a network, and weaker. The help page (F8) names the engine that
plays. New are levels that take the time of their name, less time in decided games, the network's values in a smaller size at the longer
levels, and an opening book without 23 wrong moves. **The levels of 1 to 5 s now take less time than before and play weaker for it; anyone who
wants the old strength takes the next level up.** On a Z80 the shortest level is called 1.7 s, the time that it takes. With 64 KB the clock is that of 2026.9. The figures, and what they do not say, stand in the
[changelog](CHANGELOG.md).

The engine is **Xaver**, the Z80/R800 engine of CalcSim Chess MSX, derived from the LEO line of CalcSim Chess C64; its
source lives in `../../xaver/`. Release 2026.9 carries **Xaver V NN32** for machines with 128 KB of mapped RAM or
more: a small neural network judges the positions in place of the hand-set evaluation, and the search needs less time.
In self-play at level 4 (10 seconds a move on average) an earlier build of this engine, without the root stop rule, scored 66.8 %
against Xaver IV on a 128 KB MSX2's Z80, +121.5 Elo [+100.8, +143.0] over 1,000 games, and 72.6 % on the turbo R's R800, +169.6
[+148.2, +192.2] over 994 games. The released build has not played Xaver IV at this level; what it played is listed below. Machines with 64 KB play Xaver IV's moves in less time (see "2026.9, Xaver V NN32" below).
Release 2026.8 carries **Xaver IV**: Xaver III.1 with three corrections in the search,
9 % fewer cycles a node on both processors, and nine sets of tables for the root's pawns and kings, chosen at the start
of each search from a sixth data file, `TABLES.BIN`, on machines with 128 KB of mapped RAM or more. In self-play at
level 4 (10 seconds a move on average) it scored 57.0 % against Xaver III.1 on a 128 KB MSX2's Z80, +49.0 Elo
[+29.5, +68.7] over 1,000 games, and 58.75 % on the turbo R's R800, +61.4 [+43.3, +79.9] over 1,000 games (95 %,
fixed samples registered before the first game; see "2026.8, Xaver IV" below). Releases 2026.6 and 2026.7 carry **Xaver III.1**: Xaver III with losing captures searched
after the quiet moves, faster attack, exchange and check tests that search the same trees, an avoid list of 29
first errors from the program's lost games, and the K+P v K bitbase inside small end-game searches. In self-play at
equal time, 10 seconds a move, it scored 52.6 % against Xaver III on a 128 KB MSX2's Z80, +18.1 Elo [+5.7, +30.5]
over 2,000 games (95 %, a fixed sample in two registered parts); on the turbo R's R800 it scored 51.0 %, +6.9
[-15.4, +29.4] over 600 games, which is inconclusive at that size (see "2026.6, Xaver III.1" below).
2026.7 leaves the engine as it is and changes how the program spends its time: a level's seconds are an average now, and
a single move may take up to about twice as long (see "The levels are averages").

Release 2026.5 carries **Xaver III**: it searched the same trees as Xaver II (move, score, depth, node count and tree
fingerprint) in every one of 1,036 test positions at 2,048 nodes, and needs a fifth to a quarter less time a node in
game positions (Z80 -23 to -24 %, R800 -20 to -22 %), so it searches deeper in the same time. In self-play
on a 128 KB MSX2 at 10 seconds a move of Z80 time it scored 58.6 % against Xaver II, +60.2 Elo [+47.7, +72.8] over
2,000 games, and 69.2 % against Xaver 1, +140.6 [+121.3, +160.8] over 1,000 games (see "2026.5, Xaver III"
below; self-play figures, on Xaver's own scale). Release 2026.4
carries **Xaver II**: Xaver 1 with a king-side pawn shield, the kings' distances to passed pawns in the end game,
pawn-ending terms and no late-move reduction for quiet moves that threaten a winning capture. Releases 2026.2 and
2026.3 carry **Xaver 1**, the same engine bytes in both: CalcSim Chess C64's "LEO IV+" search with LEO V's
null-move pruning, 11 to 15 % faster per node than 2026.1 on both processors. (The 2026.1 disk named the same engine
line "LEO IV+".) The build still assembles Xaver III byte for byte with `-DXV=3`, Xaver II with `-DXV=2` and
Xaver 1 with `-DXV=1`.

**MSX1 is not supported.** The program needs an MSX2's video chip (the V9938's 512 x 212 mode) and its memory
mapper; on an MSX1 the cartridge does nothing and BASIC starts as without it.

**2026.3's revision 5 (18 Dec 2026)**, the last release with Xaver 1, was a revision of all three media, after a
report from real machines. A piece dragged with the mouse onto rank 1 is now dropped there, so White castles by drag
as by clicks; up to revision 4 such a drag put the piece back. The status line keeps inside its box: the computer's
depth and move are shown only where they fit, and seven lines that were too long in one of the languages are shorter
(see the changelog). **The cartridge's revision 4 (17 Dec 2026)** also runs from SofaROM's "Memory mapper" device:
after a loader's start it reads its files into VRAM before it takes the memory (see the changelog). **Revision 3 (17
Dec 2026)** is a revision of all three media. The cartridge now also starts when a loader starts it, such as SofaROM
on a Carnivore2, and not only when the BIOS does. The program spaces two VRAM writes as real video chips need, and
on an MSX2+ or turbo R it clears the V9958's scroll and colour-mode registers. **Revision 2 (15 Dec 2026)** made the
cartridge start on an MSX2 without MSX-BASIC, such as one running the free C-BIOS, which has neither BASIC nor a
disk ROM. The engine is 2026.3's, and the title still reads 2026.3 (see the changelog).

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT).

## The story

**1976, the KIM-1.** Peter Jennings wrote MicroChess for the MOS KIM-1: a 6502 at 1 MHz with 1 KB of RAM. Its board
is a list of 32 piece squares, not a grid. Its move generator walks each piece's directions from a small table, and
its evaluation counts what each side can capture and lose after a short exchange. It played in that memory without
castling outside its opening book and without en passant or promotion.

**1977-1979, the 8080.** MicroChess was carried to the Intel 8080; on the PolyMorphic Poly-88 that line was restored
by the project as MicroChess for the Poly-88, and completed in 2026 as CalcSim Chess Poly-88: the same algorithm
with full FIDE rules, alpha-beta search, iterative deepening, quiescence, killer moves, futility pruning, an opening
book and a time control (`../../poly88/calcsim-chess-poly88/`).

**2026, the C64.** CalcSim Chess C64 rewrote that engine in native 6510 code for a stock Commodore 64 and grew a modern
search one feature at a time. Every feature had to win a self-play test (a sequential probability ratio test over
game pairs) before it was kept, and the results were dated and measured: repetition draws +28.2 Elo, quiescence
pruning +37.3, late-move reductions +45.0, Texel-tuned piece-square tables +14.4, static exchange evaluation +35.6
(9-11 December 2026). Its releases are named LEO I to LEO V.

**2026, the MSX.** The MSX engine began on 10 December 2026 as a native Z80 port of CalcSim Chess Poly-88. On the
first day it searched the 8080's trees exactly, on the Z80 and on the R800: the same move, score and node count on
all 36 test positions. From then on CalcSim Chess C64's features were carried over one at a time, and the rule was
stricter than a self-play test: a feature was kept only when the Z80 engine searched the *same trees* as the 6510
engine with the same feature set, move, score and node count equal on every test position. Each gain measured on the
C64 therefore holds on the MSX by construction. The rule also caught defects on both sides: a transposition-table
bound in the 6510 code that had been stored wrongly since LEO I, a castling score term in the Z80 code. Release
2026.1 carried LEO IV with two of LEO V's features, static exchange evaluation and the stronger mop-up: CalcSim
Chess C64's "LEO IV+" stage.

**2026.2, Xaver 1.** From here the Z80 engine went its own way: node identity with the 6510 was no longer the rule
for speed work, only for the search itself. LEO V's null-move pruning ("null2") came over node for node; then a
series of Z80- and R800-specific changes, each measured on both processors and kept only when it searched the same
trees: MAKE keeping the move in IX and IY instead of memory, SEE's attack test inline, a quiet-move generator of its
own (GENQ), the build-once tables moved out of the program area. On the 36 test positions at depth 4 the Z80 now
needs 11.5 % fewer T-states per node and the R800 14.8 % fewer cycles. In self-play at equal time Xaver 1 searched
0.35 plies deeper than 2026.1 (20 games, an even score). The same release fixed a draw claimed too early: the
threefold test compared 16-bit position keys, which collide, and now compares the search's 32-bit keys (the fault
showed in a match game against Colossus 4).

**2026.3, the long game.** On 13 December a game between two bots on Lichess, both of them programs, reached its
310th half-move (ply). 2026.1 and 2026.2 kept the game's move list and its readable text side by side in one block
of memory sized for 300 plies, and nothing stopped a game at the end of it: the text of ply 300 onwards overwrote
the start of the record, the record ran into the program's copy of the board, and the move typed as f6d7 read back
as f6a1. 2026.3 keeps 400 plies, exactly as many as the engine keeps in its own record (the program now takes the
number from the engine's symbols, so the two cannot disagree), and ends the game drawn at the 400th ply with the
reason on the screen: "Draw: 200 moves". Mate, stalemate and the rules' draws still come first, and no move is
accepted past the end. To make room, the readable text of every ply moved from main memory into the video chip's
memory, eight bytes a ply; the record the engine replays stays in main memory. The new long-game test
found a second defect on the way: a PGN line could run to 82 characters when the write buffer filled exactly on
the space before a move. The engine did not change.

**2026.4, Xaver II.** Xaver 1 was the starting point of four lines of work, each run as a series of self-play
matches against Xaver 1's search on a 128 KB MSX2 model in the project's cycle-counting harness, with every match
registered before its first game and every game replayed by python-chess as a referee: evaluation terms, a refit of
the evaluation's weights, search changes, and a small evaluation network. Five options survived. The king-side pawn
shield, the kings' distances to each passed pawn's stop square and two pawn-ending terms together gained +50.5 Elo
[+26.2, +75.3] at 2,048 nodes a move (478 games) and +27.6 [+10.5, +44.8] at 10 seconds a move of Z80 time (1,110
games), after a cache of the passed-pawn term had taken most of its cost back. Leaving a quiet move unreduced when
it threatens a winning capture gained +29.0 [+11.3, +46.8] at 2,048 nodes (1,106 games) and +27.6 [+10.4, +44.9] at
10 seconds (1,200 games). Together, as Xaver II, they gained +64.5 [+36.3, +93.6] at 2,048 nodes on opening lines no
earlier test had played (452 games), +30.0 [+16.9, +43.1] at 10 seconds a move of Z80 time (2,000 games) and +37.5
[+9.0, +66.5] at 10 seconds of R800 time on the turbo R (400 games). At equal time the whole gained about as much as
each part alone, not the sum of the parts. Every interval is 95 %, and all of these are self-play figures, on Xaver
1's scale. What did not survive is recorded too: pawn-structure terms with a pawn hash cost 7 % more Z80 time a node
and were stopped without a verdict at +13.2 [-7.3, +33.8] (2,048 nodes, 948 games), about what that cost takes back
at equal time; two refits of the evaluation's weights, labelled by a stronger engine, lowered the error on held-out
positions but not the result in play (-17.1 [-34.2, -0.1] at 2,048 nodes, 1,382 games); a residual network of eight
hidden units, written without a single multiplication, did not pass its offline gate and would have cost 21 % more
Z80 time a node; late-move pruning, in unregistered trial games, cut the best quiet replies in trees only four plies
deep. Xaver II costs about 5 % more time a node than Xaver 1 on both processors; the equal-time figures include it.

**2026.5, Xaver III.** Xaver II's equal-time gain over Xaver 1 was smaller than its gain at a fixed number of nodes,
because each node cost more. The next cycle therefore started with five lines of work at once: speed, code room,
search changes, the opening book and the turbo R's settings, every one measured against Xaver II. Two of them were
adopted. The speed work rewrote the hottest paths without changing a node of the search on any test position: the
passed-pawn term, recomputed in end games on almost every move, is now kept across captures that leave the pawns
alone and recomputed from the pawns' own slots; the capture generator and the exchange evaluation walk their piece
lists unrolled; the attack tests read the board's off-board marker and skip the piece kinds the attacker no longer
has; the kings' table values sit in the evaluation's value pages; and in check a move that cannot end the check is no
longer made at all. Fourteen such options, each checked against Xaver II's tree fingerprint on 1,036 positions on
both processors, take 24.3 % off the Z80's time a node on positions from games and 21.8 % off the R800's. The layout
work moved 800 bytes of rarely run code out of the 12 KB below 3000h into RAM that every machine has, without any
mapper segment, so the engine still plays on machines that give it none and the next changes have room. In 10-second
games on the MSX2 Xaver III searched 2,350 nodes a move against Xaver II's 1,825 and reached 4.02 plies against 3.71,
and scored +60.2 [+47.7, +72.8] (2,000 games); on the turbo R's R800 it searched 6.09 plies against 5.83 (all 600
games) and scored +64.0 [+40.6, +88.1] (598 games). What was not adopted is recorded too: a fork term in the quiescence, a penalty for
early queen moves and null-move pruning one ply lower played within a few Elo of zero at a fixed number of nodes;
larger tables, other null-move reductions, late-move pruning and a table probe in the quiescence showed no gain at
the turbo R's node budget (16,384 nodes, 256 KB); and two new opening books, one of them leaving positions about 30
centipawns better than the 2026.1 book's after eight moves (median, by a stronger engine's evaluation), did not score
better than the 2026.1 book in self-play (-3.6 [-12.3, +5.0] and -12.5 [-22.3, -2.8], 2,000 games each).

**2026.6, Xaver III.1.** Xaver III left 914 bytes of the engine's code room free, and the next cycle worked on three
lines at once: speed and search, the program's errors on Lichess, and the end game and the clock. Four changes were
adopted, each after its own test against Xaver III. A capture that loses material by the static exchange evaluation is
now searched after the quiet moves (at 10 seconds a move +19.6 [+5.9, +33.5] at its sequential test's stop, 1,470
games; +17.6 [+5.6, +29.5] over the whole run of 2,000 games). Three faster tests pay for most of that change's cost:
the attack test looks the other king up in one table read, the exchange evaluation finds the next attacker from the
target square outward, and the check test judges a pawn's double step itself. They search exactly the same trees, on
1,036 positions and both processors. The root's avoid list takes out of the root moves, in exactly 29 positions, the
move that was the first error of two or more of the bot's lost games; one of them is the opening book's 2.Nf3 after
1.e4 d5. It was adopted as a non-regression, not as a gain. Its two tests at 10 seconds a move gave -2.0 [-5.6, +1.7]
(1,400 games, no verdict at the cap) and, stopped with no regression found, +0.6 [-2.2, +3.4] at the stop (1,726
games; -0.3 [-2.5, +1.9] over all its 2,384); all 3,784 games of both together gave -0.9 [-2.9, +1.0]. And below a
small end-game root the K+P v K bitbase now scores every K+P v K node of the search (+4.3 [+1.8, +6.9] from end-game
starts, 3,998 games, one pair void). In 10-second games on the MSX2 Xaver III.1 spent 0.6 % more Z80 time a node than
Xaver III, searched 2,333 nodes a move against 2,349, and scored +18.1 [+5.7, +30.5] (2,000 games). On the turbo R's
R800 it spent 1.2 % more time a node, reached the same mean depth of 6.06 plies and scored +6.9 [-15.4, +29.4] (600
games): inconclusive at that size. What was not adopted is recorded too: a check extension only for checks that
survive the exchange (-4.1 [-15.0, +6.7] at its sequential test's stop, 1,510 games; +2.6 [-6.9, +12.1] over the whole
run of 2,000 games, no gain shown); three search extensions for errors just beyond the horizon, which avoided at most
one more of 168 such positions from lost games than Xaver III did, while more depth avoided many more; four end-game
terms; a longer think in the end game and after a changed best move under the average-time manager (-36.7 from normal
openings); and a pawn hash for the passed-pawn term, whose fastest form did not fit beside the rest. 225 bytes of code
room stay free.

**2026.7, the average levels.** Up to 2026.6 every move of a level had the same limit, and the time an easy move saved was
lost. 2026.7 keeps an account of it, the rule of CalcSim Chess C64's average manager, and lends it to the moves that need
it. In self-play at 10 seconds a move on the MSX2's Z80 the average levels scored +52.6 [+27.6, +78.3] against the same
engine with a fixed limit, at the stop of a sequential test after 266 game pairs; a figure at an early stop tends to be
too high. The average side used 0.3 % more time a move in all, its longest move took 20.5 s. The turbo R and the other
levels were not matched. The engine did not change.

**2026.8, Xaver IV.** Xaver IV was first built for the ZX Spectrum 128K and is the same source with the MSX's options.
Three corrections in the search: the fifty-move rule counts inside it, king and two knights against king and the smaller
endings without mating material are draws there, and the move list is guarded where it can overflow. A run of exact
shortcuts takes 9.0 % off the Z80's cycles a node on 1,000 positions from games (13,529 against 14,863) and 8.6 % off the
R800's (4,866 against 5,326). The table sets (`FRTB`) give the pawns and kings piece-square tables of their own for nine
groups of positions, sorted by the wings the two kings stand on; they are filled once at the start of each search, so a
node costs what it did before. On a 128 KB MSX2 the mapper has four free segments, and the sets need one: the
transposition table gives up half of its two (form B, `FSEGB`). Its match was registered against keeping the whole
table without the sets (form A), to be played only if form B failed; it did not fail. Both matches were played engine
against engine at level 4, both sides with the program's average rule, without the book, 500 game pairs each, fixed in
advance: on the 128 KB MSX2's Z80 57.0 %, +49.0 [+29.5, +68.7] (pentanomial counts 54, 71, 168, 95, 112), and on the
turbo R's R800 with 256 KB 58.75 %, +61.4 [+43.3, +79.9] (36, 69, 182, 110, 103), against 2026.7's engine, with no void
pair and the sets in use at every searched move. Xaver IV's mean time a move was 0.53 % and 0.66 % below Xaver III.1's.
64 KB machines, the turbo R's Z80 and the other levels were not matched. A search asked for in a finished game now ends at
once (calcsim #4621), which no program of this folder ever asks for. Still open is calcsim #4715: with a mapper the
transposition table's check bytes are not cleared at the start, which on the T100's build of the same engine changed the
time of one move in one measured game; on the MSX it is not measured, and 2026.8 does not have the T100's cure (`FTTE`).

**2026.9, Xaver V NN32.** Four things are new.
- *The network.* 32 sums for each side, kept up to date by the moves, stand for the position; one pass over them gives its
  value. It is the network of CalcSim Chess ZX Spectrum 128K 2026.6, the same file (`../../xaver/engine/data/zx128-net32.zn`), and stands in
  three mapper segments with its routine (`xaver/engine/src/xnet.asm`). The search asks for it only where the parent's value
  leaves the answer open. A king alone against mating material is still judged by rule.
  It was trained on positions labelled by **Stockfish 19** and **Rebel 17**, both run as separate programs. The network learned from
  7,360,645 positions; 184,472 more only checked the training. They come from games of the project's engines against themselves and
  each other and from games in which another program played, most of them of the project's ranking. At least 473,361 of the
  positions it learned from (6.4 per cent) were taken from games in which another program played: at least 315,627 of these from
  games of Quirkafleeg, and at least 112,174 from games between two other programs, some of them with Quirkafleeg. A further 593,653
  (8.1 per cent) lie one or two random moves beside a game position; from which game was not recorded. (Corrected on 29 December
  2026: before, this text did not name the ranking games, the games between two other programs or the positions beside games.) No
  code and no network of another program was read or is in this one.
- *The speed steps.* The search walks 2026.8's trees, move for move and node for node, in fewer cycles. Machines with
  64 KB get these alone, with Xaver IV's evaluation.
- *A zero-window search of the root's moves*: after the first move the others are first searched only for being better, and only one that is
  gets a second, full search. It passed its registered self-play test on the turbo R, at 10 s a move.
- *The root stop rule* (`FRSTP`, nine bytes). The clock often ends a search while it looks at such a move for the second time. The first look has then already shown the move to be better than the best one so far; the released build plays it, the earlier build threw it away.

A node with the network costs 14,807 cycles on the Z80 and 5,403 on the R800 (149 positions, 3,000 nodes each), more than without
it (12,039 and 4,371).

*Which build played which match.* The matches at 10 s against 2026.8 were played on 25 and 26 Dec 2026 by an earlier build of this engine,
without the root stop rule (`msxn.bin`, sha256 `fcaa0359…`; it was never released). The released build has the rule (`msxr.bin`, `3187f7d4…`, `NETENG.BIN`
on the disk). The network files are the same bytes in both. All matches: engine against engine, no book, 500 lines of 12 half-moves with
both colours, fixed in length and registered before the first game, except the turbo R's match at 1 s: its registration was written when one of its 500 lines had been played and no score had been read.

| Build | Opponent | Machine, average time a move | Games | Score | Elo, 95 % |
|---|---|---|---|---|---|
| **earlier build** | 2026.8 | MSX2 with 128 KB, Z80, 10 s | 1,000 (+609 =118 -273) | 66.8 % | +121.5 [+100.8, +143.0] |
| **earlier build** | 2026.8 | turbo R, R800, 256 KB, 10 s | 994 (+664 =116 -214) | 72.6 % | +169.6 [+148.2, +192.2] |
| **released build** | 2026.8 | MSX2 with 128 KB, Z80, 1 s | 1,000 (+546 =94 -360) | 59.3 % | +65.4 [+44.9, +86.4] |
| **released build** | 2026.8 | MSX2 with 128 KB, Z80, 2 s | 996 (+578 =105 -313) | 63.3 % | +94.7 [+73.7, +116.4] |
| **released build** | 2026.8 | turbo R, R800, 256 KB, 1 s | 990 (+627 =104 -259) | 68.6 % | +135.6 [+114.1, +158.2] |
| **released build** | 2026.8 | turbo R, R800, 256 KB, 2 s | 998 (+646 =107 -245) | 70.1 % | +147.9 [+127.0, +170.0] |
| **released build** | the earlier build | MSX2 with 128 KB, Z80, 10 s | 1,000 (+421 =198 -381) | 52.0 % | +13.9 [-3.7, +31.5] |

*Why there was a second build.* The root's zero-window search had been tested at 10 s a move only. A C model of the engine, which walks the same
trees as the machine code, showed on 27 Dec 2026 that on the MSX2 at 1, 2, 5 and 10 s a move and on the turbo R at 1 s the earlier build lost to the same engine without that search. The first two columns
are Elo against the engine without the zero-window search at the root, in the model, on the program's own clock, with 95 % intervals (4,000 or 8,000 line pairs):

| Machine, average time a move | the earlier build | the released build | the released build against the earlier one |
|---|---|---|---|
| MSX2, 1 s | -45.5 [-50.4, -40.6] | +17.6 [+12.8, +22.5] | +53.6 [+46.7, +60.5] |
| MSX2, 2 s | -36.2 [-40.9, -31.5] | +13.1 [+8.4, +17.8] | +50.3 [+43.6, +57.1] |
| MSX2, 5 s | -12.8 [-19.4, -6.3] | +14.0 [+7.4, +20.6] | +21.8 [+15.4, +28.3] |
| MSX2, 10 s | -9.0 [-15.5, -2.4] | +6.9 [+0.4, +13.5] | +25.5 [+20.9, +30.0] |
| turbo R, 1 s | -15.9 [-20.6, -11.3] | +15.2 [+8.6, +21.8] | +21.4 [+14.9, +27.9] |
| turbo R, 2 s | not played | +10.5 [+3.8, +17.1] | +23.2 [+16.8, +29.7] |
| turbo R, 5 s | not played | +9.8 [+3.2, +16.4] | +21.2 [+15.2, +27.3] |
| turbo R, 10 s | not played | +10.8 [+4.3, +17.2] | +14.4 [+10.3, +18.4] |

Two series, the released build at 10 s against the engine without that search, had first been stopped early and were not read; the figures here are from new series, played whole with new start positions.

On the turbo R the earlier build played two matches at 10 s. The first scored 73.3 % over 990 games and counts as not shown: its rule wanted both
sides' mean time a move within 1.0 % of each other, and the new engine had used 1.62 % less. The second, on new opening lines, was
registered with a rule that forbids only more time; it alone decides. It passed: 72.6 % over 994 games, +169.6 Elo [+148.2,
+192.2], with -1.52 % time a move. 3 line pairs with a game of 400 half-moves were left out. In the released build's matches against 2026.8, line pairs with a game of 400 half-moves were left out as well: 2 on the MSX2 at 2 s, 5 on the turbo R at 1 s and 1 on the turbo R at 2 s. The turbo R's match at 2 s was broken off once by a time limit of the computer that played it, before any game had been read, and was played again from the beginning on the same lines. Not matched: the released build against 2026.8 at 5 s and more a move,
64 KB machines, the turbo R's Z80, and other opponents.

*Known weaknesses.* The network was trained on few positions in which one side is far ahead while most men stand on their first squares, and
values such men too low there: with White to move in `rnbqkbnr/P1ppppp1/8/7p/8/8/1PPPPPPP/RNBQKBNR` the engine does not take the knight on
b8, up to 40,000 nodes; 2026.8 does. King, bishop and knight against a king was mated in 1 of 40 positions; queen, rook, and
two bishops in 40 of 40 each. With three or more queens, or a whole army against king and pawns, the evaluation can be off by one to
three pawns.

The source files carry that history where it happened: each file and each routine says what it does, which
registers it takes and changes, what it costs on the Z80 and the R800 where that was measured, where it came from,
and which dated measurement decided its form.

## Why it fits the machine

- **Pages instead of strides.** The board, the piece slot of each square and each piece's value table sit on
  256-byte-aligned pages. A square's piece is at `(H, L)` and its slot at `(H + 1, L)`, so one `INC H` crosses from
  one to the other; on the 6510 the same step reloads an index register.
- **Tables in the mapper.** An MSX2 has memory-mapped RAM in 16 KB segments. The engine keeps its 32 KB map
  (0100h-7FFFh) exactly as it was tested; the transposition table (up to 32,768 entries), the K+P v K bitbase and
  the opening book live in further segments, paged into 8000h-BFFFh only inside the engine's own calls. The network's
  rows come into page 1 for its routine, with interrupts off for less than a frame at a time.
- **One code for two processors.** The R800 executes the Z80 instruction set with shorter timings, so nothing in
  the engine tests the processor. On the depth-4 gate set (36 positions, 88,541 nodes) Xaver 1 costs 14,765
  T-states per node on the MSX's Z80 (with its M1 wait state) and 5,185 cycles per node on the R800 (with the
  turbo R's DRAM waits): 5.7 times the speed.
- **SCREEN 7 and the VDP's commands.** The V9938's 512 x 212 mode gives crisp letters and pieces. Every drawing is
  a VDP command (HMMV, LMMV, LMMM, HMMC), so the CPU sends a rectangle's 15 register bytes, not its pixels, and the
  whole interface costs the search under 1 % of its time (measured on the Philips NMS 8245).
- **The machine's own ROMs.** Kanji come from the machine's Kanji ROM at run time; without one, Japanese is shown
  in the program's own half-width katakana. The disk starts from Disk BASIC's `AUTOEXEC.BAS`. No ROM data and no
  MSX-DOS files are on the disk, and the cartridge holds only this program's own code and data.
- **Three editions, one program.** The program reads its seven data files at start through four BDOS calls (eight since
  2026.8, with `TABLES.BIN`; twelve since 2026.9, with `NETENG.BIN`, `NETA.BIN`, `NETB.BIN` and `NETR.BIN`). The
  cartridge and the one-file edition keep those loaders unchanged and put a small file shim in front of BDOS
  (`program/src/fshim.asm`): it serves the program's own files from the cartridge's banks or from inside
  CHESS.BIN and hands every other call (saved games, PGN) to Disk BASIC.

## Run it

**Needs:** an MSX2, MSX2+ or MSX turbo R. With 128 KB of mapped RAM or more (every turbo R, most MSX2) the engine
is Xaver V NN32, with its network, a transposition table and the opening book; the K+P v K bitbase joins them where seven segments of 16 KB
are free (22 on the FS-A1GT; not on a 128 KB MSX2 with 4 nor on the FS-A1ST with 6, as measured in emulation). **The network needs 128 KB:** with
64 KB (the Panasonic FS-A1WSX, for one) the program plays Xaver IV, without any of them. MSX1 is not supported.

- **In the museum:** the program is in the library of the public MSX exhibit (2026.3 with the museum's next
  release);
  <https://exhibit.nullo.de/exhibit/msx-rust?software=msx.software.calcsim-chess-msx-2026> opens the exhibit with it
  loaded (Philips NMS 8245, Toshiba HX-34, Panasonic FS-A1WSX, FS-A1ST, FS-A1GT); press Start.
- **The disk** (`../images/calcsim-chess-msx-2026.10.dsk`, 720 KB): write it to a double-sided disk (or insert the
  image), put it in drive A and switch on. Disk BASIC runs `AUTOEXEC.BAS`, which starts the program. The boot
  sector is deliberately not bootable, so that a turbo R starts its MSX-DOS 2 kernel rather than its DOS 1
  compatibility mode.
- **The ROM cartridge** (`../images/calcsim-chess-msx-2026.10.rom`, 256 KB; 128 KB up to 2026.8): a MegaROM on the **ASCII 8 KB mapper
  (ASCII8)**. Choose that mapper by hand on a flash cartridge or in an emulator; a guess may pick another one.
  - **Starting it:** put it in a cartridge slot and switch on. The program starts at BASIC's first "Ok", so it needs
    no disk drive. On a BIOS without BASIC (C-BIOS) it starts during the BIOS's slot scan. A disk that starts
    something of its own (MSX-DOS, an `AUTOEXEC.BAS`) keeps its turn.
  - **From a loader:** SofaROM 3.2 starts it with every device measured: "Carnivore 2 - RAM" (`/D14`, the one
    SofaROM picks when a Carnivore2 is present), "turboR mapper" (`/D1`) and "Memory mapper" (`/D0`), on the
    FS-A1ST, FS-A1GT and FS-A1WSX in openMSX. After a loader's start the cartridge reads all its files at once and
    then takes over the memory, so the loader cannot be returned to, and saving answers "No disk drive". The network's files
    are not read then: the program plays Xaver IV with its book, and the help page says "Network: off, not loaded".
  - **Disk use:** with a drive, saving games and the PGN export work as on the disk; without one they answer
    "No disk drive".
- **The one-file edition** (`../images/calcsim-chess-msx-2026.10/CHESS.BIN`, 133 KB): copy it to any disk (or
  hard disk or SD card under Disk BASIC) **as `CHESS.BIN`**, the name the program reads itself by, and type
  `BLOAD"CHESS.BIN",R` at BASIC's prompt. BLOAD loads the program; the program then reads its engine and data from
  the rest of the same file. It needs Disk BASIC's usual memory (HIMEM at DE67h or above, one or two drives).
- **What it shows:** the title, then the board. On a turbo R the panel reads "R800 7.16 MHz" without a key pressed.
  Keys 1, 2 and 3 on the title choose English, German or Japanese.
  The Japanese texts are machine-drafted and have not been checked by a native speaker.
  Those on the levels' average times, on the screen and below, were reviewed by a second AI model, 26 Dec 2026.
  - Moves: cursor keys and SPACE, the mouse in port 1, or a joystick in port 2. With the mouse, click the piece
    and then its target, or drag it there; castling is the king's move to g1 or c1 (g8 or c8), the marked square.
    A second click on the picked-up piece puts it back.
  - Keys: F1 the computer plays this side, F5 the level (1 to 60 s a move on average; below), `?` a hint, `-` and `+` take back and
    replay, F8 help, ESC the menu bar.
  - **The levels are averages.** At level 4 the program takes about 10 seconds a move on average, and a single move may
    take up to about 20 seconds. It moves early when the move is clear, saves that time, and spends it where the choice
    keeps changing. The Level menu shows both figures ("Level 4: 10 s average, up to about 20 s"), the panel the average
    ("Lv 4  10 s avg.").

    | Level | Average time a move | A single move, at most about |
    |---|---|---|
    | 1 | 1 s | 2 s |
    | 2 | 2 s | 4 s |
    | 3 | 5 s | 10 s |
    | 4 | 10 s | 20 s |
    | 5 | 30 s | 60 s |
    | 6 | 60 s | 120 s |

    The engine looks at the clock at intervals, so a move can end up to about one second later than that on the Z80.
    Over a game the mean stays below 17/16 of the level's time, and is often shorter, because book moves and only moves
    cost almost nothing. A new game,
    a loaded game, a move taken back or replayed, and another level start the account afresh. A hint takes half the
    level's time at most. The rule is in `program/src/avg.asm`; `AVGLV=0 sh build.sh` builds 2026.6 revision 2, whose
    levels are limits, byte for byte.

    The same section in Japanese:

    レベルの秒数は平均です。レベル4では、コンピュータは1手に平均で約10秒考えます。1手だけを見ると、最長で約20秒かかることがあります。
    指す手がはっきりしているときは早めに指し、余った時間を取っておきます。最有力の手が次々に変わる局面で、その時間を使います。
    「レベル」メニューには平均と最長の両方が、盤の横のパネルには平均が表示されます。

    | レベル | 1手の平均時間 | 1手の最長時間(約) |
    |---|---|---|
    | 1 | 1秒 | 2秒 |
    | 2 | 2秒 | 4秒 |
    | 3 | 5秒 | 10秒 |
    | 4 | 10秒 | 20秒 |
    | 5 | 30秒 | 60秒 |
    | 6 | 60秒 | 120秒 |

    コンピュータは一定の間隔で時計を確認するため、Z80では最長時間をさらに最大約1秒超えることがあります。
    ヒントにかかる時間は、長くてもレベルの秒数の半分です。
    新しい対局を始めたとき、対局を読み込んだとき、指し手を戻したり進めたりしたとき、レベルを変えたときは、取っておいた時間がゼロに戻ります。
  - A game ends at 200 moves (400 plies) at the latest, drawn. Taking a move back walks the whole game again
    from its start: near the limit one step takes about a minute on the Z80 and about ten seconds on the R800. `+`
    plays one move on from the position on the board and takes a fraction of a second.
  - Each side's clock counts up to 1,092 minutes, about 18 hours, and then starts again at 0:00. (Read in the source, a
    16-bit count of seconds; no game was run that long.)
  - F8's help page names the engine that plays, Xaver V NN32 or Xaver IV, and says in its last line at the right whether the network is
    in use ("Network: in use"), or why not ("Network: off, too little RAM" with 64 KB; "Network: off, not loaded"). When only the
    network's files are missing or damaged, Xaver IV plays with its table sets ("Tables: in use"). A saved game's PGN names the engine too.
  - Saved games (GAME.SAV) keep their format: 2026.3 to 2026.10 load those of 2026.1 and 2026.2, and the older
    releases load a game of up to 300 plies from them and refuse a longer one with "Bad save file".
  - On a turbo R, F10 switches between the R800 and the Z80.

| Medium | Starts with | Title after power-on (machine seconds) |
|---|---|---|
| disk | Disk BASIC's AUTOEXEC.BAS | NMS 8245 21 s, FS-A1ST 20 s, FS-A1GT 21 s |
| cartridge | BASIC's first "Ok" | NMS 8245 15 s, FS-A1ST 13 s, FS-A1GT 16 s |
| cartridge (r2) on C-BIOS 0.29a | the BIOS's slot scan | NMS 8245 9 s, HX-34 8 s |
| CHESS.BIN | `BLOAD"CHESS.BIN",R` | NMS 8245 15 s after RETURN, FS-A1ST 14 s |

Measured on the exhibit's machine cores (2026.2 on 12 Dec 2026, 2026.3 on 13 Dec, the same seconds), 50 frames a
second on the NMS 8245, 60 on the turbo R. Revision 3 starts on the same frames as revision 2 (17 Dec 2026).

## Against Colossus 4

Results against Colossus Chess 4 (CDS 1986, the MSX edition), run as a black box on a Toshiba HX-10 (MSX1, Z80
3.58 MHz) by the project's match harness: ten opening lines from a balanced set, each with both colours, books off
on both sides, Colossus in its average mode "15 s" (which it ran at 25-27 s a move). **These games were played by
the released 2026.2 program (Xaver 1, 12 Dec 2026)**; 2026.3 carries the same engine, byte for byte, so the rows
stand for it.

| Row | CalcSim Chess MSX | Games | Score | Elo, 95 % | Mean time a move, CalcSim / Colossus |
|---|---|---|---|---|---|
| Z80 | Philips NMS 8245, 15 s a move | 20 | 12.0 (+11 =2 -7) | +70 [-73, +244] | 15.6 s / 25.4 s |
| Z80, time-matched | Philips NMS 8245, 25 s a move | 20 | 15.5 (+15 =1 -4) | +215 [+69, +516] | 25.1 s / 26.9 s |
| R800 | Panasonic FS-A1ST, R800, 15 s a move | 20 | 19.0 (+18 =2 -0) | +512 [+353, +inf] | 14.5 s / 27.6 s |

The intervals are trinomial over the 20 games; the pentanomial ones over the ten pairs agree within a few points.
At the nominal setting Colossus thinks longer and the result is not yet separated from an even score; with equal
time on the Z80, at the machine's own clock, the program is clearly ahead. The R800 searches 1.7 plies deeper in
the same time (5.73 against 4.03, mean over all moves) and lost no game. The 2026.1 engine (LEO IV+) scored 8.5,
15.0 and 20.0 in the same three rows; 20 games do not separate the two releases in any of them.

The R800's speed comes from the emulator's model of the turbo R's DRAM timing. Before any R800 game was counted,
that model was checked against the published R800 timing (Grauw's Z80/R800 instruction table, column "R800 +
wait", which draws on openMSX's measurements of the real machine): every instruction case tested matched,
including MULUB, MULUW and the page-break wait. DRAM refresh, which that table leaves out, is modelled from the real
machine's measured cost. The row is a measurement in the emulator; real-hardware games are welcome.

## Build it

**Tools:**
- sjasmplus 1.21.0, a free Z80 cross-assembler (BSD 3-clause), not included here; build it from its tag `v1.21.0`
  at <https://github.com/z00m128/sjasmplus>.
- Python 3 with Pillow (for the piece shapes).

**One command:** `sh msx/calcsim-chess-msx/build.sh`. It:
1. builds the engine with `sh xaver/build.sh` (the engine lives in `../../xaver/engine` since 19 Dec 2026, shared
   with CalcSim Chess ZX Spectrum): `msxr.bin` (`NETENG.BIN` on the disk) with its network and routine (`NETA.BIN`, `NETB.BIN`, 16,384 bytes each,
   and `NETR.BIN`), Xaver V NN32; `msxivs.bin` (`CHESSENG.BIN`) and `msxivs.img` (`TABLES.BIN`, 8,960
   bytes, the table sets with the routine that fills them; engine and file only as a pair), Xaver IV with the speed steps, the option set
   `XV 5` with `FRTB`; `XNET=0` takes 2026.8's engine and program instead; `XAVERIV=0` takes `core.bin` instead, 16,128 bytes for 0100h-3FFFh, Xaver
   III.1, the option set `XV 4` with the cure `FTTOB` (2026.6 revision 2 to 2026.7 revision 2). It also builds III.1 without the cure, byte
   for byte the engine of 2026.6, Xaver III with `-DXV=3`, the engine of 2026.5, Xaver II with `-DXV=2`, the engine
   of 2026.4, Xaver 1 with `-DXV=1`, the engine of 2026.2 and 2026.3, and the Spectrum's builds, each checked
   against `xaver/engine/SIGNATURES` (sha256);
2. computes the K+P v K bitbase by retrograde analysis (`xaver/engine/tools/kpkgen.py`, under a minute), which
   asserts the textbook positions and prints the won counts (124,960 and 97,604, equal to the published ones);
3. generates the program's font, pieces, layout and language tables (`program/tools/`) and assembles
   `program/src/main.asm` three times: the disk edition, the cartridge edition (`-DCART`, with the cartridge's own
   code in `program/src/cart.asm`) and the one-file edition (`-DBINARC`);
4. writes the three media into `build/`: the 720 KB disk image `calcsim-chess-msx-2026.10.dsk` (its file times
   fixed by `SOURCE_DATE_EPOCH`: 1798416000, 28 December 2026, 00:00 UTC, the script's
   default), the cartridge `calcsim-chess-msx-2026.10.rom` (`program/tools/mkrom.py`) and
   `calcsim-chess-msx-2026.10/CHESS.BIN` (`program/tools/mkbin.py`). The cartridge's
   bank layout and CHESS.BIN's member offsets are fixed by the assembly as symbols; the two tools place the files
   from them and refuse any length the program would not read;
5. checks each image against `../images/SHA256SUMS`.

The build has no dates or paths in it, so it is byte-reproducible: it gives the images of 2026.10,
sha256 `853cdd83aa1a6f59aab1d43f14bf533b9723d1098932a95353830c860c3f945c` (disk),
`96638b2cf91bc88ef24d9e393091cdbb92a9ff304623899693b70ec0acbac462` (cartridge) and
`c66b4a14e15789ef6beea640c56cf287c5104b28f8cc22a5b93be4299c05f637` (CHESS.BIN). Before it writes the language tables
it measures every status line on the program's font and stops on one wider than the status box, and it stops when
the help page's heading leaves less than a space before the name line or a help line runs past the page. The images
of 2026.9, 2026.8, 2026.7 and its revision 2, 2026.6 revision 2, 2026.6 and 2026.5 (rebuilt from the commits that made them, the git log of this folder), 2026.4 (the tag `msx-calcsim-chess-2026.4` rebuilds them) and its revision 2 (rebuilt from the commit that made
it, the git log of this folder), 2026.1, 2026.2 and 2026.3, its revisions 3 and 5 (disk, cartridge and CHESS.BIN), the cartridge's revision 4
(`calcsim-chess-msx-2026.3-r4.rom`), 2026.3's first cartridge (`calcsim-chess-msx-2026.3.rom`, which needs MSX-BASIC) and its revision 2
(`calcsim-chess-msx-2026.3-r2.rom`, which a loader cannot start) stay in `../images/` beside them. Their source is
this folder's history at those releases (2026.3 and r2: build with `SOURCE_DATE_EPOCH=1797120000`; 2026.2 with
`1797033600`).

The source's comments carry each design step's measurement where the code is: what was tried, its cost or gain in
time a node or in Elo with the number of games, and whether it was adopted.

## Layout

| Path | What |
|---|---|
| `../../xaver/engine/` | the Xaver engine (shared with CalcSim Chess ZX Spectrum since 19 Dec 2026; before, `engine/` here): `src/core.asm` (top file, feature flags, the machine option `MACH`, memory map), search, evaluation, the API; `SIGNATURES`; `tools/kpkgen.py`, the bitbase generator; `data/book.bin`, the opening book (`../../xaver/README.md`) |
| `program/src/` | the program around the engine: `main.asm` (top file), screen, text, input, menus, game, disk; `fshim.asm` (the file shim of the cartridge and CHESS.BIN) and `cart.asm` (the cartridge's bank 0) |
| `program/tools/` | the generators of the program's font, kana, pieces, layout, language tables, and the writers of the disk (`mkdsk.py`), the cartridge (`mkrom.py`) and CHESS.BIN (`mkbin.py`) |
| `tests/` | `test_status_lines.py` (unittest, run by `../build.sh`): every status line fits its box; `openmsx/blackbox.py`: the mouse (castling by clicks and drags, both colours, the board turned or not) and the status box's edge, played on an emulated FS-A1ST in openMSX used as a black box (needs openMSX and the machine's ROMs, so not run in CI); `openmsx/stop.py`: SPACE pressed at the start of a search, 60 times on each of four machines; no stop may be half undone. Both must pass before a release |
| `build.sh` | the whole build |

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The opening book's lines come
from lichess-org/chess-openings (CC0-1.0); `NOTICE` lists the parts.
