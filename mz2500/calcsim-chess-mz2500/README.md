# CalcSim Chess MZ-2500 – 2026.1

A chess program for the Sharp MZ-2500, written in Z80 assembly in December 2026. It shows a board in the machine's
640 x 200 graphics in 16 colours, with the project's own pieces, and a text panel beside it: both clocks, the move
list in standard algebraic notation, the level, and the result with its reason. Moves are typed or made with the
cursor keys. Short tones mark the computer's move, an illegal move and the end of the game. The program boots from
its own disk; it needs no BASIC and no operating system. This folder holds the source of release **2026.1** of
13 December 2026.

Its engine is **Xaver 1**, the Z80 engine of CalcSim Chess MSX (`../../msx/calcsim-chess-msx`), with a platform layer
for the MZ-2500. The same engine source still builds the MSX edition byte for byte, and the MZ-2500 edition searches
the same trees. Xaver follows the LEO line of CHESS64-2026 (`../../c64/calcsim-chess-c64`), which descends through
CHESS8080-2026 (`../../poly88/chess51`) from MicroChess.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The computer thinking as Black, its clock running](docs/images/thinking-clock.png)
![Fool's mate: "0-1 Checkmate", Qh4# in the list](docs/images/fools-mate.png)

## Run it

- **On an MZ-2500:** write `../images/calcsim-chess-mz2500-2026.1.d88` to a 3.5-inch 2DD disk, put it in drive 1 and
  switch on (or press the IPL button). The IPL prints "IPL is loading CHESS". The board follows about 17 seconds
  after power-on, with "Your move" in the panel.
- **The machine:** the **MZ-2531** (256 KB main RAM, extended graphics VRAM) is the program's machine: a
  transposition table of 16,384 entries, the K+P v K bitbase and the opening book. On an **MZ-2521** (128 KB) it
  plays in reduced form: a table of 4,096 entries, no bitbase, no book. The panel says which ("TT 16K  book" or
  "TT 4K   no book").
- **An EMM** (Sharp's MZ-1R37, 640 KB, or a 1 MB board on the same ports), when fitted, holds a larger table:
  65,536 entries on 640 KB, 131,072 on 1 MB ("TT 64K", "TT 128K"). In 200 test games at 5 s a move it made no
  measurable difference (docs/HISTORY.md, M-014).
- **Playing:** you play White; the computer answers as Black.
  - Type a move as from and to square, `e2e4`, then RETURN (a promotion piece as a fifth letter, `e7e8n`; a queen
    without one). BS deletes a letter; ESC clears the input.
  - Or move the cursor with the arrow keys and press SPACE on the piece and on its square.
  - BS with no input takes back the computer's reply and your move before it, so it is your move again.

**Keys:**

| Key | What it does |
|---|---|
| F1 | the computer plays the side to move, now |
| F2 | two players on or off (on: the computer only watches) |
| F3 | sound on or off |
| F5 | the level: 1, 2, 5 (the start), 10, 30 or 60 seconds a move |
| F7 | a new game (the computer keeps its side) |
| BS | take back a move (or delete a typed letter) |
| arrows, SPACE | the cursor: pick up and put down |
| ESC | clear the typed move or the picked piece |

## Take it home

| File | What | Size |
|---|---|---|
| `../images/calcsim-chess-mz2500-2026.1.d88` | the play disk: the IPL record and the program `CHESS` (engine, bitbase and book in one load) | 697,008 bytes |

Its SHA-256 is in `../images/SHA256SUMS`. D88 is the common exchange format of Japanese 8-bit disk images. The
bytes on the disk are stored inverted, as the MZ-2500's floppy controller writes them.

## How it works

- **The engine.** Xaver's contact with its machine is one primitive: "page 2 shows segment A". On the MSX that is the
  memory mapper's port FEh; on the MZ-2500 the memory controller's windows 4 and 5 (ports B4h and B5h), one 8 KB
  block each. The engine source builds either edition (`MACHINE=1` or `2`); `build.sh` checks that the MSX edition is
  still Xaver 1 byte for byte. The MZ-2500 edition adds a clock hook (the clocks run on screen while it thinks) and
  the EMM table backend. At 6 MHz, with the MZ-2500's one WAIT state per opcode fetch, it searches about 406 nodes a
  second, 1.67 times an MSX2.
- **The program** (`program/main.asm`) boots from the disk's IPL record, which loads the program, the engine, the
  bitbase and the book in one load list. It sets the 50 Hz clock (the 8253 through the I/O controller's interrupt),
  draws the board plane by plane, and builds its 8 x 8 font from the machine's own kanji ROM (the PCG is blank after
  the IPL). It probes its memory (MZ-2531 or MZ-2521, the book, the EMM) and tells the engine which segments to use.
- **The opening book** is the program's own (`tools/mzbook.py`): every position of the CC0 ECO list to ply 20,
  offering each move within 30 centipawns of the best by Stockfish 19's depth-16 score, weighted by how close it is.
  So the openings vary from game to game. The first two plies come only from a short list after the main lines of the
  *Encyclopaedia of Chess Openings* (`book/whitelist.txt`, cited there).
- **The notation** follows the FIDE Laws of Chess, Appendix C; the result reads "1-0 Checkmate", "0-1 Checkmate" or
  "1/2-1/2" with the reason (stalemate, 50 moves, repetition, material).

The design, the memory map and the checks: `docs/DESIGN.md`, `docs/BUILD-NOTE.md`. Every step with its numbers:
`docs/HISTORY.md`.

## Build it

```
sh build.sh
```

It needs sjasmplus 1.21.0 and Python 3 with Pillow. It builds the engine twice (the MSX edition, checked against Xaver 1; the
MZ-2500 edition), the bitbase by retrograde analysis, the piece masks and the book, the program and the disk, and
compares the disk with `../images/SHA256SUMS`. `sh tests/run.sh` checks what needs no machine: the build twice,
byte for byte, the perft values against an independent move generator, and the book's start position.

## Licence

MIT, with the MicroChess reference (`LICENSE`). The parts taken from elsewhere and their terms: `NOTICE`. Where it
came from: `PROVENANCE`. The changes: `CHANGELOG.md`.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT).
