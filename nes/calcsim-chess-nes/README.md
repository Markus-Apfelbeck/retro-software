# CalcSim Chess NES 2026.1

The chess program of [CalcSim Chess C64](../../c64/calcsim-chess-c64/README.md), brought to the Nintendo
Entertainment System (NES) and the Famicom, NTSC and PAL, played with the joypad. The program does not fit the
console as it was sold: its engine needs 32 KB of work RAM, and the console has 2 KB. It is therefore written for a
cartridge with Nintendo's MMC5 mapper and 64 KB of work RAM, which is what a flash cartridge with MMC5 support can
provide. This folder holds the source of release **2026.1** of 14 December 2026, whose engine is the core of
**LEO VI.3**, and the **MMC5 cartridge self-test**, which a cartridge passes before the chess program is trusted on
it.

Both have so far been checked in emulation only. **No report from a real cartridge exists yet; reports are
welcome** (see *Run it, for testers*).

Derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com (MIT), used with his permission.

![The game after five moves, the visitor to move (NTSC)](docs/images/calcsim-chess-nes-2026.1-game.png)

*The program's screen in the project's emulator, NTSC, after 1. e4 c5 2. Nf3 Nc6 3. Bc4 Na5. The colours in this
picture are approximate.*

## Run it

- **In the museum:** <https://exhibit.nullo.de/exhibit/nes-rust?software=nes.software.calcsim-chess-nes> opens the
  public NES exhibit with the cartridge inserted; the museum's library entry "CalcSim Chess NES" offers the same
  file for download.
- **On a console:** copy `../images/calcsim-chess-nes-2026.1.nes` (65,552 bytes, SHA-256
  `d611d51708883d851f112809da5a531e766cb31726c8b0314ec51ae4c6de51b6`) to the SD card of a flash cartridge with MMC5
  support and start it from the cartridge's menu. Run the self-test below first on a cartridge the program has not
  been reported on.
- **In another emulator:** any emulator that implements the MMC5 with 64 KB of work RAM and reads the NES 2.0 header.

**The joypad.**

- The D-pad moves the cursor. A on a piece of the side to move picks it; A on its target square plays the move. A
  promotion asks for the piece in the status row: Up or Down change it, A takes it. B drops the pick.
- B held with Left takes a move back, with Right plays it again, with Up asks for a hint, and with Down makes the
  program move now.
- Select hands the side to move to the program.
- Start opens the menu: a new game, the level (1, 3, 5, 10, 15, 30 or 60 seconds a move), the board turned, the
  opening book on or off, the program playing both sides, and a draw claim under the 50-move rule.

The game ends by mate, stalemate, a position in which no mate is possible, or the 75-move rule. The program does not
detect a draw by repetition; a repeating game ends under the 75-move rule.

## Run it, for testers

Run the self-test first; if it shows PASS, start the chess program on the same cartridge.

**The file:** [`../images/mmc5-selftest-1.nes`](../images/mmc5-selftest-1.nes), 40,976 bytes, SHA-256
`7a9eb65fda2bffb754b2cf36d0e9d07916f7b0d669a3b0bb7cf4e08ff07c198d`.

**What it does.** It reads and writes RAM only: the cartridge's work RAM and the console's own. It saves nothing,
and nothing on the SD card is changed. It is harmless to the cartridge and to the console.

**How to run it.**

1. Copy `mmc5-selftest-1.nes` to the flash cartridge's SD card.
2. Start it from the cartridge's menu. If the menu offers a choice of mapper or of RAM size for this game, choose
   MMC5 (mapper 5) or "auto".
3. The screen stays dark for about six seconds (a little longer on a PAL console), then shows the verdict. It does
   not change after that.

**What the screen says.** The top line is `MMC5 CARTRIDGE SELF-TEST 1`.

- **PASS** (green): every check passed. Below it, `RAM 0-7` shows which of the cartridge's eight 8 KB RAM banks
  answered (`11111111 64K`, or `11110000 32K`; the chess program needs the first four), and `REGION` the console's
  timing as measured (NTSC, PAL or Dendy).
- **FAIL** (red): a check failed. Below it are the failing check's number and name, then the RAM bank, the address
  window it was seen through (`SLOT`), the address, the byte the check expected (`WANT`) and the byte it read (`GOT`).
  - `CHECK 08 WRITE PROTECT` is a special case: it is shown only after all the other checks have passed. It means
    that the cartridge lets the program write to its RAM even when the program has locked it. The chess program never
    locks its RAM, so this result does not stand in its way, but it is worth reporting.

![The PASS screen](docs/images/mmc5-selftest-1-pass.png)

*The PASS screen in the project's emulator, NTSC, 64 KB. The colours in this picture are approximate.*

**What to send back.**

- A photo of the whole screen: PASS or FAIL, with the lines below it readable.
- The cartridge: its model, and the version of its menu software (OS or firmware), as its menu shows it.
- The console: its model and its region. For example, a console from Argentina may be a PAL-N model or a Famicom
  clone (a "Famiclone"); please say which.
- Whether the picture was steady, or whether it rolled, flickered or showed garbage.
- After a PASS, the chess program: whether the board appears, whether a move with the joypad is played and answered,
  and whether the menu opens with Start. A photo of the board after a few moves is welcome.

Reports can be sent to whoever passed on the link, or opened as an issue in this repository.

## How the chess program works

The engine is LEO, CalcSim Chess C64's, the same 6510 code the C64 program runs, assembled for the NES memory map
from the one source of the project's 6502 programs, [`leo/engine`](../../leo/README.md) (the NES's map is its
`mach/nes.a`); only the routine that reads a byte of the opening books has an NES form, which switches the books'
ROM bank in where the C64 banks its I/O area out. Its switches (`src/nes/core-engine.a`, the version LV 70) select
the search and the evaluation of LEO VII, which this cartridge's release called the core of LEO VI.3 (the same
engine: it searches every one of the 1,036 gate positions as the C64's LEO VII core does); the opening books are
those of the C64 release 2026.1. The
NES's processor runs the 6502's instructions without the decimal mode, and the engine uses neither the decimal mode
nor the 6510's I/O port, so its instructions run unchanged; what differs is where they live.

**The memory map.** The engine modifies its own code, so it runs from RAM. The cartridge's 64 KB of PRG-ROM are
eight 8 KB banks (MMC5 PRG mode 3):

| Bank | Runs at | Contents |
|---|---|---|
| 0, 1 | $8000-$BFFF | the engine's image, copied at reset into RAM banks R1 and R2, from which it runs |
| 2 | $C000-$DFFF | the engine's own $C000 segment: the move notation (SAN) and the two opening books |
| 3 | $C000-$DFFF | the shell: the board, the joypad, the menu, the move list |
| 4 | $C000-$DFFF | the pattern tables, copied into the cartridge's CHR-RAM at reset |
| 5, 6 | | free |
| 7 | $E000-$FFFF | fixed: ZOB, the Zobrist keys, then the reset code, the NMI, the engine trampoline and the clock |

RAM bank R0 at $6000 holds the engine's data; R3 holds its search tables and is mapped into $C000 for each engine
call. `src/nes/map.a` moves the engine's pages from the C64's addresses to these; every relocation keeps the page's
low nibble, so that the engine's own alignments hold. The head of `src/nes/game.a` describes the banks in detail.

**The clock.** On the C64 the frame interrupt advances the engine's TIMER, and the engine reads its two bytes with
interrupts disabled. On the NES the frame interrupt is the NMI, which the I flag does not hold off. The NMI therefore
keeps a tick pending while the interrupted code has interrupts disabled, and delivers it afterwards
(`src/nes/clock.a`). The program measures the frame rate at start and counts 60 or 50 frames to the second.

**The screen.** The board's squares are 24 pixels, three by three tiles, drawn from CalcSim Chess C64's own figurines
(`src/gfx/glyph24b.a`) by `tools/chess/neschr.py`, with the 5x7 font of `tools/chess/font5x7.py`. Identical tiles
are stored once, so that the console's attribute grid never has to follow the squares.

## How it was checked

All checks ran in emulation, in the project's emulator, on NTSC and PAL; no check has yet run on a real console.

- **The engine is the C64's.** The development tree's test cartridge drives the engine the way the C64 program's
  test harness does, and its results equal the C64 build's: the bench at depth 4 (91,888 nodes, the same
  fingerprint), all 24 lines of the perft suite, a game the engine plays against itself at depth 3 (109 plies to
  mate, the same moves), and every line of both opening books (1,458 probes, the same book moves).
- **The game.** The development tree's tests play the cartridge through the joypad: a move and the program's reply,
  a hint, a promotion, "move now", the menu and its levels, and a game the program plays against itself to its end,
  on NTSC and PAL.
- **The museum's exhibit** starts the cartridge in Chromium and WebKit, at desk and phone sizes, plays e2-e4 on the
  on-screen joypad, and opens and closes the menu with Start.

In the same emulator, the engine searches 2.16 (NTSC) and 2.01 (PAL) times as fast as on a PAL C64 with its display
on: the NES's CPU clock is higher, and the engine's code is the same.

## The MMC5 cartridge self-test

`tools/mmc5-selftest/selftest.asm` lists its twelve checks in the order they run, each with the number the FAIL
screen shows:

| No. | Check | What it verifies |
|---|---|---|
| 01 | REGION | the frame's length in a counting loop: NTSC, PAL or Dendy |
| 02 | NMI CLOCK | the frame interrupt that will drive the chess clock, also while interrupts are held off |
| 03 | PRG-RAM SIZE | which 8 KB RAM banks exist (banks 0 to 3 are required) |
| 04 | RAM PATTERN | every byte of every RAM bank, written through one address window and read through another |
| 05 | ROM BANK | the program's ROM banks through the three switchable windows |
| 06 | ROM WRITE | writes to a window that holds ROM change nothing |
| 07 | RAM UNDER ROM | ... and do not reach the RAM bank of the same number |
| 08 | WRITE PROTECT | the RAM lock in $5102/$5103 (checked, but kept to the end; see above) |
| 09 | EXRAM MODE 2 | the mapper's 1 KB of extra RAM, read and written by the program |
| 10 | EXRAM MODE 3 | the same RAM, read-only |
| 11 | MULTIPLIER | the mapper's 8 x 8 bit multiplier |
| 12 | SCANLINE IRQ | the mapper's scanline interrupt, once a frame with the picture on |

The cartridge header is NES 2.0: mapper 5, 32 KB of PRG-ROM, 8 KB of CHR-ROM, 64 KB of work RAM without a battery
(so a flash cartridge keeps no save file for it), NTSC and PAL. A cartridge that gives only 32 KB still passes: the
chess program needs 32 KB, and the RAM line shows the difference. The test also leaves its result in the console's
RAM at $07F0-$07F5 for automated runs; the head of `selftest.asm` describes the block.

## Build it

**Tools:** ACME 0.97 (a free 6502 cross-assembler; the build refuses another release) and Python 3.8 or newer.

**One command:** `sh nes/calcsim-chess-nes/build.sh` (from the repository root; `sh nes/build.sh` runs it with the
machine's other programs, of which there are none yet). For the chess cartridge it

1. assembles the engine alone for the NES map, `src/nes/core-engine.a`, to `build/core-nes.prg` and its symbol list;
2. writes ZOB, the engine's Zobrist keys, with `tools/chess/cart.py zob`: on the C64 the engine fills the table at
   start-up from a fixed seed (`ZINIT`, `../../leo/engine/zinit.a`), on the NES the table lies in ROM, so the build runs the
   same generator;
3. assembles the game, `src/nes/game.a`, flat to the 64 KB PRG-ROM image; it places the engine's bytes and ZOB with
   `!binary` and takes the engine's addresses from its symbol list;
4. checks with `tools/chess/cart.py ines` that the image starts with the engine's bytes and holds ZOB at $E000, and
   puts the NES 2.0 header in front of it;
5. regenerates the pattern tables `src/nes/chr-pat.a` and `chr-sqt.a` with `tools/chess/neschr.py` and compares
   them with the files in `src/`.

For the self-test it writes the CHR-ROM with `tools/mmc5-selftest/mkchr.py` and assembles `selftest.asm`. Both
images are then compared with their published SHA-256:

| Product | SHA-256 |
|---|---|
| `calcsim-chess-nes-2026.1.nes` (CalcSim Chess NES 2026.1) | `d611d51708883d851f112809da5a531e766cb31726c8b0314ec51ae4c6de51b6` |
| `mmc5-selftest-1.nes` (MMC5 cartridge self-test 1) | `7a9eb65fda2bffb754b2cf36d0e9d07916f7b0d669a3b0bb7cf4e08ff07c198d` |

The build is byte-reproducible: nothing in it reads the clock or the path, and ACME writes no dates.

## Layout

| Path | What |
|---|---|
| `src/nes/game.a` | the chess program's shell and the cartridge's banks (6502 assembly, ACME) |
| `src/nes/core-engine.a`, `b0core-nes.a`, `map.a` | the engine for the NES map: its version and switches, the image, the program's part of the map |
| `src/nes/clock.a` | the engine's clock on the NMI |
| `src/nes/chr-pat.a`, `chr-sqt.a` | the pattern tables and the squares' tile map, generated by `tools/chess/neschr.py` |
| `src/book/book2.a` | the opening books of CalcSim Chess C64 2026.1 |
| `../../leo/engine/` | the engine LEO with its tables and the SAN module, one source for the 6502 programs; `mach/nes.a` its NES map (the build reads them through ACME's search path, `-I ../../leo`) |
| `src/gfx/glyph24b.a` | CalcSim Chess C64's figurines, from which the squares are drawn |
| `tools/chess/` | `cart.py` (ZOB and the header), `neschr.py` and `font5x7.py` (the pattern tables and the font) |
| `tools/mmc5-selftest/` | the self-test (`selftest.asm`) and its CHR-ROM (`mkchr.py`) |
| `docs/images/` | the reference pictures |
| `build.sh` | the build and the byte-for-byte check |
| `CHANGELOG.md`, `PROVENANCE`, `LICENSE`, `NOTICE` | the versions, who wrote what, the licence, the terms of the parts |

## Licence and provenance

MIT License: `LICENSE`. The chess program is derived from MicroChess, Copyright 1976 Peter Jennings, benlo.com, and
carries the notice of CalcSim Chess C64 (`NOTICE`). The self-test is the project's own work and contains no
third-party code or data. `PROVENANCE` says who wrote what, when, and from which sources.
