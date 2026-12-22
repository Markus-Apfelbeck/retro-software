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

**Status: in work, not released.** The engine is complete in machine code and visits the same nodes as its reference in C on both processors.
The program around it runs on the project's emulated Color Computer 3 with 128 KB. It has not run on a real one.
The tests start it from a stand-in for the machine's ROM (`asm/standin.asm`) and, where the host has it, from the ROM itself. `DESIGN.md`, section 6, has the measured speed.

## The program

`sh franz/build.sh` makes two cartridges of 32 KB, `build/coco1.rom` for a machine with an HD6309 and `build/coco0.rom` for the machine as
sold, and one disk for both, `build/chess.dsk`: `RUN "CHESS"` starts it, and it finds out which processor is there.

A cartridge file has the half for $C000 first and the half for $8000 second; `tools/mkcart.py --address-order` writes them the other way
round. No file has been tried on a real cartridge. Type a move as `e2e4` (`e7e8n` for a promotion to a knight; the queen needs no letter) and press ENTER. The left arrow deletes.

| Command | |
|---|---|
| `new` | a new game |
| `go` | Franz takes the side to move |
| `hand` | both sides are moved by hand |
| `back` | takes back the last two half-moves |
| `flip` | turns the board round |
| `time 30` | seconds a move for Franz, 1 to 999; 15 at the start |
| `save 1`, `load 1` | keeps the game on the disk and brings it back, 1 to 9; with the disk version |
| `sound` | sounds off, and on again |
| `tv` | the colours for a television, and back to those for an RGB monitor |
| `help` or F1 | the help page |
| BREAK, while Franz thinks | move now |
| RESET | the game goes on where it was; with the disk version, after `RUN "CHESS"` |

The program asks the machine whether an RGB monitor is plugged in and chooses its colours by the answer. The colours for a
television were chosen on the project's model of the composite output, not on a real set.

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
