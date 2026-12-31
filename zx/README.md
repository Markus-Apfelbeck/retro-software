# ZX Spectrum

Programs for the Sinclair ZX Spectrum 48K and 128K.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess ZX Spectrum 48K 2027 RC4, a release candidate: the same program with the engine Xaver V NNUE 16, whose small neural network fits into the 48K | `calcsim-chess-zx/` | `images/calcsim-chess-zx-2027-rc4.tap` (BASIC loader, two blocks); earlier: `images/calcsim-chess-zx-2027-rc3.tap`, `images/calcsim-chess-zx-2027-rc1.tap` | [Run it](calcsim-chess-zx/README.md#run-it) | [Build it](calcsim-chess-zx/README.md#build-it) |
| CalcSim Chess ZX Spectrum 2026.5, a chess program for the 48K (and a 128K in its 48K memory map); engine Xaver IV, the engine of CalcSim Chess MSX, derived from MicroChess; the keys of Quirkafleeg 48K | `calcsim-chess-zx/` | `images/calcsim-chess-zx-2026.5.tap` (BASIC loader, program, engine, title and key pages); earlier: `images/calcsim-chess-zx-2026.4.tap`, `images/calcsim-chess-zx-2026.2-r2.tap`, `images/calcsim-chess-zx-2026.1.tap` | [Run it](calcsim-chess-zx/README.md#run-it) | [Build it](calcsim-chess-zx/README.md#build-it) |
| CalcSim Chess ZX Spectrum 128K 2027 RC1, a release candidate for the 128K and +2: engine Xaver V NNUE 32 with a larger neural network in three RAM banks, and its analysis on the screen | `calcsim-chess-zx/` | `images/calcsim-chess-zx128-2027-rc1.tap` (BASIC loader, program, engine, title and key pages, network) | [Run it](calcsim-chess-zx/README.md#run-it) | [Build it](calcsim-chess-zx/README.md#build-it) |
| CalcSim Chess ZX Spectrum 128K 2026.6, the same program for the 128K and +2: engine Xaver V NN32 with a small neural network and a transposition table of 32 KB, each in two RAM banks, and its analysis on the screen | `calcsim-chess-zx/` | `images/calcsim-chess-zx128-2026.6.tap` (BASIC loader, program, engine, title and key pages, network); earlier: `images/calcsim-chess-zx128-2026.5.tap`, `images/calcsim-chess-zx128-2026.4.tap`, `images/calcsim-chess-zx128-2026.3.tap` | [Run it](calcsim-chess-zx/README.md#run-it) | [Build it](calcsim-chess-zx/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). `sh build.sh` here
rebuilds the 48K tapes 2027 RC4 and 2026.5, 2026.5's Interface 2 cartridge (`images/calcsim-chess-zx-2026.5.rom`, the same program and
engine) and the 128K tapes 2027 RC1 and 2026.6 from this repository and checks every image's SHA-256; the earlier tapes come from the
folder's history (`calcsim-chess-zx/README.md`, *Build it*).
