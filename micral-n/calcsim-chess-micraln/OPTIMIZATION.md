# Speed pass: MicroChess for the Micral N

Project decision of 10 Dec 2026: MicroChess for the Micral N is optimised for speed at the machine level only. The
algorithm and the moves stay the same, with a target of about 10 minutes a move (median).

## Measurement

GO on the 36 positions of `tests/go-positions.txt` at levels S, B and N. The times are 8008 machine time at 500 kHz on
chip-i8008. Before the pass, a profile at level S over the 36 positions put 61 % of the time in CMOVE's search of
BOARD (CMLOOP) and 8 % in SRET.

## Changes

| step | change | median at S |
|---|---|---|
| 0 | the first translation (images of 10 Dec, morning) | 1,187 s |
| 1 | the BOARD scans of CMOVE and MOVE with a sentinel below BOARD: `DCL / CPM / JFZ`, 24 states a piece, where the 2200's loop took 59 | 788 s |
| 2 | INV, a page that gives for each square the BOARD slot on it (or none). CMOVE and MOVE read it in place of the scan; MOVE, UMOVE and REVERSE keep it; GO, CHKTST and the harness entries build it from the board | 536 s |

Step 2 supersedes step 1's loops. REVERSE rebuilds INV in two passes over the 32 slots, about 4,500 states, against
the CMOVE calls between two reversals, which save about 380 states each.

## Result

| level | median before | median after | mean before | mean after | max before | max after |
|---|---|---|---|---|---|---|
| S | 1,187 s (19.8 min) | 536 s (8.9 min) | 1,036 s | 468 s | 2,104 s | 898 s |
| B | 1,199 s (20.0 min) | 544 s (9.1 min) | 1,156 s | 526 s | 3,554 s | 1,660 s |
| N | 1,228 s (20.5 min) | 556 s (9.3 min) | 1,180 s | 536 s | 3,594 s | 1,676 s |

## Gates

The gates after the pass:
- **perft:** the generator's move list equals the 8080 edition's at every node, to depth 4.
- **GO:** at S, B and N, 36 of 36 equal to the 8080 edition, and the moves and values are those of the build before
  the pass.
- **Stack:** at most 5 return addresses.
- **Build:** the image is byte-identical under asm8008.
