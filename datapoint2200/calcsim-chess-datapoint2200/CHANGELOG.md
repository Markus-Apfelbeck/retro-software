# Changelog

## 16 Dec 2026: new names, versions and tags

- Renamed to CalcSim Chess Datapoint 2200 (versions 2026.1 of 9 Dec and 2026.1 revision 2 of 13 Dec) and MicroChess
  for the Datapoint 2200 (2026.1); the folder moved to `datapoint2200/calcsim-chess-datapoint2200`. Tags:
  `datapoint2200-calcsim-chess-2026.1`, `datapoint2200-calcsim-chess-2026.1-r2`, `datapoint2200-microchess-2026.1`.
  No program, image or tape changed.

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
