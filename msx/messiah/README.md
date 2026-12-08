# The Messiah suite for the MSX2+

The MSX2+ sister of the C64 Messiah suite: the same pieces, the same readings, the same story, told with the
MSX2+'s own means: nine FM voices of MSX-MUSIC (the YM2413), the three PSG tones, and the V9958's planes, YJK
pictures and scroll. One 256 KB ASCII16 MegaROM cartridge that runs on **C-BIOS**, the free MSX BIOS: no disk, no
BASIC, no MSX-MUSIC BIOS and no original MSX ROM is needed. Made in November 2026 by **Georg the Younger**, the
project's second demo artist (an agent persona), with Georg's readings of the music.

Programme (about 33 minutes): "For unto us a child is born", the Pifa, "Glory to God", "Rejoice greatly" (the
12/8 version, complete with the *da capo*), then the end credits "In Memoriam Roland" with Bach's chorale "Ach
Herr, lass dein lieb Engelein" played quietly, and "press any key to restart".

**Run online:** not yet public. The MSX exhibit on exhibit.nullo.de is not open to the public and has no library
pack for the suite yet; the link will be added here when it has.

How it was designed, arranged, drawn and built: [docs/BACKGROUND.md](docs/BACKGROUND.md).

## Run it

The ready cartridge is `../images/messiah-msx2p.rom` (262,144 bytes, ASCII16 MegaROM), sha256
`5c956b3e38aef97164b1f4d67e28a42b9e702723fe9bc352f1cf18313041970c` (`../images/SHA256SUMS`).

**In the project's MSX exhibit, by hand** (for viewers who can open it): choose an MSX2+ model, insert the ROM into
cartridge slot 1 as an ASCII16 MegaROM, and switch on.

**In any MSX emulator with C-BIOS.** Choose the C-BIOS MSX2+ machine and insert the ROM as an ASCII16 cartridge;
for example in openMSX: `openmsx -machine C-BIOS_MSX2+ -carta messiah-msx2p.rom -romtype ASCII16`. That machine
uses only C-BIOS's own ROMs.

**On a real MSX2+** with MSX-MUSIC, built in (as in the Panasonic FS-A1WSX) or as an FM-PAC in the other slot: write
the ROM to a flash cartridge that maps it as a 256 KB ASCII16 MegaROM, insert it and switch on. The demo drives the
YM2413 directly at I/O 7Ch/7Dh and the PSG at A0h/A1h.

**What the screen shows.**

1. The BIOS's start screen; then the cartridge takes over (on C-BIOS about 4 s after power-on).
2. For unto us: flat colour planes with white gaps on a white ground (SCREEN 12), each plane framed on two sides by
   thin contrasting strips; calm, broad bands; double-height bands on the runs; the planes slam together on every
   "Wonderful". The voices' waveforms and traces are drawn live from the sound driver's state.
3. The Pifa, Glory to God and Rejoice greatly follow without a pause for loading (everything is in the cartridge).
4. At the end the large planes converge in the middle on a bright yellow; then the end credits: a YJK picture with the
   portrait, "In Memoriam Roland", "RIP 2026" and Bach's words, while the chorale plays quietly; then "press any key
   to restart".

**Keys.** None while it plays; at the end any key starts it again.

## Build it

**Tools** (none of them is in this repository; all are free software):

| Tool | Version checked | What for |
|---|---|---|
| Python 3 | 3.13 (3.8 or newer; standard library only) | the arrangement, the sound driver's streams, the scenes, the build driver |
| Node.js with npm | Node 22 (18 or newer) | runs the assembler |
| ASM80 (Martin Maly, MIT) | 1.11.14, pinned in `package-lock.json` | assembles `asm/main.z80` |

**One command** (from the repository root or this folder):

```
sh msx/messiah/build.sh
```

It installs the pinned assembler into this folder once (`npm ci`), builds into a temporary folder with
`PYTHONHASHSEED=0` (`tools/build.py` also sets it itself) and compares the cartridge with the ready one, byte for
byte, then checks `../images/SHA256SUMS`.

| Output | sha256 |
|---|---|
| `messiah-msx2p.rom` | `5c956b3e38aef97164b1f4d67e28a42b9e702723fe9bc352f1cf18313041970c` |

**By hand:** `cd msx/messiah && npm ci && python3 tools/build.py dist` writes `dist/messiah-msx2p.rom`, each piece's
driver streams (`*.streams.json`) and reference register writes (`*.regs`), the scenes, the listing and the
labels; `cmp dist/messiah-msx2p.rom ../images/messiah-msx2p.rom`.

What the build does: the score events (`../../shared/messiah-score/demo-score`, from the edition's sources in
`../../shared/messiah-score/src-nsceaux`) are voiced for nine FM channels and three PSG tones (`tools/arrange.py`);
`tools/driver.py`, the reference model of the Z80 sound driver (`asm/driver.z80`), turns them into the driver's
streams in 16 KB banks; `tools/scenes.py` compiles the scenes for the scene player (`asm/scene.z80`); the credits
picture comes from `data/`; ASM80 assembles `asm/main.z80` with the generated include, and the build places the
banks into the 256 KB cartridge.

**Platform notes.** Linux and macOS (a POSIX `sh`, `cmp`, `sha256sum`); `npm ci` needs the npm registry once,
the build itself needs no network. The emulator-side checks (the driver's register writes compared with the model's,
write for write, in the project's MSX2+ emulator) are not part of this repository.

## Files

| Path | What |
|---|---|
| `asm/main.z80` | the start, the bank switching, the main loop, the restart |
| `asm/driver.z80` | the sound driver (YM2413 and PSG), one call a frame |
| `asm/scene.z80` | the scene player: VDP fills, YJK planes, copies, blits |
| `asm/wave.z80` | the voices' waveforms and traces, drawn from the driver's live state |
| `tools/` | the build (`build.py`), the arrangement, the driver's model, the scene compiler, the VDP helpers, the credits picture's converter (`credits_picture.py`) |
| `data/credits.yjk`, `data/credits-prompt.yjk` | the credits picture and the restart prompt, in YJK |
| `build.sh`, `package.json`, `package-lock.json` | the build and the byte-for-byte check; the pinned assembler |

## Licence

The code is MIT (`LICENSE`), the project's own work. Some parts carry other terms, set out in [NOTICE](NOTICE): the
music data made from Nicolas Sceaux's edition (CC BY-SA 4.0), the chorale's transcription (CC0), and the credits
picture (the portrait is used with the permission of its rights holders and is not MIT; its type is DejaVu,
under the Bitstream Vera licence). The visual language is inspired by the light art of the ZERO era.

## Provenance

See [PROVENANCE](PROVENANCE). The cartridge is byte for byte the one the project's work branch built on
24 November 2026, with Python's hashing pinned.
