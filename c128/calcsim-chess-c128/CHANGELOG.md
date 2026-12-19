# Changelog

## 2026.1, 19 Dec 2026: the first release, engine LEO VII.1

- A chess program for the Commodore 128 in C128 mode: the 80-column screen, the 8502 at 2 MHz all the time, a disk
  that boots itself or loads with `LOAD"CHESS128",8`.
- The engine is LEO VII.1, the search and evaluation of CalcSim Chess C64 2026.3, built from LEO's one source
  (`../../leo/engine`, machine 1), with the transposition table in the second 64 KB bank: 4,096 entries, eight times
  the C64's (+35.5 Elo [+20.8, +50.4] in 1,168 self-play games at 24 s a move, measured with LEO VII).
- The program: a board of 7 x 3 character squares, both clocks, the last eight moves and the search's figures; typed
  moves, the program on either side or both, two players, seven levels (2 s to 3 min a move on average, or depth 5),
  a move back, move now.
- Checked in emulation only, PAL and NTSC; no report from a real C128 yet.
