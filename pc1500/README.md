# Sharp PC-1500

Programs for the Sharp PC-1500 pocket computer of 1981 and its PC-1500A, the LH5801 processor at 1.3 MHz.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess PC-1500 2026.1 (chess for the PC-1500A with the CE-161, engine LEO pocket; derived from MicroChess) | `calcsim-chess-pc1500/` | `images/calcsim-chess-pc1500-2026.1.bin` (for 0200-57EF), `images/calcsim-chess-pc1500-2026.1.bas` | [Run it](calcsim-chess-pc1500/README.md#run-it) | [Build it](calcsim-chess-pc1500/README.md#build-it) |
| MicroChess for the PC-1500 2026.1: Peter Jennings' MicroChess of 1976, translated to the LH5801, for the PC-1500 without a module | `microchess-pc1500/` | `images/microchess-pc1500-2026.1.bin` (for 40C5-47FC) | [Run it](microchess-pc1500/README.md#run-it) | [Build it](microchess-pc1500/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh build.sh` rebuilds every image from this repository and checks it byte for byte.
