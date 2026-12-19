# Tests

The tests of CalcSim Chess C64 2026.4 (engine LEO VII.2). The positions are in `positions/`, the results the released
engine gives in `expected/`. Two kinds of test need no emulator and run with `sh tests/run.sh` (and in `build.sh`);
the others run the engine itself, `build/chess64-core.prg`, in the project's test harness.

## Without an emulator (`run.sh`)

| Test | What it checks |
|---|---|
| perft | `perft.py`, an independent perft in Python written apart from the 6510 engine, reproduces every count of `positions/perft.txt` |
| expected results | every move in `expected/` is legal in its position (by `perft.py`'s move generator), every expected file covers its position file in order, and the node totals add up |

## With the test harness

The harness emulates a 6510 on 64 KB of flat RAM without the KERNAL, loads `build/chess64-core.prg` (the engine with
stub entry and exit points, `src/chess64-core.a`), sets each position through the engine's own FEN routine and calls
THINK, PERFT and the rest by their symbols in `build/chess64-core.sym`. It counts the 6510's cycles as machine time
(0.985 MHz) and reads the results from the engine's cells. It lives in the project's development tree, together with
the match harness and the Texel tuner, and is not part of this repository; the expected values here are what it
produced for the released engine on 19 December 2026 (LEO VII.2: bench and mates unchanged, node for node; the tactical set the same moves).

| Test | Positions | How | Expected |
|---|---|---|---|
| perft | `perft.txt`: 24 counts on 7 positions | PERFT to the given depth | the counts in the file; all 24 equal |
| node-identity bench | `bench.txt`: 36 positions | THINK to depth 4, the clock frozen, the book off | `expected/bench-d4.txt`: move, score, nodes each; 91,804 nodes; the harness's fingerprint 20024aa1a6d74556 (at depth 5: 245,148 nodes, fingerprint 386b3bcb611e5d42, the strength tests' core) |
| mate sets | `mates.txt`: 30 mates in 2 or 3 | THINK to depth 4 and to depth 5 | `expected/mates-d4.txt` (21 mates found), `mates-d5.txt` (27 found) |
| tactical set | `tactical.txt`: the 14 decisive mistakes of LEO III in a 40-game match | THINK with 15 s of machine time (900 ticks), the book off | `expected/tactical-15s.txt`: the moves, and their loss by Stockfish 19 at depth 16: 9 of 14 still drop 150 cp or more, the same 9 moves as LEO VII and VII.1 |
| conversion suite | `conversion.epd`: 50 won positions | the winning side played at 15 s against the same engine defending, to mate, a draw or 300 plies | measured per release: LEO I 45, LEO III 46, LEO IV 47 of 50 won (not measured again for LEO VII, VII.1 or VII.2) |

A change meant only to make the engine faster must leave the bench, the mate sets and the tactical set unchanged:
the same move, score and node count on every position. A change meant to make it stronger is judged by games (a
sequential probability ratio test in self-play), not by these sets; they only show what it changed.

The scores are in centipawns for the side to move; a score beyond ±6000 is a mate score. The moves are written as
from-square and to-square (`e2e4`).
