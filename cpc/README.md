# Amstrad and Schneider CPC

Programs for the CPC 6128.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess CPC 2026.1 alpha 2, a test version of a chess program for the CPC 6128 (128 KB): engine Xaver V NN32 with a small neural network, from the same source as CalcSim Chess MSX and ZX Spectrum | `calcsim-chess-cpc/` | `images/calcsim-chess-cpc-2026.1-alpha.2.dsk` (data format, 178 KB); four expansion ROMs, `images/calcsim-chess-cpc-2026.1-alpha.2-1.rom` to `-4.rom`; earlier: `images/calcsim-chess-cpc-2026.1-alpha.1.dsk` | [its README](calcsim-chess-cpc/README.md#run-it) | `sh build.sh` |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`). `sh build.sh` here rebuilds alpha 2 from this repository and checks every image; alpha 1 is the build of its tag.
No ROM of the machine is here or on the disk.
