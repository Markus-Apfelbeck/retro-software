# Willi: history

How the engine came about, from the feasibility study of 13 December 2026 to Willi I on 17 December
and Willi II on 18 December.
The figures are measured ones; where a figure comes from an emulated machine, the text says so. The
engine's development name was CHESS040.

## 1. The question (13 December)

The project's NeXT exhibits run OPENSTEP 4.2 on an emulated NeXTstation Color Turbo (68040 at 33 MHz,
128 MB) and NeXTcube with NeXTdimension. The question was what a chess program written for that
machine could use: the 68040, its FPU, the megabytes of RAM, the DSP56001, the NeXTdimension's i860.
A feasibility study measured each before anything was built:

- **The 68040.** A plain C perft (0x88 board, legality by make and attack test) counted 27,700
  leaves a second on the emulated 68040, NeXT cc 2.7.2.1 with `-O2`.
- **The DSP56001.** The only documented path for a user program under OPENSTEP is the sound
  driver's DSP-message protocol. Its round trip is 1.215 ms, and a fixed 0.81 ms of it remains
  once the DSP has real work to do: worth a few dozen nodes of a designed engine. Evaluation,
  exchange evaluation and leaf work on the DSP lose outright; only coarse work of more than
  about ten milliseconds, a second searcher at the root or during pondering, could pay. (A first
  probe with the raw protocol hung whenever the DSP took longer than the driver's first poll;
  NeXT's *Reference* documents exactly that behaviour.)
- **The display.** A full redraw of a 2D board took 0.29 s on the NeXTstation Color, a one-move
  redraw 25 ms; a software-rendered 3D frame took about a second. The program therefore draws a
  flat board for play and a prerendered diorama for the 3D view.

## 2. The engine (14 December)

The engine was written in C89 from the design of the project's 6502 engine LEO and its Z80 engine
Xaver: the same search frame, the same threat policy, the same late-move-reduction table, the same
starting evaluation (Michniewski's tables), in a 0x88 board with piece lists. Its first search ran
at 1,715 nodes a second on the emulated 68040; a first round of speed work brought it to 4,370 by
the next morning, node for node the same search. Every step since has been checked the same way:
bench signatures, the perft suite, a tree self-test that compares the generators, the legality
filter and the board at every node, and an A/B test of the main search, its selectivity switched off, against plain alpha-beta.

## 3. Ports behind switches (15 December)

LEO's measured improvements were brought over one at a time, each behind its own UCI option and off
by default, so that the default search stayed the one that had been measured: the threat-move rule,
the kings' distances to passed pawns, safe checks, pawn-ending knowledge, the bishop pair's switch
and an exact KPK bitbase from the retrograde analysis written for Xaver. Each option has its own
bench signature in `tests/signatures.json`.

## 4. Speed (15 December)

A profile on the emulated 68040 (the kernel's own PC sampler, no instrumentation) found no single
culprit: a node cost about 7,970 cycles, spread over a dozen functions. The largest single gain was
a compiler switch: NeXT cc compiles position-independent code by default, and telling it that the
engine is a plain program gave 13.7 % more nodes a second. The rest was slow work: one ray scan
where there were three, rook counts kept by the board instead of a search of the piece list, a
capture generator of its own for the quiescence search, an exchange evaluation that remembers its
rays and stops as soon as the threshold is decided. Then nine routines went into hand-scheduled
68040 assembly, each first beside its C on every call:

| Step | Nodes a second (bench d6) |
|---|---|
| start of the day | 4,246 |
| position-independent code off | 4,827 |
| work cuts in generation, exchange and evaluation | 5,599 |
| capture generator and en-prise test in assembly | 5,942 |
| exchange evaluation's attacker scan in assembly, threshold test | 6,305 |
| evaluation's side sums without a multiply per term | 6,358 |
| make and unmake in assembly | 6,590 |
| full generator in assembly | 6,677 |
| evaluation in assembly | 7,034 |
| attack test and gives-check in assembly | 7,134 |
| evasion legality inline, 16-bit blend, threshold scan in assembly | 7,524 |

The emulated 68040 is the project's model of the processor (Motorola's instruction timings and a
model of its 4 KB caches), not the chip. On it, a change of a few instructions moves the whole
engine by up to about 4 % through cache placement, in either direction; a gain below about 5 % on
one bench is therefore not attributed to its step.

## 5. The DIAB DS90 (15 December)

The same C was built on a DIAB DS90-10 (68010 at 10 MHz, D-NIX 5.3) with the 1989 Diab D-CC, the
system's own compiler, run on the machine itself. Two findings shaped `c/config.h`: D-CC accepts
`unsigned long long` but makes it 32 bits without a warning, so the key generator runs on two
32-bit words there and gives the host's keys bit for bit; and every 32-bit multiply is a library
call of about 320 cycles, so the evaluation's blend multiplies 16-bit values where they fit. The
C alone ran at 257 nodes a second, node for node the host's search at a 1 MB table. A translator
then turned the 68040 routines into 68000 code for the D-NIX assembler; all nine passed the
equivalence build on the machine, and the program reached 367 nodes a second (+43 %).

## 6. One tree (17 December)

By then the engine existed in three copies: the development tree, the DS90's snapshot with a
patch step, and the NeXT application's sources. On 17 December the project decided that the 68k
machines share one engine, developed in the open in this repository, and named it Willi. Willi I
is the state the two shipped programs run; the DS90's patches became settings, and the copies stop
here.

## 7. The 68000 baseline (17 December)

The 68000 routines had been the 68040 routines translated: correct, but shaped for a processor with
a 32-bit bus, scaled indexes and cheap register saves. On the 68000 every long operand costs a second
bus cycle, a square index is shifted at each use, and saving and restoring eleven registers by MOVEM
costs about 200 clocks (Motorola, *M68000 Family Programmer's Reference Manual* and *MC68000 8-/16-/32-Bit
Microprocessors User's Manual*, instruction execution times). With the processor models of
`tools/m68k-run`, which count the 68000's bus cycles exactly, every step could be measured to the
clock on the same bench (depth 4, ten positions, 49,091 nodes), and an exact profile by function
showed where the clocks went (`docs/MEASUREMENTS.md`).

The work went routine by routine, by the size of the profile's entries, and each step searched the
same tree: the pawn structure into assembly; make and unmake written for the 68000, then the board's
undo state laid out for one MOVEM; the quiescence search into assembly; the capture generator, the
exchange's scans, the en-prise test, gives-check and the attack test written for the 68000; a
register convention for calls between routines (`docs/ABI.md`); the evaluation written for the
68000; check information and the legality tests in assembly; the quiescence's capture ordering in 68000
forms; the full generator written for the 68000; gives-check by register from the quiescence. The
search's clocks a node on the 68000 went from 25,027 with the nine translated routines to 19,968,
below the 20,000 set as the 68000 baseline's aim; the move picker's sort, its capture stage and its
quiet stage in assembly, a lighter frame for the threshold scan's calls and
the blend skipped at full phase then took it to 19,296. Two lessons from the way: converting a C body into assembly gains less than its share of the
profile suggests, because most of its time lies in the routines it calls; and a register convention
pays only for routines that fit its scratch registers, which the evaluation, written for it, was the
first to do.

## 8. The 68020 and 68030 measured (17 December)

Until then the project's processor models counted clocks exactly on the 68000 and 68010 and by a
cost model on the 68040; the 68020 and 68030, the processors of the Amiga 1200 and 3000 and the
Atari Falcon, ran Willi node for node but could not time it. On 17 December the project's
68020/68030 core got its cost model, built from the two processors' user's manuals (Motorola,
MC68020 User's Manual, 1984, section 9; MC68030 User's Manual, third edition, 1990, section 11),
and `tools/m68k-run` took it over. The first figures: the C at 11,918 clocks a node on the 68030
and the routines of the 68020-040 set at 9,299, a gain of 28 %, against 44 % on the 68040
(MEASUREMENTS.md). The routines had been scheduled on the 68040; the older processors are the
next target of the speed work.

The speed work on the 68020-040 set then started on all four processors with the rule of the
68000 baseline: a step is kept when it is node for node the C and measured faster. The first came
from the 68000 line itself: the capture generator written for the 68000 was faster on the 68020,
68030 and 68040 than the one written for them (MEASUREMENTS.md, "The 68020-040 set: speed steps").
The second made the first routine set for one generation: the 68020-030 set, the same routines
rewritten where the 68020 and 68030 pay for a form that costs the 68040 nothing (a long immediate
operand above all), so that each processor runs the forms that suit it from one generator.

## 9. Willi II (17 and 18 December)

The first measurement of Willi I against Stockfish put a number on the distance: Stockfish 11
scored 50 % against Willi I at 100,000 nodes a move when it searched 1/20 of those nodes, and at
equal nodes Willi I lost by 540 to 870 Elo. The twenty lost games that were analysed lost about
equally in the opening's first moves after the book, in single tactical moves and in the endgame.
The work towards Willi II went along four lines at once, each change behind its own option and
tested on its own in self-play before anything was combined:

- **What the evaluation knows.** Willi I's evaluation had no mobility and no attack on the king,
  the two terms that Slate and Atkin's CHESS 4.5 had already counted in 1977. Both were added from
  one scan of each piece's attacked squares, together with the end-game terms that Willi I had
  carried switched off since its first week.
- **What the weights are.** The hand weights (Michniewski's tables, round numbers elsewhere) were
  fitted to the results of 31,227 self-play games by Texel's method: a logistic link from the
  evaluation to the game's result, minimised over the weights (Österlund 2014; the same idea as
  Buro's statistical feature combination of 1995). The fit split every piece-square table into a
  middle-game and an end-game table, which the hand tables could not express. The opening
  positions of those games had been chosen as balanced with the help of the engine Stockfish 19,
  and so had those of the later games of Willi against itself that the second fit used. No score
  of that engine entered either fit.
- **Where the search looks.** Late-move pruning near the horizon, adaptive null-move reductions
  (Heinz 1999), a stronger late-move-reduction table and reverse futility over six plies, each
  bounded by the threat policy that Willi I had from LEO: a move that answers a threat is never
  pruned.
- **In which order.** A bounded history after Winands et al.'s relative history heuristic, a
  continuation history keyed on the two moves before, and a quiescence search that uses the
  transposition table.

Combined, the changes were worth +241 Elo against Willi I in self-play at 50,000 nodes a move,
about the sum of the single tests at 10,000 nodes. Against Stockfish 11 the equality point moved
from 1/20 to 1/11.6 of Willi's nodes: about +140 Elo against an engine that Willi had never been
tested against during the work, a little more than half the self-play gain. Stockfish 11 is still
several hundred Elo stronger at equal nodes, by the ladder's fit about 600 at 100,000.

The 68000 does not get the same engine for free, and neither, it turned out, does the 68040.
Mobility is a scan over every piece's moves at every evaluation, written in C; with it on, the
evaluation leaves its assembly routine altogether. A node then costs three times Willi I's clocks on
the 68000 and 2.6 times on the 68040, and at equal time that price eats what the two terms bring.
The rule that LEO and Willi I were built by, that a change is a gain only if it wins back the time
it costs, decided the form of the release: two profiles of one tree. The light profile, for the
68000 and 68010, leaves out mobility, the king attack, the table in the quiescence and the
continuation history, and is built for a machine of 512 KB in all, the floor of an Amiga 500; the
full profile has everything.
Measured at fixed nodes, the full profile is +241 Elo against Willi I and the light one, as it runs
in 512 KB, +152; converted to equal time with the measured value of a doubling of nodes, the full
profile comes to about -20 on the 68000 and +18 on the 68040, the light one to about +146 on both.
Two of the light profile's members were tested on the 68000 itself at equal time: the bounded
history stayed (+17), the table in the quiescence went (its probes cost more clocks than its smaller
tree saves with a 64 KB table).
An assembly form of the mobility scan, or a mobility updated with each move, would change that
balance; until one exists, by these estimates, the light profile is the stronger engine wherever
time is counted.
