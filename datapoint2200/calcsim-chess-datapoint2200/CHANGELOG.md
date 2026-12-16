# Changelog

## 16 Dec 2026: new names, versions and tags

- Project decision of 16 Dec 2026, one naming convention for the project's chess programs: CHESS2200-2026 is now
  **CalcSim Chess Datapoint 2200**, its first release (r1, 9 Dec) version 2026.1 and its r2 of 13 Dec version
  2026.1 revision 2; CHESS2200, the faithful translation of the 1977 algorithm, is now **MicroChess for the
  Datapoint 2200** 2026.1. The folder moved from `datapoint2200/chess2200` to
  `datapoint2200/calcsim-chess-datapoint2200`. Tags: `datapoint2200-calcsim-chess-2026.1`,
  `datapoint2200-calcsim-chess-2026.1-r2`, `datapoint2200-microchess-2026.1`; `chess2200-2026-final` stays.
- No program, image or tape changed: the published bytes, their file names and the programs' screens keep the
  former names.

## 9 Dec 2026: imported into retro-software

- CHESS2200 and CHESS2200-2026, their sources, tools, cassette images, and the porting and optimization notes
  (pull request #10).
- `PORTING.md` states the fault of the clock handler exactly: BETA and ALPHA take effect only at the next
  instruction's cycle 0, so the handler waits one instruction before it uses H:L (pull request #11).

## 13 Dec 2026: CHESS2200-2026 r2

- CHESS2200-2026 revision r2: the 1 ms clock handler can no longer be entered again while it runs (location 0
  holds DI, JMP TICK; TICK ends POP, ALPHA, EI, RET). The checks against the 8080 edition pass unchanged. A new image
  and tape, pinned in `build/SHA256SUMS`; the r1 image and tape stay in `history/r1/`. CHESS2200 (1976) has no
  clock handler and is unchanged. The museum's Library pins the r2 tape from CHESS2200-2026 pack 1.1.0.

## 12 Dec 2026

- `build.sh` checks its products against `build/SHA256SUMS`; the joined sources and listings it writes are ignored
  by git.
