# Sharp PC-1500

Programs for the Sharp PC-1500 pocket computer of 1981 and its PC-1500A, the LH5801 processor at 1.3 MHz.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess PC-1500 2026.1 (chess for the PC-1500A with the CE-161, engine LEO pocket; derived from MicroChess) | `calcsim-chess-pc1500/` | `images/calcsim-chess-pc1500-2026.1.bin` (for 0200-57EF), `images/calcsim-chess-pc1500-2026.1.bas` | [Run it](calcsim-chess-pc1500/README.md#run-it) | [Build it](calcsim-chess-pc1500/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh calcsim-chess-pc1500/build.sh` rebuilds the program's images from this repository; `sh build.sh` also checks
them byte for byte.
