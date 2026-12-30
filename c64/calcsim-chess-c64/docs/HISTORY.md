# CalcSim Chess C64 – 2026.4: history

How the program came about, from the first design note on 9 December 2026 to the release of LEO VII on
15 December. The figures are the measured ones; the Elo intervals are 95 % intervals of sequential probability ratio
tests (SPRT) in self-play unless a match is named. The book about the project's chess programs tells the same story at
length; this is the condensed record that belongs with the source.

## 1. The lineage

MicroChess was written by Peter Jennings for the MOS KIM-1 in 1976: a 6502 at 1 MHz with 1 KB of RAM, a board kept
as a list of 32 piece squares, a move generator walking each piece's directions, and an evaluation that counted what
each side could capture and lose. Its line reached the Intel 8080; the project found an incomplete 8080 copy,
CHESS51, on collector tapes of a PolyMorphic Poly-88, restored it after the 1976 algorithm as MicroChess for the
Poly-88, and completed it in 2026 as CalcSim Chess Poly-88: full FIDE rules, alpha-beta with iterative deepening,
quiescence, check extension, futility pruning, killer moves, Michniewski's piece-square tables, a small opening book
(`poly88/calcsim-chess-poly88/` in this repository). The same algorithm went on to the Datapoint 2200 and the Micral
N. On those machines the memory ran out before the strength did; the C64 was the first target with room.

## 2. Design and the first engine (9 December)

The aim was set on the morning of 9 December: for every exhibit of the museum, the best chess program the machine
can carry, published with its source. For the C64 that meant a stock machine with a 1541 and nothing else, the
graphics of a tournament diagram, an opening library, and Elo as the measure. In the afternoon the target became
concrete: Quirkafleeg (Anders Strange, 2026), a current chess program for the stock C64, to be beaten in a match. Its
key layout was adopted as a convention the same day, so that its players would feel at home.

The design note chose a native 6510 engine over a translation of the 8080 code and kept CalcSim Chess Poly-88 as the
oracle: the first 6510 engine, B0, had to search exactly the same trees. It did so the same afternoon: perft 24 of
24, and on 36 positions at depths 2 and 3 the same move, score and node count as the 8080 (102,608 nodes at depth
3). At equal machine time the 6510 at 0.985 MHz searched 182 nodes a second against the 8080's 127 at 1.84 MHz.

## 3. The first night: from the oracle to a modern search (9-10 December)

From B0 on the engine was allowed to diverge, under one rule: every change that could alter a move had to win an
SPRT in self-play, at 5 s a move in those first days. The steps that were kept:

| Step | Gain |
|---|---|
| repetitions in the search are draws (with 32-bit Zobrist keys) | +28.2 [+11.0, +45.6] |
| quiescence pruning (delta margin, the defended-lesser-piece rule) | +37.3 [+16.7, +58.1] |
| staged move generation (captures first) | +13.8 [+3.1, +24.5] |
| reverse futility pruning | +42.2 [+20.3, +64.6] |
| late-move reductions from a logarithmic table | +45.0 [+22.0, +68.4] |
| the transposition table | +10.3 [+2.0, +18.6] |
| passed pawns, checks at the quiescence frontier, the whole move time, the history heuristic | +27.4 [+10.3, +44.6] |

Many were rejected: principal variation search lost in every form tried (−23.2 at its last test), late-move pruning
lost 37, countermoves and killers kept between searches showed nothing at the depths a 1 MHz machine reaches. The
1541 got a job too: its own 6502 and 2 KB ran a helper program that served a deeper opening book from the disk.

The first matches against Quirkafleeg beta 11 were sobering: 0 of 20 for the early engine, and in a later match of
80 games the build of the second evening still stood at −209 Elo.

## 4. LEO I (10 December)

On 10 December the engine's releases got names: LEO I, then LEO II and so on. LEO I was cut after a code-efficiency
pass that searched the same trees with 27.1 % fewer cycles a node, worth +60.3 Elo [+40.6, +80.5] at 15 s (about one
Elo point per per cent of speed, as a time-odds measurement had predicted). It added the conversion package (the
mop-up of a lone king and a pressure against the 50-move rule when ahead: 45 of 50 won positions converted), a clock
check at every node, the title screen and the 1541 helper. Against Quirkafleeg beta 11 it stood at −231 [−260, −204]
over 800 games on a held-out set of openings, used once.

## 5. The interface, and LEO II that was never released (10-11 December)

The evening of 10 December went to the interface: a new board ("light oak", without the fill sprites of the first
design, which cost the search 6-7 % of its cycles), the last move and the hint marked on the board, the thinking
information, statistics after a game, the player's name on the title screen and a score file on the play disk. The
rule from then on: no interface change may cost the search more than 0.05 % of its cycles a node. The engine work of
that night (a verified null move after David-Tabibi and Netanyahu 2002, a third table slot) gave no verdict, and the
planned "LEO II" became LEO III when it took the next real gains.

## 6. The table defect and LEO III (10-11 December)

The MSX edition's engine, ported from this one and held to the same trees node for node, found a defect that had
been in every build with a transposition table: the routine that stored an entry took its bound from the wrong byte,
and part of the score's high byte also landed in the entry's age bit. The fix alone lost (−8.5): the other prunings
had been tuned with the defect present. LEO III carried the fix with two gains that paid for it: the Texel-tuned
tapered evaluation (+79.5 [+56.5, +103.3]; middle-game and end-game tables fitted on 81,126 quiet positions labelled
by Stockfish as a black box) and the root's aspiration window (+15.8 [+6.5, +25.1]). Against Quirkafleeg beta 11:
−203 in 40 games. Half of the losses were tactics within four plies; those 14 positions became the tactical set in
`tests/`.

## 7. LEO IV (11 December)

A screen of transposition-table schemes found the one that let the corrected bounds pay: bounds cut off at any
window, exact entries only at a null window, and a replaced entry kept in the second slot (+15.2 [+6.1, +24.3]). LEO
IV, with it and another speed round, was +31.6 [+17.8, +45.5] over LEO III and scored −127 in 40 games against
Quirkafleeg. The day's largest miss was a refit of the evaluation that won +46.5 on one base and lost 61 on the
next.

## 8. LEO V and V.1 (11 December)

Static exchange evaluation in the capture search, which had cost too much depth on the first try, now gained +35.6
[+20.9, +50.5]; with it LEO IV drew level with Quirkafleeg beta 11 in a 40-game match (an even score; LEO IV
without it had scored −127 [−254, −27] in 40 games). LEO V added null-move pruning from depth 2 (+12.9), a stronger mop-up, speed
work that kept the trees, and the 15 s level as an average with a bounded debt. The gliding pieces gave their bytes
to the engine. LEO V.1 turned pondering on by default (+12.2 [+4.3, +20.2] with pondering) and tuned the increment
level "15 minutes + 10 seconds" for matches under an arbiter.

## 9. LEO VI (12 December)

A speed bundle (a sentinel board, SBX steps for the rays, an inline move pick) and a ponder search that takes the
expected reply from the transposition table (+18.3 [+8.2, +28.5]) made LEO VI +33.0 [+18.9, +47.2] stronger than
LEO V.1. The program's move time now ends when its reply is on the board, and NTSC machines count their real frame
rate. A 100-game rehearsal against Quirkafleeg beta 11 under the announced match conditions (15 min + 10 s, books and
pondering on, emulated PAL machines with a 1541) ended 44 of 100, −42 Elo [−108, +21], and the public match was
postponed.

Correction, 20 December 2026: both programs were to think on their opponent's time. A fault in the project's
match program gave Quirkafleeg only about three quarters of that time (share 0.78; CalcSim Chess 0.99). The
result favours CalcSim Chess by an unknown amount and does not show which program is stronger. The games stay
public. Follow-up, 20 December 2026: a repeat of a shorter series with the fault repaired (198 scored games
of 200, two void, at 15 s per move, LEO VII against Quirkafleeg v1.0.4) scored 0.075 points a game less for
CalcSim Chess than with the fault (95 % interval: 0.161 less to 0.011 more); this series has not been
repeated.

## 10. LEO VI.1 (12-13 December)

The code window was full. Moving the clock, the hint and the statistics' counting into a resident block at $8C80 made
room, and three changes went in, each measured alone and then together at a time control like the match's:

- the check extension only for checks whose piece cannot simply be won, or discovered checks;
- a middle-game penalty for pushing the pawns in front of the castled king;
- the static exchange evaluation through attacker lists built once per call (the same trees, about 3 % faster).

Together they were +13.2 [+4.8, +21.5] over LEO VI in 4,332 games. The bishop pair, which looked best on every test
position, lost 9.4 Elo over 4,194 games and stayed out.

There was no room left for both the new search code and the 1541 helper. The museum's exhibit took the stronger
engine: on 13 December the C64 exhibit switched to LEO VI.1 without the co-processor, with the opening books in RAM
unchanged. The full release tests passed on PAL and NTSC: twenty boots from the play disk, the key and notation
tests, a reference game through the interface, the 506-ply game, the score file and the statistics, and two 6-game
matches at 15 s a move whose clocks stayed at 13.3 and 13.4 s a move on average. That set is release 2026.1.

## 11. LEO VII (13-15 December)

LEO VII is LEO VI.1 with ten steps, sorted here by the test that kept each:

- **Kept after a self-play test that gained:** the kings' distances to each passed pawn's stop square in the end
  game's passed-pawn term (the defender's king counts twice); no late move reduction for a quiet move that threatens
  a capture winning material; and the checks of a futile node one ply from the horizon searched instead of pruned.
- **Kept after a self-play test that showed no loss:** pawn-ending knowledge, the pawn count and the rule of the
  square in endings of kings and pawns alone.
- **Kept after a check that the search stays the same, node for node:** a cache for the passed-pawn term across king
  moves; the attack geometry from one table of the 0x88 board (SATK) in the exchange evaluation and in the threat test,
  with faster attack tests built on it; the exchange evaluation's two most-read cells in zero page; and the late move
  reductions' table read as thresholds.

A pawn shield for the castled king was tried in this round and is not in LEO VII. The 15 s level gives 14.0 s of
credit a move instead of 13.5 s, with the bound of 14.8 s a move on average and 32 s for one move unchanged. The
release tests of 2026.1 ran again on the LEO VII play disk and passed, the two 6-game matches at 15 s a move among
them: own clock 13.65 s a move on average (PAL) and 13.82 s (NTSC), at most 31.82 s for one move. That set is release
2026.2.

## 12. LEO VII.1 (16-19 December)

Two reviews of the code, not a lost game, found what LEO VII.1 corrects. A port of the engine to other machines
noticed that the first iteration of each search read two cells of the root's frame that nothing wrote: on the C64
their bytes came from the load image and from the power-on RAM, while the test harness, with its zeroed memory, had
always searched with zeros there. The difference was one node in 31,319 on eight positions at depth 4, confined to
the first iteration, but on a real machine it depended on whatever the RAM held. A reading of the move generator against the
FIDE Laws found the second: every double pawn step set the e.p. square, so a position repeated after a double step
that allowed no e.p. capture did not count as the same position, and a threefold claim could come one ply late. Both
are corrected: the search zeroes the two cells at its start, and the e.p. square is set only when an enemy pawn
stands beside the pawn that moved. A third, smaller correction came with the first: the passed-pawn term kept between
positions now records the side to move it was made for, since the pawn endings' rule of the square depends on it.

The corrections were measured against LEO VII for a loss, not for a gain. The first run of 6,698 games at 24 s a move
ended at −6.5 Elo [−12.8, −0.3]; the second, with another seed and the same length, at +0.1 [−6.0, +6.1]. By the rule
set before the second run (a second loss would have kept them out), the corrections went in.
Against Quirkafleeg C64 v1.0.4, the match form of LEO VII.1 then scored 167 of 300 games at 15 minutes and 10 seconds
a game: +40 Elo [+4, +76], one measurement at one time control.

Correction, 20 December 2026: both programs were to think on their opponent's time. A fault in the project's
match program gave Quirkafleeg only about three quarters of that time (share 0.77; CalcSim Chess 0.99). The
result favours CalcSim Chess by an unknown amount and does not show which program is stronger. The games stay
public. Follow-up, 20 December 2026: a repeat of a shorter series with the fault repaired (198 scored games
of 200, two void, at 15 s per move, LEO VII against Quirkafleeg v1.0.4) scored 0.075 points a game less for
CalcSim Chess than with the fault (95 % interval: 0.161 less to 0.011 more); this series has not been
repeated.

The corrections cost 52 bytes, more than LEO VII's code window had left, so the program forms now unroll only the
rooks' attack rays and the bot form none; the search stays the same, node for node. The release tests ran again on the
LEO VII.1 play disk and passed; that set is release 2026.3, and this folder holds its source.

## 13. LEO VII.2 (19-20 December)

LEO VII.2 is a speed release with three corrections. The analysis of LEO VII.1's lost games had shown that its tactical and end-game errors
were errors of depth, not of pruning or of missing knowledge: at 15 s a move the program reaches a mean depth of about
3.3 in those positions, and four times the time recovered far more of them than any rule did. Three lines of work ran
side by side, each measured against LEO VII.1 in self-play only (a project decision for this cycle).

- **Speed with the same search.** Every part changes only how many cycles a node takes, never which nodes are
  searched: the same move, score and node count on 918 gate positions and the bench, checked for each part alone and
  for every form. The largest single gain came from unrolling the move generator's capture loop (up to 16 copies, with
  no count and no end test); others reorder the exchange evaluation's attacker filter so that a slot no piece can use
  is rejected after 15 cycles instead of 30, scan only the slots that can hold a pawn, keep each pawn's file and rank
  for the passed-pawn test, list the passed pawns so that a king move does not test every pawn again, read the king
  distances from a table, and move the hottest cells into zero page. At fixed depth the match form's engine needs
  3.4 % less time on the bench, 3.8 % on 150 middle-game positions, 5.7 % on 600 positions from real games and 10.7 %
  on 83 end-game positions; the bot form's 2.6, 3.1, 4.6 and 8.5 %. The room for the unrolled loops came from three
  memory moves that change no behaviour: the game's cells into the unused tail of the killer table, the type-ahead
  queue into unused engine cells, and parts of the move notation out of the code window.
- **A list of moves not to repeat.** The online bot is deterministic, and so are many of its opponents: 34 of its
  lost games had repeated an earlier loss's first error, in 17 positions. The bot form now takes 16 of those moves
  (the 17th is a book move, tested separately) out of the root list in exactly those positions; every other search is
  unchanged. Over 6,698 self-play games the list measured −2.7 Elo [−8.0, +2.6], which the pre-registered rule reads as
  no loss. It only acts in positions the bot has already lost from, so self-play cannot show a gain.
- **End game and time.** A time-management change (more time in the end game and after the best move changes) used
  4.6 % more time for no measurable gain: −0.5 [−6.2, +5.3] over 6,698 games, not adopted. No end-game knowledge was
  added, since none of the measured error classes was short of knowledge rather than depth.

Two candidates from the loss analysis, a penalty for an early king move and one for an early queen move, and a cheaper
passed-pawn term in the quiescence search are not in LEO VII.2: the two penalties were still being measured when it was
cut, and the test of the passed-pawn term had not started. A book reply against 1.e4 d5 had shown no difference.

The release matches were registered before their first game and played to a fixed length at the 15 s level, both
programs with the same emulated time: against LEO VII.1, 1,039/2,000 (+755 =568 −677), +13.6 Elo [+1.9, +25.2] over
2,000 games; against LEO VII, 517.5/1,000 (+378 =279 −343), +12.2 Elo [−4.1, +28.5] over 1,000 games, an interval that
still holds 0. LEO VII.2 as a whole gained on LEO VII.1 at equal time, by about what its speed predicts (twice the time
is worth about 160 Elo in this self-play; LEO VII.2 needs 3-10 % less of it). The build that played also carried the
avoid list, so the match does not measure the speed alone. These are self-play figures; no game against another
program was played for LEO VII.2.

Between these matches and the release an independent review of the engine found three defects, all of them old. The
repetition test looks up the game's earlier positions by their distance from the search's root, and a search on the
opponent's time starts one ply later than the game's record: every look-up landed on a position with the other side to
move. The program could therefore not see, while pondering, that a move repeated the game's position, and after a
correctly guessed reply it played that search's move. The search also did not know the fifty-move rule, and the
evaluation took a lone bishop for an advantage of about three pawns. All three were corrected (calcsim #4516, #4517)
before the release and after the two matches above, whose figures therefore belong to the build without them. The
corrections change nothing where the defects could not act: on 1,918 gate positions the move, score and node count are
the same except on 22, each with a draw by one of the two rules in its tree. Against that build, at the same level and
with pondering on, the corrected one scored 2,020/4,000 (+1,465 =1,110 −1,425), +3.5 Elo
[−3.6, +10.6] over 4,000 games. The interval holds 0 and excludes a loss of 10 Elo, the bound set before the match.

The release tests were run again on the corrected build, all of them, on the bytes that are released.

## 14. The disk (20-21 December)

After the release of LEO VII.2 the program's use of the disk was examined on its own, without the engine: the
statistics overlay and the score file that the exhibit loads and writes after every game. The method was the release
gates' own, the true 1541 of the project's emulator, with copies of the play disk given one fault each (a file's block
unreadable, the BAM's, the directory's, every block, the disk write-protected or taken out) and with the disk changed
for another one at fixed moments of the save: a foreign disk with another ID, one with the play disk's ID, and a
second play disk.

Two kinds of fault came out. A read error in the middle of `CHESS64.SAV` hung the machine for good: the KERNAL's
`LOAD` waits for the drive without end, and only the STOP key, which the program's interrupt routine did not scan,
would end it. The same disk hangs a plain `LOAD` from BASIC on a second emulator with Commodore's ROMs, so the defect
was the program's reliance on the KERNAL, not the emulator. And a disk changed between two files of the save was
written to as if it were the play disk, because the 1541's DOS trusts the BAM it has read until it is told to read it
again: the new disk got the old one's BAM and directory block, and a disk with the play disk's ID lost the entries of
its own files.

Release 2026.5 answers both (calcsim #4674): the program's interrupt routine presses STOP itself when a load has run
past a limit far beyond any sound load, and before each file the save writes the program reads the drive's own record
of a disk change, the flag the 1541's DOS sets whenever a disk body passes its write-protect sense. A change while a
file is open for writing stays beyond any program's reach, as on any 1541: the disk must not be changed while the
drive's light is on. The engine was not touched; every form but the exhibit is 2026.4's byte for byte.

The first form of the check did not reach the release. It had the drive read the BAM again ("I0") before every file
and compared the disk's name and ID, and over 147 cases on PAL and as many on NTSC it lowered the harmed disks from 94
to 33; but in 7 of the 294 runs it harmed a disk that 2026.4 had left alone at the same moment, and the release was held
until each of the seven was understood and fixed. Traced one by one, with the drive's jobs, its write gate
and the DOS's flag printed every eighth of a frame, they came apart into two kinds. In three the disk was changed
while the check's own "I0" read, or just after it: the read clears the DOS's flag, a copy of the play disk has the
same name and ID, and the next OPEN took the new disk for the file. In the other four the measuring tool itself was
at fault: its moments "n frames into the save" started where it first saw the program counter in the overlay, which
in 2026.4 happened 32 frames later than in 2026.5, so the "same" moment fell into another part of a write. The tool
had also counted every changed file as a hang (calcsim #4746). The second form reads the flag itself, one byte and no
disk access, and so leaves the save's timing as 2026.4 had it, to within 3 ms. Counted from the save's first OPEN in
both builds, it harms no disk that 2026.4 left alone, neither in the 294 runs nor at any of 244 moments 0.2 s apart;
the harmed disks fall from 87 to 42, and the hangs from 3 to none.

## 15. LEO VII.3 and LEO VII.4 (20-21 December)

The analysis of LEO VII.2's lost games pointed at depth again, and at two places where the search spent its nodes
badly. A capture whose exchange loses, a piece worth more than its victim taken onto a defended square, was searched
before the quiet moves, in the order of the victim's value; and the transposition table, 512 entries, was full long
before a search at the match level ended. Each became a step with its own switch, screened alone against LEO VII.2
in self-play, pre-registered, by a sequential test that stops at its first verdict:

- **S1, losing captures last** (`FSEEO`): such a capture now waits until the quiet moves have been searched. To make
  room in the bot form, code that no path of the C64 forms reaches was left out (`FROOM`), with the same trees.
- **S2, twice the table** (`TTNB` 2): a second bank of 512 entries. The room for it came from two places: the game
  record's move texts, twelve pages, which now keep one byte a ply and write each text when it is shown, and two pages
  of the Zobrist key tables, which had held entries for four piece codes that do not exist.

Both screens ended for the step. LEO VII.3, LEO VII.2 with S1 and S2, was then measured against LEO VII.2 at a fixed
length set before the first game, at the match level (an average of 1,440 ticks, 24 s, a move, at most 60 s for
one, pondering on both sides): 3,132.5/6,000 (+2,426 =1,413 −2,161), +15.4 Elo [+8.1, +22.6]. LEO VII.3 was not
released; the next step was already being screened.

The third step, T, changes the evaluation and not the search. The piece-square tables of LEO VII.2 are fixed: a knight
on f5 is worth the same whether the pawns leave it a square no enemy pawn can drive it from or not. Before each search LEO VII.4 now makes the knight's, bishop's, rook's and queen's tables anew from the
root's pawns and kings: the squares each piece reaches past the pawns, the squares near the enemy king, and outposts
(on the fourth to sixth rank, defended by an own pawn, beyond the reach of the enemy's pawns), each counted with a
weight. The weights were fitted offline by least squares on quiet
middle-game positions of the project's own engines' games, whole games held out, and then left alone; the search reads
the tables as before and pays nothing a node. Making them costs about 150,000 cycles a search, 0.15 s, paid on the
clock like everything else: 0.6 % of the average 24 s. Their RAM, and the
code's, came from keeping the game's keys as a ring of 256 positions instead of the whole game.

Two forms were screened against LEO VII.3 side by side: the tables made at the root (T), and as its control a plain
refit of the fixed tables on the same positions (C), to see whether the new weights alone did the work; both screens ended for the change, and the registration sent the one with the
higher estimate, T, to a confirmation on openings neither had played. A screen's estimate is biased upwards by its own
stopping rule, so only the confirmation is reported: LEO VII.4 against LEO VII.3, 696.5/1,228 (+563 =267 −398),
+47.0 Elo [+29.8, +64.4], at the verdict of the pre-registered test (SPRT [0, 5]) after 614 pairs. These are
self-play figures between versions of one engine; no game against another program was played for LEO VII.4.

LEO VII.4 is in the match and bot forms of 2026.6. The exhibit has one byte free in its code window and its score file
reads the move texts whose pages the second bank takes; it keeps LEO VII.2 until room is made (calcsim #4757). The
public engine carries VII.4 as `LV` 74; its match and bot forms are the development tree's builds byte for byte, and
its test core searches the measured core's trees on the bench and on 918 further gate positions.

## 16. LEO VII.5 (21-22 December)

LEO VII.4's weights for the tables made at the root had been fitted beside fixed piece-square tables that dated from
before them. The next step fitted everything of that kind at once: the middle-game and end-game tables, the piece
values and the root weights, on 103,847 quiet positions from 4,224 of LEO VII.4's own recorded test games. The label
of a position was Stockfish 19's judgement at 20,000 nodes, and a ridge held the fit near the old values. On LEO's
own opening lines held out of the fit, the loss as built fell by 3.3 % [2.2, 4.4]; on its ranking games against other
programs, never trained on, by 2.1 % [1.2, 3.0].

Two things were found before any game counted. The queen's terms added up to more than the one byte a square has: 5 of
3,000 positions came out 256 points off when the engine was compared with the fit. Part of her weight moved into her
value, and the assembler now checks every piece's bound. And against the results of earlier games with other programs,
instead of Stockfish's judgement, the refit was slightly worse than LEO VII.4 (loss +0.35 %). A gain in self-play alone
was therefore not to be enough for a release.

The screen (SPRT [0, 10]) passed at 784 pairs, +22.4 Elo [+7.3, +37.6]. The confirmation (SPRT [0, 5]) on opening lines no
LEO version had played passed at 989 pairs, 1,076/1,978 (+855 =442 −681), +30.6 [+17.1, +44.3]; all 1,472 pairs delivered gave +29.8
[+18.6, +41.1]. Then both versions met Willi III.2, the project's 68000 engine, at a fixed 3,300 nodes a move, 4,000 games
each on the same 2,000 opening lines: LEO VII.4 scored 2,094.5/4,000 (+1,779 =631 −1,590), LEO VII.5 2,177.5/4,000 (+1,834 =687 −1,479);
the difference is +14.5 Elo [+1.4, +27.6]. The rule had been set before the first game: the interval of the
difference must lie above −20 and reach above 0.

Three other ideas of these days did not make it: pruning late moves lost in its screen (−26.6 Elo [−47.0, −6.4], 432
pairs); using the transposition table's scores as the evaluation made LEO's trees larger, and returning scores outside
the window saved at most 1.3 % of the time, so neither was played.

LEO VII.5 is `LV` 75 of the public engine, in the match and bot forms of 2026.7, which also draw the castled rook on
its new square (calcsim #4775). The exhibit keeps LEO VII.2.

## 17. LEO VIII NN8 (23-24 December)

Until LEO VII.5 every term of the evaluation had been thought of by a person and only its weight fitted. LEO VIII turns
that round: a small network sees nothing but which man stands where, and what the squares are worth to each other it
learned from 2.7 million positions, as Stockfish 19 and Rebel 17 judged them. Of the 2,717,016 positions it learned
from, 79.1 % come from games of the project's own programs against themselves and each other. 6.5 % come from games in
which other programs played, most of them of the project's ranking: 4.1 % from games with Quirkafleeg, 2.4 % from games
with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, with
1.7 % of all positions, were between two other programs. The remaining 14.3 % lie one or two random moves beside a game
position; from which game was not recorded (shares rounded). (Corrected on 29 December 2026.)

The question was whether 1 MHz can pay for it. The first forms were computed by the computer that ran the test, at the
same number of nodes for both sides. They showed how much there was to win, and that such a figure is not strength: on
the machine every sum costs time. So the network was cut to what a 6510 does well. No multiplication; sums of one byte;
one ramp for all; two views that share their weights; and it is asked only where material and the last answer on the
way leave the decision open. In the program's own code, and paying for it, the network with the count of material scored
52.92 % [50.92, 54.93] in 2,000 games against the same search with LEO VII.5's evaluation.

A second form kept the whole hand-made evaluation and added the network to it. It scored 53.87 % [51.85, 55.90] against
the same reference. The two were not played against each other and their intervals overlap widely. A rule written down
before the second match was sent out asked for a clear lead of the larger form, because it leaves less memory for speed;
the lead was not that large, so the smaller form went on. (The margin had been raised after the first match's result was
known and before the second had a game.) The other one waits for the next version.

Not every step helped. A network trained further on more games was no better in 2,000 games, and searching less deep
where the table knows no move gained nothing in 4,000. Neither is in the program.

## 18. LEO VIII.1 NN8

LEO VIII.1 thinks what LEO VIII thought, only sooner. The network and the search stayed as they were; twenty small changes to the inner loops, sixteen of them first used on the C128, took about
3.6 % of the time away, and the clock learned to spend what earlier moves had saved. Such steps are checked without a game: at the same depth the move, the
score and the number of nodes have to be the same.

A gain so small is hard to see on the board. The match against 2026.8 was therefore laid out for 10,000 games, and the rule was written down before
the first: released at half the points or more, called stronger only if the whole 95 % interval lies above one half. It scored 51.79 % [50.95, 52.59],
+12.4 Elo [+6.6, +18.0]: a small step, and the whole interval lies above one half.

## 19. What the method was

- **Identity before strength.** A change meant to make the engine faster must leave the bench unchanged: the same
  move, score and node count on every position at a fixed depth. Such a change needs no games; its value is its
  speed (about one Elo point per per cent).
- **Every strength change wins an SPRT** against the current reference, at a stated time control, with a pre-stated
  rule for stopping. Screens on single positions decide what is worth testing, never what is kept.
- **Release gates on the real program**, not on the bare engine: boots, keys, the clock on PAL and NTSC, the long
  game, the disk.
- **Against the rival only as a black box:** its keyboard and its screen, at equal conditions.
