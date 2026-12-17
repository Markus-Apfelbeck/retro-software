# Willi: measurements

The figures behind the engine's design. Machine time is the emulated machine's own clock. The NeXT
figures come from the project's emulated NeXTstation Color Turbo (68040, 33 MHz; Motorola's
instruction timings and a model of the 4 KB caches), the DS90 figures from the emulated DIAB
DS90-10 (68010, 10 MHz). Bench: the ten positions of `uci/main.c` to a fixed depth, search time
only.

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

| Processor | Program | C | Eleven routines |
|---|---|---|---|
| 68020 | default, 68020-040 routines, `-m68020` | 13,219 clocks a node | 10,534 (+25 % nodes a second) |
| 68030 | default, 68020-040 routines, `-m68030` | 11,899 | 9,450 (+26 %) |
| 68040 | the same, `-m68040` (for comparison) | 4,764 | 3,391 (+41 %) |

The routines gain less on the 68020 and 68030 than on the 68040: they were scheduled on the
68040's model, and the older processors spend more of a node in the instructions both the C and
the routines need (an indexed read costs 6 clocks in the 68030's cache case against 3 on the
68040, a taken branch 6 against 2). The instruction cache matters little in this model: with it
off, the 68030 needs 9,613 clocks a node (+1.7 %), since the manual's tables let a sequential
prefetch overlap execution and the engine's loops are longer than the cache (a third of the
fetched long words hit). Where the 68030's clocks go with the eleven routines (`m68k-run
--profile`, bench d4, the whole run): capture generator 1,465 clocks a node, search (C) 999,
attacker scan 990, evaluation 984, quiescence 846, make 797, en-prise test 557, threshold scan
449, unmake 419, gives-check 314, pawn structure 269, full generator 253, check information (C)
202, the legality tests (C) about 300.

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

## Identity

Every figure above is for the same search. The checks behind that statement, for every build:
the bench signatures of `tests/signatures.json` (sixteen bench lines over two table sizes and the
options), the perft suite to depth 5 (30 positions, sum 7b4f5cdc), the tree self-test to depth 4
on Kiwipete (4,085,603 leaves, every node checked) and the A/B test on fourteen positions (the
main search with its selectivity off against plain alpha-beta). Each assembly routine was in addition run beside its C on every call (`-DASM68K_CHECK`)
on the emulated 68040 and on the DS90, with no difference; CI does the same on every change, on
the 68000, 68010, 68020, 68030 and 68040 models of `tools/m68k-run` (bench d4 with the check, bench d4
and d5 and the tree self-test with the routines alone).
