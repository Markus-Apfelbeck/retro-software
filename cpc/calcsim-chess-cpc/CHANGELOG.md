# Changelog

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
