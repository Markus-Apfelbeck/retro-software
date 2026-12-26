# Franz

Franz is the chess engine for the Motorola MC6809 and the Hitachi HD6309, and the engine of **CalcSim Chess CoCo** for
the Tandy Color Computer 3. Its first version is Franz I. It belongs to a family with one engine a processor: LEO
(6502, [`../leo/`](../leo/README.md)), Xaver (Z80, [`../xaver/`](../xaver/README.md)) and Willi (68000,
[`../willi/`](../willi/README.md)).

A Color Computer 3 as sold has a 68B09E. The HD6309 is an upgrade chip that an owner puts in its place. Franz is written
for the upgraded machine and uses the HD6309's own registers and instructions; the same source also builds a form for
the 68B09E.

![The program on the emulated Color Computer 3](docs/screen.png)

*The program on the CalcSim project's Color Computer 3, HD6309 form, Franz playing both sides at 15 seconds a move.*

**Released** in [CalcSim Chess CoCo 2026.2](../coco3/calcsim-chess-coco/README.md), as Franz I: how to run it, its commands and what it does not have
are there. The engine's machine code visits the same nodes as its reference in C, on both processors. Everything was checked in emulation; nothing has
run on a real machine. `DESIGN.md`, section 6, has the measured speed.

## The program

`sh franz/build.sh` makes the disk and the cartridges in `build/` and tests them; `sh coco3/build.sh` makes only them and compares them with the
published ones. A cartridge file has the half for $C000 first and the half for $8000 second; `tools/mkcart.py --address-order` writes them the
other way round. No file has been tried on a real cartridge.

### The disk

35 tracks for Disk Extended Color BASIC. Directory, allocation table and granules follow Tandy's *Color Computer Disk System*, pp. 58-59, and
the sectors go through the routine DSKCON as the same manual describes it on pp. 60-61. Games are the files GAME1/CHS to GAME9/CHS.

The manuals do not say what a file of `SAVEM` holds. It was measured on Disk Extended Color BASIC 1.1's output: known bytes were saved on
the emulated machine and read back from the disk.

| Bytes | |
|---|---|
| 00, length (2), address (2), the bytes | a segment |
| FF 00 00, entry address (2) | the end |

`LOADM` takes a file of several segments, too (tried with three). A program saved with `SAVE "NAME",A` is a carriage return, then the
lines, each with a carriage return behind it.

## What is where

- [`DESIGN.md`](DESIGN.md): the design, the place of every feature of the processor and the machine, the speed
- [`CHANGELOG.md`](CHANGELOG.md): the versions
- `c/`: the reference engine in C, node for node LEO VII.2 and, with three options, LEO VII.4; `tests/` holds the proof
- `asm/`: the machine code, both forms from one source; `harness/`: the bare test machine it runs on
- `match/`: the match runner and its scorer
- `asm/program.asm`: the program; `asm/boot.asm`: the cartridge's start; `asm/loader.asm`, `asm/disk.asm`, `asm/files.asm`: the disk; `screen/`: runs it on the emulated machine
- `counts/`: the counted pieces of code from before the machine code existed
- `build.sh`: builds and tests all of it
- `../tools/asm6309/`: the assembler and cycle counter

## The name

An earlier chess program had nearly the same name: **Frantz**, by Fritz Königshofer and Gerhard Wolf of the Graz University
of Technology, ran on a UNIVAC 494 and played in the first World Computer Chess Championship in Stockholm in 1974
([Chess Programming Wiki](https://www.chessprogramming.org/Frantz)). There is no relation between the two
programs.

## Licence

MIT, with the reference to MicroChess that LEO carries (`LICENSE`, `../leo/NOTICE`). The font is CalcSim Chess NES's, the pieces are the
figurines of CalcSim Chess C64, both drawn for the project.
