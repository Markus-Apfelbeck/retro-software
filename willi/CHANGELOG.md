# Changelog

Willi's versions name searches, not builds. A version is defined by the bench signatures in
`tests/signatures.json`: every build of every target must reproduce them for its table size. A
change of play (evaluation, search, ordering) makes a new version, kept only after a self-play
test (SPRT) against the version before, reported with score, number of games and the Elo
interval; a major version (Willi II) gathers such changes into a release, a point version
(Willi II.1) is a smaller step. Work that searches the same tree (speed, new assembler routines,
new machines and front ends) makes no new version: it is listed under the current one as "same
nodes", and the programs that use it say so in their own changelogs. A version is identified by
its signatures, and every later tree still searches the earlier ones node for node: Willi I is
`Profile=willi-I` (or a build with `-DWILLI_PROFILE=0`), checked by `build.sh` on every change.

## In the making, not released: the version after CalcSim Chess Amiga 2027 RC1

This tree builds a test disk, named "next test". It has no version number yet, and its engine still calls itself Willi V NNUE 96. Its signatures have taken the
place of Willi V's in `tests/signatures.json`; those of the released program are in the tree of its tag.

- **The network has learnt from Willi's own searches.** It goes on from Willi V's network: its first layer and the starts of its sums were taught further,
  half on positions of the program's own games, half on boards that its own search meets. Stockfish 19 scored them (`NOTICE`, section 6). The output is Willi V's.
- **Faster routines for the 68000, same nodes.** The search finds the same moves with the same nodes in less time: 24 searches on an emulated Amiga 500
  took 1.4 % less. The table for king and pawn against king is smaller, and more values of the network are remembered (`NET_MEMO`).
- **A clock that knows when a game is decided** (`WILLI_GAME_CLOCK`, `c/search.c`). After two searches in a row that find the engine 5 pawns or more behind,
  or 7 or more ahead, a move gets a quarter of the level; every other move gets 1.12 times the level. No single move takes longer than before.
  `average off` leaves the new clock out, too. `tests/time_bank.c` checks its limits.
- **Known:** on rare boards, such as two bishops and a knight against three rooks, one of the network's sums can wrap round its byte: the value of that
  one board is then wrong by about 80 centipawns, with no lasting error.
- **Not yet shown:** no counted match against another program has been played with this version. 100 games on emulated Amigas were practice, for the clock's times.

## Willi V NNUE 96, CalcSim Chess Amiga 2027 RC1, 28 Dec 2026

A release candidate, made and tested for the Amiga 500. The engine is called Willi V for short; the disk of its match bore the name Willi V alone.

- **A network with 96 sums for each side** instead of 64 (`c/net_weights.h`), with a tail at both ends of each output curve. It was trained from nothing on 12,451,976 positions from games of Simon and Willi against themselves, scored by Stockfish 19 (`NOTICE`, section 6); the numbers of its output were then fitted on 202,500 pairs of games of the engine against itself. In self-play the fitted output scored 2,103 of 4,000 points against the same network before the fit, 52.57 %; that match ended early at its upper bound, which flatters the size.
- **A table of 192 KB with entries of 12 bytes** (`WILLI_TT12`, `c/tt.h`): as many entries as 256 KB hold at 16 bytes. The network's further tables take the room.
- **A guard on the network's total.** The 68000 adds it in 16 bits. If it stands at 16,384 or more either way, halfway or at the end, it is added again in 32 bits and held to the word (`net_total()`, `m68k/gen/net000.py`). The generator works out for every network that no total can pass unseen, and refuses one that breaks this. It costs 0.15 % of the clocks in middle games and 0.13 % in end games; every tested position that stays within the word has the same value as before.
- **The quiescence search asks for the stack's floor,** as the main search does. Without it a long row of captures below the deepest search node could have written beyond the stack. It was never seen to happen. Where the floor is not reached, every node and move is as before.
- **A known weakness:** a queen against a lone knight or bishop is often not won. From 100 won positions, against the best defence and at 9,900 nodes a move, Willi V won 24, Willi IV.4 NN64 41 and 2026.11 33 (`README.md`, "Known weaknesses").
- **Clocks a node:** 12,857 in middle games and 11,009 in end games (Willi IV.4 NN64: 11,157 and 9,676), on 60 positions.
- **Matches:** **56.15 %** (+455 =213 -332) [53.4, 58.9] in 1,000 games, registered before the first game. Under these conditions Willi V was the stronger program: the whole 95 % interval, in brackets, is above 50 %. The games were played with the match disk (sha256 `56962bdf853795130f6be6d0c69da6c76afa65980a6e3f9532edd78a3305bb7e`). It is the same program byte for byte as the released disk (sha256 `747af3b2b9ff96cd0969cf7b85e4cbcad612baec1b7c46330141e4e0999ac504`), except for its name and the title picture that shows it, and the packing and the block checksums that follow from them. The match ran on the project's emulated Amiga 500 (Kickstart 1.3, 1 MB). Quirkafleeg played at its level of 15 seconds a move, CalcSim Chess at 15 seconds a move on average, one move at most 17.1 seconds by its own clock; by the match's clock CalcSim Chess took 14.23 seconds a move on average and 17.03 at most, Quirkafleeg 15.32 and 16.41. No opening books, no thinking on the opponent's time. The version was chosen after 800 practice games of two earlier builds against the same challenger, 400 each; they are not counted here. The result holds for this challenger and these conditions only.

## Willi IV.4 NN64, 27 Dec 2026, not released

All of this is in 2027 RC1, too.

- **What Willi IV.4 NN64 changes against Willi IV.3 NN64.** The network's 128 output weights come from a second round of fitting on games (2,152,000 pairs of the engine against itself), with a slope for each of the 128 output curves. And after a null move the check against zugzwang is made only when the side to move has few pieces left, or far from the horizon (`T_NVU`). Together the two brought +9.6 Elo [+6.5, +12.7] in 31,936 games of self-play against Willi IV.3 NN64. By themselves the weights missed a first final (+4.1 [-0.3, +8.5] in 16,000 games) and passed a second on new lines (+4.1 [+1.1, +7.2] in 31,958 games); both finals together give +4.1 [+1.6, +6.6]. The rule by itself had missed its final (+3.8 [-0.6, +8.2] in 16,000 games); it is proven only together with the weights. **It uses more of its time** (`T_TBN` 79, `T_TBL` 61, `T_TBX` 113, `AVERAGE_MS` in `amiga/a500.c`)**:** a move takes 2.6 % more thinking on average. The average of a game still never passes 15 seconds a move, but one move may take up to 17.1 seconds (Willi IV.3 NN64: 16.35). With this clock the whole of Willi IV.4 NN64 scored 52.77 % against Willi IV.3 NN64 with its own clock, +19.3 Elo [+16.2, +22.3], in 31,936 games. With the old clock it was the +9.6 above, so about half of the gain is more time. At the levels of 1, 2, 5 and 10 seconds, 8,000 games each: +3.7 [-3.2, +10.6], +13.7 [+7.1, +20.4], +14.9 [+8.6, +21.3] and +17.3 [+11.1, +23.6]. All of this is self-play in a model of the 68000's speed; it says nothing about other programs.
- **The counted matches were played by the build before this one.** The counted games against these two versions up to 27 December 2026 were played by Willi IV.3 NN64 (disk `f97d3b07…`), which was not released: 53.80 % [51.1, 56.5] in 1,000 games against Quirkafleeg A500 0.9.4 and 48.12 % [43.8, 52.4] (+146 =93 -161) in 400 games against version 0.9.5; in the second match the interval includes 50 %. Willi IV.4 NN64 scored 48.50 % [44.4, 52.6] in 400 games against version 0.9.5, a test that decided about its further use and is not counted; that interval includes 50 % too. An earlier build of Willi V with the same network scored 56.6 % [52.5, 60.8] (+177 =99 -124, 226.5 points) in 400 practice games against version 0.9.5, on other opening lines. It is not counted either: it decided that this version plays the 1,000 games.

### Willi IV.3 NN64, the build of the counted matches, not released

All of this is in 2027 RC1, too. Willi IV.3 NN64 is Willi IV.2 NN64 with new output weights in its network and five changes of play, three in the time and at the root and two in the pruning (`tests/signatures.json`). All of them hold with the network's
constants alone (NetMargins): the other versions of the family search as before.

- **A first root move that fails low is the bound for the others** (`T_RFL`, `c/tune.h`): when the move chosen so far comes out worse than expected, the
  other moves are compared with its new value and not with the old expectation. A better one ends the iteration without another pass over all moves.
  In self-play +10.9 Elo [+6.6, +15.2] in 16,000 games on lines made for this test, its length fixed before the first game.
- **Time for a move** (`T_TBN`, `T_TBL`, `T_TBC`, `T_TBD`): a search ends earlier when its last iterations kept the same move, and goes on longer when the
  last one changed it or its score fell. 2026.11 had this rule only behind the command `average on`; now it is on from the start, with new
  values. In self-play these gain +6.7 Elo [+2.5, +11.0] over the old ones in 16,000 games, both sides with the average; they use 95.3 % of the level against
  92.6 %, so a part of the gain is the time.
- **A stopped iteration plays the move that it has already found better** (`T_PRN`): each later root move is first asked only whether it is better than the
  best so far, and searched again for its value if it is. When the time ran out in that second search the older move was played. The answer to the first
  question is known by then, at the iteration's full depth, so the new move is played now. The first iteration, which has no finished one before it, stays as it
  was. In self-play +25.8 Elo [+21.7, +30.0] in 16,000 games.
- **Reverse futility asks for no man in danger** (`T_RFPE` 0): a position far enough above beta is given up near the horizon by its evaluation. Until now the value of
  the most valuable man under attack was taken from it first, which costs clocks at every such node. Without that question the search is faster and prunes more.
  In self-play +12.7 Elo [+8.3, +17.1] in 16,000 games at equal time, the saved clocks counted.
- **A move that threatens a man is searched at full depth** (`T_TMR`): late quiet moves are searched less deep. One whose man now attacks a dearer man, or one
  that nobody defends, no longer is. The question is asked only of a move that would be reduced, and has its own routine on the 68000 (`m68k/68000-late/search.s`).
  In self-play +10.4 Elo [+6.1, +14.8] in 16,000 games at equal time, the clocks of the question counted.
- **The network's 128 output weights are fitted on games** (`c/net_weights.h`, `tools/net_fit.py`): in 847,000 pairs of games the engine played against itself
  with all these weights shifted a little one way on one side and the other way on the other. Which shifts won more says how to move each weight. The
  rest of the network is that of 2026.11. In self-play +11.9 Elo [+7.6, +16.3] in 16,000 games on new lines.
  No scores of positions were used, and the opening lines are Willi's own: ten plies grown at random and kept when Willi's search calls them balanced.
- **The network's units stand in a new order** (`tools/net_order.py`): those that are silent in nearly every middle game position come first, and the 68000 asks
  four of them at once. No evaluation changes by it.
- **Together:** against the test version before the last four changes of play and evaluation (`T_PRN`, `T_RFPE`, `T_TMR` and the output weights), at the real clocks of both and so
  with the speed gained since, +60.3 Elo [+55.8, +64.8] in 16,000 games of self-play (58.59 %). `T_RFL` and the new time setting are on both sides. It is a gain
  over an earlier state of this version, not over 2026.11, and says nothing about other programs.

- **Limits of the sums:** each hidden sum of the network is one byte, and with extra queens one can leave it. With two or more queens on one side, in rare cases with one, the network's value can be wrong:
  in made-up positions with up to four queens on the board by up to 315 centipawns, with more queens by up to 691, and in searches from such positions by up to 1,620.
  In 967,820 values from positions of the program's own games with two or more queens on a side it did not happen.

- **Tried without gain, not used**, each in self-play against the program without it:
  - A second round of the fit, with 2,152,000 pairs of games and a slope for each of the 128 output curves: +4.1 Elo [-0.3, +8.5] in 16,000 games, not taken then; passed a second final and is in Willi IV.4 NN64 (above).
  - Networks trained further on scores of positions, thirteen, by different selections and aims: none was better in games, although several foretold the scores better.
  - Ten constants of the search fitted together on games: -6.2 Elo [-12.2, -0.2] in 8,000 games.
  - Quiet checks dropped by the late-move count and by futility: -21.3 [-27.4, -15.2]. Reductions one ply earlier: -38.4 [-44.6, -32.2]. No extension for checks:
    -10.6 [-16.8, -4.5]. Each in 8,000 games.
  - Castling, forks and developing moves spared by the late-move count: +11.1 [+5.1, +17.1] in a first test of 8,000 games, -1.6 [-6.0, +2.8] in the final of
    16,000 on new openings. First tests sort the candidates; only the final decides.
  - A null move's cut-off verified only when the side to move has few men left (`T_NVU`): +3.8 [-0.6, +8.2] in 16,000 games; not taken for Willi IV.3 NN64, passed with the new weights (above).

- **Speed of the programs with the network.** With the options of CalcSim Chess Amiga 500 a node takes 4.8 % fewer clocks in middle games and 4.9 %
  fewer in end games on the 68000 model, 8 % and 11 % on the 68020 to 68040 models (`docs/MEASUREMENTS.md`, with the share of each step):
  - `WILLI_LATE_SUMS` (`c/config.h`): the material and piece-square sums of the hand-set evaluation are counted when that evaluation is asked, for
    kings and pawns only or a king alone, and not carried through every move; the board keeps the place of the next undo record.
  - The pieces under attack are found in one pass outward from the enemy's men (`c/see.c`, `enprise.s`), not by a look along eight lines from each piece.
  - The king's moves in a list are tested together when the enemy has at most eight men: a table tells for each of them which squares round
    the king he could reach (`c/movegen.c`, `king_reach[]`, 1,673 bytes; `legalfilt.s`).
  - `pseudo_legal()` in assembly (`pseudoleg.s`), no search for a repetition before the fourth reversible ply, and on the 68000 the memo of recent
    evaluations also for the hand-set ones.
- **Speed on the 68000, second part.** The same program takes another 14.0 % fewer clocks a node in middle games and 17.5 % fewer in end games on the
  68000 model (15,702 to 13,497 and 13,798 to 11,389), for the same nodes. Measured for the 68000 only.
  - `search()` below the root is written in assembly (`m68k/68000-late/search.s`), and the C function stays as its reference.
  - A quiet move that futility pruning would drop leaves the list before it is tested, scored and sorted (`gen_undropped()`, in every build).
  - The quiet moves are made, tested and scored in one pass (`genquiet.s`), the moves out of check from the squares that end the check (`evasions.s`).
  - The network's evaluation goes straight through for a plain move after an evaluated position (`68000-late/net.s`).
- **Speed on the 68000, third part.** Another 5.3 % fewer clocks a node in middle games and 3.7 % fewer in end games on the 68000 model (13,497 to 12,780
  and 11,389 to 10,964), for the same nodes. The search takes the captures of a node one by one, with the exchange and the legality asked for a move when
  its turn comes; the best move of a list is picked without moving the others; and one sort by one key puts the quiet moves in order.
- **Speed on the 68000, fourth part.** Another 2.8 % fewer clocks a node in middle games and 7.8 % fewer in end games (12,780 to 12,421 and 10,964 to
  10,106), for the same nodes: the evasions of both searches, the king's steps, killers, countermove and history in assembly, and a quiescence with the
  search's state by name. Where one side is far ahead at the root, the search leaves the network out. The four parts together: from 16,500 to 12,421 in
  middle games and from 14,503 to 10,106 in end games, about 25 % and 30 %.
- **Speed on the 68000, fifth part.** The nodes of the quiescence look into the table, and ask the network, before the move that leads to them is made. Most of
  them end there, and their move is then neither made nor taken back. Another 1.7 % fewer clocks a node in middle games and 0.8 % fewer in end games
  (11,628 to 11,423 and 9,811 to 9,736), for the same nodes.
- **Other machines.** On an Amiga 4000 with the AROS ROM the disk halted the machine at the start: that ROM leaves the address of the last byte of
  chip memory at 0, and the title took its picture's place from it. It asks for any chip memory there now. The boot block and the title also
  empty the processor's caches after the program has come from the disk, which a 68040 or an accelerator card may need
  (`tests/m68k/loadtest.c`). Tested in emulation.
- **The time a move is an average** in CalcSim Chess Amiga 500. What a search leaves of its level is kept for later moves; all searches of a game together
  never take more than the level times their number, and no move takes more than 17.1 s (Willi IV.3 NN64: 16.35 s) at the level of 15 s (`T_TBX`, `c/tune.h`). `average off`
  brings the strict limit for every move back.
- **The menu:** the value "15 on average", new in this version, was copied into a place of 12 characters, so it ran into the place of the next row, and three rows were
  drawn again and again and flickered. The place has 20 characters now, and a row is drawn when it changes. No released program has this error: the longest value there
  is "sometimes".
- **An error of this version's own assembly repaired:** a step of the king off the board was taken for a capture when the search came with a data register
  whose upper half was not zero (`evasions.s`). The board was then damaged after the search. No released program has this error.
- **After a stop** the 68000's quiescence only counts its node, as the C does. It had searched on for one to four nodes and now and then stored one more entry, a true
  one, in the table; board and move were right. `tests/m68k/replay.py` compares every node, move, value and table through whole games, and `stop.py --late` late in games.
- **A net under the search:** the program compares the board with a copy after every search and asks whether the move is legal. If not, it says so,
  puts the position back and searches again. The tests set the error off on purpose, and no other game has needed it.
- **Tests:** `tests/m68k/dirty.c` calls every 68000 routine that has a C entry with six patterns in the registers and asks for the same answer, the same lists,
  the caller's registers and the same board. It was written after a fault of the new `evasions.s`, never released: half of a register was loaded, and with
  one bit left in the other half a king in check could step off the board. The 60 positions and the signatures had not met it; a whole game did. Built as the
  A500 program is, with its options as constants, and with positions whose search runs without the network.
- `tests/en_prise.c` compares both passes with the plain question on random games and boards. `tests/m68k/evaltest.c` calls the evaluation
  with dirty scratch registers: an index taken for a long word had passed every other test, because the C hands on clean registers most of the time.
  `tests/m68k/integrity.py` asks a separate program what a search has left of the board, `garbage.py` runs the search with rubbish in every register that a
  routine may not rely on, and `stop.py` (not in `build.sh`) breaks searches off at any point.
  `tests/m68k/gametest.c` plays through a whole game with the routines alone and looks at the board and the move after each of its 155 searches.
  `tests/m68k/rare.c` searches 162 positions that no game brings, each on empty and on used tables, in C and with the routines alone: thirty with one side far ahead, a king alone,
  kings and pawns, promotions, en passant, castling, double checks and the last moves before the fifty-move rule.
- **Long runs on the finished program of Willi IV.3 NN64**, not in `build.sh`: after each of 8,183,023 searches the board and the network's sums were as before the search. In 6,315 further
  searches, and in 412 long ones, nodes, moves, scores and every table were those of the C reference. The same with Willi IV.4 NN64 in 412 long searches of 8,248,604 nodes. In 4,196 searches of it that were
  stopped at the root, no move from an unfinished search was played.

## Willi IV.2 NN64, an earlier test build, not released

The build had the engine Willi IV.2 NN64: Willi IV.1 NN64 with BarePawns, a change
of play in one kind of ending, and with less time spent on the network. Its disk was never published; 2027 RC1 contains all of it. The bench signatures are those of Willi IV.1 NN64.

- **Against 2026.11 in self-play:** +11.9 Elo [+5.7, +18.1] in 8,000 games (+2859 =2556 -2585) at 74 million modelled 68000 clocks a move for both, on 4,000
  opening lines with both colours, registered before the first game and read once. The match measures BarePawns and the faster network code together and cannot tell their shares
  apart. 88 of the 4,000 lines, or the position a half-move before their end, also occur in the material the network of both sides was trained on, 71 of them without the
  games of the first training; without the 88 it is +12.2 Elo [+5.9, +18.4]. The registration had named fewer sources for this check than there are. This is a gain over the
  version before in games between the two; it is not a rating gain against other programs.
- **Against Quirkafleeg A500 0.9:** 84.6 % (+627 =99 -74) [82.3, 86.8] in 800 games with the candidate's disk, 15 s a move, on the project's emulated Amiga 500 with Kickstart 1.3,
  books, thinking on the opponent's time, gambits and the average time off. 2026.10 had 82.6 % and 2026.11 81.2 %, each in 800 games on other lines, so the three can be
  compared only roughly. All three are against version 0.9 and say nothing about Quirkafleeg A500 0.9.4, published on 26 December 2026.

- **Pawns against a king alone** (option BarePawns, on in CalcSim Chess Amiga 500): the hand-set evaluation, which judges positions without
  pieces, valued a pawn about to promote above the queen it becomes, so the promotion waited. With kings and pawns only and one king alone
  its value is now halved. In 1,438 endings with a safe pawn on the seventh, at 4,590 nodes a move, 2026.11 drew 6 by the fifty-move rule; with the
  change none is drawn, and 1,434 pawns promote at once (2026.11: 362). In self-play it neither gains nor loses for certain: -0.5 Elo
  [-1.8, +0.8] in 4,000 games, registered before the first game with the rule that the interval must stay above -3. The bench positions do not see
  the change; `tests/endings.py` plays the six endings.
- **Tried and left out:** a bonus for the winning king's nearness to a king alone when pieces are on the board. At 4,590 nodes a move 2026.11 draws 9 of 600
  such endings with two bishops, 1 of 600 with a queen and none of 600 with a rook; with the bonus (and BarePawns) it was 6, 0 and 0. In self-play it brought
  +0.2 Elo [-1.4, +1.7] in 4,000 games. So small an effect does not justify the code, and these few endings stay drawn.
- **It starts on the AROS ROM of the Amiga 500**, with the drawn board, the sounds, the opening book and the table of 256 KB, 28 s after power-on. AmigaDOS takes so
  much memory there that the game does not fit beside it. So the boot block (`amiga/boot.c`) knows this ROM and starts the title itself, and the
  program shows its picture, takes keys and mouse and reads the book without AmigaDOS (`amiga/bare.c`). There is no prompt behind the game: `quit`
  starts the machine again. The same search takes 4 % longer there than on Kickstart 1.3. The start on the two Kickstarts is as before. On an Amiga 4000 with the
  AROS ROM the disk of Willi IV.2 NN64 did not start; that of 2027 RC1 does ("Other machines" above).
- **Memory:** the network's rows stand in memory once. The table has its 256 KB with two disk drives as well, on all three ROMs.
- **The network on the 68020, 68030 and 68040** (same nodes): its last step and its output are one assembly pass (`m68k/gen/net020.py`), each new sum giving its
  products from the register it was made in. On the cost models of `tools/m68k-run` a node takes 30 to 34 % fewer clocks on the 68020, 31 to 35 % on the
  68030 and 37 to 41 % on the 68040 (`docs/MEASUREMENTS.md`); no real machine has run it. No released program for these processors has the network yet.
  The programs for the Amiga 500, the X68000 and the Falcon keep every byte.
- `tools/uci_options.py` sets an engine's options from python-chess line by line and checks them against the lines sent. The library's own
  configure() keeps back every option that equals the announced default, also when Profile has changed it since.

## Willi IV.1 NN64, CalcSim Chess Amiga 500 2026.11, 25 Dec 2026

CalcSim Chess Amiga 500 2026.11 (`amiga/images/calcsim-chess-a500-2026.11.adf`) has the engine Willi IV.1 NN64: Willi IV NN64 with a new
network of the same shape and new pruning constants.
All other profiles search as before, node for node.

- **Against 2026.10 in self-play:** +23.0 Elo [+14.7, +31.2] in 5,000 games (+1996 =1338 -1666) at 74 million modelled 68000 clocks a move for both, on
  2,500 new opening lines with both colours, registered before the first game and read once. The model counts the work of the search and was checked
  against the exact 68000 of m68k-run; screen, system and memory waits are not in it. This is a gain over the version before in games between the two;
  it is not a rating gain against other programs.
- **The network** has the same 64 sums for each side and costs the same time. Its second training step had 14,015,770 positions, one in nine as a check, **with scores computed by
  Stockfish 19**, run as a separate program, in the place of 5,506,778 (`NOTICE`, section 6). It is the network that was left out of 2026.10 because its second match then
  did not show a gain for certain.
- **The pruning constants** (NetMargins, `c/tune.h`) were fitted a second time with a network in the engine. The late-move reductions have a new table and
  look at a move's history, the count of late-move pruning at depth 4 and the start of the reductions have a value of their own with the network.
- **Limits of the sums:** in positions with several extra queens a single sum can leave its byte, and the value is then wrong by up to 229 centipawns in the positions
  tried (2026.10's network: 504). In searches from positions of real games it did not happen in 4.28 million evaluations.
- **A click that chooses nothing** on the drawn board leaves the typed line as it is.
- **Signatures:** "Willi IV.1 NN64" (`tests/signatures.json`). With the 256 KB table: bench d4 10,063 nodes f4e2ffbb, d8 169,887 e5fdf659,
  benchnodes 5000 45,243 920b0aeb. The search of Willi IV NN64 (88469d2e, b691cf83, 9610764d) is built from the tag of 2026.10.
- Opening book, gambits, menu, sounds and memory needs are those of 2026.10. It starts on Kickstart 1.3 and on KickSlopStart, not on the AROS ROM.

## Keys and clicks in their order, CalcSim Chess Falcon, not released yet

- **CalcSim Chess Falcon:** a line typed right after a click on the board could lose its first letters. The game read waiting keys before a
  waiting click, so the click came late and cleared what had been typed. Keys and clicks now come in the order in which they were made
  (`falcon/screen.c`; test `falcon/test_input.c`, run by `build.sh`).
- A click that chooses nothing leaves the typed line as it is (`board68k/game.c`; on the Amiga 500 since 2026.11).

## Willi IV NN64, CalcSim Chess Amiga 500 2026.10, 24 Dec 2026

Willi IV NN64 is the engine of CalcSim Chess Amiga 500 2026.10 (`amiga/images/calcsim-chess-a500-2026.10.adf`): Willi II.4 light with a **network** in the place of the hand-set
evaluation (options Net and NetMargins, on in that program only), and much faster routines for the 68000. All other profiles search as before,
node for node.

- **The name:** NN64 stands for a small neural network with 64 sums for each side. The engine was tested as **"Willi II.5 light, test version"**;
  since then the name, the title picture, the page of keys and the loading of the opening book (off in those games) have changed. The search is
  the same, node for node.
- **Against Quirkafleeg A500 0.9**, 15 s a move, on the emulated Amiga 500 with 1 MB and Kickstart 1.3, opening books and thinking on the
  opponent's time off, registered before the first game: 82.6 % (+603 =116 -81) [80.4, 84.8] in 800 games; the first 500 alone
  82.2 % (+378 =66 -56) [79.3, 85.1]. On the opening lines of those 500 games 2026.7 scored 35.5 % (+126 =103 -271)
  [31.8, 39.2]; 2026.9 scored 36.8 % (+102 =90 -208) [32.6, 40.9] in 400 games.
- **The network:** 768 inputs, 64 sums for each side, clipped, squared and weighted (`README.md`, "The network"). It was trained first on
  500,000 games of the project's engine Simon against itself, then on positions from games of Simon and Willi
  **with scores computed by Stockfish 19**, run as a separate program (`NOTICE`, section 6).
- **Against the engine of 2026.7 and 2026.9 in self-play at equal 68000 time:** +439.6 Elo [+416.1, +466.1], 2,000 games. Willi II.4 light searched 3,500 nodes a move and
  Willi IV NN64 4,590, from their clocks a node on m68k-run's exact 68000 model by the least favourable game phase. This is a gain over the
  version before in games between the two; it is not a rating gain against other programs.
- **What each step gave** (2,000 games each at equal 68000 time, 95 % intervals): 32 sums in the place of 16 +88.2 [+74.2, +102.5]; squared
  sums with the Stockfish step +40.0 [+26.4, +53.7]; 64 sums in the place of 32 +50.4 [+37.5, +63.4]; 5.5 million scored positions in the place
  of 1.2 million +17.0 [+3.8, +30.4]; share 0.8 of the score in the training's target in the place of 0.7 +17.0 [+4.1, +30.1].
- **Pruning constants fitted with the network** (NetMargins, `c/tune.h`: the margins of reverse futility, futility and razoring, the
  aspiration window, the counts of late-move pruning, the table of late-move reductions): +56.6 [+44.0, +69.4] against the constants of the
  hand-set evaluation, 2,000 games at equal nodes; a node takes 2 % fewer clocks with them.
- **What gave nothing:** a table of 512 KB, output weights 15 % larger, shares 0.3, 0.5 and 0.9, a second seed, 5.7 million positions
  with 193,655 far-won ones. Two networks from 14 million positions gained about 20 in a first match of 2,000 games and +11.5 [-1.6, +24.6]
  and +1.9 [-10.9, +14.8] in a second one, and were left out: the rule was that the second match alone decides.
- **The 68000 routines** for the exchange test, captures, attack and check tests, make and unmake, the legality filter and the quiet stage are
  written anew: 16,415, 14,876 and 14,096 clocks a node with 24 to 11, 10 to 7 and 6 to 0 points of game phase, where the released 2026.9 takes 21,974,
  20,218 and 21,789 without a network (depth 3).
- **A look at the clock** takes the ticks of 1/50 s as they are, without divisions in 64 bits: about 4 % more nodes at 15 s a move (seven
  positions).
- **The level is a limit:** the time of a move counts from Return or the click to the answer, the drawing between them included, and the
  search ends 0.24 s before the level, for the nodes until its next look at the clock and the entry of the answer. Until 2026.9 the level
  was the search's alone and a move took up to 0.14 s more than it.
- **ROMs:** it starts on Kickstart 1.3 and on KickSlopStart. It does not start on the AROS ROM, which leaves too little of the megabyte.
- **With a second disk drive** connected the opening book is loaded as well. On Kickstart 1.3 the table then has 128 KB in the place of
  256 KB, and the program says so (`README.md`, "With a second disk drive").
- **Signatures:** "Willi IV NN64" (`tests/signatures.json`), with the 256 KB table: bench d4 12,652 nodes 88469d2e, d8 211,744 b691cf83, benchnodes
  5000 45,243 9610764d.
- **Memory:** the program's variables are several hunks, and the program takes a smaller transposition table when 256 KB are not free.
- `WILLI_NET=0` builds the engine without the network, for machines with 512 KB.

## Thinking on the player's time, CalcSim Chess Amiga 500, 24 Dec 2026

Same nodes with the switch off, which is how the program starts.

- **"Willi thinks on your time"** in the menu, `ponder on|off`, `-p`. While the player thinks, the engine searches the position
  after the reply that it expects. If that move is played, the search goes on for the engine's own time in full; at any other
  move it stops within 32 nodes.
- It runs in a task of its own below the program's priority. A key, a click, the menu and a move taken back are answered as
  soon as without it; a new game waits up to a tenth of a second for the search to end.
- It takes no memory but its code: the search's board stands in undo records that a game does not reach, its stack is the engine's.
- Worth in 2,000 games against itself with the switch off, both players using the same time a move (the engine without its
  network, 3,500 nodes a move): +135 Elo [+122, +149]; the expected move came in 70 of 100 cases.
  With the network, in 600 games of a model at 4,600 nodes a move: +143.8 Elo [+119.9, +169.0]. Both figures hold against an opponent that
  does not think on the other side's time.

## Front end of CalcSim Chess Amiga 500, 24 Dec 2026

Same nodes: the search and the evaluation are untouched, the signatures are the engine's. In the engine's files only the making of
one table has changed, not the table.

- **A new board**, 320 x 256 in sixteen colours, with own pieces lit from the side, the last move, the legal squares of
  a chosen piece, check, both clocks, the moves in chess notation, the men taken, the score with its depth and the opening's name. Two sets
  of colours, "midnight" and "walnut". A piece glides to its square; a typed move stands at once.
- **A menu** for everything the program can do, by mouse and by keys. Commands and the mailbox stay as they were; new
  commands are listed in `amiga/a500.c`.
- **Sounds** for a move, a capture, castling, promotion, check and mate, and a tune, all computed by `front/sounds.py`.
- **An intro** over the loading time.
- **Gambits**: 30 lines with their ideas, a lesson, and an engine that plays them when asked to.
- **After every key** only what has changed is drawn, so lines typed fast are read as fast as before.
- The texts of the board are in one table (`front/text.h`), ready for other languages.
- **The start is shorter**: the network's table of products is made by adding instead of dividing, the same table byte for byte.
  The player's turn comes 29 s after power-on on Kickstart 1.3, the opening book included.
- **A look at the clock** takes 5 ms less: the time comes from the ticks of 1/50 s without 64-bit divisions. A search with a limit
  of time looks every 32 nodes, so it gets about 4 % further.
- **An opening book** of 5,400 moves in 3,825 positions (`amiga/willi.book`). Its moves are **Stockfish 19's own choice**, not only scored by it
  (`NOTICE`, section 7). Against the same engine without a book: +25.1 Elo [+16.4, +34.0] from the initial position (4,000 games), no gain
  from 16 usual openings (4,096 games).
- **The opening book** is read into pages of 512 bytes, four at a time where there is room, so it also finds room with KickSlopStart, and has a check sum. Without a
  sound book the program plays on and says so on the bottom line.
- **Too little memory** is said in plain words, with how much is missing. The AROS ROM leaves too little of 1 MB.

Measured on the A500 model with Kickstart 1.3, every row from the same build, against the same engine and time limit with
the old board and the old clock:

| Measurement | old board | new front end |
|---|---|---|
| `willi bench 4` at the prompt, 12,652 nodes, 88469d2e | 33.48 s | 33.32 s |
| `willi benchnodes 5000` at the prompt, 45,243 nodes, 9610764d | 118.84 s | 118.82 s |
| ten positions on the drawn board, 15 s a move | 51,873 nodes in 148.76 s | 54,081 nodes in 148.66 s |
| the same ten to depth 5, 33,747 nodes, with the drawing | 89.52 s | 90.26 s |

The last row has no limit of time and shows the drawing alone: 0.07 s a move more than the old board's in this test, where the
two names change at each move. With a limit the faster clock gives back more than that.
With the board open, 16 KB are free beside the position table of 256 KB and the book.

## Willi III.3, 22 Dec 2026

Same nodes, 22 Dec 2026: the UCI front end (`uci/uci.c`) no longer adds a meaningless ponder move to `bestmove 0000`
where there is no legal move.

Willi III.3 changes the full profile, the default for the 68020 and later and for hosts: the four
changes that make Willi II.4 light on the Amiga 500 (below) are on there as well, TTEval,
GradedThreats, Razoring and SecondFit. The light profile, the A500 program's engine (Willi II.4
light), the DS90's program and Willi I search as before, node for node.

- **Against Willi III.2 in self-play at equal 68040 time:** 4,000 games, a fixed sample, score 0.673,
  **+125.1 Elo [+115.8, +134.6]**. Registered before its first game, with an exact node stop checked before every
  part, on openings that no test had played and that no game of the fit began from, 16 MB of table.
  Willi III.2 searched 96,000 nodes a move, the median of 15 s at the NeXT ranking level; Willi III.3
  99,338, 97,750 or 88,406 by the game phase of the position (0-6, 7-10, 11-24), from its clocks a
  node on m68k-run's 68040 cost model (0.966, 0.982, 1.086). The screen before it, on other
  openings, gave +136.3 [+120.0, +153.2] over 1,374 games.
- **The time a node on the NeXT itself.** The cost model has no caches. On the emulated NeXTstation Color
  Turbo, whose caches are modelled, the same engine took 0.970, 0.997 and 1.084 times Willi III.2's
  time a node in the three phases (30 game positions near 96,000 nodes). By these ratios the match gave
  Willi III.3 at most 1.5 % too many nodes, in the middle phase range.
- **What the figure is:** a gain over the version before, in self-play. It is not a rating gain against
  other programs.
- **Against another program:** Stockfish 11, held to 12,000 nodes a move to bring the scores near one
  half. Over the same 1,000 openings with both colours Willi III.3 scored 867 of 2,000 and Willi III.2
  711 of 2,000 at the budgets above: a difference of **+56.9 Elo [+37.8, +76.4]**, less than half of the
  self-play figure. Registered before the first game. It holds for this one challenger at these node odds;
  it is no rating and no comparison with Stockfish at equal time.
- **Mate and tactics suites** at the same budgets: of 1,500 forced mates in 2 to 6 moves Willi III.3
  keeps 1,486 and Willi III.2 1,482 (p = 0.42). Of 1,731 tactical positions
  Willi III.3 finds the best move in 1,653, Willi III.2 in 1,639 (p = 0.08).
- **Signatures:** "Willi III.3" (`tests/signatures.json`): bench d6 73,549 nodes e9983e4d, d8 286,408
  edfeac29, benchnodes 3500 36,894 8aa77d80. Willi III.2 is the same build with TTEval=false
  GradedThreats=false Razoring=false SecondFit=false (d6 85e666db, d8 4f3552a6), and the full
  versions before it with these beside their own options; `build.sh` checks them all. The light
  builds' lines for Profile=full follow the full profile. The UCI name is "Willi III.3".
- **CalcSim Chess Amiga 500**, same nodes: the profile switch is shared, so this tree builds another
  disk, `amiga/images/calcsim-chess-a500-2026.8.adf`, a build image and not a release. Its search is
  2026.7's.

Same nodes, 22 Dec 2026: **CalcSim Chess Falcon 2026.1** (`falcon/images/calcsim-chess-falcon-2026.1.st`), the
first version for the Atari Falcon030, engine Willi II.4 light with 256 KB of table, as on the Amiga 500, with the
routines for the 68030. The signatures are that program's (bench 4 ef66c9a5, benchnodes 5000 fc019942), on the 68030
model and on the emulated Falcon with 4 MB under TOS 4.04 and under EmuTOS 1.4.

- **A drawn board** of 640 x 480 in fourteen colours, played with the mouse or by typing (`board68k/`, the X68000's).
  A button sets the time a move, 5 to 180 seconds. Leaving the game brings the desktop back with its mode and colours.
- **Speed** on the emulated Falcon: `bench 4` runs at 1,068 nodes a second under TOS 4.04 and 1,069 under
  EmuTOS, `benchnodes 5000` at 1,025 and 1,026. From the opening position 15 seconds give depth 7, with 13,122 nodes
  under TOS 4.04 and 13,090 under EmuTOS.
- **The system's pointer variables** (Line-A: place, buttons, size of the screen) follow the pointer the game draws,
  and get their old values back at the end: an emulator that leads the pointer by them finds it.
- **A mouse packet that has lost its first byte** reads as key presses. The key repeat is off during the game and only
  the characters of moves and commands are taken, so that such a key leaves one character at most.
- **Checked under both systems:** the start by double-click from the floppy; a whole game to checkmate,
  the button for a new game and leaving by its button, on a VGA and a colour monitor, the pointer led by the system's
  variables alone and every second move typed while the mouse moves; and on a VGA and a colour monitor castling,
  en passant, every promotion and four ends of a game, the board compared with the host's picture after each move,
  pixel for pixel.
- **Checked under EmuTOS only, by the opening screen and a few moves:** a television, and the board as text on a
  monochrome monitor.
- **With 1 MB of memory** TOS 4.04 leaves too little for the picture and the board is printed as text; under EmuTOS the
  program does not start.
- **Not checked on a real Falcon.**

Same nodes, released on 25 Dec 2026: **CalcSim Chess X68000 2026.1**
(`x68000/images/calcsim-chess-x68000-2026.1.xdf`), the first version for the Sharp X68000, engine Willi II.4
light with 256 KB of table, as in the Amiga 500's 2026.9. The signatures are that program's (bench 4 ef66c9a5,
benchnodes 5000 fc019942), on the 68000 model and on the emulated X68000 EXPERT and X68000 XVI under
Human68k 3.02.

- **A drawn board** of 640 x 480 in fourteen colours, played with the mouse or by typing (`board68k/`). A button
  sets the time a move, 5 to 180 seconds. `B:CHESS PLAY` keeps to text.
- **Speed** on the emulated machines: `bench 4` runs at 433 nodes a second on the EXPERT (10 MHz) and at 735 on
  the XVI (16.67 MHz), `benchnodes 5000` at 416 and 706. From the opening position 15 seconds give 5,249 nodes
  and depth 6 on the EXPERT, 8,832 nodes and depth 7 on the XVI.
- **Checked** by whole games with the mouse, the board compared with the host's picture after every move, pixel
  for pixel; castling, en passant and promotion among them. `quit` gives the prompt, the screen and the keyboard
  back on both machines.
- **Not checked on a real X68000.**

Same nodes, 22 Dec 2026: **CalcSim Chess Amiga 500 2026.9** (`amiga/images/calcsim-chess-a500-2026.9.adf`),
engine Willi II.4 light as in 2026.7, with the same signatures (bench 4 ef66c9a5, benchnodes 5000
fc019942). The disk starts with a drawn board:

- **A board on a screen of its own**, 320 x 256 in eight colours, with the names, the time each side has used,
  the last twelve moves and a line of text. The pieces are own drawings (`amiga/pieces.py`).
- **Moves by mouse:** a click on the piece, a click on its square. A pawn on the last rank is offered queen,
  rook, bishop and knight, by click or key. "New game" asks once more in a running game. Clicks made while
  the engine thinks are dropped.
- **Everything typed before still works**, moves and commands. When the engine plays White, the board is turned.
- **The printed board stays:** `willi play` at the prompt is the program of 2026.7 revision 2, text for text.
  The game falls back to it when there is no memory for the screen.
- **After `quit` on KickSlopStart 0.2.73** the program takes back the lines that this ROM also gave to the window
  behind. The ROM keeps 63 characters of them; an unfinished line among those is left at the prompt.

Same nodes, 22 Dec 2026: **CalcSim Chess Amiga 500 2026.7, revision 2**
(`amiga/images/calcsim-chess-a500-2026.7-r2.adf`), engine Willi II.4 light as in 2026.7. The signatures
of the A500 program are unchanged (bench 4 ef66c9a5, benchnodes 5000 fc019942); only its text and its
way out differ:

- **Black's pieces are marked** in inverse video. In the font of KickSlopStart, the free Kickstart, the
  small p of a black pawn looked like the capital P of a white one. The letters stay:
  capitals for White, small letters for Black.
- **The lines of a game fit the window** at the start, which holds 61 characters a line: the heading, the
  commands, the end of the game and the engine's answer, whose figures take a line of their own where
  they need it. A position printed as FEN and the lines of the measuring commands stay
  whole and may still break at the edge.
- **`quit` returns 0.** The entry code passed no status to its way out, so the CLI wrote `willi failed
  returncode 47912` or another number.
- **Cost:** the board with all pieces takes 0.74 s to print on Kickstart 1.3 and 0.76 s on KickSlopStart
  0.2.73, where 2026.7 takes 0.58 and 0.66 s. The search's time is as before.
- **Checked** on the emulated Amiga 500 with both ROMs: the start, 1.e4 d5 after 15.1 s, a game of the
  engine with itself at depth 2 to checkmate after 47 plies, `quit`. The final position is the host's.

## Willi II.4 light, 21 Dec 2026

Willi II.4 light is the engine of CalcSim Chess Amiga 500 2026.7: Willi II.3 light with Razoring and
a second fit of the evaluation weights. Both are defaults of the A500 program (`amiga/a500.c`), as
QSearchTT, TTEval and GradedThreats are. The light profile, the DIAB DS90's program, the full
profile (Willi III.2) and Willi I search as before, node for node.

- **Razoring** (UCI option Razoring): one or two plies from the horizon, outside PV nodes and out of
  check, a position whose evaluation lies 250 centipawns a ply or more below alpha is put to the
  quiescence search first. If that does not find it above alpha either, its value stands and the quiet
  moves are not searched. The idea is Birmingham and Kent's (1977); asking the quiescence is the later
  form.
- **SecondFit** (UCI option SecondFit): the values of the evaluation, fitted again by Texel's method
  (`c/eval_fit2.h`; tools `tools/texel_dump.c`, `tools/texel_refit.py`). The first fit used 31,227
  games of Willi I. The second starts from its values and uses 6,870,715 quiet positions of 365,522
  self-play games of Willi I to III.2 at 3,000 to 100,000 nodes a move; the mean squared error on a
  validation tenth falls from 0.105605 to 0.104402. The code of the evaluation is unchanged. Both
  sets are in the tree, and only the A500 program uses the second.
- **Against Willi II.2 light, the engine of the released disk 2026.4, at equal 68000 time:** 20,000
  games, a fixed sample, score 0.636, **+96.8 Elo [+92.4, +101.3]**. Registered before its first game, with an exact
  node stop checked before every part, on openings that no test had played and that no game of the fit
  began from; both sides with the A500's 256 KB table. Willi II.2 light searched 3,244 nodes a move
  (about the A500's 15 s). Willi II.4 light searched 3,255, 3,236 or 3,095 by the game phase of the
  position (0-6, 7-10, 11-24): its nodes cost 0.997, 1.003 and 1.048 times the clocks on m68k-run's
  exact 68000 model (`docs/MEASUREMENTS.md`).
- **What the figure is:** a gain over the released version before, in self-play at equal 68000 time by
  that model. It is not a rating gain against other programs.
- **How the set was chosen**, each step by a match registered before its first game, at equal 68000
  time. SecondFit alone against II.2 light: +30.2 Elo [+21.7, +38.8] (5,000 games). With TTEval and
  GradedThreats: +80.0 [+71.2, +88.8] (5,000). Razoring on top of TTEval and GradedThreats: +19.4
  [+11.1, +27.7] (4,500), and with SecondFit as well +23.5 [+15.4, +31.7] (5,000). All four against
  II.2 light: +96.9 [+88.1, +105.8] (5,000). A rule that pruned by whether the position was improving
  gave -3.2 [-9.1, +2.8] (9,000) and was dropped.
- **The new weights on games against other programs**, which the fit never used: the error in
  predicting the results fell by 0.79 % on 3,561 ranking games of the project's programs against others
  and by 2.02 % on 34,229 games of Willi I against Stockfish 11 and 19 (both intervals clear of zero);
  on 1,395 ranking games between other programs the change, -0.18 %, is within noise. **One weak
  spot:** in the end games against Stockfish the new values predict 0.89 % worse (clear of zero).
  Keeping the first fit's end-game values lost 8.1 Elo [-13.9, -2.3] in self-play (10,000 games), so
  the second fit's stay.
- **Mate and tactics suites**, positions from games against other programs judged by Stockfish 19, both
  versions at equal 68000 time: of 1,500 forced mates in 2 to 6 moves Willi II.4 light keeps 1,456 and
  Willi II.2 light 1,443; of 1,731 positions with one clearly best move it finds 1,497 against 1,472.
  Neither suite shows a loss beyond noise (`docs/MEASUREMENTS.md`).
- **Signatures:** the light builds searched with QSearchTT=true TTEval=true GradedThreats=true
  Razoring=true SecondFit=true and the program's 256 KB table (`tests/signatures.json`, "Willi II.4
  light"): bench d4 19,612 nodes ef66c9a5, d6 78,377 5cee0ade, d8 397,942 25feafc7; benchnodes 5000
  46,113 4b5bcb61 (WILLI_POLL 1,024) and 45,246 fc019942 (32: the A500 program).
- **The disk** is `amiga/images/calcsim-chess-a500-2026.7.adf`. 2026.6 (Willi II.3 light, below) was
  superseded by it before it was published.

## Willi II.3 light, 21 Dec 2026

Willi II.3 light is the engine of CalcSim Chess Amiga 500 2026.6: Willi II.2 light with two more
rules on, TTEval and GradedThreats. Like QSearchTT they are defaults of the A500 program
(`amiga/a500.c`), not of the light profile: the DIAB DS90's program, the light builds, the full
profile (Willi III.2) and Willi I search as before, node for node.

- **TTEval** (UCI option TTEval): where the transposition table holds a bound on the right side of the
  static evaluation, a lower bound above it or an upper bound below it, the bound takes the static
  evaluation's place in reverse futility, in the null move's condition and in futility. The table
  goes on storing the static evaluation.
- **GradedThreats** (UCI option GradedThreats): a piece en prise used to switch futility and late-move
  pruning off at the whole node and to take one ply off every late-move reduction. Now it protects the
  moves that answer the threat (they move the piece, take the attacker or block its line). Any other
  quiet move that gives no check and is no killer or countermove is pruned by futility as usual, by
  move count after twice the usual count, and reduced in full. The threat that the null move finds
  keeps its protection.
- **Against Willi II.2 light, at equal 68000 time**, both rules on, both sides with the A500's 256 KB
  table: 5,000 games, score 0.573, **+50.9 Elo [+42.8, +59.1]** (SPRT H0 0, H1 5: accepted),
  registered before its first game, with an exact node stop checked before the match, on openings that
  no test had played. Willi II.2 light searched 3,244 nodes a move (about the A500's 15 s). Willi
  II.3 light searched 3,209, 3,100 or 3,009 by the game phase of the position (0-6, 7-10, 11-24): its
  nodes cost 1.011, 1.047 and 1.078 times the clocks on m68k-run's exact 68000 model
  (`docs/MEASUREMENTS.md`).
- **What the figure is:** a gain over the version before, in self-play at equal 68000 time by that
  model. It is not a rating gain against other programs and was not played on an Amiga 500.
- **Background:** each rule was first tested alone against Willi II.2 light under the same conditions, a
  screen and then a confirmation on other openings, 5,000 games each. TTEval gave +25.5 Elo
  [+17.5, +33.7] and +30.4 [+22.5, +38.4], GradedThreats +34.6 [+26.4, +42.8] and +37.2
  [+29.0, +45.4]. The two save nodes in the same places, so together they gain less than the sum.
- **Signatures:** the light builds searched with QSearchTT=true TTEval=true GradedThreats=true and the
  program's 256 KB table (`tests/signatures.json`, "Willi II.3 light"): bench d4 21,209 nodes 6c2177b2,
  d6 92,026 71081191, d8 428,082 48fa96a9; benchnodes 5000 46,109 d2a2d9a5 (WILLI_POLL 1,024) and
  45,246 d8cd3324 (32: the A500 program). To depth 4 the bench needs about half of Willi II.2 light's
  nodes.
- **The disk** is `amiga/images/calcsim-chess-a500-2026.6.adf`, superseded by 2026.7 before it was
  published. 2026.5 is the build image of the tree
  of Willi III.2 (below), never released; a name is never used for other bytes.

## Willi III.2, 21 Dec 2026

- **Same nodes, 22 Dec 2026: the NeXT program no longer hangs on its 512 KB stack.** Where iterations
  cost next to nothing (the engine is mated next move, a dead endgame), the search ran past depth 115
  within seconds; iterative deepening inside a node had then stacked more frames than OPENSTEP's
  512 KB hold, and the process went on spinning without a move. The command-line and UCI program now
  sets the floor of the search's frames on the NeXT from the process's own stack limit
  (`uci/main.c`), as the A500 program has done since 20 Dec: a node below the floor is scored like one
  at the ply limit, and above it the search is unchanged, node for node. `tests/stack.py` runs the
  same code on the host under stacks of 512, 384 and 256 KB, with the program without the floor as
  the control that must fail; `build.sh` calls it. No other target changes.

Willi III.2 changes the full profile, the default for the 68020 and later and for hosts, and with
it the engine of the NeXT program: GatedVerify is on there. The light profile (Willi II.1 light,
and Willi II.2 light in the A500 program), the DS90's program and Willi I search as before,
node for node.

- **GatedVerify** (UCI option GatedVerify): Willi verifies a null-move cut-off by searching the
  node one ply shallower before it trusts it (the verified null move of David-Tabibi and
  Netanyahu). The verification costs that search wherever the pass holds, and pays only where
  passing misses a zugzwang, which the textbook cases place in endings with little material. With
  GatedVerify the verification is kept where the remaining depth is 8 or more, or where the side
  to move has at most a rook's worth of pieces besides pawns (knight and bishop 3, rook 5, queen
  9); elsewhere a null-move cut-off is taken as it stands. The null move is also not tried where
  the table holds an upper bound below beta for the position. To a fixed depth the full profile
  searches about a fifth fewer nodes (bench d8 633,620 against 813,954).
- **Zugzwang check first**, registered before any result: in 600 positions from self-play where the
  option changes the search, searched to depth 10, the move chosen with GatedVerify lost on average
  1.8 cp more than the verified null move's (against a margin of 5), it lost 100 cp or more in 9
  positions against 7 (margin 3), and it finds the Q+R zugzwang Kh6 at depth 5, as the verified
  null move does.
- **At equal 68040 time**, against Willi III.1, the same build with the option off: GatedVerify
  costs 1.004 times the clocks a node on m68k-run's 68040 cost model at bench depth 8 (3,392.9
  against 3,379.2 with a 1 MB table; 1.010 to 1.017 at depths 4 to 7), so it played 95,600 nodes a
  move against 96,000, the median of 15 s at the NeXT ranking level. Charged at the shallower
  depths' ratios, the option's side would have had 0.6 to 1.3 % fewer nodes, worth 1.3 to 2.9 Elo
  at the value of a doubling measured for Willi I (`docs/MEASUREMENTS.md`); the gain stays above
  zero. Registered before its first
  game, with an exact node stop checked before every chunk, on openings that no test had played:
  4,058 games, score 0.519, **+13.4 Elo [+5.3, +21.6]** (SPRT H0 0, H1 5: accepted). The screen
  before it, at equal nodes (both sides 96,256 a move, then the harness's stop at a multiple of
  1,024), gave +20.8 Elo [+10.6, +31.0] over 2,676 games. A first confirmation was withdrawn after
  its first chunk for that stop (1,328 games, +12.8 [-0.7, +26.4] at equal nodes), and two more
  registrations were withdrawn before any game (a node-stop check set too strict, an openings file
  cut short).
- **Not measured:** the light profile, where the option stays off; the time on a NeXT beyond the
  68040 model's clocks a node.
- **Signatures:** "Willi III.2" (`tests/signatures.json`): bench d6 167,991 nodes 85e666db, d8
  633,620 4f3552a6, benchnodes 3500 36,894 27b6147f. Willi III.1 is the same build with
  GatedVerify=false (d6 d263c620, d8 be493a82), which `build.sh` checks with that option, and
  Willi III and Willi II with it beside their own options. The light builds' line for
  Profile=full (a light build switched to the full profile, under Willi II light and Willi II.1
  light) follows the full profile, as it did at Willi III: d8 633,620 4f3552a6. The UCI name of the
  full profile is "Willi III.2".
- **CalcSim Chess Amiga 500**, same nodes: the search code is shared by both profiles, so the A500
  program's bytes change and this tree builds another disk, `amiga/images/calcsim-chess-a500-2026.5.adf`.
  That image is the build image of this tree, not a release: the released disk stays 2026.4,
  rebuilt byte for byte from the tree of its release. The search is Willi II.2 light's, node for
  node: `build.sh` checks the program on the 68000 model against 2026.4's bench 4 (89c58a1c) and
  benchnodes 5000 (6527025f).

## Willi II.2 light, 21 Dec 2026

Willi II.2 light is the engine of CalcSim Chess Amiga 500 2026.4: the light profile (Willi II.1
light) with QSearchTT on, the quiescence search probing and storing the transposition table. It is
a default of the A500 program (`amiga/a500.c`), not of the light profile: the DIAB DS90's program,
the light builds and Willi I are unchanged, and a change for the DS90 needs its own measurement at
that machine's table and budget. The full profile (Willi III.1) has had QSearchTT since Willi II.

- **Against Willi II.1 light**, the same build with QSearchTT off, both with the A500's 256 KB
  table, registered at equal 68000 time: 3,244 nodes a move with QSearchTT against 3,500 without
  (about the A500's 15 s), by the clocks a node of m68k-run's exact 68000 model with every routine
  on (bench d4 20,665 with QSearchTT, whose probes and stores run in C, against 19,152: 1.079).
  Registered before its first game, on openings that no test had played: 23,424 games, score 0.557,
  **+39.4 Elo [+35.7, +43.2] at equal nodes** (SPRT H0 0, H1 5: accepted). Both sides were in fact
  played at 4,096 nodes a move, not at the registered budgets (correction below), so the figure is
  not one at equal time.
- **At equal 68000 time** (the re-check, 21 Dec 2026): the same commit, options and budgets, now
  with the exact node stop (3,244 against 3,500 nodes a move, checked before every chunk),
  registered before its first game as a fixed sample of 23,424 games on openings that no test had
  played: score 0.527, **+18.6 Elo [+14.9, +22.4]**. QSearchTT stays a gain at equal time on the
  A500, about half the figure first given; the release figure is corrected to this one, as the
  re-check's rule fixed in advance (its interval excludes +39.4).
- **Correction, 21 Dec 2026, after the release.** The self-play harness built the engines with the
  host build's poll interval of 1,024 nodes (`c/config.h`, `WILLI_POLL`), and the search looks at
  its node limit only when the count is a multiple of it: `go nodes N` stopped at the first
  multiple of 1,024 at or above N. 3,244 and 3,500 both became 4,096; over 294 positions of
  self-play, 3,244 and 3,500 nodes chose the same move as 4,096 in all 294. The match therefore
  compared QSearchTT on and off at equal nodes, and the 7.9 % more 68000 clocks a node that
  QSearchTT costs were not charged. The figure stands as measured, labelled "at equal nodes"; the
  release's claim "at equal 68000 time" was wrong. The harness now builds with an exact node stop
  and checks it before every match; the re-check at equal 68000 time gave +18.6 Elo [+14.9, +22.4]
  (above). The program itself is unaffected: the A500 build
  polls every 32 nodes and plays by the clock, and the ranking measures it in real games at 15 s a
  move.
- **Background:** the test that found it, on other openings, gave +36.9 Elo [+33.2, +40.7] (23,690
  games), also at equal nodes (4,096 a move each) for the same reason. At a 64 KB table and 10,000 nodes a move the option had lost (−3.8 Elo [−8.6, +0.9],
  Willi II; played at 10,240 against 11,264 nodes, a charge of 1.100 where 1.086 was registered),
  which is why the light profile left it out; with the larger table and the smaller
  budget QSearchTT reaches a depth with about a fifth fewer nodes (bench d4 40,019 against 51,099),
  more than its cost a node. A first registration of the same test played no game of the
  candidate: the self-play harness had not passed the option to the engine, and every pair of games
  was one game twice. That match was withdrawn, the harness corrected, and the test registered again.
- **Signatures:** the light builds searched with QSearchTT=true and the program's 256 KB table
  (`tests/signatures.json`, "Willi II.2 light"): bench d4 40,019 nodes 89c58a1c, d6 192,975
  ed43960b, d8 961,806 516fa8f2; benchnodes 5000 46,108 e6a82260 (WILLI_POLL 1,024) and 45,245
  6527025f (32: the A500 program); `build.sh` checks both builds with that option and the A500
  program on the 68000 model.
- **CalcSim Chess Amiga 500 2026.4:** `amiga/images/calcsim-chess-a500-2026.4.adf`, built with
  Debian's GCC 14.2.0-19 and binutils 2.44, byte for byte what `build.sh` builds under that
  toolchain. The image 2026.3 (the build image of Willi III.1's tree) was never tagged and is
  superseded; the name 2026.3 stays with its bytes.

## Willi III.1, 21 Dec 2026

Willi III.1 changes the full profile, the default for the 68020 and later and for hosts: PartialRoot
is on there as well (Willi II.1 light, below, has it in the light profile). When the clock or a
node limit stops an iteration, the engine plays the best root move that the stopped iteration
searched to its end above the previous best, where one was; Willi I and the light profile are
unchanged.

- **Against Willi III as released**, both the full profile, 100,000 nodes a move (about the
  68040's 15 s), registered before its first game, on openings that no test of PartialRoot had
  played: 2,752 games, score 0.530, **+21.1 Elo [+12.7, +29.5]** (SPRT H0 0, H1 5: accepted).
- **Signatures:** the fixed-depth bench is unchanged. `willi benchnodes 3500`: Willi III.1 36,892
  nodes 805fbf96; Willi III, the same build with PartialRoot=false, 76d33ee5, which `build.sh`
  checks with that option (and Willi II with it beside its own options). The UCI name of the full
  profile is "Willi III.1".
- **CalcSim Chess Amiga 500**, same nodes: the profile switch now sets PartialRoot from one rule for
  both profiles, so the A500 program's code changes and this tree builds another disk,
  `amiga/images/calcsim-chess-a500-2026.3.adf`. That image is the build image of this tree, not a
  release: the released disk stays 2026.2, rebuilt byte for byte from the tree of its release. The
  search is Willi II.1 light's, node for node: `build.sh` checks the program on the 68000 model
  against 2026.2's bench 4 (40a5932c) and benchnodes 5000 (3b734fee).

## Willi II.1 light, 21 Dec 2026

Willi II.1 light changes the light profile, the default for the 68000, the 68010 and the DIAB DS90,
and with it the engine of CalcSim Chess Amiga 500; the full profile (Willi III) and Willi I are
unchanged.

- **PartialRoot on** (UCI option PartialRoot): when the clock or a node limit stops an iteration,
  Willi used to play the move of the last iteration it had finished. In games with a node budget the
  last finished iteration ended at a median 61 % of the budget (quartiles 42 % and 79 %), so about
  two fifths of every move's nodes went into an iteration whose result was not used. Now, where
  the stopped iteration has searched a root move to its end above the previous best (at the
  iteration's depth, not in the iterative deepening inside the root node), that move is played;
  its expected reply is not known, so no ponder move is given. The rule is the
  "partial iteration" of Slate and Atkin's CHESS 4.5.
- **Against Willi II light as released** (20 Dec 2026), both the light profile with the
  A500's 256 KB table, registered before its first game at 3,500 nodes a move (the A500's 15 s)
  and played at 4,096 a move each (correction below), on the self-play set's openings from the
  19,475th on: 17,374 games, score 0.559, **+41.1 Elo [+37.1, +45.0]** at 4,096 nodes a move
  (SPRT H0 0, H1 5: accepted). The first test of PartialRoot (the
  same build with the option on and off) had played the openings up to the 19,477th, so the first
  three pairs replayed three of its lines; without them the score and the interval are the same
  (17,368 games).
- **Correction, 21 Dec 2026, after the release.** The self-play harness's engines stopped
  `go nodes N` only at the first multiple of 1,024 at or above N (Willi II.2 light, correction),
  so this match was played at 4,096 nodes a move on both sides, about 17 % more than the 3,500
  that the A500's 15 s buy. +41.1 Elo is PartialRoot's gain at 4,096 nodes a move; the re-check
  below measured it at 3,500. The program itself is unaffected: the A500 build polls every 32 nodes
  and plays by the clock, and the ranking measures it in real games at 15 s a move.
- **At 3,500 nodes a move** (the re-check, 21 Dec 2026): 3,500 nodes a move each with the exact
  node stop, checked before each batch of games, registered before its first game as a fixed sample of
  4,376 games on openings that no test had played: score 0.568, **+47.3 Elo [+39.0, +55.7]**.
  It was played from ac0fc4d with the rule on and off (PartialRoot), shown identical search for
  search to Willi II.1 light and Willi II light (400 positions, every iteration's output and
  move). The interval contains +41.1 and lies above 0, so by the rule fixed in advance the release
  figure stands as the one at 4,096 nodes a move, and this is the figure at 3,500.
- **Signatures:** the fixed-depth bench is unchanged (it never stops in an iteration). The new
  `willi benchnodes N` stops each bench position after N nodes, as seen every WILLI_POLL nodes
  where the clock is read: Willi II.1 light n5000 46,110 nodes bcf46fef (1,024, a default build),
  45,247 nodes 3b734fee (32: the DS90's configuration, the 68000 and the A500 program); Willi II
  light, the same builds with PartialRoot=false, b367ef3e and 31e6cf3d.
- **Same nodes**, CalcSim Chess Amiga 500: the board is built in memory and written with one dos
  `Write()` (README section "CalcSim Chess Amiga 500", with the measured time per move).
- **CalcSim Chess Amiga 500 2026.2, the released disk** (`amiga/images/calcsim-chess-a500-2026.2.adf`,
  SHA-256 in `amiga/images/SHA256SUMS`): the disk this tree builds, byte for byte, with Debian's
  GCC 14.2.0-19 and binutils 2.44-3; `build.sh` compares it under that toolchain, as for 2026.1.

## Willi III, 19 Dec 2026

Willi III changes the full profile, the default for the 68020 and later; the light profile (the
68000, the 68010, the DIAB DS90) searches as Willi II light did, node for node, and a little faster.
Each test was registered before its first game and played at equal 68040 time: each side got the
nodes a move that the same time buys on the 68040, by the clocks a node of the 68040 cost model of
`tools/m68k-run` (bench depths 4 to 7, geometric mean, every routine on, 1 MB table); the candidate
50,000 nodes a move; the openings of the self-play set, each with both colours; SPRT H0 0, H1 10,
alpha = beta = 0.05; Elo with its 95 % interval from the pair variance.

- **LazyEval on, margin 100** (LazyEval, LazyMargin): the evaluation without mobility and the king
  attack first, and the scan only where that value lies within 100 centipawns of the window
  (`docs/MEASUREMENTS.md`). The margin was chosen against Willi I at equal 68040 time, fixed samples
  of 2,000 games: 100 gave +189.2 Elo [+174.2, +204.9], 150 gave +171.9 [+157.6, +186.7] at the
  slower speed of the scan in C, about +189 converted to the assembly scan's speed: a tie, which the
  rule registered beforehand gave to the larger estimate, 100, the cheaper margin. Against Willi II
  as released (0.512 times its clocks a node): 2,726 games, score 0.721, +164.6 Elo [+153.5, +176.1].
- **Mobility and KingAttack off** in the full profile as well. At 50,000 nodes a move the two were
  worth about +21 Elo together (Willi II against Willi I with and without them: +241.3 and +220.1),
  but on the 68040 even the lazy scan makes a node 1.28 times as dear. Against the same build with
  them on: 2,130 games, score 0.536, +25.3 Elo [+13.8, +37.0]. The options remain; with both off,
  LazyEval has nothing to leave out.
- **Willi III (the full profile) against Willi II as released**, Willi III 50,000 nodes a move and
  Willi II 19,635 (0.393 times its clocks a node on the 68040): 2,726 games, score 0.738,
  **+180.0 Elo [+168.1, +192.2]** (SPRT: accepted).
- **Same nodes** (speed, every profile):
  - the lazy evaluation keeps the sums of its first evaluation (the C and the 68020-040 routine
    store them before the blend) and adds the scan's terms to them, where it once evaluated the
    whole position again in C: with mobility on, 2.4 % fewer clocks a node on the 68040;
  - reverse futility needs only the most valuable piece en prise: where the threat list is not yet
    built, the pieces are asked from the queen down and the first one en prise answers (the list is
    still built where a later rule asks for it): 2.2 % fewer clocks a node for Willi III on the
    68040, 2.1 % for the light profile on the 68000.
- **Incremental attack tables** (CHESS 4.5's, kept current by make and unmake) were counted on the
  bench positions and not built: about 45 probes and 18 changed entries a make, twice the entries
  with unmake, against 17 probes a node for the lazy scan they would replace (`docs/MEASUREMENTS.md`).
- **Signatures:** Willi III bench d6 195,172 nodes d263c620 (8 MB table), 195,480 nodes 2dea006e
  (1 MB); bench d8 be493a82. Willi II is the same build with the options Mobility=true
  KingAttack=true LazyEval=false LazyMargin=150, which `build.sh` checks against Willi II's
  signatures; Willi II light and Willi I are unchanged.
- **Clocks a node**, bench d4 to d7, 68040 cost model: Willi II 8,533 / 8,400 / 8,437 / 8,470;
  Willi III 3,259 / 3,290 / 3,318 / 3,360; Willi I 3,252 / 3,157 / 3,218 / 3,265. On the 68030
  Willi III takes 0.42 times Willi II's clocks a node. The light profile on the 68000 (the DS90's
  configuration): 19,485 / 19,980 / 20,444 / 20,956 -> 19,196 / 19,587 / 19,950 / 20,392.

Same nodes, 19 Dec 2026: the program's UCI name for the full profile is "Willi III" (the first
Willi III build still answered "Willi II"); reverse futility finds each kind's pieces by their count
instead of sorting the piece list first (68040, bench d5 and d6: 3,290 / 3,318 -> 3,270 / 3,292
clocks a node).

Same nodes, 21 Dec 2026: **CalcSim Chess Amiga 500 2026.1, the released disk**
(`amiga/images/calcsim-chess-a500-2026.1.adf`, SHA-256 in `amiga/images/SHA256SUMS`): the disk
this tree builds, byte for byte, with Debian's GCC 14.2.0-19 and binutils 2.44-3, and the one the
ranked games were played with. `build.sh` checks the image against its list and, under that
toolchain, compares the disk it builds with it; under another it prints the sum it built.

Same nodes, 20 Dec 2026: **CalcSim Chess Amiga 500** (`amiga/`, README section "CalcSim Chess
Amiga 500"): the light profile as an AmigaDOS program on a bootable disk for the Amiga 500 with
Kickstart 1.3 and 1 MB, its table 256 KB. On the project's A500 model, bench d4 at 342 nodes a
second, the start position at 244 over 60 s (250 with the display's bitplanes off).

- **Signatures:** Willi II light with a 256 KB table (`HashKB=256`), bench d4 51,099 nodes
  40a5932c, d5 111,562 40ec4ef3, d6 236,727 b1808478, d8 1,151,851 ada93897; the A500 program
  reproduces d4 on the A500 model and on m68k-run's 68000. Against the same engine with 64 KB, at
  fixed nodes, 300 games a point: +15 Elo [-18, +48] at 4,096 nodes a move, +28 [-4, +61] at
  16,384, +30 [+1, +60] at 65,536, +64 [+36, +94] at 262,144.
- **The clock** is read every 32 nodes on the 68000 and 68010 targets (`WILLI_POLL`, `c/config.h`),
  every 1,024 elsewhere as before: at 1,024 a search given 5 s took 5.4 s on m68k-run's 68000.
  The assembly quiescence had its own fixed 1,024; it now takes the build's interval
  (`QsEnv.poll_mask`). A search given 10 s took 11.2 s on the A500 model before, 10.1 s after.
- **The stack's floor** (`search_stack_floor`, `c/search.c`; set only by the A500 program, 72 KB
  below its start in a 96 KB stack): a search node below it is scored like a node at the ply
  limit. Without the floor, iterative deepening inside a node (IID) at depth 75-119 (lost endgames, where a
  15 s search goes that deep) stacked up to 528 KB on the 68000, and the program stopped in six of
  20 gate games. Above the floor nothing changes, node for node; every other target has no floor.
- **The node rate** is printed from integers (nodes times 1,000 over milliseconds), not from a
  `double`: the 68000 builds have no floating point (`tests/m68k/libc.c` stops a program that asks
  for it), so the UCI engine on the 68000 model stopped at its first `info` line with a time in it.
- `tests/m68k/libc.c` can leave its system calls to the program (`-DWILLI_SYS_EXTERN`, with an
  allocator: the Amiga's `AllocMem()`); `tools/elf2hunk.py` writes an AmigaOS load file from an ELF
  linked with its relocations and checks them against a second link at other addresses;
  `tools/mkadf.py` writes an AmigaDOS (OFS) disk with a boot block and reads it back.

## Willi II, 18 Dec 2026

Willi II gathers nine tested changes of play: evaluation knowledge, a first fit of the
evaluation's weights to game results, more selective search near the horizon, and better move
ordering. Each change was first tested on its own in self-play at 10,000 nodes a move, against
Willi I or on top of the changes of its own line accepted before it (each entry says which),
each opening of a generated set of balanced 8-ply lines played with both colours (SPRT with H0 0
and H1 10 Elo unless stated, alpha = beta = 0.05; Elo with its 95 % interval from the pair
variance). Each is a UCI check option. Willi II comes in two profiles, full and light, that
differ in which of them are on (below).

- **End-game terms of Willi I switched on together** (PasserKings, PawnEndings, KPK), against
  Willi I: 5,870 games, score 0.540, +27.8 Elo [+21.8, +33.8].
- **Mobility** (Mobility; safe squares per knight, bishop, rook and queen, after Slate and
  Atkin's CHESS 4.5), on top of the above: 13,634 games, +32.9 Elo [+27.8, +38.1].
- **Attack on the king** (KingAttack; attack units on the king's zone from the same scan,
  squared, with at least two attackers), on top of the above: 13,634 games, +15.1 Elo
  [+10.4, +19.8]. The three together at 50,000 nodes a move, against Willi I: 2,726 games,
  +99.8 Elo [+88.3, +111.4].
- **A first Texel fit of the weights** (TunedEval; `tools/texel.py`, after Österlund and Buro):
  piece-square tables split by phase, fitted to 2,753,154 quiet positions of 31,227 self-play
  games of Willi I that started from a tuning set of openings disjoint from the test set and
  from the Stockfish gauge's. Against Willi I: 13,634 games, +62.0 Elo [+56.7, +67.4]; at
  50,000 nodes, 2,726 games, +89.9 Elo [+77.9, +102.1] (SPRT H1 5). The fit covers the weights up to the tempo
  bonus; the Willi II terms after it keep their hand values.
- **Late-move pruning** (LateMovePruning) within 3 plies of the horizon, inside the threat
  policy (never a move that answers a threat, a check, a capture, a promotion or an advanced
  pawn push), against Willi I: 5,192 games, +28.8 Elo [+20.8, +36.8].
- **Reductions retuned** (StrongerReductions): the late-move-reduction table's divisor 2.5 -> 2.0,
  and the null move's reduction adaptive, R = 3 + d/4 + min(2, (eval - beta)/200), still verified
  (after Heinz), on top of late-move pruning: 13,148 games, +17.7 Elo [+12.7, +22.7].
- **Reverse futility** (DeepRFP) to 6 plies at 80 centipawns a ply; under a static threat the
  most valuable piece en prise counts as lost instead of vetoing the cut, on top of the
  reductions: 13,634 games, +7.4 Elo [+2.5, +12.3] (SPRT H1 5).
- **History2:** a bounded, aged history (after Winands et al.'s relative history) and a
  continuation history keyed on the last two moves (ContHistory; 1,179,648 bytes), against
  Willi I: 13,634 games, +10.2 Elo [+5.5, +14.9]; at 50,000 nodes, 2,726 games, +25.8 Elo
  [+15.2, +36.5].
- **QSearchTT:** the quiescence probes and stores the transposition table when not in check;
  search() takes the static evaluation from a table hit. On top of History2: 13,634 games,
  +35.5 Elo [+30.6, +40.5]; at 50,000 nodes, 2,726 games, +29.8 Elo [+19.5, +40.1].
- **Willi II (the full profile) against Willi I**, all of the above together, 50,000 nodes a
  move: 2,726 games, score 0.800, **+241.3 Elo [+227.3, +256.0]** (SPRT H0 0, H1 10: accepted).
- **Against Stockfish 11** (the official Stockfish 11 source compiled unchanged, bench
  5,156,767, used as a black box; Willi at 100,000 nodes a move, Stockfish 11 at 1/k of that,
  200 games a point, the Stockfish gauge's openings): Stockfish 11 scores 50 % at k = 11.6
  [10.7, 12.5] (Willi I: 20.1 [19.6, 20.6]), 173 Elo a doubling of k. At equal nodes Willi II
  scores 0.117 at 10,000 (-350 Elo [-442, -285]; Willi I -486 on the same 100 lines, -542 on
  the larger set it was measured with) and 0.013 at 100,000 (Willi I 0.007 to 0.013). At equal
  nodes Stockfish 11 stays far stronger: by about 600 Elo at 100,000 nodes by the ladder's fit, by about 350 in the 10,000-node match (`docs/MEASUREMENTS.md`).
- **Two profiles, because the 68000 counts clocks as well as nodes** (`c/config.h`
  `WILLI_PROFILE`, chosen by the processor a build is for; the UCI option `Profile` at start-up).
  Mobility and the king attack are computed in C, and with either on the 68k evaluation routines
  hand the position to the C: a node costs about three times Willi I's clocks on the 68000 and
  2.6 times on the 68040. The **full** profile has every change on and is the default for the
  68020 and later and for hosts; the **light** profile is the same without Mobility, KingAttack,
  QSearchTT and the continuation history, the default for the 68000, the 68010 and the DIAB
  DS90, and fits a machine of 512 KB in all (no continuation table, a pawn table of 1,024 entries, a 64 KB
  transposition table there).
- **Each profile against Willi I, at fixed nodes and at equal time** (50,000 nodes a move;
  equal time from the clocks a node of the processor models and the self-play value of a doubling
  of nodes at 50,000, measured for the purpose: +160.4 Elo [+147.2, +174.1]; estimates):
  - full: +241.3 Elo [+227.3, +256.0] at fixed nodes; at equal time about -20 on the 68000
    (3.09 times the clocks a node), +18 on the 68040 (2.63 times, by the cost model of
    `tools/m68k-run`), +103 on a host;
  - light, as it runs in 512 KB (64 KB table, against Willi I's 16 MB): 1,712 games, score 0.706,
    +152.1 Elo [+136.3, +168.5] at fixed nodes; at equal time about +147 on the 68000 (1.024 times
    the clocks a node, both with a 64 KB table) and +146 on the 68040.
  By these estimates the full profile, the default for the 68020 and later as decided for this
  release, gains nothing measurable over Willi I at equal time on the 68k processors; the light profile keeps
  nearly all of its gain everywhere. An assembly mobility scan would change that.
- **What the light profile keeps** was decided on the 68000 at equal time (each side given the
  nodes the same 68000 time buys, 10,000 nodes a move, 13,634 games each, registered rule: kept if
  above 0): History2 without its continuation table +16.7 Elo [+12.0, +21.4], kept; QSearchTT
  with the 64 KB table -3.8 Elo [-8.6, +0.9], left out (its probes and stores run in C and cost
  the 68000 about 9 % a node).
- **512 KB:** the light profile's 68000 build runs node for node on the 68000 model with 512 KB of
  RAM in all: program 323,300 bytes, table 65,536, stack at most 72,064 at bench depth 7, about
  63,000 bytes to spare. The light profile's figures above are measured in that configuration.
  What the 512 KB cost in play, light with the continuation history and a 16 MB table against
  light as it runs in 512 KB, 50,000 nodes a move: +44.5 Elo [+24.7, +64.6] after the first 314
  pairs (628 games) of a registered fixed sample of 2,000 pairs, which continues.
  *Correction, 21 Dec 2026:* the match did not compare what it was registered to compare. The
  self-play harness sent an option only when its value differed from the engine's declared
  default; ContHistory=true equals the full profile's default and was never sent, and
  Profile=light had switched the continuation history off, so both sides played without it. The
  2,000 pairs compare a 16 MB table with a 64 KB one in the light profile: +39.1 Elo
  [+30.7, +47.5]. What the 512 KB floor costs in full is not measured (`docs/MEASUREMENTS.md`).
- **Willi I from the same tree.** Willi II's reduction and reverse-futility steps, which had
  changed the search unconditionally, are options too (StrongerReductions, DeepRFP), so that with
  every option off the tree searches Willi I node for node; `build.sh` checks a Willi I build in
  both configurations against Willi I's signatures, and `tests/m68k/run.py` runs it with every
  routine beside its C on the 68000, 68030 and 68040, where the evaluation and the quiescence
  routines, which Willi II's terms bypass, are still compared with their C.
- **Memory, same nodes:** the pawn table's size is the build's (`WILLI_PAWN_ENTRIES`; the
  routines read its mask), the PV is kept as a triangle, the tree self-test keeps 16 plies of
  parent lists, and a table entry is 16 bytes as intended (a padding word had made it 20, so
  every table took 1.25 times its size). `tools/m68k-run` takes `--ram 512k`.
- Implemented, still off and not yet measured: PawnStructure, PieceTerms, TTEval.
- **Signatures:** full: bench d6 186,263 nodes 7dbf3747 (8 MB table), 186,507 nodes e62ee37b
  (1 MB); bench d8 427eb386. Light: bench d6 233,594 nodes 2e28cdbb (8 MB), 233,622 nodes
  b3d59257 (1 MB), 239,298 nodes b2f989cf (64 KB). Perft suite to depth 5 7b4f5cdc. Willi I's
  signatures stay in `tests/signatures.json`, and every tree reproduces them.

Same nodes, 18 Dec 2026: the full profile's mobility scan marks in bytes and multiplies in 16
bits, and runs as a routine of its own in assembly, 68000 instructions for both sets
(`ASM68K_MOBSCAN`; the routine and its C twin write the same raw counts, and the weights are
applied in C for both). Clocks a node of the full profile at bench depth 4: 68000 (the DS90's
configuration) 60,770 -> 45,246; 68040 8,533 -> 7,076.

## Willi I, 17 Dec 2026

The engine of CalcSim Chess NeXT and CalcSim Chess DS90 as they stand on 17 December 2026, and the
first release in this repository.

- **Search:** iterative deepening with aspiration windows, principal variation search, a
  transposition table of 8 MB (1 MB on the DS90), quiescence over captures and queen promotions
  with static exchange evaluation and delta pruning, staged move picking (table move, captures,
  killers, countermove, history), check extension, verified null move, reverse futility and
  futility pruning, late move reductions, and a threat policy under which no move that answers a
  threat is pruned or reduced.
- **Evaluation:** material and Michniewski's piece-square tables tapered between middle and end
  game; doubled, isolated and passed pawns; bishop pair; rooks on open and half-open files; king
  shield; mop-up; tempo. Off by default, each behind an option: threat moves, the kings'
  distances to passed pawns, safe checks, pawn endings, the KPK bitbase.
- **68k assembly:** nine hot routines (capture generation, the full generator, make and unmake,
  evaluation, attack test, gives-check, en-prise test, the exchange's attacker scan and its
  threshold test) for the 68020-040 and for the 68000, each switchable and each checked against
  its C on every call in an equivalence build.
- **Measured** (bench at depth 6, ten positions): 7,526 nodes a second on the emulated
  NeXTstation (68040, 33 MHz) with all nine routines; 367 nodes a second on the DIAB DS90-10
  (68010, 10 MHz) with all nine, 257 in C alone (`docs/MEASUREMENTS.md`).
- **Signatures:** bench d6 369,953 nodes d9cad803 (8 MB table), 370,311 nodes 0f00bca1 (1 MB);
  bench d8 1f5e20b3; perft suite to depth 5 7b4f5cdc (`tests/signatures.json` has the full set).

Same nodes, 17 Dec 2026: the engine and its routines run on every change on the 68000, 68010,
68030 and 68040 models of `tools/m68k-run` (`tests/m68k/`), in C, with each routine checked
against its C on every call, and with the routines alone.

Same nodes, 17 Dec 2026: the pawn structure (`pawn_fill`) in assembly, written with 68000
instructions for both sets, behind its own switch (`ASM68K_PAWNFILL`): the first routine of the
68000 baseline, 2.0 % more nodes a second on the exact 68000 model. `m68k-run --profile` and
`tools/m68kprof.py` give an exact profile by function.

Same nodes, 17 Dec 2026: promotions are made and unmade by the assembly routines (en passant and
castling still by the C); the generator saves in each routine only the registers it uses.

Same nodes, 17 Dec 2026: make and unmake for the 68000 and 68010 are written for those processors
instead of translated from the 68020-040 routines.

Same nodes, 17 Dec 2026: the board's fields that an undo record keeps (castle, en passant, fifty,
the keys, the sums, the pawn key, the rook files) lie together in the record's order; the 68000's
make and unmake copy them with one MOVEM each way.

Same nodes, 17 Dec 2026: the quiescence search in assembly (`ASM68K_QSEARCH`), 68000 instructions
for both sets; an equivalence build compares its whole tree (score, nodes, selective depth) with
the C's from every call of the search.

Same nodes, 17 Dec 2026: the capture generator for the 68000 and 68010 is written for those
processors instead of translated from the 68020-040 routine.

Same nodes, 17 Dec 2026: the exchange evaluation's attacker scan and threshold scan take 68000
forms for their piece tests, ray steps and small comparisons.

Same nodes, 17 Dec 2026: the en-prise test, gives-check and the attack test take the same 68000
forms.

Same nodes, 17 Dec 2026: a register convention for calls from routine to routine on the 68000
(`docs/ABI.md`); the exchange's threshold scan calls its attacker scan by register.

Same nodes, 17 Dec 2026: the quiescence calls the capture generator, make and unmake by register on the 68000.

Same nodes, 17 Dec 2026: the evaluation for the 68000 and 68010 is written for those processors
instead of translated from the 68020-040 routine; the quiescence calls it by register.

Same nodes, 17 Dec 2026: check information, the quiet legality test and the legality filter of the
generated lists in assembly, 68000 instructions for both sets (`ASM68K_CHECKINFO`,
`ASM68K_LEGALNIC`, `ASM68K_LEGALFILT`); the 68000 quiescence calls the legality test by register.
The filter is one C function for both generators (`legal_filter_c`), as it was the same code twice.

Same nodes, 17 Dec 2026: the 68000 quiescence orders its captures with 68000 forms (pointers,
byte cells, word operations).

Same nodes, 17 Dec 2026: the full generator for the 68000 and 68010 is written for those processors
instead of translated from the 68020-040 routine.

Same nodes, 17 Dec 2026: gives-check has a register entry on the 68000, which the quiescence calls.

Same nodes, 17 Dec 2026: the move picker's stable sort in assembly, 68000 instructions for both
sets (`ASM68K_SORT`).

Same nodes, 17 Dec 2026: the move picker's capture stage is one function (`pick_captures_c`) and in
assembly, 68000 instructions for both sets (`ASM68K_PICKCAP`).

Same nodes, 17 Dec 2026: the move picker's quiet stage is one function (`pick_quiets_c`) and in
assembly, 68000 instructions for both sets (`ASM68K_PICKQUIET`).

Same nodes, 17 Dec 2026: the 68000 threshold scan keeps less around its calls of the attacker scan.

Same nodes, 18 Dec 2026: the 68000 evaluation skips the phase blend's multiply and divide where the
phase is 24 or more.
