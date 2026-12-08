# The Messiah suite for the MSX2+

**Run online:** available when the exhibit opens to the public.

## What it is

The MSX2+ sister of the C64 Messiah demo: the same pieces, the same readings, the same story, told with the
MSX2+'s own means: nine FM voices of MSX-MUSIC (the YM2413), the three PSG tones, and the V9958's planes,
YJK pictures and scroll. One 256 KB ASCII16 MegaROM cartridge that runs on **C-BIOS**, the free MSX BIOS: no
disk, no BASIC, no MSX-MUSIC BIOS and no original MSX ROM is needed.

Programme (about 33 minutes): "For unto us a child is born", the Pifa, "Glory to God", "Rejoice greatly"
(the 12/8 version, complete with the da capo), then the end credits "In Memoriam Roland" with Bach's chorale
"Ach Herr, lass dein lieb Engelein" played quietly, and "press any key to restart".

| Library pack | Ready file |
|---|---|
| none yet (the demo is not in the museum's library yet; its pack will pin this file) | `ready/messiah-msx2p.rom` (262,144 bytes, ASCII16) |

## Ready to run

| File | sha256 |
|---|---|
| `ready/messiah-msx2p.rom` | `5c956b3e38aef97164b1f4d67e28a42b9e702723fe9bc352f1cf18313041970c` |

Listed in `../READY.sha256` too; `npm run verify` at the repository's root builds it and compares.

## How to build

Python 3 (standard library only) and Node 22.18 or newer (for the ASM80 assembler from the repository's
`npm ci`).

```sh
npm ci                     # once, at the repository's root
cd msx/messiah
npm run build              # = python3 tools/build.py dist
```

`dist/messiah-msx2p.rom`, each piece's driver streams (`*.streams.json`) and reference register writes
(`*.regs`), the scenes, the listing and the labels. The score sources are in `src-nsceaux/` (see Licence);
`demo-score/` turns them into the machine-neutral event lists the C64 demo uses too; `tools/arrange.py`
voices them for nine FM channels and three PSG tones; `tools/driver.py` is the reference model of the Z80
sound driver (`asm/driver.z80`); `tools/scenes.py` writes the scene streams for `asm/scene.z80`.

The build always runs Python with `PYTHONHASHSEED=0` (it sets this itself): the scene encoder walks a set
whose order follows Python's string hashing, and with a fixed seed the cartridge is the same bytes on
every build.

## How to run it

- **A real MSX2+** with MSX-MUSIC (built in, as in the Panasonic FS-A1WSX,
  or an FM-PAC in the other slot): write the ROM to a 256 KB ASCII16 MegaROM flash cartridge, insert it,
  switch on. The demo drives the YM2413 directly at I/O 7Ch/7Dh and the PSG at A0h/A1h.
- **openMSX:** `openmsx -machine C-BIOS_MSX2+ -carta messiah-msx2p.rom -romtype ASCII16`. The machine
  `C-BIOS_MSX2+` uses only C-BIOS's own ROMs (`cbios_main_msx2+.rom`, `cbios_logo_msx2+.rom`,
  `cbios_sub.rom`, `cbios_music.rom`).
  - Checked on 25 Nov 2026 with openMSX's C-BIOS MSX2+ and no other ROM:
    - the cartridge is in slot 1, mapped at 4000h-BFFFh;
    - after 40 s the CPU runs in it (PC 40A8h) with the display on (VDP R#1 = 60h, R#9 = 80h);
    - the music plays through the whole first minute recorded (the level never falls to silence).
- **In our emulator:** the museum's MSX exhibit, once it opens to the public.

## Licence

The code (`asm/`, `tools/`, `demo-score/*.py`) is MIT (`LICENSE`), our own work, except:

- **The note text** (`src-nsceaux/`, and therefore the music data in the cartridge): after the LilyPond
  edition of Handel's *Messiah* by Nicolas Sceaux (github.com/nsceaux/nenuvar at commit
  4a3ac1ba199209636d5db9e9012a9ec4f6cccc44; each folder's `SHA1SUMS` lists the files as taken, unchanged),
  **CC BY-SA 4.0**. The cartridge's music data is CC BY-SA 4.0 with it.
- **The chorale** (`demo-score/pieces/chorale_bwv245.py`): a transcription from the
  Bach-Gesellschaft-Ausgabe XII/1 (1863), CC0.
- **The credits picture** (`data/credits.yjk`, `data/credits-prompt.yjk`): derived from a portrait used
  with the family's agreement; the photograph itself is not published. Its type is DejaVu (the Bitstream
  Vera licence).
- The YM2413's instrument patches and C-BIOS are not in the cartridge; the machine supplies them.
- ASM80 1.11.14 (Martin Maly, MIT), installed from npm at build time.

The visual language is inspired by the light art of the ZERO era.

## Provenance

Imported on 25 Nov 2026 from the calculator and computer museum project's repository: branch
`msx/messiah-demo` at 071dca448 (`msx/demos/messiah` and the shared `c64/demos/demo-score`), with the score
sources that branch builds from. Built from that branch with `PYTHONHASHSEED=0`, the cartridge is byte for
byte this repository's ready file. The test tools that run it in the museum's MSX emulator stay there.
