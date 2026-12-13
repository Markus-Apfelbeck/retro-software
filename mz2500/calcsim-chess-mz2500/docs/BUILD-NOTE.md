# Build note: CalcSim Chess MZ-2500 – 2026.1

## Toolchain

- sjasmplus 1.21.0 (`DEVICE NOSLOT64K`; the engine with `-DMACHINE=1` or `2`).
- Python 3 with Pillow (tools/pieces.py draws the pieces before they are reduced to masks).

## Build

`sh build.sh` from this folder:

| Step | Input | Output |
|---|---|---|
| engine, MSX edition | engine/src, `-DMACHINE=1` | engine/build/core-msx.bin, checked = Xaver 1 (sha256 171b6130...) |
| engine, MZ-2500 edition | engine/src, `-DMACHINE=2` | engine/build/core.bin (15,360 bytes, code to 2FEEh) |
| bitbase | engine/tools/kpkgen.py (retrograde analysis) | engine/build/kpk-a.bin, kpk-d.bin |
| piece masks | tools/mzpieces.py, tools/pieces.py | program/gen/pieces.inc |
| book | tools/mzbook.py, book/ | build/mzbook.bin (40,010 bytes), program/gen/bookkeys.inc |
| program | program/main.asm (with emm.asm) | build/img-0000.bin, img-8000.bin, img-c000.bin, img-e000.bin |
| EMM backend alone | program/emmonly.asm | build/emm.bin, checked equal to the program's copy at DC00h |
| disk | tools/mkimage.py, tools/mkd88.py | build/calcsim-chess-mz2500-2026.1.d88 (697,008 bytes) |

The disk is a pure function of the source: no date, no name of the building machine, no random number. Built twice
in fresh trees, under different locales and time zones, it is the same byte for byte; `tests/run.sh` checks that, and
`build.sh` compares it with `../images/SHA256SUMS`.

## The disk

A 3.5-inch 2DD D88 (80 cylinders, 2 sides, 16 sectors of 256 bytes), every byte inverted as the MZ-2500's floppy
controller stores it. Record 0 is the IPL record ("IPLPRO", the name CHESS, the load list and the run map;
tools/mkd88.py documents each field with its IPL ROM address). The program follows from record 32: 15 blocks of
8 KB, 122,880 bytes.

## Checks

On the project's MZ-2500 machine core (not in this folder; docs/HISTORY.md gives every number):
- the engine's identity with Xaver 1: perft on 24 positions, fixed-depth searches of 36 positions to depth 4, mates
  to depth 5, all with the same move, score and node count (M-005), again after each engine change (M-010, M-014);
- 100 self-play games through the API, every move and end checked by an independent generator (M-007);
- the program end to end: boot, the book reply, the clock during the search, cursor and typed moves, an illegal move,
  Fool's mate and its result, take-back, the level, a new game, SAN (Nbd2, O-O, dxe4), the tones measured from the
  sound chip's output, and the three memory configurations: MZ-2531 ("TT 16K  book"), MZ-2521 ("TT 4K   no book"),
  and an EMM of 1 MB ("TT 128K") or 640 KB ("TT 64K");
- the book: different replies to 1.e4 in four boots.

Here: `tests/run.sh` (the build twice, perft against tools/ref/perft.py, the book's start position).
