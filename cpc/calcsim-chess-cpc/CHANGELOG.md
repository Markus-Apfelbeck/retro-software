# Changelog

## 2026.1 alpha 3, 30 Dec 2026

- **The levels are averages: AVG5S, AVG10, AVG30, AVG60,** with the time account of CalcSim Chess ZX Spectrum. In alpha 1 and 2 a level was the longest time for a move, and the program used about half of it.
- **A new game begins as after loading.** The engine kept its history, its table and the values of positions over New Game, which could change its moves in the next game (never a rule); and the
  frame stayed where it was.
- **Keys typed while it thinks are dropped.** They were obeyed after its move, though nothing had shown them; an N could end a game that way.
- **Bishops alone, all on squares of one colour, are a draw,** however many and whose they are; before, only one bishop a side counted.
- **A pawn on the last rank:** the piece is asked for only when the move is legal; fire, COPY and space give the queen as ENTER does; ESC or DEL give the move up.
- **A wrong first square takes nothing.** In alpha 1 and 2 an empty square or the other side's man was taken as the first square, and every move after it was "Not legal". Now the program says
  "Wrong square"; another man of one's own is taken instead of the first, and ESC or DEL let go.
- With two players the program says whose move it is, "White moves" or "Black moves".
- Search and network are unchanged.

## 2026.1 alpha 2, 30 Dec 2026

- **The program as four expansion ROMs** of 16 KB, started with `|CHESS`. The first adds the command, the others hold the engine and the network and are found by a mark, whatever their
  numbers. Engine, network and play are alpha 1's.
- **Q, then Q leaves the program:** the machine starts anew, with BASIC and all its ROMs. After a fault while loading a key does the same.
- Checked in emulation only, on a CPC 6128: the four ROMs under different numbers, with the disk system and without it, with one missing.

## 2026.1 alpha 1, 30 Dec 2026

The first version, for tests on real machines.

- The engine Xaver V NN32 with the search and the network of CalcSim Chess ZX Spectrum 128K 2026.6, on the CPC 6128's 128 KB.
- A board in mode 1, moves by arrows, joystick or typing, take-back, four levels, both sides for the player or for the machine, German and English, a running clock.
- Checked in emulation only: joystick, keys and clock, whole games of the program against itself whose moves a second program found legal, castling, en passant, all
  promotions, mate, stalemate and the draws. It has not run on a real CPC and has played no match.
