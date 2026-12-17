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
(Ubuntu's m68k cross compiler, as in CI) with `-O2` and run by `tests/m68k/run.py`. The 68000 and 68010 count their bus cycles exactly, the
68040 counts by its cost model without its caches; the 68030 has no cost model.

| Processor | Configuration | C | With the nine routines | Nodes a second |
|---|---|---|---|---|
| 68000 | DS90 (`-DDNIX`), 68000 routines | 43,784 clocks a node | 33,344 | +31 % |
| 68010 | the same program | 43,691 | 33,254 | +31 % |
| 68040 | default, 68020-040 routines | 6,127 | 4,838 | +27 % |

Debian's build of GCC 13.3 gives a few clocks less a node, GCC 14.2 about 2 % more (44,583 on
the 68000 in C): the figures follow the compiler, the nodes do not.

The C here is GCC's, with the project's own multiply and divide helpers for the 68000 (a
32-bit product from three 16-bit `mulu`, a quotient by shift and subtract), so it is not the
DS90's D-CC build; the gain of the routines on the 68000 model (+31 %) is close to the one
measured on the DS90 (+33 % with eight routines, +43 % with nine and two C changes).

## Identity

Every figure above is for the same search. The checks behind that statement, for every build:
the bench signatures of `tests/signatures.json` (sixteen bench lines over two table sizes and the
options), the perft suite to depth 5 (30 positions, sum 7b4f5cdc), the tree self-test to depth 4
on Kiwipete (4,085,603 leaves, every node checked) and the A/B test on fourteen positions (the
main search with its selectivity off against plain alpha-beta). Each assembly routine was in addition run beside its C on every call (`-DASM68K_CHECK`)
on the emulated 68040 and on the DS90, with no difference; CI does the same on every change, on
the 68000, 68010, 68030 and 68040 models of `tools/m68k-run` (bench d4 with the check, bench d4
and d5 and the tree self-test with the routines alone).
