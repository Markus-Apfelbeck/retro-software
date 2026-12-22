# CalcSim Chess CoCo 2026.2

A chess program for the Tandy Color Computer 3 with 128 KB or more. It shows a board of 320 x 192 pixels in 16 colours, both clocks, the
list of moves, and what its engine has found. Moves are typed. It comes as a disk that serves every Color Computer 3, and as
two cartridge files. Games are saved on the disk.

Its engine is **Franz I** ([`../../franz/`](../../franz/README.md)), the engine for the Motorola MC6809 and the Hitachi HD6309 in the
project's family of one engine a processor. Franz has two forms from one source: one for the 68B09E that every Color Computer 3 was
sold with, and one for the **HD6309**, an upgrade chip that some owners have put in its place. Both play the same moves in the same
positions at the same depth; the HD6309 gets there sooner.

Derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The board after twelve moves, Franz playing both sides at 15 seconds a move](docs/images/board.png)

**Checked in emulation only**, on the CalcSim project's own Color Computer 3. It has not run on a real one. Reports from owners are
welcome.

## Run it

**From the disk** (a drive with Disk Extended Color BASIC): put the disk in drive 0 and type

```
RUN "CHESS"
```

The program finds out which processor is there and loads the form for it. The board follows about 14 seconds later.

**From a cartridge file:** `-68b09e.rom` for the machine as sold (it runs on an HD6309 as well, without using it),
`-hd6309.rom` for a machine with an HD6309 only; on a 68B09E it says so and stops. The program starts by itself. The files have the half for
$C000 first and the half for $8000 second; `franz/tools/mkcart.py --address-order` writes them the other way round. No cartridge made from
them has been tried on a real machine.

**Playing.** You have White, Franz answers with Black. Type a move as from and to, `e2e4`, and press ENTER. For a promotion add the piece,
`e7e8n`; a queen needs no letter. The left arrow deletes a letter.

| Command | |
|---|---|
| `new` | a new game |
| `go` | Franz takes the side to move |
| `hand` | both sides are moved by hand |
| `back` | takes back the last two half-moves |
| `flip` | turns the board round |
| `time 30` | seconds a move for Franz, 1 to 999; 15 at the start |
| `save 1`, `load 1` | keeps the game on the disk and brings it back, 1 to 9; disk version only |
| `sound` | sounds off, and on again |
| `tv` | colours for a television, and back to those for an RGB monitor |
| `help` or F1 | the help page |
| BREAK, while Franz thinks | move now |
| RESET | the game goes on where it was; with the disk version, after `RUN "CHESS"` |

The program asks the machine whether an RGB monitor is plugged in and chooses its colours by the answer.

## Take it home

| File | What |
|---|---|
| `../images/calcsim-chess-coco-2026.2.dsk` | the disk, 35 tracks, for either processor |
| `../images/calcsim-chess-coco-2026.2-68b09e.rom` | the cartridge file for the machine as sold, 32 KB |
| `../images/calcsim-chess-coco-2026.2-hd6309.rom` | the cartridge file for a machine with an HD6309, 32 KB |

Their SHA-256 are in `../images/SHA256SUMS`.

## How fast it is

Measured on the project's processor models without video, 150 middle-game positions searched to depth 5:

| | Clocks a node | Nodes a second at 1.79 MHz |
|---|---:|---:|
| 68B09E | 2,677 | 669 |
| HD6309 | 2,274 | 787 |

2026.1 took 2,883 and 2,435 clocks for the same nodes. These are speeds, not playing strength. No figure for its strength exists yet.

## What it does not have

- no opening book, and no thinking on the opponent's time
- the clocks count sixty to the second; on a PAL machine with 50 fields a second they run slow. PAL machines have not been tried
- the hash table is the same small one on every machine; 512 KB bring nothing yet
- a long game takes its time to come back from the disk, because every move is made again: about ten seconds for 100 half-moves
- a write-protected disk should give the message "Write protected"; this has not been tried

## How it was checked

On the emulated machine with 128 KB, on both processors, from the disk and from the cartridge, with the machine's own ROMs:

- eleven set positions with typed moves: mate by either side, stalemate, fifty moves, the third time, no mate possible, castling to both
  sides, en passant, the four promotions; every move, end and final position compared with the engine's reference in C
- whole games of Franz against itself, to the end
- RESET in the middle of a game; sounds; the colours for both kinds of display
- games saved and loaded, also from one processor to the other; a full disk, a damaged game, an empty drive
- on the HD6309, an undefined instruction and a division by zero: the processor's trap leads back to the program
- with 512 KB: a whole game and saving

The engine's machine code gives the same move, score and node count as its reference on 1,269 positions, on both processors.

## Build it

```
sh build.sh
```

It needs Python 3. It assembles the program with the project's own assembler (`../../tools/asm6309`), packs the disk and the cartridges, and
compares them with `../images`. `sh ../../franz/build.sh` runs the engine's tests; it needs a C compiler as well.

## Licence

MIT, with the reference to MicroChess (`LICENSE`). The parts and their terms: `NOTICE`. Where it came from: `PROVENANCE`. The versions:
`CHANGELOG.md`.
