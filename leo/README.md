# LEO, the 6502 chess engine

LEO is the chess engine of CalcSim Chess C64, C128, VC 20, PET and NES: one 6502 source (`engine/`, ACME 0.97) that
runs on the C64's 6510, the C128's 8502, the VC 20's and the PET's 6502 and the NES's 2A03. It descends from Peter
Jennings' MicroChess (1976) through CalcSim Chess Poly-88; its history is in
`../c64/calcsim-chess-c64/docs/HISTORY.md`, how it searches in `../c64/calcsim-chess-c64/docs/DESIGN.md`, and how
one source serves five machines in `engine/DESIGN.md`. The programs around it live with their machines and assemble
it with their own code: `../c64/calcsim-chess-c64/`, `../c128/calcsim-chess-c128/`, `../vc20/calcsim-chess-vc20/`,
`../pet/calcsim-chess-pet/` and `../nes/calcsim-chess-nes/`.

## One engine, one build option per machine

The machine is an assembler option, `MACH`, as Xaver (`../xaver/`) keeps one Z80 source and Willi (`../willi/`) one
C source with a profile per machine. It decides where the engine's data lie and, on the C128 and the NES, how the
engine reaches the memory beyond the 64 KB it addresses; it changes nothing the search does, and each machine's build
is checked node for node against the C64's at the same version (`engine/DESIGN.md`, section 6).

| `MACH` | Machine | Map | The engine's data |
|---|---|---|---|
| 0 (default) | Commodore 64 | none | the C64's addresses, $0002-$CFFF |
| 1 | Commodore 128 | `engine/mach/c128.a` | the C64's addresses in RAM bank 0; the transposition table in RAM bank 1 (TT128): 4,096 entries |
| 2 | VC 20 with 32 KB | `engine/mach/vc20.a` | pages moved into the expansion's blocks 1-3 and 5 |
| 3 | PET 2001/4032/8032 with 32 KB | `engine/mach/pet.a` | pages moved below $8000; a quarter of the table |
| 4 | NES on an MMC5 cartridge | `engine/mach/nes.a` | pages moved into the MMC5's RAM banks and ExRAM; the books in a ROM bank |

`LV` chooses the version: 81 is LEO VIII.1 NN8, LEO VIII in less time and with a better use of the clock, for the C64's match and bot forms; 80 is LEO VIII NN8, with a small neural network for the evaluation (`net/README.md`), for the C64's
match form only; 75 is LEO VII.5, LEO VII.4 with refitted piece tables and root weights (data only), for the
same memory map; 74 is LEO VII.4, LEO VII.2 with losing captures searched last, twice the transposition
table and piece tables made at the root, for the C64's memory map only (its tables lie in the C64 forms' free RAM);
72 is LEO VII.2, LEO VII.1's search in fewer cycles with three corrections (repetitions
while pondering, the fifty-move rule, dead material), for the C64's and the
C128's memory map (the assembler refuses it for another `MACH`); 71 (the default) is LEO VII.1, the newest version that
runs on every machine; 70 is LEO VII. Every older release stays buildable byte for byte.

| Program | Engine |
|---|---|
| CalcSim Chess C64 2026.11 | LEO VIII.3 in the match form (LEO VIII.2 with five more switches, the same document, section 9) |
| CalcSim Chess C64 2026.10 | LEO VIII.2 in the match form (LV 81 with the switches in `../c64/calcsim-chess-c64/docs/BUILD-NOTE.md`, section 8) |
| CalcSim Chess C64 2026.9.1 | LEO VIII.1 NN8 in the bot form (LV 81); nothing else is new |
| CalcSim Chess C64 2026.9 | LEO VIII.1 NN8 in the match form (LV 81); the exhibit is 2026.5's |
| CalcSim Chess C64 2026.8.1 | LEO VIII NN8 in the bot form (LV 80); nothing else is new |
| CalcSim Chess C64 2026.8 | LEO VIII NN8 in the match form (LV 80); the bot form is 2026.7's, the exhibit 2026.5's |
| CalcSim Chess C64 2026.7 | LEO VII.5 in the match and bot forms (LV 75); the exhibit, its disk and its PRG are 2026.5's, LEO VII.2 |
| CalcSim Chess C64 2026.6 | LEO VII.4 in the match and bot forms (its images in `../c64/images`; rebuilt at LV 74 byte for byte, by the C64 program's `build.sh`) |
| CalcSim Chess C64 2026.5 | LEO VII.2 (the engine and every form but the exhibit byte for byte 2026.4's; the disk code changed; rebuilt at LV 72 byte for byte) |
| CalcSim Chess C64 2026.4 | LEO VII.2 (its images in `../c64/images`; rebuilt at FDSK 0 byte for byte, by the C64 program's `build.sh`) |
| CalcSim Chess C64 2026.3 | LEO VII.1 (its images in `../c64/images`; rebuilt from this tree at LV 71 byte for byte, by the C64 program's `build.sh`) |
| CalcSim Chess C64 2026.2 | LEO VII (its images in `../c64/images`; rebuilt from this tree at LV 70 byte for byte) |
| CalcSim Chess C128 2026.3 | LEO VIII NN8 with the table in bank 1 (LV 80) and sixteen speed steps more than the C64's match form (`engine/core.a`), the same trees |
| CalcSim Chess C128 2026.2 | LEO VII.2 with the table in bank 1 (rebuilt at LV 72 byte for byte) |
| CalcSim Chess C128 2026.1 | LEO VII.1 with the table in bank 1 (its image in `../c128/images`; rebuilt from this tree at LV 71 byte for byte, by the C128 program's `build.sh`) |
| CalcSim Chess VC 20 2026.1 | LEO VII |
| CalcSim Chess PET 2026.1 | LEO VII with a quarter of the table |
| CalcSim Chess NES 2026.1 | LEO VII (released as "the core of LEO VI.3", the same engine) |

## Build and signatures

`sh leo/build.sh` assembles the engine as the test harness's core for every machine and version and checks each
binary against `engine/SIGNATURES` (sha256), where the node counts of the gate sets stand beside each. The programs
are built by their machines' scripts, which find the engine through ACME's search path (`acme -I ../../leo`) and
compare their images byte for byte.

Until 19 Dec 2026 each machine kept a copy of the engine: the C64 in `c64/calcsim-chess-c64/src/engine` (moved here
unchanged, `git mv`), the VC 20 and the NES in `src/b0` of their folders (copies of the development tree with a port
rewrite, deleted), the PET in a copy that was never published. Every published image was the same byte for byte
before and after the move.

Needs ACME 0.97 and Python 3.

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. `NOTICE` lists the parts.
