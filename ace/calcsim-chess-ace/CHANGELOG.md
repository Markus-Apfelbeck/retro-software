# Changelog

## 2027 alpha 3, 30 Dec 2026

- **CLOCKS OFF** stands in the panel as long as the clocks are stopped.
- **`t` starts the clocks,** as its words CLOCKS ANEW say. In alpha 2 stopped clocks stayed stopped.
- **The move list** keeps the space behind the number from move 100 on.
- **LOADING CALCSIM CHESS, ABOUT 4 MINUTES** stands on the screen while the long part of the tape loads. The room for your own words is some 50 bytes smaller for it.
- Engine, network and play are alpha 2's.

## 2027 alpha 2, 30 Dec 2026

The first published version, for tests on real machines.

- The engine Xaver V NNUE 16 with the search and the network of CalcSim Chess ZX Spectrum 48K 2027 RC3, on the Ace's 48K pack.
- A drawn board, moves by typing or with the arrows, eleven time levels, take-back, hint, set-up, two players, two clocks.
- Loaded with one line of Forth. `q` gives Forth back with your own words, `go` goes on with the game.
- Checked in emulation only: loading, keys and clocks, whole games of the program against itself whose moves a second program found legal, castling, en passant, all promotions, mate, stalemate and
  the draws. It has not run on a real Jupiter Ace and has played no match. *Known limits* in `README.md` names what is open.
