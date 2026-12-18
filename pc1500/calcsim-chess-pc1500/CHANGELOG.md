# Changelog

## 2026.1, 18 Dec 2026: the first release

- The engine **LEO pocket**: CalcSim Chess C64's engine LEO VII reduced for a small machine, without the
  transposition table and the Zobrist key (repetitions in the search from the moves alone), with a history table of
  one page and a move stack of 320 entries; frozen on 17 Dec 2026 after a 400-game test on the C64 against LEO VII
  (-46 Elo, 95 % interval -77 to -16, at the same time per move).
- Translated routine by routine to the LH5801 and checked against the 6510 program node for node: 36 test positions
  searched to depth 4 (101,435 nodes) and depth 5 (278,837 nodes), every node's window, depth, ply and move equal,
  the best move and score equal.
- The shell on the PC-1500's line of 26 characters: nine levels, either colour, moves typed as E2E4, take-back, the
  board rank by rank, and the board printed on the CE-150 by six BASIC lines.
