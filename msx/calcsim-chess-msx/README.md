# CalcSim Chess MSX – 2026.2

A chess program for the MSX2, the MSX2+ and the MSX turbo R, written in Z80 assembly in December 2026. One program
serves every machine, on a 720 KB disk, on a ROM cartridge or as a single file to BLOAD. On a turbo R the same
engine code runs on the R800 at 7.16 MHz, chosen by the program at start, or on the Z80 at 3.58 MHz, and F10
switches between them during a game. This folder holds the source of release **2026.2** of 12 December 2026.

The engine is **Xaver**, the Z80/R800 engine of CalcSim Chess MSX, derived from the LEO line of CHESS64-2026. Release
2026.2 carries **Xaver 1**, named so on the title screen, the help page and in the PGN tags: CHESS64's "LEO IV+"
search with LEO V's null-move pruning, 11 to 15 % faster per node than 2026.1 on both processors. (The 2026.1 disk
named the same engine line "LEO IV+".) During development the program was called CHESSMSX-2026.

**MSX1 is not supported.** The program needs an MSX2's video chip (the V9938's 512 x 212 mode) and its memory
mapper; on an MSX1 the cartridge does nothing and BASIC starts as without it.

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
2026.1 carried LEO IV with two of LEO V's features, static exchange evaluation and the stronger mop-up:
CHESS64's "LEO IV+" stage.

**2026.2, Xaver 1.** From here the Z80 engine went its own way: node identity with the 6510 was no longer the rule
for speed work, only for the search itself. LEO V's null-move pruning ("null2") came over node for node; then a
series of Z80- and R800-specific changes, each measured on both processors and kept only when it searched the same
trees: MAKE keeping the move in IX and IY instead of memory, SEE's attack test inline, a quiet-move generator of its
own (GENQ), the build-once tables moved out of the program area. On the 36 test positions at depth 4 the Z80 now
needs 11.5 % fewer T-states per node and the R800 14.8 % fewer cycles. In self-play at equal time Xaver 1 searched
0.35 plies deeper than 2026.1 (20 games, an even score). The same release fixed a draw claimed too early: the
threefold test compared 16-bit position keys, which collide, and now compares the search's 32-bit keys (issue
#4042, found in a match game against Colossus 4).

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
  the engine tests the processor. On the depth-4 gate set (36 positions, 88,541 nodes) Xaver 1 costs 14,765
  T-states per node on the MSX's Z80 (with its M1 wait state) and 5,185 cycles per node on the R800 (with the
  turbo R's DRAM waits): 5.7 times the speed.
- **SCREEN 7 and the VDP's commands.** The V9938's 512 x 212 mode gives crisp letters and pieces. Every drawing is
  a VDP command (HMMV, LMMV, LMMM, HMMC), so the CPU sends a rectangle's 15 register bytes, not its pixels, and the
  whole interface costs the search under 1 % of its time (measured on the Philips NMS 8245).
- **The machine's own ROMs.** Kanji come from the machine's Kanji ROM at run time; without one, Japanese is shown
  in the program's own half-width katakana. The disk starts from Disk BASIC's `AUTOEXEC.BAS`. No ROM data and no
  MSX-DOS files are on the disk, and the cartridge holds only this program's own code and data.
- **Three editions, one program.** The program reads its seven data files at start through four BDOS calls. The
  cartridge and the one-file edition keep those loaders unchanged and put a small file shim in front of BDOS
  (`program/src/fshim.asm`): it serves the program's own files from the cartridge's banks or from inside
  CHESS.BIN and hands every other call (saved games, PGN) to Disk BASIC.

## Run it

**Needs:** an MSX2, MSX2+ or MSX turbo R. With 128 KB of mapped RAM or more (every turbo R, most MSX2) the engine
adds its transposition table, opening book and K+P v K bitbase; with 64 KB (the Panasonic FS-A1WSX, for one) it
plays without them. MSX1 is not supported.

- **In the museum:** the program is in the library of the public MSX exhibit (2026.2 with the museum's next
  release);
  <https://exhibit.nullo.de/exhibit/msx-rust?software=msx.software.calcsim-chess-msx-2026> opens the exhibit with it
  loaded (Philips NMS 8245, Toshiba HX-34, Panasonic FS-A1WSX, FS-A1ST, FS-A1GT); press Start.
- **The disk** (`../images/calcsim-chess-msx-2026.2.dsk`, 720 KB): write it to a double-sided disk (or insert the
  image), put it in drive A and switch on. Disk BASIC runs `AUTOEXEC.BAS`, which starts the program. The boot
  sector is deliberately not bootable, so that a turbo R starts its MSX-DOS 2 kernel rather than its DOS 1
  compatibility mode (issue #4043).
- **The ROM cartridge** (`../images/calcsim-chess-msx-2026.2.rom`, 128 KB): a MegaROM on the **ASCII 8 KB mapper
  (ASCII8)**. Choose that mapper by hand on a flash cartridge or in an emulator; a guess may pick another one. Put it
  in a cartridge slot and switch on: the program starts at BASIC's first "Ok", so it needs no disk drive. With a
  drive, saving games and the PGN export work as on the disk. A disk that starts something of its own (MSX-DOS, an
  `AUTOEXEC.BAS`) keeps its turn.
- **The one-file edition** (`../images/calcsim-chess-msx-2026.2/CHESS.BIN`, 73 KB): copy it to any disk (or
  hard disk or SD card under Disk BASIC) **as `CHESS.BIN`**, the name the program reads itself by, and type
  `BLOAD"CHESS.BIN",R` at BASIC's prompt. BLOAD loads the program; the program then reads its engine and data from
  the rest of the same file. It needs Disk BASIC's usual memory (HIMEM at DE67h or above, one or two drives).
- **What it shows:** the title, then the board. On a turbo R the panel reads "R800 7.16 MHz" without a key pressed.
  Keys 1, 2 and 3 on the title choose English, German or Japanese.
  - Moves: cursor keys and SPACE, the mouse in port 1, or a joystick in port 2.
  - Keys: F1 the computer plays this side, F5 the level (1 to 60 s a move), `?` a hint, `-` and `+` take back and
    replay, F8 help, ESC the menu bar.
  - On a turbo R, F10 switches between the R800 and the Z80.

| Medium | Starts with | Title after power-on (machine seconds) |
|---|---|---|
| disk | Disk BASIC's AUTOEXEC.BAS | NMS 8245 21 s, FS-A1ST 20 s, FS-A1GT 21 s |
| cartridge | BASIC's first "Ok" | NMS 8245 15 s, FS-A1ST 13 s, FS-A1GT 16 s |
| CHESS.BIN | `BLOAD"CHESS.BIN",R` | NMS 8245 15 s after RETURN, FS-A1ST 14 s |

Measured on the exhibit's machine cores (12 Dec 2026), 50 frames a second on the NMS 8245, 60 on the turbo R.

## Against Colossus 4

Results against Colossus Chess 4 (CDS 1986, the MSX edition), run as a black box on a Toshiba HX-10 (MSX1, Z80
3.58 MHz) by the project's match harness: openings from a balanced set, each line with both colours, books off on
both sides, Colossus in its average mode "15 s" (which it ran at 25-27 s a move). **These games were played by the
2026.1 engine (LEO IV+)**; Xaver 1 differs from it by null-move pruning and speed, and scored even against it in
20 self-play games at equal time.

| Row | CalcSim Chess MSX | Games | Score | Elo, 95 % | Mean time a move, CalcSim / Colossus |
|---|---|---|---|---|---|
| Z80 | Philips NMS 8245, 15 s a move | 20 | 8.5 (+7 =3 -10) | -53 [-214, +88] | 15.8 s / 24.8 s |
| Z80, time-matched | Philips NMS 8245, 25 s a move | 20 | 15.0 (+13 =4 -3) | +191 [+61, +407] | 25.2 s / 25.9 s |
| Z80 (control) | Panasonic FS-A1ST in Z80 mode, 15 s a move | 19 | 9.5 (+9 =1 -9) | +0 [-163, +163] | 15.7 s / 25.2 s |
| R800 | Panasonic FS-A1ST, R800, 15 s a move | 20 | 20.0 (+20) | at least +277 | 14.6 s / 27.2 s |

On the Z80, at its own clock, the program is about Colossus's equal when both take the same time, and stronger;
at the nominal setting Colossus thinks longer. The R800 searches 1.3 plies deeper in the same time and won every
game. The R800's speed comes from the emulator's model of the turbo R's DRAM timing. Before any R800 game was
counted, that model was checked against the published R800 timing (Grauw's Z80/R800 instruction table, column
"R800 + wait", which draws on openMSX's measurements of the real machine): every instruction case tested matched,
including MULUB, MULUW and the page-break wait. DRAM refresh, which that table leaves out, is modelled from the real
machine's measured cost. The row is a measurement in the emulator; real-hardware games are welcome.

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
   `program/src/main.asm` three times: the disk edition, the cartridge edition (`-DCART`, with the cartridge's own
   code in `program/src/cart.asm`) and the one-file edition (`-DBINARC`);
4. writes the three media into `build/`: the 720 KB disk image `calcsim-chess-msx-2026.2.dsk` (its file times
   fixed by `SOURCE_DATE_EPOCH`, the release date), the cartridge `calcsim-chess-msx-2026.2.rom`
   (`program/tools/mkrom.py`) and `calcsim-chess-msx-2026.2/CHESS.BIN` (`program/tools/mkbin.py`). The cartridge's
   bank layout and CHESS.BIN's member offsets are fixed by the assembly as symbols; the two tools place the files
   from them and refuse any length the program would not read;
5. checks each image against `../images/SHA256SUMS`.

The build has no dates or paths in it, so it is byte-reproducible: it gives the released images, sha256
`2f42d88cd8a5dde65c97aea3acd88a113a842205abafc542d4a8f6953b72a566` (disk),
`153b11ec654dc5c0a08c4e70f55aa4067a67f2beef144dbb1eb8e9196029fcf7` (cartridge) and
`74c4656c14bcb22188f4bcd2226ef0573c0d6c03d489c6bb57749f4bed362c63` (CHESS.BIN). The 2026.1 disk stays in
`../images/` beside them; its source is this folder's history at 2026.1.

Comments in the source that name an "engine log X-nnn" refer to the engine's dated development log, where each
step's measurements were first written down; the measurements that matter are repeated where the code is.

## Layout

| Path | What |
|---|---|
| `engine/src/` | the Xaver engine: `core.asm` (top file, feature flags, memory map), search, move generation, make/unmake and evaluation, transposition table, SEE, bitbase probe, book walker, the API |
| `engine/tools/kpkgen.py` | the K+P v K bitbase generator |
| `engine/data/book.bin` | the opening book (CHESS64's lines in the engine's format) |
| `program/src/` | the program around the engine: `main.asm` (top file), screen, text, input, menus, game, disk; `fshim.asm` (the file shim of the cartridge and CHESS.BIN) and `cart.asm` (the cartridge's bank 0) |
| `program/tools/` | the generators of the program's font, kana, pieces, layout, language tables, and the writers of the disk (`mkdsk.py`), the cartridge (`mkrom.py`) and CHESS.BIN (`mkbin.py`) |
| `build.sh` | the whole build |

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The opening book's lines come
from lichess-org/chess-openings (CC0-1.0); `NOTICE` lists the parts.
