# Commodore VC 20 (VIC-20)

Programs for the Commodore VC 20, sold as the VIC-20 in North America and the VIC-1001 in Japan, PAL or NTSC. The
machine has 5 KB of RAM; memory expansions add blocks of 8 KB at `$2000`, `$4000`, `$6000` and `$A000` (blocks 1, 2,
3 and 5). A program comes on a D64 disk for a 1541 at 8, on a TAP tape for the Datassette, and as a PRG.

| Program | Folder | Images | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess VC 20 2026.1 (engine LEO VII): the chess program of CalcSim Chess C64, for a VC 20 with 32 KB in blocks 1-3 and 5 | `calcsim-chess-vc20/` | `images/calcsim-chess-vc20-2026.1.d64`, `.tap`, `.prg` | [Run it](calcsim-chess-vc20/README.md#run-it) | [Build it](calcsim-chess-vc20/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh build.sh` builds every program of the machine and checks each image byte for byte. Tools: ACME 0.97, VICE's
c1541 and Python 3.

The engine of the chess program is LEO, one source for every 6502 machine of the project: [`../leo/`](../leo/README.md).
