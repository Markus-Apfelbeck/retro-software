# CalcSim Chess NeXT 2026.3 (engine Willi III.3)

A chess program for OPENSTEP 4.2 on NeXT computers with a 68040, written in 2026 in Objective-C and C.

![The board of the 3D view after a few moves](docs/board-3d.png)

*The 3D view's board and pieces, put together on a PC from the program's own pictures; not a screenshot.*

- Two boards, switched in the View menu: a flat one with coordinates, and a picture in perspective.
- Two clocks, the move list, the captured pieces, and the engine's line with depth and score.
- Levels from 2 to 60 seconds a move, and four time controls from 3+2 to 90+30.
- Move by click or by dragging; New Game, Take Back, Move Now, either colour, Flip Board; games are opened and saved as PGN.
- Grey pictures for the black-and-white NeXT screen, and colour ones for the NeXTstation Color and the NeXTdimension.

The engine is [Willi](../../willi/README.md), the 68k chess engine of this repository. The program starts it as a process of its own and
speaks UCI with it.

**Run online:** the museum's NeXT at [exhibit.nullo.de](https://exhibit.nullo.de/) starts with this program on the screen.

There is no ready-to-run file here: the program is built inside OPENSTEP with NeXT's own compiler, which is not free software. It has
been tested in emulation only (a NeXTstation Color Turbo), not on a real NeXT.

## Build it

On a PC or Mac with git, in a clone of this repository:

    git fetch origin tag next-calcsim-chess-2026.3
    sh next/calcsim-chess-next/getwilli.sh

The second command puts the engine in the version that belongs to this program into `willi/`. Copy the folder `calcsim-chess-next` to the
NeXT. There, in a Terminal, with OPENSTEP 4.2's Developer tools installed:

    cd calcsim-chess-next/app
    make

This makes `CalcSim Chess NeXT.app`. To install it in `/LocalApps` and test the engine on that machine, as root:

    cd calcsim-chess-next
    sh install/chess040.sh .

The last lines must contain `SELFTEST PASS`: the move generator finds the published number of positions, and the engine searches exactly
the recorded tree (73,549 nodes, signature `e9983e4d`).

`-Mode 2d`, `-Seconds 10` and `-TimeControl 300+0` after the program's name choose the board, the time a move and the clock.

## Check it without a NeXT

    sh next/calcsim-chess-next/check.sh

compares the pictures with their checksums and tests the move notation with 6,637 moves and the ten positions. With the engine fetched it also
builds that for the host and compares its search. `DRAW=1` before the command draws all pictures again (Python 3, numpy, Pillow).

## The files

| Part | What it is |
|---|---|
| `app/Chess040.m` | the program: window, boards, clocks, move list and the talk with the engine. Chess040 was its first name |
| `app/notation.c`, `notation.h`, `notation_test.c` | moves in standard notation, PGN, the end of the game, and their test |
| `app/Positions/` | ten positions to try castling, en passant, promotion and a mate |
| `app/art/` | the pictures of boards and pieces, and where each square lies on the screen |
| `app/Chess040.tiff`, `Chess040.iconheader` | the icon |
| `tools/render_sprites.py`, `render_flat.py`, `gen-icon.py` | the programs that draw all of these pictures |
| `tools/check_art.py` | puts a position together from the pictures, on a PC |
| `install/chess040.sh` | installs the program and tests the engine |
| `getwilli.sh`, `check.sh` | the engine for the build; the checks on a host |

## Good to know

- The program writes a log of the moves to `/tmp/Chess040.log`; tests from outside use it.
- In a saved game the engine is called "CalcSim Chess NeXT 0.2", an old number that 2026.3 still has.

MIT licence ([LICENSE](LICENSE)); [NOTICE](NOTICE) and [PROVENANCE](PROVENANCE) say what the program was made from.
