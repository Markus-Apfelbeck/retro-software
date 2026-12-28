# Willi: measurements

The figures behind the engine's design. Machine time is the emulated machine's own clock. The NeXT
figures come from the project's emulated NeXTstation Color Turbo (68040, 33 MHz; Motorola's
instruction timings and a model of the 4 KB caches), the DS90 figures from the emulated DIAB
DS90-10 (68010, 10 MHz). Bench: the ten positions of `uci/main.c` to a fixed depth, search time
only.

Node budgets: until 21 Dec 2026 the self-play harness's engines stopped only at the first multiple
of 1,024 nodes at or above the budget (`CHANGELOG.md`, Willi II.2 light, correction), so on both
sides 3,500 nodes a move were played as 4,096, 10,000 as 10,240, 50,000 as 50,176 and 100,000 as
100,352. The budgets below are the registered ones where not stated otherwise; every test between
equal budgets was played at equal nodes, at the budget as played.

## Speed by machine (Willi I)

| Machine | Build | Bench d6 | Cycles a node |
|---|---|---|---|
| NeXTstation Turbo, 68040 33 MHz | NeXT cc 2.7.2.1 `-O3 -fomit-frame-pointer -m68040`, static objects, nine routines | 7,526 nodes/s | about 4,390 |
| DIAB DS90-10, 68010 10 MHz | D-CC `-O`, `-DDNIX`, C only | 257 nodes/s | about 38,900 |
| DIAB DS90-10 | the same with the nine 68000 routines | 367 nodes/s | about 27,200 |

The DS90 needs about six times the NeXT's cycles for each node of the same search: 32-bit
operations take two bus cycles on the 68000 family's 16-bit bus, a 32-bit multiply or divide is a
library call (about 320 and 640 cycles), and D-CC's code is plainer than gcc's.

## Where a node's time goes on the 68040

A profile of the NeXT build with all nine routines (bench d8, a profiling build at 4,710 cycles a
node; the kernel's PC sampler, 64 Hz, 14,982 samples):

| Function | Cycles a node | | Function | Cycles a node |
|---|---|---|---|---|
| capture generator (asm) | 515 | | en-prise test (asm) | 348 |
| evaluation (asm) | 474 | | move picker | 244 + 82 sort |
| search | 460 | | threshold scan (asm) | 208 |
| attacker scan (asm) | 396 | | unmake (asm) | 198 |
| quiescence | 359 | | gives-check (asm) | 168 |
| make (asm) | 351 | | full generator (asm) | 151 |

61 % of the samples are in the nine assembly routines; the C still on the hot path (search,
quiescence, move picking, legality, check information, the pawn table's misses, the
transposition table) is the other 39 %, about 1,830 cycles a node.

## The routines on the 68010

Cycles a call of each 68000 routine on the DS90-10, against its C compiled by D-CC (calls counted
in bench d4, 49,091 nodes):

| Routine | Calls | C | Assembly | Ratio |
|---|---|---|---|---|
| capture generator | 22,554 | 12,182 | 7,764 | 0.64 |
| full generator | 3,297 | 16,640 | 9,463 | 0.57 |
| attacker scan | 53,688 | 4,267 | 2,069 | 0.48 |
| en-prise test | 28,605 | 4,391 | 2,115 | 0.48 |
| attack test | 12,158 | 3,687 | 1,308 | 0.35 |
| make (common moves) | 43,927 | about 3,170 | 2,570 | 0.81 |
| unmake (common moves) | 43,927 | about 2,020 | 1,414 | 0.70 |
| evaluation | 45,831 | 3,550 | 3,105 | 0.87 |
| gives-check | 52,716 | 759 | 689 | 0.91 |

Weighted by calls, the assembly needs 0.64 of the C's cycles; the routines are about half of the
DS90's time per node.

## On the emulated processors of `tools/m68k-run`

The same bench (depth 4, ten positions, 1 MB table, 49,091 nodes), compiled freestanding by GCC 13.3
with `-O2` and run by `tests/m68k/run.py`; the clocks of the searches alone, without the clears of
the tables between the positions (a game does not repeat them). The 68000 and 68010 count their
bus cycles exactly, the 68040 counts by its cost model without its caches, the 68020 and 68030 by
theirs (below). GCC's builds for the CI's runner (Ubuntu) and for Debian differ by a few clocks a node; the
nodes do not differ.

| Processor | Configuration | C | Nine routines | Ten routines (with pawn_fill) |
|---|---|---|---|---|
| 68000 | DS90 (`-DDNIX`), 68000 routines | 35,467 clocks a node | 25,027 (+42 % nodes a second) | 24,545 (+44 %) |
| 68010 | the same program | 35,375 | 24,938 | 24,468 |
| 68040 | default, 68020-040 routines | 4,764 | 3,475 | 3,416 |

The C here is GCC's, with the project's own multiply and divide helpers for the 68000 (a
32-bit product from three 16-bit `mulu`, a quotient by shift and subtract), so it is not the
DS90's D-CC build; the gain of the nine routines on the 68000 model (+42 %) is close to the one
measured on the DS90 (+43 % with nine routines and two C changes). The first figures of 17 Dec
(43,784 and 33,344 clocks a node on the 68000) counted the table clears as well.

## The 68020 and 68030

Since 17 Dec 2026 `tools/m68k-run` times the 68020 and 68030 by the project's cost model of the two
processors (`tools/m68k-run/src/timing020.rs`), built from Motorola's instruction timing tables:
the MC68030 User's Manual (third edition, 1990), section 11, gives each instruction's head, tail
and instruction-cache-case time, and an instruction costs its cache-case time less its overlap
with the instruction before (the lesser of that one's tail and its own head); the MC68020 User's
Manual (1984), section 9, gives best and cache cases, from which the model takes the 68020's
times and heads. Both have a 256-byte instruction cache, on in these runs as an operating system
turns it on; an instruction fetch the cache does not hold is a bus cycle (two clocks on the
68030, three on the 68020), which a branch waits for and a straight run of code mostly hides
behind the clocks the instructions spend without the bus. The manual's own worked examples come out at its
figures (40 and 12 clocks for the two 68030 streams of section 11.3.4). The 68030's data cache is
not modelled (the tables assume it off), nor wait states (none here). Like the 68040's model,
it is documented and plausible, not cycle-exact; it ranks code, which is its use here.

| Processor | Program | C | Fifteen routines |
|---|---|---|---|
| 68020 | default, 68020-040 routines, `-m68020` | 13,240 clocks a node | 10,377 (+28 % nodes a second) |
| 68030 | default, 68020-040 routines, `-m68030` | 11,918 | 9,299 (+28 %) |
| 68040 | the same, `-m68040` (for comparison) | 4,766 | 3,310 (+44 %) |

The routines gain less on the 68020 and 68030 than on the 68040: they were scheduled on the
68040's model, and the older processors spend more of a node in the instructions both the C and
the routines need (an indexed read costs 6 clocks in the 68030's cache case against 3 on the
68040, a taken branch 6 against 2). The instruction cache matters little in this model: with it
off, the 68030 needs 9,454 clocks a node (+1.7 %), since the manual's tables let a sequential
prefetch overlap execution and the engine's loops are longer than the cache (a third of the
fetched long words hit). Where the 68030's clocks go with the eleven routines (`m68k-run
--profile`, bench d4, the whole run): capture generator 1,466 clocks a node, attacker scan 990,
evaluation 984, quiescence 845, search (C) 815, make 797, en-prise test 557, threshold scan 449,
unmake 419, gives-check 314, pawn structure 269, full generator 254, legality filter 217, check
information 168, attack test 146, the move picker's sort 104.

## The 68000 baseline: where a node's clocks go

An exact profile of the 68000 build with ten routines (`m68k-run --profile`, summed by
`tools/m68kprof.py`; bench d4; clocks a node of the whole run, which includes the table clears,
`memset`, 2,362 a node, not part of the search):

| Function | Clocks a node | | Function | Clocks a node |
|---|---|---|---|---|
| capture generator (asm) | 3,401 | | en-prise test (asm) | 1,163 |
| search (C) | 2,895 | | gives-check (asm) | 793 |
| evaluation (asm) | 2,403 | | full generator (asm) | 598 |
| attacker scan (asm) | 2,359 | | pawn structure (asm) | 598 |
| make (asm) | 2,269 | | check information (C) | 536 |
| quiescence (C) | 2,166 | | legality in check (C) | 390 |
| unmake (asm) | 1,310 | | special moves' make (C) | 375 |
| threshold scan (asm) | 1,197 | | attack test (asm) | 341 |

About two thirds of the search's clocks are in the routines; the C still on the hot path (the
search and the quiescence, check information and legality, the special moves' make and unmake,
the threat list, the move picker, the transposition table) is about 8,600 clocks a node.

| Step (17 Dec 2026) | 68000 search clocks a node | Nodes a second |
|---|---|---|
| the nine routines of Willi I | 25,027 | |
| the pawn structure (`pawn_fill`, 17,390 clocks a call in C) in assembly: 9,622 a call | 24,545 | +2.0 % |
| promotions made and unmade in assembly (C makes 4,716 -> 724 a bench; only en passant and castling stay in C) | 24,515 | +0.1 % |
| each routine saves only the registers it uses (unmake 8 instead of 11, pawn_fill 10) | 24,467 | +0.2 % |
| make and unmake written for the 68000 (scaled square indexes, base registers within the 8-bit index range, the piece-square address by `ROR.W #5`, the key's changes combined in a register): make 2,571 -> about 2,200 clocks a call, unmake 1,436 -> 1,290 | 24,002 | +1.9 % |
| the board's undo state (castle .. rook_files, twelve words) laid out together in the record's order, copied by one MOVEM each way in the 68000's make and unmake (212 clocks against 336, each way) | 23,791 | +0.9 % |
| the quiescence in assembly (`qsearch.s`, 68000 instructions in both sets): its own recursion without a C frame, the captures taken in the C's order by a stable selection instead of a full insertion sort, the routines reached through search.c's `qs_env`; the evasions in check stay in C. The body: 2,365 clocks a node in C (qsearch and qsearch_move), 1,890 now | 23,408 | +1.6 % |
| the capture generator written for the 68000 (a loop per side with the pawn's direction, promotion rank and piece codes as constants and its targets as fixed displacements; the enemy test as a byte and `BTST` in a mask of the enemy's codes; a pawn's move word built only when it captures): 3,401 -> 2,360 clocks a node | 22,366 | +4.7 % |
| the exchange's attacker scan and threshold scan in 68000 forms (piece codes compared on the cell's low byte, the rays stepped with LEA, small kinds and values compared as words, the promotion kind by SWAP): see_attacker 2,359 -> about 2,170, see_ge_scan 1,197 -> about 1,165 clocks a node | 22,141 | +1.0 % |
| the en-prise test, gives-check and the attack test in 68000 forms (the same three: piece codes on the cell's low byte, LEA ray steps, word compares of small values) | 21,985 | +0.7 % |
| the register convention (`docs/ABI.md`), first stage: the threshold scan calls the attacker scan by its register entry (the attacker scan saves d4-d7 instead of eight registers, and loads no arguments from the stack; the caller keeps three registers across the call) | 21,872 | +0.5 % |
| the convention, second stage: the quiescence calls the capture generator, make and unmake by register entries (the quiescence's count, count left and stand pat move from registers to its frame) | 21,805 | +0.3 % |
| the evaluation written for the 68000 instead of translated (the rook terms from two `file_nibbles` words read once for both sides, the files without own pawns first, the counts summed only when not zero; each side's terms added to the sums or subtracted at once; small values read as bytes and words; the pawn-table index by one MULU), and a register entry that changes only the scratch registers, which the quiescence calls: 2,403 -> 1,474 clocks a node | 20,868 | +4.5 % |
| check information and the legality tests in assembly (68000 instructions in both sets): `check_info` (536 -> 339 clocks a node), the quiet legality test `legal_not_in_check` with a register entry that the quiescence calls (197 -> 106, and the quiescence's call through `qs_env` gone), and the legality filter of the generated lists, `legal_filter` (the not-in-check loop and the in-check test, about 640 -> 514) | 20,452 | +2.0 % |
| the quiescence's capture ordering in 68000 forms: the moves and their keys walked by pointers instead of an index scaled twice per move, the attacker's and the victim's kinds from their cells' low bytes with word operations (the key as the attacker's kind + 80 - 16 x (the victim's kind - 1), the same number), the selection scan counted by DBRA: the quiescence 1,871 -> 1,602 clocks a node | 20,183 | +1.3 % |
| the full generator written for the 68000 instead of translated, as the capture generator was (a loop per side with the pawn's step, start and promotion ranks and the piece codes as constants; cells tested as their low byte, the enemy test by BTST in a mask of the enemy's codes; a piece's move word built once, each step's move one LEA from it; the en passant square less the pawn step taken once a call): 598 -> 431 clocks a node | 20,016 | +0.8 % |
| gives-check with a register entry (a second copy of its body that saves d4-d7 and the translation's spare a3 instead of eight registers and loads no arguments), which the quiescence calls instead of going through `qs_env` | 19,968 | +0.2 % |
| the move picker's stable sort of the quiet moves (`sort_stable`, the C's bottom-up merge sort) in assembly, 68000 instructions in both sets: the two lists merged as (score, move) records on the stack, a record moved by two MOVE.L with postincrement; the search's C 2,896 -> 2,318 clocks a node, the routine 250 | 19,640 | +1.7 % |
| the move picker's capture stage (the good-capture test and the scores, out of `next_move()` into `pick_captures_c`) in assembly, 68000 instructions in both sets: kinds from the cells' low bytes, the material test by `piece_value[]`, the exchange test by `see_ge()` only where it decides | 19,469 | +0.9 % |
| the move picker's quiet stage (the under-promotions set aside, the tried moves left out, the history scores; out of `next_move()` into `pick_quiets_c`) in assembly, 68000 instructions in both sets, no calls: the moves tested in registers, the history index built by word operations from the piece's low byte | 19,376 | +0.5 % |
| the threshold scan's calls of the attacker scan: only the side is pushed around each call; the target square is reloaded from a frame slot and the rays pointer is the frame's base (instead of a MOVEM of three registers each way) | 19,359 | +0.1 % |
| the evaluation's phase blend skipped where the phase is 24 or more (mg x 24 / 24 is mg exactly): two MULS and a DIVS, about 240 clocks, saved in about 30 % of the calls (DIVU of the magnitude instead of DIVS was measured too, and was slower) | 19,296 | +0.3 % |

The figures in this table are the CI's (GCC 13.3 of the runner's Ubuntu image). A local GCC 13.3
build of the same tree gave the same clocks to the clock until the capture stage, and one or two
clocks a node fewer from then on (19,468 and 19,374 there): the C around the routines compiles a
little differently.
The nodes are the same in both, and the CI's figure is the one quoted.

The promotions gained less than their C share promised (make_move_c and unmake_move_c were 542
clocks a node): GCC's C make for a promotion cost 3,900 clocks, the routine's path 3,400, and
the test for a promotion now runs on every pawn move. Most routines use all eleven
callee-saved registers, so the smaller saves touch two of them. Both steps are kept: the first
takes promotions off the C path that the assembly core is to replace, the second is free.

Make and unmake for the 68000 were the 68020-040 routines translated: every square index was
scaled by four at each use, every operand beyond the 68000's 8-bit index displacement went
through a spare address register with three additions, and the piece-square record's address
took a shift by eleven (30 clocks). Written for the 68000, the pair costs about 3,490 clocks
instead of 4,007 (measured per call, bench d4). What is left is mostly the board state's copy
into and out of the undo record, twelve long words each way at 28 clocks a word, which the next
step took on by laying those fields out together for one MOVEM (the Board structure's
order changed; the search did not).

The evaluation was the 68020-040 routine translated, and its largest part, the rook terms (about
900 clocks a node), did on the 68000 what costs little on a 68040: for each side, two file masks
built with long NOT and AND operations, two `file_nibbles` lookups through shifted indexes, and
two nibble sums of about 90 clocks each, whether or not a rook stood on such a file (it stands on
an open file in about 3 % of the calls). Written for the 68000, a side's rooks are first reduced
to those on files without own pawns, which is zero in about half the calls, and the sums run only
for counts that are not zero. The phase blend (two `MULS` and a `DIVS`, about 240 clocks a call)
is now the routine's largest single cost.

Check information and the legality tests were C on the hot path, about 1,300 clocks a node with
their callers' loops. In assembly the check information takes 339, of which about 200 is its walk
over the enemy pieces (some 80 clocks a piece: its kind, its line through the king, the walk) and
about 55 its saves of eleven registers. The filter's remaining cost is the evasions: a side in
check filters the full pseudo-legal list, about 37 moves, nearly all of which fail the test that
the move takes the checker or stands between it and the king, at about 140 clocks a move. The 68040
gains as well (3,391 -> 3,346 clocks a node on its cost model): the three routines carry the same
68000 instructions in both sets.

The search's own C was profiled by source line (a build with `-g`, the exact profile mapped by
`addr2line`): most of its 2,896 clocks a node were the move picker inlined into it, and the
largest single part, about 470, the stable merge sort of the quiet moves. The sort's result is
unique (a stable sort by score), so the routine is checked against the C on every call. The 68040
gains too (3,346 -> 3,310 on its cost model).

## The 68020-040 set: speed steps

The routines of the 68020, 68030, 68040 and 68060, measured as the 68000 baseline is: bench d4,
49,091 nodes, the searches' clocks a node, node for node the host's; the 68020 and 68030 by the
cost model of `tools/m68k-run` (the MC68020 and MC68030 User's Manuals' timing tables, the
instruction cache on), the 68040 by its cost model without its caches.

| Step (17 Dec 2026) | 68020 | 68030 | 68040 |
|---|---|---|---|
| the sixteen routines of 17 Dec (Willi I's eleven and the 68000 line's check information, legality test and filter, the picker's sort and capture stage, all in both sets) | 10,355 | 9,274 | 3,301 |
| the capture generator in the form written for the 68000 (one loop per side with the pawn's direction, promotion rank and piece codes as constants; the enemy test as a byte and `BTST` in a mask of the enemy's codes; a pawn's move word built only when it captures), with the 68020's scaled index for the square's cell | 10,048 (-3.0 %) | 8,998 (-3.0 %) | 3,249 (-1.6 %) |
| main with the move picker's quiet stage (seventeen routines) | 10,041 | 8,986 | 3,243 |
| the 68020-030 set (`m68k/gen/to68030.py`): the 68020-040 routines rewritten where the 68020 and 68030 pay for a form the 68040 does not, each rewrite leaving registers, memory and condition codes as they were: a long immediate operand of CMP, AND, OR, EOR, ADD or SUB that MOVEQ can load goes through a data register the routine writes again before any use (`CMPI.L #5,D0`, 6 clocks in the 68030's cache case, becomes `MOVEQ #5,D3` and `CMP.L D3,D0`, 4); `ADDA.W #n,An` becomes `LEA n(An),An` (4 against 6); `CMP #0` becomes `TST` | 9,993 (-0.5 %) | 8,865 (-1.3 %) | 3,243 (the 68020-040 set, unchanged) |

The 68000 form wins on all three processors: its enemy test reads one byte and tests one bit
(MOVE.B, BTST, Bcc) where the 68040 form subtracts and compares a long word against an immediate
(MOVE.L, SUB.L, CMPI.L #5, Bcc), and the long immediate costs the 68020 and 68030 four clocks of
its own (MC68030UM 11.6.2, fetch immediate effective address). Make and unmake in their 68000
forms, tried the same way before the 68000 line's new routines, lost on all three (the 68040 3,363 against 3,339 clocks a node, the
68020 by 0.4 % and the 68030 by 1.3 %): they trade the scaled index for base registers, which the 68020
and its successors do not need.

The 68020-030 set is the first per-generation variant: the 68040 keeps the forms that cost it one
clock (MC68040UM section 10), and the 68020 and 68030 take theirs (MC68020UM 9.2.2, MC68030UM
11.6.2, the immediate fetched as part of the effective address). A build chooses the set by its
processor (`ASMSET` in the Makefile; `tests/m68k/run.py` runs the 68020 and 68030 on it). The
rewrite takes 148 sites in the seventeen routines (107 long immediates, 40 ADDA.W, one CMP #0); where
no data register is free it leaves the immediate, which is why the gain is modest. What the profile still shows on the 68030 lies in
register saves and restores (MOVEM, about 530 clocks a node) and in taken branches (6 clocks
against 4 not taken, where the 68040 pays 2 against 3), each a larger step.

## Willi II: strength and its price

**Self-play against Willi I**, 50,000 nodes a move, the openings of the generated test set each
played with both colours, Threads 1; Willi I always with a 16 MB table; SPRT H0 0, H1 10 Elo,
registered before the first game:

| Build | Table | Games | Score | Elo [95 %] | Pairs scoring 0, 1/2, 1, 3/2, 2 |
|---|---|---|---|---|---|
| Willi II (full profile) | 16 MB | 2,726 | 0.800 | +241.3 [+227.3, +256.0] | 24, 52, 264, 308, 715 |
| Willi II, Mobility=false KingAttack=false (still with QSearchTT and the continuation history) | 16 MB | 2,726 | 0.780 | +220.1 [+206.7, +234.1] | 21, 65, 312, 295, 670 |
| Willi II light, as in a 512 KB machine | 64 KB | 1,712 | 0.706 | +152.1 [+136.3, +168.5] | 40, 57, 242, 192, 325 |

The light profile's match stopped at H1 after 1,712 games (its first block of games, cut at the
time limit). It was played as the light profile runs in 512 KB: without QSearchTT and the
continuation history and with a 64 KB table against Willi I's 16 MB, so its figure is a floor for
machines with more memory. The single changes and their tests are in `CHANGELOG.md`.

**Against Stockfish 11**, as a black box: the official Stockfish 11 source, compiled unchanged
(`uci` "Stockfish 11 64 POPCNT", bench 5,156,767 nodes, as the release states), Threads 1,
16 MB table, its defaults otherwise. Willi II at 100,000 nodes a move against Stockfish 11 at
100,000/k, and both at equal nodes; 100 lines of 3,349 CC0 ECO openings, each played with both
colours (200 games a point); the game rules of the Willi I measurement (no adjudication;
repetition, the 50-move rule, bare kings or a lone minor piece and 300 plies end a game drawn).

| k | Stockfish 11 nodes | Willi II's score | Elo [95 %] |
|---|---|---|---|
| 1 (Willi 10,000) | 10,000 | 0.117 | -350 [-442, -285] |
| 1 | 100,000 | 0.013 | -759 [-1166, -573] (Clopper-Pearson) |
| 2.83 | 35,355 | 0.107 | -368 [-455, -305] |
| 4 | 25,000 | 0.182 | -261 [-317, -214] |
| 5.66 | 17,678 | 0.265 | -177 [-225, -135] |
| 8 | 12,500 | 0.375 | -89 [-136, -45] |
| 11.3 | 8,839 | 0.480 | -14 [-56, +27] |
| 16 | 6,250 | 0.593 | +65 [+21, +112] |
| 22.6 | 4,419 | 0.745 | +186 [+140, +240] |
| 32 | 3,125 | 0.902 | +387 [+320, +484] |

Fitting Elo = a + b log2 k by maximum likelihood to the rungs with a score between 0.15 and 0.85
(k = 4 to 22.6), with a pair bootstrap for the interval: Stockfish 11 scores 50 % at
**k = 11.6 [10.7, 12.5]**, and a doubling of k is worth 173 Elo (all eight rungs: 11.1 [10.4,
11.8], 192). Willi I, measured the same way with 2,000 games a point: k = 20.1 [19.6, 20.6], 197
Elo a doubling; at equal nodes 0.042 at 10,000 (-542 [-579, -511]) and 0.007 at 100,000, on
other lines than these 100 (on these 100 lines Willi I scored -486 at 10,000: like for like, the
gain at equal nodes there is about +136, not +192). The
equality point moved by 0.79 doublings, about +140 Elo against Stockfish 11, a little more than
half of the self-play gain. At equal nodes Stockfish 11 is still the far stronger engine: at
100,000 nodes the fit puts it about 600 Elo ahead. Each engine counts nodes its own way; k compares
the counts, not the work.

**The value of a doubling of nodes.** Willi I against itself with twice the nodes, a fixed
sample registered beforehand: at 10,000 against 20,000 nodes a move, 2,000 games, +176.1 Elo
[+161.3, +191.5]; at 50,000 against 100,000, 2,000 games, **+160.4 Elo [+147.2, +174.1]**. This is
the rate at which a change of the time a node takes is turned into Elo at equal time below: a node
x times as dear costs 160.4 x log2 x Elo at 50,000 nodes a move.

**The price in time.** Clocks a node of the search on the processor models of `tools/m68k-run`,
every assembly routine on (GCC 14.2): the 68000 and 68010 exact, in the DS90's configuration with
a 1 MB table; the 68040 by its cost model (no caches). Bench positions to depths 4, 5, 6 and 7;
the ratio to Willi I is the geometric mean over the four depths. The full profile on the 68000 is
built without the continuation table (the 68000's builds leave it out), which changes its nodes
slightly and its clocks a node by little.

| Processor | Build | d4 | d5 | d6 | d7 | Against Willi I |
|---|---|---|---|---|---|---|
| 68000 | Willi I | 19,565 | 19,019 | 19,609 | 20,054 | 1 |
| 68000 | Willi II light | 19,485 | 19,980 | 20,444 | 20,956 | 1.033 |
| 68000 | Willi II full | 60,770 | 59,930 | 60,339 | 60,580 | 3.09 |
| 68000, 512 KB machine (64 KB table) | Willi I | 19,602 | 19,192 | 20,118 | 20,862 | 1 |
| 68000, 512 KB machine (64 KB table) | Willi II light | 19,507 | 20,043 | 20,651 | 21,495 | 1.024 |
| 68040 | Willi I | 3,249 | 3,154 | 3,215 | 3,262 | 1 |
| 68040 | Willi II light | 3,252 | 3,291 | 3,327 | 3,379 | 1.029 |
| 68040 | Willi II full | 8,533 | 8,400 | 8,437 | 8,470 | 2.63 |

The 68010 runs within 0.5 % of the 68000's clocks, the 68020 and 68030 (cost models with the
instruction cache) between them and the 68040: at depth 4 Willi I 10,011 and 8,887, the full
profile 23,718 and 21,474 (2.4 times). Built for a host (bench depth 9), Willi II light
searches 0.99 times Willi I's nodes a second and the full profile 0.55 times.

Mobility and the king attack are computed in C. With either on, the evaluation routine of each
68k set hands the position to the C evaluation, and that, not the two terms' own work, is most of
the factor: the C evaluation with its scan of every piece's moves against the routine. QSearchTT
costs the 68000 about 9 % a node in the light profile (its probes and stores run in C, so the
quiescence leaves its routine, and the table removes cheap nodes from the average); it is not in
the light profile (below). What the light profile pays, about 3 %, is History2's updates, the
end-game terms and the tests of late-move pruning.

**At equal time.** Elo against Willi I at fixed nodes, less the price in time at 160.4 Elo a
doubling (an estimate: it assumes that the bench positions' clocks a node hold in games, and that
the rate measured for Willi I holds for Willi II):

| Profile | Processor | Elo at fixed nodes | Time a node, against Willi I | Price at 160.4 a doubling | At equal time |
|---|---|---|---|---|---|
| full | 68000 | +241.3 [+227.3, +256.0] | 3.09 | 261 | **-20** [-56, +17] |
| light | 68000 (DS90, 1 MB table) | +152.1 [+136.3, +168.5] (64 KB table) | 1.033 | 8 | **+145** [+128, +162] |
| light | 68000, 512 KB machine | +152.1 [+136.3, +168.5] | 1.024 | 5 | **+147** [+130, +164] |
| full | 68040 | +241.3 [+227.3, +256.0] | 2.63 | 224 | **+18** [-15, +51] |
| light | 68040 | +152.1 [+136.3, +168.5] (64 KB table) | 1.029 | 7 | **+146** [+129, +163] |
| full | host build | +241.3 [+227.3, +256.0] | 1.82 (nodes a second) | 138 | **+103** [+77, +129] |
| light | host build | +152.1 [+136.3, +168.5] (64 KB table) | 1.005 (nodes a second) | 1 | **+151** [+135, +167] |

The intervals combine the match's interval with the rate's. By these estimates the full profile
gains nothing measurable over Willi I at equal time on the 68000 or the 68040: its mobility and
king attack, worth about +20 Elo at fixed nodes (the first and third rows of the first table),
cost a factor of 2.6 to 3.1 in clocks a node, more than the rest of Willi II gains. The light
profile keeps nearly all of its fixed-node gain at equal time on every processor; its fixed-node
figure was measured with the 512 KB machine's table, so with more memory it is at least that.
Willi II's default for the 68020 and later is nonetheless the full profile, as decided for this
release (a project decision); on these figures the light profile is the stronger choice there too until the mobility
scan has an assembly form.

**What the light profile keeps, at equal 68000 time.** Two changes that cost clocks on the 68000
beyond mobility and the king attack were tested there, each against the light profile without it,
each side given the nodes that the same 68000 time buys (from the clocks a node in a 512 KB
machine), 10,000 nodes a move, a fixed sample of 6,817 pairs registered with its rule (kept if the
estimate is above 0):

| Change (A) against the light profile without it (B) | Clocks a node, A against B | B's nodes | Games | Elo [95 %] | Kept |
|---|---|---|---|---|---|
| QSearchTT (64 KB table) | 1.086 | 10,860 | 13,634 | -3.8 [-8.6, +0.9] | no |
| History2 without its continuation table (QSearchTT off on both sides) | 1.0075 | 10,075 | 13,634 | +16.7 [+12.0, +21.4] | yes |

Correction, 21 Dec 2026: the harness's engines stopped only at multiples of 1,024 nodes (the host
build's `WILLI_POLL`, `CHANGELOG.md`, Willi II.2 light), so these two tests were played at 10,240
nodes for A and 11,264 and 10,240 for B: QSearchTT was charged 1.100 rather than 1.086, and History2
ran at equal nodes, its 0.75 % uncharged.

QSearchTT had gained +35.5 at fixed nodes with the 16 MB table (`CHANGELOG.md`); with the 512 KB
machine's 64 KB table the quiescence's entries crowd the table, and its probes, which run in C,
cost more 68000 time than the smaller tree saves.

**512 KB.** The light profile's 68000 build runs, node for node, on the 68000 model with 512 KB of
RAM in all (`tests/m68k/run.py`): the program image 323,300 bytes (code and constant tables
108,176, among them the KPK bitbase's 24,576; the board with its move history 63,116; the
triangular PV 34,060; the pawn table 38,912; the history and countermove tables 16,384), the
transposition table 65,536 (`-DWILLI_TT_KB=64`), and a stack that reached 64,068 bytes at bench
depth 4 and 72,064 at depth 7. That leaves about 63,000 bytes of the 512 KB, which is what a port
has for the system and the screen; the program as measured also carries the tree self-test and
the tuning code, which a machine's program can leave out.

What the 512 KB cost in play, as registered: light with the continuation history and a 16 MB table
against light as it runs in 512 KB, 50,000 nodes a move, a fixed sample of 2,000 pairs registered
beforehand. After its first 314 pairs (628 games) this section gave: score 0.564, +44.5 Elo
[+24.7, +64.6], pairs scoring 0, 1/2, 1, 3/2, 2: 16, 48, 128, 84, 38.

*Correction, 21 Dec 2026.* The match did not play what was registered. The self-play harness set the
UCI options through a library call that sends an option only when its value differs from the one
the engine declared at start-up, and Willi declares the full profile's values. `Profile=light`,
sent first, switched the continuation history off inside the engine; `ContHistory=true`, equal to
the declared default, was then never sent. Both sides played light without the continuation
history, and the match compared a 16 MB transposition table with a 64 KB one. Shown on the same
build: with the options set as before, a pair of light against light with `ContHistory=true` plays
the same game twice in 6 of 6 openings; with every option written to the engine, in none. The
complete sample, read as what it is: 2,000 pairs (4,000 games), score 0.556, +39.1 Elo
[+30.7, +47.5], pairs scoring 0, 1/2, 1, 3/2, 2: 136, 346, 710, 550, 258. What the 512 KB floor costs
in full, the continuation history included, is not measured. The harness now writes every option
to the engine and stops a match whose two games of a pair are mostly the same game. The other
light-profile figures of this file were checked against their commits' sources: each option they
set reached the engine, and none of their pairs repeat in that way.

## The full profile's price, cut down (18 Dec 2026)

Clocks a node of the full profile on the processor models (bench depths 4 to 7, geometric mean
against Willi I's 3,249 / 3,154 / 3,215 / 3,262 on the 68040; every routine on):

| Step | 68000, bench d4 | 68040, d4 | 68040 against Willi I | Nodes |
|---|---|---|---|---|
| Willi II as released | 60,770 | 8,533 | 2.63 | the same |
| the scan's marks in bytes, its products in 16 bits | 56,533 | 8,274 | | the same |
| the scan in assembly (`mobscan.s`) | 45,246 | 7,076 | | the same |
| + LazyEval, margin 150 (option, off) | 29,967 | 4,718 | 1.431 | a change of play |
| + LazyEval, margin 100 | 28,222 | 4,440 | 1.344 | a change of play |

LazyEval takes the evaluation without mobility and the king attack (the routine's case) where it
lies more than the margin outside the window: in the quiescence's stand pat, beyond alpha or
beta; in the search's static evaluation, above beta or more than 350 below alpha (futility's
largest margin). At bench depth 8, 70 % of the quiescence's evaluations are lazy at 150 cp and 78 %
at 100. Whether that costs more in play than it saves in time is measured at equal 68040 time:

| Against Willi I, equal 68040 time, 50,000 nodes a move, fixed sample of 2,000 games | Willi I's nodes | Score | Elo |
|---|---|---|---|
| full, LazyEval 150, the scan in C (1.540 times Willi I's clocks a node) | 77,020 | 0.729 | +171.9 [+157.6, +186.7] |
| full, LazyEval 100, the scan in assembly (1.344 times) | 67,207 | 0.748 | +189.2 [+174.2, +204.9] |
| full without LazyEval, the scan in C (2.628 times) | 131,400 | 0.616 | +82.1 [+68.3, +96.1] |

Converted to the speed of the scan in assembly at 160.4 Elo a doubling of nodes, margin 150 comes
to about +189 (1.431 times Willi I's clocks a node) and the full profile without LazyEval to about
+126 (2.18 times): LazyEval pays, and the two margins tie. The rule registered before the games
took the larger estimate, margin 100, which is also the cheaper one. Willi III has it on by default
(and mobility and the king attack off, which leaves it nothing to do: next section).

Incremental attack tables, kept current by make and unmake (CHESS 4.5's scheme), were counted
and not built. An instrumented build (same nodes) counted, at bench depth 8 with LazyEval 100,
what the smallest such table would do in each make: the moved piece's attacks taken off its origin
and put on at its destination, a captured piece's taken off, and, for the origin and for the
destination of a move that captures nothing, the walk along the eight directions to the first
piece and, where that is a slider moving that way, its ray extended or cut beyond the square.
819,772 nodes made 802,457 moves; per move the walks took 45.2 probes (the pieces' own attacks
14.7, a captured piece's 3.3, the eight directions 24.1, the rays beyond 3.1) and changed 17.8
entries of the table, which unmake has to restore. The scan they would replace ran in 16.7 % of
the nodes at 100 probes each: 16.7 probes a node. With attacker masks per square the eight
directions fall away, and the table still does about 21 probes and 36 entry writes per make and
unmake, about three times the scan's work, before the evaluation reads anything from it. On the
68040 model the scan in assembly costs about 37 clocks a probe; the attack tests such a table could
answer instead (en prise, SEE's attackers, attacked, gives check, check information) cost about
800 clocks a node together. Neither sum brings mobility within the 10 % of a node's clocks that
its +21 Elo at fixed nodes would pay for.

## Willi III (19 Dec 2026)

Mobility and the king attack against their time, and Willi III against Willi II as released, at
equal 68040 time (the candidate 50,000 nodes a move; clocks a node from bench depths 4 to 7,
geometric mean; registered before the first game; SPRT H0 0, H1 10):

| Match | Clocks a node, A / B (68040) | B's nodes | Games | Score | Elo |
|---|---|---|---|---|---|
| full with LazyEval 100 (A) against Willi II as released (B) | 0.512 | 25,580 | 2,726 | 0.721 | +164.6 [+153.5, +176.1] |
| the same build, Mobility and KingAttack off (A) against on (B) | 0.782 (A: 63,972 nodes) | 50,000 | 2,130 | 0.536 | +25.3 [+13.8, +37.0] |
| Willi III (A) against Willi II as released (B) | 0.393 | 19,635 | 2,726 | 0.738 | +180.0 [+168.1, +192.2] |

Pairs scoring 0, 1/2, 1, 3/2, 2 points for A: [21, 94, 340, 477, 431], [78, 211, 393, 244, 139],
[26, 82, 329, 420, 506]. Each result was recounted from the games themselves.

Clocks a node of Willi III's speed steps (same nodes), 68040 cost model, bench d4 / d5 / d6 / d7:

| Build | d4 | d5 | d6 | d7 |
|---|---|---|---|---|
| Willi II as released | 8,533 | 8,400 | 8,437 | 8,470 |
| full, LazyEval 100, the scan in assembly | 4,440 | 4,299 | 4,284 | 4,291 |
| + the scan's terms added to the kept sums | 4,320 | 4,192 | 4,190 | 4,200 |
| Mobility and KingAttack off (before the next step) | 3,311 | 3,360 | 3,403 | 3,458 |
| Willi III: + reverse futility asks the pieces from the queen down | 3,259 | 3,290 | 3,318 | 3,360 |
| Willi I | 3,252 | 3,157 | 3,218 | 3,265 |

Willi III searches fewer nodes to a depth than Willi I (bench d6 195,480 against 370,311 with a
1 MB table) at about the same clocks a node. A profile of Willi III at bench depth 6 on the 68040
model puts the largest shares on the search itself (C, 12 %), the evaluation routine (10 %), the
capture generator (9 %), the quiescence (C, 8 %), SEE's attacker scan (8 %) and make (8 %). The
quiescence in assembly, without the table, saves 1.2 % of the clocks against its C; one with the
table was therefore not written.

## Willi III built in the NeXT guest (20 Dec 2026)

The tree as of 20 Dec built inside the emulated NeXTstation Color Turbo (68040, 33 MHz; ROM Rev 3.3 v74) under OPENSTEP 4.2 with
that system's own cc, as and make, all 18 routines in (`-DASM68K`). The compiler gave warnings only
(unused C fallbacks, an implicitly declared getpid, external relocations in __TEXT noted by ld).

| Build | Check | Nodes, signature | Search |
|---|---|---|---|
| 18 routines | perft suite | 18 positions, 0 failures, sum dc6c9155 (cpu 1.09 s) | |
| 18 routines | bench d6 | 195,172, d263c620 | 7,204 nodes/s (27.09 s) |
| 18 routines | bench d8 | 813,954, be493a82 (as on the host) | 7,024 nodes/s |
| C only, `-O3 -fomit-frame-pointer -m68040` | bench d6 | 195,172, d263c620 | 5,295 nodes/s |
| Willi I as the NeXT app's former engine | bench d6 | 369,953, d9cad803 | 7,469 nodes/s |

Times are the guest's own CPU time (its clock()). The routines give the search 1.36 times the C's speed at depth 6. Willi III against that former engine,
each with the nodes it searches in 5 s on this machine (Willi III 36,020 a move, the former engine 37,345), 200 games: 0.735
[0.679, 0.791] for Willi III. The figure compares two of the project's own engines and nothing else.

## Willi II light and II.1 light on the DS90 (20 and 21 Dec 2026)

The DS90's program (`ds90/`) built on the emulated DS90-10 by D-CC MC68000 Rel 2.02, `sh build.sh`
with all 18 routines, no warning: from this tree (Willi II.1 light, 21 Dec 2026) in 694 s of machine
time, willi 181,701 bytes, dchess 185,911 bytes (text 87,724, data 49,068, bss 224,688); from the
tree of 20 Dec 2026 (Willi II light) in 691 s, willi 181,272 and dchess 185,742 bytes. Both builds
give the benches below, node for node: a search to a fixed depth is the same for the two versions,
since PartialRoot acts only in a search stopped within an iteration.

| Bench, 1 MB table | Nodes | Signature | Search |
|---|---|---|---|
| d4 | 51,099 | 40a5932c | 484 nodes/s |
| d5 | 111,549 | 16ff85a6 | 476 nodes/s |

Willi I with its nine routines searched 367 nodes/s at bench depth 6 on the same machine (above).

Strength against the DS90's former program (Willi I, nine routines), measured for what the
program builds, Willi II.1 light, on the host in the DS90's configuration (both `-DDNIX`, Willi I
with `-DWILLI_PROFILE=0`, one tree): 4,800 nodes a move against 3,670, the nodes of 10 s at each
engine's DS90 bench speed, with a node stop that ends a search at its budget (the self-play
harness builds with `-DWILLI_POLL=1` and checks the stop before any game). Registered before its
first game: a fixed sample of 100 pairs on balanced eight-ply openings that no test had played,
each played with both colours. Willi II.1 light scored 151.5 of 200 (75.8 %),
**+197.9 Elo [+152.5, +250.4]**; pairs scoring 0, 1/2, 1, 3/2, 2 points: [3, 3, 26, 24, 44].

An earlier paired match (20 Dec 2026) measured the candidate of the tree before PartialRoot,
Willi II light, not the Willi II.1 light this program now builds: each engine in the DS90's
configuration (`-DDNIX`) was given the nodes of 10 s at its own DS90 bench speed, 3,670 for Willi I
and 4,800 for Willi II light. The DS90
build looks at its node limit every 32 nodes (`WILLI_POLL`, `c/config.h`), so the searches
stopped at 3,680 and 4,800 nodes. The move played is the last finished iteration's; those
iterations had taken 2,116 and 2,844 nodes on average (the engines' own reports). 100 openings of
eight random plies within 0.8 pawns, each played with both colours. Willi II light scored 145.5 of
200 (72.8 %), +171 Elo [+127, +220]; pairs scoring 0, 1/2, 1, 3/2, 2 points: [2, 6, 33, 17, 42].

## Willi III.2 (21 Dec 2026)

GatedVerify's price a node, m68k-run's 68040 cost model, bench with a 1 MB table (`Hash=1`), the
full profile with the option on and off:

| Bench | Nodes, on | Clocks a node, on | Nodes, off | Clocks a node, off | Ratio |
|---|---|---|---|---|---|
| d4 | 38,416 | 3,292.6 | 39,998 | 3,248.9 | 1.013 |
| d5 | 86,592 | 3,312.8 | 90,378 | 3,276.6 | 1.011 |
| d6 | 168,200 | 3,355.8 | 195,480 | 3,299.1 | 1.017 |
| d7 | 310,428 | 3,369.9 | 374,327 | 3,335.6 | 1.010 |
| d8 | 674,027 | 3,392.9 | 834,011 | 3,379.2 | 1.004 |

The match charged the depth-8 ratio, the depth nearest to the 96,000 nodes a move of the NeXT
ranking level (its median at 15 s): 95,600 nodes a move with the option against 96,000 without. At
the ratios of depths 4 to 7 the side with the option would have had 94,400 to 95,000 nodes, 0.6 to
1.3 % fewer than it played. If those ratios hold in games, the match favoured the option by that
many nodes: at the value of a doubling of nodes measured above (Willi I, 50,000 against 100,000
nodes a move: 160.4 Elo), 1.3 to 2.9 Elo. That
moves the confirmation's +13.4 [+5.3, +21.6] to about +10.5 to +12.1, with a lower bound of about
+2.4 to +4.0; the gain stays above zero, so the verdict stands, with the smaller figure the more
cautious one.

Zugzwang check, registered before any result of the option: 600 positions from self-play of the full
profile, every fourth position from ply 30 on where the side to move has more than a rook's worth of
pieces besides pawns and both sides together at most 28 units (the positions where the option drops
a verification below depth 8), each searched to depth 10. A move's loss is the best value among the
four searches' moves less its own, each value from a search without the null move to depth 11.

| Search at depth 10 | Mean loss (cp) | Positions losing 100 cp or more |
|---|---|---|
| without the null move | 7.08 | 7 |
| the verified null move (Willi III.1) | 54.49 | 7 |
| the null move without verification | 55.18 | 7 |
| GatedVerify (Willi III.2) | 56.26 | 9 |

The means are dominated by a few mate-sized losses that the three null-move searches share. The
registered limits were the verified null move's mean plus 5 cp and its count plus 3; both held, and
GatedVerify finds the Q+R zugzwang `1q1k4/2Rr4/8/2Q3K1/8/8/8/8 w - -` (Kh6) from depth 5, as the
verified null move does.

Self-play, same build with the option on (A) and off (B), Hash 16 MB, exact node stop, registered
before the first game; SPRT H0 0, H1 5:

| Match | Nodes a move, A / B | Games | Score | Elo | Pairs 0, 1/2, 1, 3/2, 2 |
|---|---|---|---|---|---|
| screen, equal nodes (both played 96,256) | 95,600 / 96,000 registered | 2,676 | 0.530 | +20.8 [+10.6, +31.0] | [88, 317, 430, 353, 150] |
| confirmation, equal 68040 time | 95,600 / 96,000 | 4,058 | 0.519 | +13.4 [+5.3, +21.6] | [147, 456, 713, 519, 194] |

## Willi II.3 light on the A500 configuration (21 Dec 2026)

The price a node of TTEval and GradedThreats together, by game phase (knight and bishop 1, rook 2,
queen 4, at most 24), on m68k-run's exact 68000 model: the A500 program's configuration (light profile
with QSearchTT, 256 KB table, the 68000 routines), 100 positions from self-play for each range, at the
depth whose nodes a position lie nearest to 3,244.

| Phase | Depth | Clocks a node, Willi II.2 light | Willi II.3 light | Ratio | Nodes, II.3 / II.2 | Budget, II.3 (II.2: 3,244) |
|---|---|---|---|---|---|---|
| 0-6 | 5 | 22,938.3 | 23,191.9 | 1.0111 | 0.901 | 3,209 |
| 7-10 | 4 | 20,831.5 | 21,802.8 | 1.0466 | 0.865 | 3,100 |
| 11-24 | 4 | 21,650.5 | 23,339.5 | 1.0780 | 0.694 | 3,009 |

The rules add almost no work of their own. A node costs more on average because the nodes that go are
the cheap ones. The table was measured on the build of the matches before they were registered, and
again on the tree of the release: the same nodes, signatures and clocks.

Self-play in that configuration, the same build with the options on (A) and off (B, Willi II.2 light),
exact node stop, B at 3,244 nodes a move, A by the phase at the root; each match registered before its
first game on openings of its own; SPRT H0 0, H1 5; 5,000 games each:

| Match | A's nodes a move, phase 0-6 / 7-10 / 11-24 | Score | Elo | Pairs 0, 1/2, 1, 3/2, 2 |
|---|---|---|---|---|
| TTEval, screen | 3,241 / 3,222 / 3,194 | 0.537 | +25.5 [+17.5, +33.7] | [254, 439, 882, 536, 389] |
| TTEval, confirmation | the same | 0.544 | +30.4 [+22.5, +38.4] | [228, 418, 937, 523, 394] |
| GradedThreats, screen | 3,209 / 3,111 / 3,015 | 0.550 | +34.6 [+26.4, +42.8] | [259, 391, 867, 561, 422] |
| GradedThreats, confirmation | the same | 0.553 | +37.2 [+29.0, +45.4] | [231, 422, 862, 553, 432] |
| **both (Willi II.3 light)** | 3,209 / 3,100 / 3,009 | 0.573 | **+50.9 [+42.8, +59.1]** | [210, 362, 886, 575, 467] |

These are gains over Willi II.2 light in games between the two, at equal 68000 time by the model. They
are not rating gains against other programs.

## Willi II.4 light on the A500 configuration (21 Dec 2026)

The price a node of the four changes since Willi II.2 light (TTEval, GradedThreats, Razoring,
SecondFit), measured as for Willi II.3 light above:

| Phase | Depth | Clocks a node, Willi II.2 light | Willi II.4 light | Ratio | Nodes, II.4 / II.2 | Budget, II.4 (II.2: 3,244) |
|---|---|---|---|---|---|---|
| 0-6 | 5 | 22,947.4 | 22,871.9 | 0.9967 | 0.978 | 3,255 |
| 7-10 | 4 | 20,837.0 | 20,889.9 | 1.0025 | 0.804 | 3,236 |
| 11-24 | 4 | 21,653.3 | 22,694.4 | 1.0481 | 0.633 | 3,095 |

Razoring saves nodes of the main search, which are dearer than the quiescence's, so a node costs less
on average with it (0.968, 0.946 and 0.967 times, on top of TTEval and GradedThreats).

Self-play in the A500 configuration at equal 68000 time, exact node stop, every match registered
before its first game on openings of its own; the budgets by phase follow from the clocks a node:

| Match | Games | Score | Elo | Pairs 0, 1/2, 1, 3/2, 2 |
|---|---|---|---|---|
| SecondFit on II.2 light | 5,000 | 0.543 | +30.2 [+21.7, +38.8] | [308, 366, 880, 476, 470] |
| TTEval, GradedThreats, SecondFit v II.2 light | 5,000 | 0.613 | +80.0 [+71.2, +88.8] | [206, 292, 835, 499, 668] |
| Razoring on TTEval and GradedThreats | 4,500 | 0.528 | +19.4 [+11.1, +27.7] | [234, 385, 831, 496, 304] |
| Razoring on the three | 5,000 | 0.534 | +23.5 [+15.4, +31.7] | [277, 410, 905, 514, 394] |
| the four v II.2 light | 5,000 | 0.636 | +96.9 [+88.1, +105.8] | [167, 268, 826, 517, 722] |
| the first fit's end-game values in the four | 10,000 | 0.488 | -8.1 [-13.9, -2.3] | [730, 975, 1723, 942, 630] |
| pruning by "improving" on TTEval and GradedThreats | 9,000 | 0.495 | -3.2 [-9.1, +2.8] | [596, 842, 1635, 902, 525] |
| **Willi II.4 light v II.2 light, fixed sample (the release figure)** | 20,000 | 0.636 | **+96.8 [+92.4, +101.3]** | [700, 1025, 3292, 2108, 2875] |

These are gains over the project's own versions; they are not rating gains against other programs.

The second fit on games against other programs, none of them in the fit: the mean squared error of the
game results on quiet positions, the scale K fitted for each set of weights, the interval from 2,000
bootstrap samples of whole games.

| Games | Positions | First fit | Second fit | Change |
|---|---|---|---|---|
| 3,561 ranking games, the project's programs v others | 119,186 | 0.127563 | 0.126553 | -0.79 % [-1.21, -0.33] |
| 1,395 ranking games between other programs | 47,474 | 0.121428 | 0.121204 | -0.18 % [-0.95, +0.59] |
| 34,229 games of Willi I v Stockfish 11 and 19 | 1,124,915 | 0.124009 | 0.121502 | -2.02 % [-2.19, -1.84] |
| the last, phase 11-24 | 484,115 | 0.181235 | 0.174433 | -3.75 % [-3.95, -3.55] |
| the last, phase 1-6 (end games) | 454,067 | 0.072277 | 0.072921 | **+0.89 %** [+0.63, +1.15] |

Mate and tactics suites, positions from games against other programs, both versions at the node budgets
of the matches (equal 68000 time). The judge is Stockfish 19, used as a black box. Mates: 1,500 positions
with a forced mate in 2 to 6 moves; solved if the move played still mates by force (400,000 nodes of the
judge). Tactics: 1,731 positions whose best move is at least 200 centipawns better than the second, at
60,000 and again at 600,000 nodes; solved if that move is played. The last column is the exact McNemar
test on the positions that only one of the two solves.

| Suite | Willi II.2 light | Willi II.4 light | Solved by one only, II.2 / II.4 | p |
|---|---|---|---|---|
| mates, a forced mate kept | 1,443 (96.2 %) | 1,456 (97.1 %) | 9 / 22 | 0.03 |
| mates, kept at the shortest | 1,142 (76.1 %) | 1,128 (75.2 %) | 90 / 76 | 0.31 |
| tactics | 1,472 (85.0 %) | 1,497 (86.5 %) | 51 / 76 | 0.03 |
| tactics, the best move is quiet | 488 of 683 (71.4 %) | 507 (74.2 %) | 34 / 53 | 0.05 |
| tactics, end games (phase 0-6) | 340 of 387 (87.9 %) | 343 (88.6 %) | 9 / 12 | 0.66 |

## Willi III.3 (22 Dec 2026)

The time a node of the four changes (TTEval, GradedThreats, Razoring, SecondFit) in the full profile
against Willi III.2, by game phase. The cost model is m68k-run's 68040 without caches, 100 positions a
range. The NeXT is the emulated NeXTstation Color Turbo (OPENSTEP 4.2, NeXT cc, all routines, caches
modelled): 10 positions a range, each searched to the depth whose nodes lie nearest to 96,000, CPU time
of the process; the interval from 4,000 bootstrap samples of the positions.

| Phase | Cost model | NeXT, ratio | NeXT, nodes/s, III.2 / III.3 | Budget played | Budget by the NeXT's ratio |
|---|---|---|---|---|---|
| 0-6 | 0.9664 (d10) | 0.970 [0.954, 0.986] | 7,063 / 7,285 | 99,338 | 99,025 |
| 7-10 | 0.9821 (d9) | 0.997 [0.976, 1.017] | 7,035 / 7,057 | 97,750 | 96,291 |
| 11-24 | 1.0859 (d9) | 1.084 [1.043, 1.114] | 6,604 / 6,093 | 88,406 | 88,573 |

Self-play against Willi III.2 (96,000 nodes a move), Hash 16 MB, exact node stop, each match registered
before its first game on openings of its own:

| Match | Games | Score | Elo | Pairs 0, 1/2, 1, 3/2, 2 |
|---|---|---|---|---|
| screen (SPRT H0 0, H1 5) | 1,374 | 0.687 | +136.3 [+120.0, +153.2] | [22, 72, 176, 205, 212] |
| **confirmation, fixed sample** | 4,000 | 0.673 | **+125.1 [+115.8, +134.6]** | [67, 211, 548, 622, 552] |

The same budgets against Stockfish 11 (native arm64 build, one thread, Hash 16 MB, 12,000 nodes a move),
registered before the first game: 1,000 openings from a list of named openings, both colours, the same for
both arms. The odds are chosen to bring the scores near one half; they are not equal time. The intervals come
from 10,000 bootstrap samples of the openings, both arms' games of an opening drawn together.

| Against Stockfish 11 at 12,000 nodes | Games | Won / drawn / lost | Score | Elo |
|---|---|---|---|---|
| Willi III.2 | 2,000 | 567 / 288 / 1,145 | 0.356 | -103.4 [-118.1, -88.9] |
| Willi III.3 | 2,000 | 695 / 344 / 961 | 0.434 | -46.5 [-60.5, -32.8] |
| **difference** | | | | **+56.9 [+37.8, +76.4]** |

The gain against another program is real at these odds and less than half of the gain in self-play.

The mate and tactics suites of Willi II.4 light, at the same budgets (p from the exact sign test):

| Suite | Willi III.2 | Willi III.3 | Solved by one only, III.2 / III.3 | p |
|---|---|---|---|---|
| mates, a forced mate kept | 1,482 (98.8 %) | 1,486 (99.1 %) | 5 / 9 | 0.42 |
| mates, kept at the shortest | 1,326 (88.4 %) | 1,332 (88.8 %) | 65 / 71 | 0.67 |
| tactics | 1,639 (94.7 %) | 1,653 (95.5 %) | 21 / 35 | 0.08 |
| tactics, the best move is quiet | 609 of 683 (89.2 %) | 619 (90.6 %) | 16 / 26 | 0.16 |
| tactics, end games (phase 0-6) | 370 of 387 (95.6 %) | 368 (95.1 %) | 7 / 5 | 0.77 |

## Two routines for the 68000 and the 68040 (22 Dec 2026)

The same nodes, in fewer clocks. Two places still ran in C in the released programs' settings:

- **The evaluation's end games.** `evaluate.s` left to the C every position with a side without pawns, or
  with nothing but kings and pawns: 45 % of the evaluations at phase 0-6 and 16 to 18 % at 7-10. It now does all but
  king and pawn against king, which the C looks up in its bitbase. The mop-up term's ten products are
  read from three tables that `eval_init()` fills from the weights (990 bytes together).
  The common case has no test more than before.
- **The quiescence with the transposition table** (`qsearchtt.s`): `qsearch.s` with the probe and the store of `tt.c`
  written out in it, for the option QSearchTT.

One call of the evaluation on random boards (`tests/m68k/evaltest.c`, 300 a class, the first fit's weights):

| Board | 68000, C | 68000, routine | 68040, C | 68040, routine |
|---|---|---|---|---|
| one side without pawns | 14,647 | 3,017 | 1,219 | 518 |
| no pawns | 16,833 | 2,375 | 1,310 | 423 |
| kings and pawns | 12,819 | 2,991 | 1,250 | 540 |

Clocks a node in the search, 100 positions from self-play a phase range, the hash table's clear between them
included:

| Machine | Phase | Depth | Nodes | Before | Evaluation | Both | Change |
|---|---|---|---|---|---|---|---|
| 68000, Willi II.4 light | 0-6 | 5 | 259,075 | 22,871.9 | 19,038.1 | 18,636.8 | -18.5 % |
| | 7-10 | 4 | 161,769 | 20,889.9 | 19,315.7 | 18,660.0 | -10.7 % |
| | 11-24 | 4 | 154,608 | 22,694.4 | 22,692.6 | 21,707.3 | -4.3 % |
| 68040, Willi III.3 | 0-6 | 7 | 1,136,500 | 3,214.0 | 3,013.2 | 2,996.3 | -6.8 % |
| | 7-10 | 6 | 680,970 | 3,234.2 | 3,155.5 | 3,131.3 | -3.2 % |
| | 11-24 | 6 | 632,240 | 3,736.5 | 3,736.4 | 3,704.0 | -0.9 % |

The 68000's clocks are exact. The 68040's are a cost model's without its caches; the NeXT has not been
measured with these routines. No game has been played with them: what the time saved is worth in
strength is not known.

In the check build (`-DASM68K_CHECK`) the quiescence with the table starts twice from the same table: what
the C stored is put back before the routine runs, and both must leave the same entries.

## CalcSim Chess Amiga 500 on the AROS ROM (25 Dec 2026)

Emulated Amiga 500, 512 KB chip and 512 KB expansion memory, one drive; free bytes, from exec's lists.

| | Kickstart 1.3 | AROS |
|---|---|---|
| in the boot block's program, before AmigaDOS | 998,232 | 898,864 |
| the same with a screen of 320 x 256 in 16 colours and its window, by intuition.library | 954,768 | 796,152 |
| at AmigaDOS's prompt | 947,808 | 694,000 |

A screen of intuition.library takes 101,144 bytes on AROS: 42,968 of chip memory and 58,176 of the other. The second part is the same with one plane, with
200 rows, with planes of the caller's and without a font, and CloseScreen() gives it back. The game needs about 840,000 bytes
beside its picture. With a copper list of its own the picture takes 41,280 bytes, and that fits.

Three searches to depth 6 (12,439 nodes) take 34.6 s on AROS and 33.3 s on Kickstart 1.3, node for node the same.

## The network on the 68020, 68030 and 68040

Until then these processors ran the network's C (`c/net.c`), the 68000 its assembly (`m68k/68000/net.s`). `m68k/gen/net020.py` writes the last step
and the output as one pass: four sums of eight bits are made in a register, stored, and give their products from the same register. The way back
over several moves, castling and the table of values stay in C. Clocks a node over the 60 bench positions, 4,590 nodes each, with the
options of the Amiga 500 program; the trees before and after are the same:

| Model | Positions | Before | After | Change |
|---|---|---|---|---|
| 68020 | middle game | 17,994 | 11,952 | -33.6 % |
| | end game | 13,947 | 9,801 | -29.7 % |
| 68030 | middle game | 16,309 | 10,601 | -35.0 % |
| | end game | 12,588 | 8,668 | -31.1 % |
| 68040 | middle game | 6,504 | 3,849 | -40.8 % |
| | end game | 5,012 | 3,167 | -36.8 % |
| 68000 | middle game | 16,500 | 16,500 | none |
| | end game | 14,503 | 14,503 | none |

The figures of the 68020 to 68040 are a cost model's, that of the 68040 without its caches; no real machine has been measured. Beside its
C on every call the pass was run on all three; eight faults planted in it, one at a time, were each found on each of them.

## Identity

Every figure above is for one search, Willi I's, except in the section on Willi II. The checks behind that statement, for every build:
the bench signatures of `tests/signatures.json` (for Willi II 24 bench lines over two table sizes
and the options, for Willi III 31), the perft suite to depth 5 (30 positions, sum 7b4f5cdc), the tree self-test to depth 4
on Kiwipete (4,085,603 leaves, every node checked) and the A/B test on fourteen positions (the
main search with its selectivity off against plain alpha-beta). Each assembly routine was in addition run beside its C on every call (`-DASM68K_CHECK`)
on the emulated 68040 and on the DS90, with no difference; CI does the same on every change, on
the 68000, 68010, 68020, 68030 and 68040 models of `tools/m68k-run` (bench d4 with the check, bench d4
and d5 and the tree self-test with the routines alone).

## The step after Willi IV.2 NN64: sums on demand and two passes (25 Dec 2026)

Clocks a node of the searches of 60 positions, 30 middle games and 30 end games, 4,590 nodes each, with the options of CalcSim Chess Amiga 500. The
68000's clocks are exact for a machine without wait states; the others are the cost models of `tools/m68k-run`, not compared with a real machine. Every
column searches the same tree in every row.

| Step | 68000 middle | 68000 end | 68020 middle | 68020 end | 68030 middle | 68030 end | 68040 middle | 68040 end |
|---|---|---|---|---|---|---|---|---|
| before | 16,500 | 14,503 | 11,952 | 9,801 | 10,601 | 8,668 | 3,849 | 3,167 |
| hand-set sums on demand, the undo record's place kept | 16,267 | 14,337 | 11,824 | 9,730 | 10,504 | 8,621 | 3,814 | 3,151 |
| pieces under attack in one pass | 15,762 | 14,391 | 11,041 | 9,612 | 9,822 | 8,514 | 3,563 | 3,111 |
| squares round the king in one pass | 15,791 | 13,981 | 11,053 | 8,783 | 9,836 | 7,769 | 3,569 | 2,850 |
| repetitions, `pseudo_legal`, the memo | 15,702 | 13,798 | 11,024 | 8,734 | 9,805 | 7,722 | 3,556 | 2,830 |
| together | -4.8 % | -4.9 % | -7.8 % | -10.9 % | -7.5 % | -10.9 % | -7.6 % | -10.6 % |

The first pass costs the 68000 0.4 % in end games, where the side to move has few pieces to ask about, and the second costs 0.1 to 0.2 % in middle games, where
the enemy has too many men for it. The 68020 to 68040 gain more from the two passes because their sets asked the C for each king move and had
the loop over the pieces in C. On an x86 processor of today neither pass changes the speed of the C.

Looked at and not written: `tt_probe`, `tt_store` and the sort of the quiet moves. From the compiler's code and the profile each would gain 0.2 % at most;
that is an estimate, not a measurement.

## The step after that: the search by hand on the 68000 (26 Dec 2026)

The same 60 positions, options and model; the 68000 alone. Every row searches the same tree, with the same moves and scores.

| Step | middle | end | program, bytes |
|---|---|---|---|
| before | 15,702 | 13,798 | 179,086 |
| `prune_quiets` | 15,538 | 13,654 | 179,118 |
| hopeless quiet moves left out before the test and the scores; the null-window nodes in assembly | 14,438 | 12,037 | 183,578 |
| the open nodes below the root too | 13,999 | 11,755 | 182,194 |
| the network's usual case straight through | 13,891 | 11,701 | 182,426 |
| quiet moves made, tested and scored in one pass | 13,660 | 11,551 | 183,938 |
| evasions from the squares that end the check | 13,510 | 11,395 | 185,026 |
| a shorter way to the pawns in the pass for attacked men | 13,497 | 11,389 | 185,026 |
| together | -14.0 % | -17.5 % | +5,940 |

The profile is flat after this. The network takes 32 % in middle games, three quarters of it the output, 128 products read from a table; the capture generator 10 %,
make and unmake 12 %. The 68020 to 68040 sets have none of the new routines; there only the first half of the second row, in C, applies, and it was not measured.
