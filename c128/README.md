# Commodore 128

Programs for the Commodore 128 in C128 mode: the 8502 at 1 or 2 MHz, 128 KB of RAM in two banks, the 40-column VIC-IIe
and the 80-column VDC. A program comes on a D64 disk for a 1571 (or a 1541) at 8; a disk with a boot sector starts
itself at power-on.

| Program | Folder | Images | Run it | Build it |
|---|---|---|---|---|
| CalcSim Chess C128 2026.3 (engine LEO VIII NN8, with a small neural network): chess on the 80-column screen, the 8502 at 2 MHz all the time, the transposition table in the second 64 KB bank | `calcsim-chess-c128/` | `images/calcsim-chess-c128-2026.3.d64` (2026.2, engine LEO VII.2: `images/calcsim-chess-c128-2026.2.d64`; 2026.1, engine LEO VII.1: `images/calcsim-chess-c128-2026.1.d64`) | [Run it](calcsim-chess-c128/README.md#run-it) | [Build it](calcsim-chess-c128/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh build.sh` builds every program of the machine and checks each image byte for byte. Tools: a C compiler, ACME 0.97 and Python 3.

The engine of the chess program is LEO, one source for every 6502 machine of the project: [`../leo/`](../leo/README.md).
