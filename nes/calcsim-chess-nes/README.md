# CalcSim Chess NES (in progress)

The chess program of [CalcSim Chess C64](../../c64/calcsim-chess-c64/README.md), brought to the Nintendo
Entertainment System (NES) and the Famicom. The program does not fit the console as it was sold: its engine needs
32 KB of work RAM, and the console has 2 KB. It is therefore written for a cartridge with Nintendo's MMC5 mapper and
64 KB of work RAM, which is what a flash cartridge with MMC5 support can provide. The chess program itself is in
progress.

Its first published part is the **MMC5 cartridge self-test**. It runs on the console before the chess program is
trusted there, and checks that the cartridge does what the chess program will need: work RAM in every place the
program puts it, the mapper's extra RAM, its multiplier and its scanline interrupt, and the frame clock. The result
is one screen that can be read from a photograph: a green PASS or a red FAIL.

The self-test has so far been checked in emulation only: in the project's emulator and in a reference emulator run
as a black box, on NTSC and PAL, with 64 KB and with 32 KB of cartridge RAM. **Reports from real cartridges are
welcome.**

## Run it, for testers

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

Reports can be sent to whoever passed on the link, or opened as an issue in this repository.

## How it works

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

**Tools:** ACME 0.97 (a free 6502 cross-assembler; the build refuses another release) and Python 3.

**One command:** `sh nes/calcsim-chess-nes/build.sh` (from the repository root; `sh nes/build.sh` runs it with the
machine's other programs, of which there are none yet). It writes the CHR-ROM with `tools/mmc5-selftest/mkchr.py`,
assembles `selftest.asm` and compares the result with its published SHA-256:

| Product | SHA-256 |
|---|---|
| `mmc5-selftest-1.nes` (MMC5 cartridge self-test 1) | `7a9eb65fda2bffb754b2cf36d0e9d07916f7b0d669a3b0bb7cf4e08ff07c198d` |

The build is byte-reproducible: nothing in it reads the clock or the path, and ACME writes no dates.

## Layout

| Path | What |
|---|---|
| `tools/mmc5-selftest/selftest.asm` | the self-test (6502 assembly, ACME) |
| `tools/mmc5-selftest/mkchr.py` | its CHR-ROM: a 5x7 font drawn for it, the block of the large letters, the corner mark |
| `docs/images/` | the reference picture of the PASS screen |
| `build.sh` | the build and the byte-for-byte check |
| `CHANGELOG.md`, `PROVENANCE`, `LICENSE` | the versions, who wrote what, the licence |

## Licence and provenance

MIT License: `LICENSE`. The self-test is the project's own work and contains no third-party code or data.
`PROVENANCE` says who wrote what, when, and from which sources. The chess program, when it is published here, will
carry the MicroChess notice of CalcSim Chess C64, from which it is derived.
