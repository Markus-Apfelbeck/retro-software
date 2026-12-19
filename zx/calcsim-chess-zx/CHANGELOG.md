# Changelog

## 2026.1, 19 Dec 2026: the first release

The tape `calcsim-chess-zx-2026.1.tap`: a BASIC loader, the program (6000h) and the engine (8100h).

- **The engine Xaver III**, the engine of CalcSim Chess MSX 2026.5, from the same source (`xaver/engine`) built
  for the Spectrum (`-DMACH=1`: everything 8000h higher, in the uncontended RAM). Without a transposition table, a
  bitbase or a book, as on an MSX with no free memory segment; node for node that MSX build on 1,036 test positions
  at 2,048 nodes and in every port gate.
- **The keys of Quirkafleeg 48K v2.9** (owner's decision, 19 Dec 2026): moves as from and to square, the commands N
  B R S T E H M C F P with ENTER, SPACE to move at once, 0 to delete, its eleven time controls in its order; plus `I`
  (or `?`) for the key page and the cursor keys for moving pieces.
- **The screen:** the board in 16 x 16 squares without attribute clash, the last move, check and cursor marked; both
  clocks; the last ten moves in long algebraic notation; the engine's depth and best move while it thinks.
