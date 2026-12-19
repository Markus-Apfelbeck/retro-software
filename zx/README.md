# ZX Spectrum

Programs for the Sinclair ZX Spectrum 48K and 128K.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess ZX Spectrum 2026.1, a chess program for the 48K (and a 128K in its 48K memory map); engine Xaver III, the engine of CalcSim Chess MSX, derived from MicroChess; the keys of Quirkafleeg 48K | `calcsim-chess-zx/` | `images/calcsim-chess-zx-2026.1.tap` (BASIC loader, program, engine) | [Run it](calcsim-chess-zx/README.md#run-it) | [Build it](calcsim-chess-zx/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). `sh build.sh` here
rebuilds every image from this repository and checks it byte for byte. The next release, 2026.2 (in test), adds a tape of its own for the 128K
(`calcsim-chess-zx/README.md`, *The 128K tape*); its images join `images/` when it is released.
