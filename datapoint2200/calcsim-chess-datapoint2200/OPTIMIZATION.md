# Optimization log: the chess programs for the Datapoint 2200

Project decision (9 Dec 2026): each 2026-style engine gets deliberate, measured optimization passes:
memory, then speed, then strength. Correctness gates (perft, same-move) stay green after every pass. The 1976
edition takes only move-identical speed/size passes. Every entry records before/after numbers and the host load.

## CalcSim Chess Datapoint 2200

### Pass 0: the first complete translation (9 Dec, 10:42 UTC)
- Image 11.4K (0000H-2D60H): boot 0.2K, io 0.8K, 2026 code 8.5K (8080: 6.1K, ratio 1.4), tables 0.25K,
  PST 0.5K, texts 1.0K, book 0.3K.
- RAM after the first layout cuts: 22 pages (board + start position on one page, input line and start block in
  the soft stack's unused halves, game record + keys contiguous). Total 8 pages over the 16K.

### Pass 1 (memory), step 1: layout (9 Dec, 10:44 UTC)
- SEARCH's frames (40 x 12 bytes) and the soft stack (48 entries) moved into the screen copy's unused columns
  80-127 (six 128-byte line slots): -4 pages. The input line after the 40 undo records the search can use
  (records 0-39: SEARCH makes moves only below MAXPLY), the start position's block on page 0 after the boot.
- RAM 22 -> 18 pages; image unchanged (11.4K). Still 4 pages over 16K: next the move stack by measured peak use
  and the code (8.3K: SEARCH 559, MAKE 553, BOOK 340, FENCMD 316, ID 255, PERFT 232, SHOWMV 230, RFRONT 222,
  H0242 221, UNMAKE 215 bytes).

### Pass 1 (memory), step 2: fit 16K (9 Dec, 10:49 UTC; load 1.05)
| item | pass 0 | step 1 | step 2 | 8080 edition |
|---|---|---|---|---|
| image (bytes) | 11,617 | 11,617 | 11,617 + 139 (start block, input line in its last page) | 6,070 code + data |
| work RAM (pages) | 22 | 18 | 16 + 2 (undo records at the top, exact length) | 32 (4000H-5FFFH) |
| end of RAM | 4B00H | 4400H | 4000H (fits, no margin) | 6000H |
| game length (plies) | 255 | 200 | 150 | 400 |
| move entries / limit | 384 / 320 | 384 / 320 | 256 / 192 | 704 / 640 |
| search plies (MAXPLY) | 40 | 40 | 32 | 40 |

- Fix found on the way: the killers' first placement (0060H, 160 bytes) overlapped io.inc's code at 00A7H; now
  0004H-0083H (128 bytes), asserted below the end of the boot code.
- The limits are the price of fitting at all. Pass 1 continues on the code (8.3K) to buy them back:
  redundant immediate loads (scan: 40 LH, 82 bytes), loops for the unrolled undo record, cold macros as
  subroutines, the small-tables page's 114 free bytes.

### Correctness baseline for the passes (9 Dec, 11:03 UTC; host load 8-13)
- Perft (tests/perft-2026.txt, 24 lines up to depth 4, the expected values checked with an independent perft):
  the 2200 and the 8080 agree on every line.
- Fixed-depth THINK (tests/go-positions.txt, 36 positions; clock frozen, book off): depth 2 gives the same
  move, score and node count on all 36. Depth 3 gives the same on 32. In the other 4 the moves and scores
  agree, but the node counts differ (12181 vs 12192, 4383 vs 4386, 11688 vs 11725, 11589 vs 12121).
- The 4 differences are the port limits, not the translation: with its move-entry limit patched to 192
  entries and MAXPLY to 32, the 8080 reproduces the 2200's node counts exactly on all 4. The move-stack limit
  therefore already acts at depth 3 in busy middlegames. That is the measured case for spending reclaimed
  RAM on the move stack first.
- Speed baseline (pass 0 code, depth 3, the 36 positions): 65-131 nodes per second of 2200 machine time.
  The 2200 needs 1.5-1.7x the 8080 edition's machine time for the same search.

### Pass 1 (memory), step 3: code and placement (9 Dec, 11:18 UTC; host load 19-21)
| change | bytes |
|---|---|
| RFRONT: byte-wise block move replaced by entry swaps through PICK's SW1 (same order as the 8080's move) | 222 -> 68 |
| V-form cell loads (LDAV/STAV/LHLDV/SDEV/LDEV: no LH where straight-line code already set H = VPG; 17 uses, each checked at build time) | -34 |
| short texts into the small-tables page's free bytes; the other texts before the aligned tables, so the alignment gap shrinks | image a page shorter |
| start block and input line after the image, each kept within one page | - |

- End of image 2D5EH -> 2C51H (-269 bytes); end of RAM 4000H -> 3F00H, and the free page goes to the move stack:
  **5 pages, 320 entries, limit 256** (was 4 / 256 / 192).
- Result: fixed-depth THINK at depth 3 now gives the same move, score and node count as the 8080 on **36/36**
  positions (was 32/36). The 4 earlier differences came from the move limit.
- Next page: 203 more bytes before the aligned tables (the large cold routines BOOK 340, PERFT 232, ID2 305
  against the 8080's 198, 119, 198).

### Pass 1 (memory), step 4 and two fixes (9 Dec, 11:22 UTC; host load 20-30)
| change | bytes |
|---|---|
| PERFT keeps its node in SEARCH's frames (FSAVE/FLOAD, PLY + 1), not four soft-stack pushes and pops | 232 -> 137 |
| BOOK: the game-record compare through one helper (BKCMP: PUSH/POP H:L in place of two XCHGs per byte) | 340 -> 292 |

- Code end 23CBH -> 239FH.
- **Assembler fix.** An EQU that uses a symbol defined further down (SSHI EQU SHPG+4; GKEYS EQU
  GAME+3*MAXNP) took a wrong value in pass 1, and with two passes the code before the EQU kept it. The
  effect: the 2026 soft stack sat in code pages 4-5, and the game's position keys overwrote the start of
  the game record. The book test found it (the book was lost at ply 7). dp2200asm now repeats pass 1 until
  every symbol is stable and rejects any EQU that still changes in pass 2 (a phase error). The 1976 binary
  is unchanged (it has no such EQU).
- New gate: the opening book on both machines (`chess2200h c26book`): the moves chosen for clocks 0-15 at
  every ply of a book line agree.
- Re-run after the fix: fixed-depth THINK at depth 2, 36/36 equal; book equal. 1976 GO at level S: 36/36
  equal.

### Pass 1 (memory), step 5: placement (9 Dec, 11:24 UTC; host load 19-21)
- The start block (38 bytes) goes to page 0 after the killers, in the loader's dead bytes. The input line
  (101 bytes) moves to the top of the move stack: the search's slack above MVLIM, which only a search can
  reach, and no input is read during a search. Assertions cover both.
- The book and the first texts sit before the aligned tables; the other texts go after the piece-square
  tables. The alignment gap shrinks from 212 to 41 bytes.
- End of image 2C51H -> 2BC0H; tape 46 -> 45 records. A page is free and goes to the game record:
  **200 plies** (was 150).

| limit | 8080 edition | pass 0 (first fit) | now |
|---|---|---|---|
| game length (plies) | 400 | 150 | 200 |
| move entries / search limit | 704 / 640 | 256 / 192 | 320 / 256 |
| search plies | 40 | 32 | 32 |

Gates after the step: perft quick set, book, and fixed-depth THINK depth 2 (36/36) are equal to the 8080. The
2026 edition plays from tape on the chip model (1.e4 Nf6 from the book, then 2.Nf3 Nxe4: depth 3, 861 nodes,
11.4 s).

### Pass 2 (speed), step a (9 Dec, 11:41 UTC; host load 21-27)
Measured on the chip model, clock frozen, book off: THINK to depth 3 on the 8 positions of tests/prof-set.txt
(23,738 nodes; the node counts are unchanged, so every cycle saved is a cycle per identical tree).

A harness fix first: the profiler stepped past the depth test, so its THINK ran on until the clock stopped
it. The earlier per-routine shares were taken on deeper, time-limited searches; the numbers below are the
first ones at the stated depth.

| routine | change | cycles before | after |
|---|---|---|---|
| FSAVE | two cells a turn: the second into B, the first in A; one bound test (was one cell a turn with a counter) | 10,833,785 | 7,548,072 |
| FLOAD | the same | 11,286,566 | 8,286,270 |
| PICK | the scan walks the score bytes; L + 4 with one carry test; the end mark MVHI + 3; INCHK read before ATEND, which leaves H:L = MVCUR | 10,509,906 | 8,072,452 |
| ADDMV | A keeps L while the entry is written (L + 1 = AD 1 / LLA); the carry of MVPUT + 4 used across the loads | 12,466,842 | 11,863,324 |
| SLIDE | CAPONL read once a ray, two inner loops (neutral: rays are short in these positions; kept for open ones) | 15,903,954 | 15,907,462 |

| | pass 1d | pass 2a |
|---|---|---|
| cycles, 8 positions | 176,549,469 | 167,099,967 |
| nodes/s (2200 machine time) | 84.0 | 88.8 |

Code size: the image end is unchanged (the 26-byte gap before the aligned tables took the growth).
Gates: perft (24 positions), book, THINK depth 2 (36/36) equal to the 8080; depth 3 re-run.

### Pass 2 (speed), step b (9 Dec, 11:51 UTC; host load 20-24)
| routine | change | cycles before (2a) | after |
|---|---|---|---|
| AKSTEP (king part) | the attacking king by one look-up: its square K (piece-list slot 0) is next to C when DIRT[K-C+77H] = K-C; the eight king steps are gone, the knight steps stay | 7,971,924 | 3,936,873 |
| ATTKD | the ray loops end on the table pointer E (no counter cell) | 8,623,544 | 7,930,698 |
| STEP | the table's end in C, the from-square in D (read once a call, not once a step) | 11,036,109 | 9,144,225 |

| | pass 1d | pass 2a | pass 2b |
|---|---|---|---|
| cycles, 8 positions, depth 3 | 176,549,469 | 167,099,967 | 160,458,711 |
| nodes/s (2200 machine time) | 84.0 | 88.8 | 92.5 |

Speed pass 2 so far: -9.1 % cycles for identical trees (+10.1 % nodes/s). The attack test's result is a yes or
no, so the order of its tests does not change the search.

Gates after 2b: perft 24/24 ALL OK, book equal, THINK depth 2 36/36 equal; depth 3 running (tests/c26go-d3-pass2b.log).

### Pass 2 (speed), step c (9 Dec, 12:14 UTC; host load 21-22)
| routine | change | cycles before (2b) | after |
|---|---|---|---|
| MAKE | the undo record written with A keeping L (L + 1 = AD 1 / LLA) | 14,769,873 | 14,382,427 |
| UNMAKE | the same for its reads | 8,651,984 | 8,209,076 |

Profile set, depth 3: 159,625,235 cycles, 92.9 nodes/s (pass 1d: 84.0; -9.6 % cycles).

Not done, measured as too small for the bytes: PSQV without its index cell (about 0.7 % for about 10 bytes);
SLIDE with the capture-only choice once a call instead of once a ray (about 20 bytes).

Gates after 2c: perft 24/24 ALL OK, book equal, THINK depth 2 36/36 equal (against the unchanged 8080 edition).

## Pass 3 (strength): method and candidate log
Each candidate is made in CalcSim Chess Poly-88 first. It is played against the unchanged edition on the 8080 (the
harness's c26self: book openings from seeded clocks, each opening twice with colours swapped, the time per move
varied by -12..+12 % per opening so that repeated openings give new games; mate, stalemate, threefold repetition,
50 moves, bare material and 190 plies end a game). Levels: S (300 ticks, 5 s a move) and B (900 ticks, 15 s).
A change is kept only on a clear gain (the lower 2-sigma bound above 50 %) at both levels, and only if it fits the
2200. Scores are the new edition's; +- is 2 sigma of the mean game score.

| candidate | bytes 8080 / 2200 | S (200 games) | B (200 games) | verdict |
|---|---|---|---|---|
| futility margin 100 (was 150) | 0 / 0 | 50.5 % +- 3.5 | - | rejected: no gain |
| futility margin 250 | 0 / 0 | 49.8 % +- 3.9 | - | rejected: no gain |
| a root move into a game position seen once scores a draw | 13 / about 14 | 54.0 % +- 4.8 | 44.2 % +- 5.5 | rejected: a loss at B |
| the same, seen twice (a real threefold) | 14 / about 15 | 49.8 % +- 4.6 | 53.2 % +- 4.8 | rejected: no clear gain |
| seen once, scored a draw less 0.5 (contempt) | 13 / 14 | 55.8 % +- 5.0 (+40 Elo, 2 sigma +5..+76) | 49.2 % +- 4.7 (300 games) | rejected: a gain at S only |
| the next iteration while time is left (was: only in the first half) | -1 / about -4 | 52.2 % +- 3.9 | 50.2 % +- 4.0 | rejected: no gain |
| null move, R = 2, depth >= 3, not in check, not twice in a row, a piece besides pawns | about 185 / over 100 | 50.0 % +- 3.9 | 47.9 % +- 6.3 (73 games, stopped) | rejected: no gain, and too large for either edition (its 8080 test build moved the work area) |

Result of the first round: no candidate kept; both editions stay move-identical. The contempt variant was built for the
2200 too (14 bytes). Six whole games of it against the unchanged edition at depth 3 were move for move the same on
the 2200 and on the 8080. That cross-machine game check is now a gate for any kept change.

Observation that started the pass: with the same edition on both sides, 38 of 40 games ended in a threefold
repetition, many with a large material difference. The search knows nothing about repetitions.

## Final state (9 Dec, project decision)
Strength work for the 2026 editions of the 2200 and the 8080 is closed after round 1; it continues with the C64
edition, which has room for the larger candidates. CalcSim Chess Datapoint 2200 as of speed pass 2c and CalcSim
Chess Poly-88 2026.1 (unchanged) are the final 2026 editions; they play the same moves. One correction after the
freeze (9 Dec): TICK gained an LAA after its BETA (calcsim #3831, PORTING.md): 1 byte and 3.2 µs a millisecond tick
(0.3 % of the machine's time while the clock runs). The search's trees are unchanged; perft, book, depth 2 and the
whole-game check were run again. Tag: datapoint2200-calcsim-chess-2026.1.
