# R2E Micral N

The R2E Micral N (1973), built around the Intel 8008, in the configuration of the **8008 Basic machine contract**
(`8008-basic/docs/MACHINE-CONTRACT.md`):
- 16 K of RAM;
- the TTY coupler on input group 0 and output 8;
- the **replica display card** and keyboard of 8008 Basic: 16 × 64 characters through a Signetics 2513 character
  generator, a memory-mapped 2 K window, the keyboard on input group 1.

The display card is a project design in the spirit of the 1974 report's interface, which was never built or
documented. It is labelled as a replica wherever it appears.

## Programs

| Program | Folder | Image |
|---|---|---|
| 8008 Basic: a reconstruction of the 1974 Illinois BASIC for the 8008, with the original Datapoint floating-point package | `8008-basic/` | `images/8008basic.bin` (load at 0000, then power on) |
| SCELBAL (Scelbi, 1976–77) with its Mathematical Functions and Strings Supplements, transcribed from the printed listings, on the TTY coupler with a Teletype (paper-tape SAVE and LOAD); not under the MIT licence (`scelbal/NOTICE`) | `scelbal/` | `images/scelbal.bin` (load at 0000, then power on) |
| CalcSim Chess Micral N 2026.1, a complete chess engine, and MicroChess for the Micral N 2026.1, the 1976 algorithm, both translated from the Datapoint 2200 programs (MicroChess, Copyright 1976 Peter Jennings benlo.com, MIT; used with permission) | `calcsim-chess-micraln/` | `images/calcsim-chess-micraln-2026.1.bin`, `images/microchess-micraln-2026.1.bin` (load at 0000, then power on; the exhibit's slot *Program*) |

The images and their SHA-256 are in `images/SHA256SUMS`. `sh build.sh` (or `sh 8008-basic/build.sh`, `sh scelbal/build.sh`,
`sh calcsim-chess-micraln/build.sh` one by one) rebuilds the images from this repository and checks them byte for
byte.
