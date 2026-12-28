# Commodore PET and CBM

Programs for the Commodore PET and CBM. The PET 2001 of 1977 has BASIC 1 or 2 and up to 32 KB; the 4032 and the
8032 of 1980 have BASIC 4, 32 KB and a screen of 40 or 80 columns. A program comes on a D64 disk for a drive at 8
(such as the 2031), on a TAP tape for the Datassette, and as a PRG.

| Program | Folder | Images | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess PET 2026.1 (engine LEO VII): the chess program of CalcSim Chess C64 for the 4032 and the 8032 | `calcsim-chess-pet/` | `images/calcsim-chess-pet-2026.1.d64`, `.tap`, `.prg` | [Run it](calcsim-chess-pet/README.md#run-it) | [Build it](calcsim-chess-pet/README.md#build-it) |
| MicroChess for the PET 2026.1: Peter Jennings' MicroChess of 1976 for the KIM-1, byte for byte, on the 2001, the 4032 and the 8032 | `microchess-pet/` | `images/microchess-pet-2026.1.d64`, `.tap`, `.prg` | [Run it](microchess-pet/README.md#run-it) | [Build it](microchess-pet/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh build.sh` builds every program of the machine and checks each image byte for byte. Tools: ACME 0.97, VICE's
c1541 and Python 3.

The engine of the chess program is LEO, one source for every 6502 machine of the project: [`../leo/`](../leo/README.md).
