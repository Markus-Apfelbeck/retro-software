# Changelog

## Source, 19 Dec 2026 (no new release)

- The engine copy `src/b0/` is gone: the program builds from `../../leo/engine`, LEO's one source for the C64, C128,
  VC 20, PET and NES programs, with the VC 20's engine map `engine/mach/vc20.a` and the version LEO VII (LV 70). The
  PRG, the disk, the tape and the bench are byte for byte those of 2026.1.

## 2026.1, 16 Dec 2026: the first release, engine LEO VII

- The chess program of CalcSim Chess C64 2026.2 for the Commodore VC 20 (VIC-20), PAL or NTSC, with 32 KB of
  expansion memory in blocks 1, 2, 3 and 5.
- The engine is LEO VII, the search and evaluation of CalcSim Chess C64 2026.2 at their full size: the VC 20 build
  searches the C64 engine's trees node for node.
- The shell: a board of multicolour characters with the program's own figurines, typed moves (`e2e4`), seven levels
  by the average time a move (2 s to 180 s), a move back, the board turned, the program on either or both sides; the
  small opening table of CHESS8080-2026.
- Left out against the C64 program: the larger opening books, pondering, the move list, figurine notation, sound and
  the statistics.
- On a disk (D64), a tape (TAP) and as a PRG.
