# Sharp MZ-2500

Programs for the Sharp MZ-2500 (1985; the MZ-2531 and the MZ-2521): a Z80B at 6 MHz, 640 x 200 graphics in 16
colours, 3.5-inch 2DD floppy drives.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess MZ-2500 – 2026.1, a chess program for the MZ-2500 (engine Xaver 1 of CalcSim Chess MSX), derived from MicroChess | `calcsim-chess-mz2500/` | `images/calcsim-chess-mz2500-2026.1.d88` (bootable 3.5-inch 2DD disk) | [Run it](calcsim-chess-mz2500/README.md#run-it) | [Build it](calcsim-chess-mz2500/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). Each program's
`build.sh` rebuilds its image from this repository and checks it byte for byte; `sh build.sh` here runs them all.
