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

## Identity

Every figure above is for the same search. The checks behind that statement, for every build:
the bench signatures of `tests/signatures.json` (sixteen bench lines over two table sizes and the
options), the perft suite to depth 5 (30 positions, sum 7b4f5cdc), the tree self-test to depth 4
on Kiwipete (4,085,603 leaves, every node checked) and the A/B test on fourteen positions (the
main search with its selectivity off against plain alpha-beta). Each assembly routine was in addition run beside its C on every call (`-DASM68K_CHECK`)
on the emulated 68040 and on the DS90, with no difference.
