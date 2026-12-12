# CalcSim Chess MSX – 2026.1

A chess program for the MSX2, the MSX2+ and the MSX turbo R, written in Z80 assembly in December 2026. One disk
serves every machine. On a turbo R the same engine code runs on the Z80 at 3.58 MHz or on the R800 at 7.16 MHz, and
F10 switches between them during a game. This folder holds the source of release **2026.1** of 12 December 2026.

The engine is **Xaver**, the Z80/R800 engine of CalcSim Chess MSX, derived from the LEO line of CHESS64-2026. In
2026.1 it stands at CHESS64's "LEO IV+" stage, and **the 2026.1 disk still names it "LEO IV+" on its title screen,
its help page and in its PGN tags** (the engine's own name string reads "CHESSMSX-2026 LEO IV+"); the name Xaver
appears on the screens from release 2026.2. During development the program was called CHESSMSX-2026.

Inspired by and derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT).

## The story

**1976, the KIM-1.** Peter Jennings wrote MicroChess for the MOS KIM-1: a 6502 at 1 MHz with 1 KB of RAM. Its board
is a list of 32 piece squares, not a grid. Its move generator walks each piece's directions from a small table, and
its evaluation counts what each side can capture and lose after a short exchange. It played in that memory without
castling outside its opening book and without en passant or promotion.

**1977-1979, the 8080.** MicroChess was carried to the Intel 8080; on the PolyMorphic Poly-88 that line was
restored by the project as CHESS8080, and completed in 2026 as CHESS8080-2026: the same algorithm with full FIDE
rules, alpha-beta search, iterative deepening, quiescence, killer moves, futility pruning, an opening book and a
time control (`../../poly88/chess51/`).

**2026, the C64.** CHESS64-2026 rewrote that engine in native 6510 code for a stock Commodore 64 and grew a modern
search one feature at a time. Every feature had to win a self-play test (a sequential probability ratio test over
game pairs) before it was kept, and the results were dated and measured: repetition draws +28.2 Elo, quiescence
pruning +37.3, late-move reductions +45.0, Texel-tuned piece-square tables +14.4, static exchange evaluation +35.6
(9-11 December 2026). Its releases are named LEO I to LEO V.

**2026, the MSX.** The MSX engine began on 10 December 2026 as a native Z80 port of CHESS8080-2026. On the first
day it searched the 8080's trees exactly, on the Z80 and on the R800: the same move, score and node count on all 36
test positions. From then on CHESS64's features were carried over one at a time, and the rule was stricter than a
self-play test: a feature was kept only when the Z80 engine searched the *same trees* as the 6510 engine with the
same feature set, move, score and node count equal on every test position. Each gain measured on the C64
therefore holds on the MSX by construction. The rule also caught defects on both sides: a transposition-table
bound in the 6510 code that had been stored wrongly since LEO I, a castling score term in the Z80 code. Release
2026.1 carries LEO IV with two of LEO V's features, static exchange evaluation and the stronger mop-up:
CHESS64's "LEO IV+" stage.

The source files carry that history where it happened: each file and each routine says what it does, which
registers it takes and changes, what it costs on the Z80 and the R800 where that was measured, where it came from,
and which dated measurement decided its form.

## Why it fits the machine

- **Pages instead of strides.** The board, the piece slot of each square and each piece's value table sit on
  256-byte-aligned pages. A square's piece is at `(H, L)` and its slot at `(H + 1, L)`, so one `INC H` crosses from
  one to the other; on the 6510 the same step reloads an index register.
- **Tables in the mapper.** An MSX2 has memory-mapped RAM in 16 KB segments. The engine keeps its 32 KB map
  (0100h-7FFFh) exactly as it was tested; the transposition table (up to 32,768 entries), the K+P v K bitbase and
  the opening book live in further segments, paged into 8000h-BFFFh only inside the engine's own calls.
- **One code for two processors.** The R800 executes the Z80 instruction set with shorter timings, so nothing in
  the engine tests the processor. The depth-5 bench (37 positions, 272,502 nodes) costs 15,637 T-states per node on
  the MSX's Z80 (with its M1 wait state) and 5,707 cycles per node on the R800 (with the turbo R's DRAM waits):
  5.5 times the speed.
- **SCREEN 7 and the VDP's commands.** The V9938's 512 x 212 mode gives crisp letters and pieces. Every drawing is
  a VDP command (HMMV, LMMV, LMMM, HMMC), so the CPU sends a rectangle's 15 register bytes, not its pixels, and the
  whole interface costs the search under 1 % of its time (measured on the Philips NMS 8245).
- **The machine's own ROMs.** Kanji come from the machine's Kanji ROM at run time; without one, Japanese is shown
  in the program's own half-width katakana. The disk starts from Disk BASIC's `AUTOEXEC.BAS`. No ROM data and no
  MSX-DOS files are on the disk.

## Run it

**Needs:** an MSX2, MSX2+ or MSX turbo R with a 720 KB disk drive. With 128 KB of mapped RAM or more (every turbo R,
most MSX2) the engine adds its transposition table, opening book and bitbase.

- **In the museum:** the program joins the library of the public MSX exhibit with the museum's release of
  12 December 2026. From then on
  <https://exhibit.nullo.de/exhibit/msx-rust?software=msx.software.calcsim-chess-msx-2026> opens the exhibit with it
  loaded (Philips NMS 8245, Toshiba HX-34, Panasonic FS-A1WSX, FS-A1ST, FS-A1GT); press Start.
- **On a real machine or in an emulator:** write `../images/calcsim-chess-msx-2026.1.dsk` to a 720 KB double-sided
  disk (or insert the image), put it in drive A and switch on.
- **What it shows:** the title (about 21 s after power-on on an NMS 8245, 25 s on an FS-A1ST), then the board. Keys
  1, 2 and 3 on the title choose English, German or Japanese.
  - Moves: cursor keys and SPACE, the mouse in port 1, or a joystick in port 2.
  - Keys: F1 the computer plays this side, F5 the level (1 to 60 s a move), `?` a hint, `-` and `+` take back and
    replay, F8 help, ESC the menu bar.
  - On a turbo R, F10 switches between the Z80 and the R800.

## Build it

**Tools:**
- sjasmplus 1.21.0, a free Z80 cross-assembler (BSD 3-clause), not included here; build it from its tag `v1.21.0`
  at <https://github.com/z00m128/sjasmplus>.
- Python 3 with Pillow (for the piece shapes).

**One command:** `sh msx/calcsim-chess-msx/build.sh`. It:
1. assembles the engine (`engine/src/core.asm`) to `engine/build/core.bin` (`CHESSENG.BIN` on the disk), 15,360
   bytes for 0100h-3CFFh;
2. computes the K+P v K bitbase by retrograde analysis (`engine/tools/kpkgen.py`, under a minute), which asserts
   the textbook positions and prints the won counts (124,960 and 97,604, equal to the published ones);
3. generates the program's font, pieces, layout and language tables (`program/tools/`) and assembles
   `program/src/main.asm` to `CHESSMSX.BIN` and the two language files;
4. writes the 720 KB disk image `build/calcsim-chess-msx-2026.1.dsk`, its file times fixed by `SOURCE_DATE_EPOCH`
   (the release date);
5. checks the image against `../images/SHA256SUMS`.

The build has no dates or paths in it, so it is byte-reproducible: it gives the released image, sha256
`877abf879a4d5020c81771abff04d1d6be3b244620482710df004d3740c1f454`.

## Layout

| Path | What |
|---|---|
| `engine/src/` | the Xaver engine: `core.asm` (top file, feature flags, memory map), search, move generation, make/unmake and evaluation, transposition table, SEE, bitbase probe, book walker, the API |
| `engine/tools/kpkgen.py` | the K+P v K bitbase generator |
| `engine/data/book.bin` | the opening book (CHESS64's lines in the engine's format) |
| `program/src/` | the program around the engine: `main.asm` (top file), screen, text, input, menus, game, disk |
| `program/tools/` | the generators of the program's font, kana, pieces, layout, language tables, and the disk writer |
| `build.sh` | the whole build |

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The opening book's lines come
from lichess-org/chess-openings (CC0-1.0); `NOTICE` lists the parts.
