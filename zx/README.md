# ZX Spectrum

Programs for the Sinclair ZX Spectrum 48K and 128K.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess ZX Spectrum 2026.2, a chess program for the 48K (and a 128K in its 48K memory map); engine Xaver III, the engine of CalcSim Chess MSX, derived from MicroChess; the keys of Quirkafleeg 48K | `calcsim-chess-zx/` | `images/calcsim-chess-zx-2026.2-r2.tap` (BASIC loader, program, engine, title and key pages); 2026.1: `images/calcsim-chess-zx-2026.1.tap` | [Run it](calcsim-chess-zx/README.md#run-it) | [Build it](calcsim-chess-zx/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). `sh build.sh` here
rebuilds every image from this repository and checks it byte for byte. 2026.2's 128K tape and its Interface 2 cartridge (`calcsim-chess-zx/README.md`) are
built from the same source and stay in test; their images join `images/` when they are released.
