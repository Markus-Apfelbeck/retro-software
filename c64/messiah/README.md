# Messiah: a Christmas suite for the Commodore 64

**Run online:** available when the suite is in the C64 exhibit's library on exhibit.nullo.de.

## What it is

G. F. Handel's *Messiah* HWV 56: four movements in Handel's order, each complete, on the three voices of
one SID, with light. Colour planes with white gaps rise and wave with the voices, a calm raster light
comes at the acclamations, and each movement is its own chapter.

| | Movement | Length |
|---|---|---|
| 1 | For unto us a child is born (No. 12) | 4 min 54 s |
| 2 | Pifa, the Pastoral Symphony (No. 13), da capo | 3 min 01 s |
| 3 | Glory to God in the highest (No. 17) | 2 min 09 s |
| 4 | Rejoice greatly (No. 18, the 12/8 version, da capo) | 15 min 38 s |

Then come the end credits, "In Memoriam Roland", with J. S. Bach's chorale "Ach Herr, lass dein lieb
Engelein" played quietly. A key at the end plays the suite again from the beginning.

| Library pack | Ready file |
|---|---|
| none yet (the suite's pack will pin this file) | `ready/messiah-suite-2026-11-25c.d64` (a 1541 disk: the program `MESSIAH` and its nine parts) |

The MSX2+ sister demo (`../../msx/messiah`) tells the same story with the same readings.

## Ready to run

| File | sha256 |
|---|---|
| `ready/messiah-suite-2026-11-25c.d64` | `3de67987a8db848fcd4871df159e8f755b87c1053d2671408af8c8959c0b4b04` |

Listed in `../READY.sha256` too; `npm run verify` at the repository's root builds it and compares.

## How to build

The build needs:

- Python 3 (standard library);
- ACME, the 6502 cross-assembler (built and checked with 0.97);
- `c1541` from VICE (checked with 3.9), which writes the disk image.

```sh
cd c64/messiah
npm run build              # = python3 demo/tools/build_demo.py  ->  demo/build/messiah.d64
```

The build runs in one go:

1. It arranges "For unto us" from Sceaux's source in `demo/src-nsceaux/` (`demo/tools/arrange.py`).
2. It arranges the Pifa (`pifa/`), and Glory and Rejoice (`suite/`, from the event lists that
   `shared/messiah-score/demo-score` makes from `shared/messiah-score/src-nsceaux/`), and the chorale
   (`bach-chorale/`).
3. It assembles every part with the shared player (`sid-player/player.asm`) and the scenes
   (`demo/demo.asm`, `demo/loader.asm`).
4. It writes the parts to the disk.

It always runs Python with `PYTHONHASHSEED=0`, so two builds give the same disk.

`demo/NOTES.md`, `pifa/NOTES.md` and `bach-chorale/NOTES.md` say how each arrangement is made.

## How to run it

- **A real C64 or an emulator, PAL only (50 Hz).** Put the disk in drive 8 and type `LOAD"*",8,1`, then `RUN`.
- **Loading:** each movement loads from the disk when the one before it ends, so keep the disk in the drive.
  - With the stock 1541 loader, the first load takes about a minute and a quarter, and the pauses between
    movements take 10-45 seconds.
  - A fast loader or an emulator's warp mode makes them a few seconds.
- **Skipping:** the right arrow (CRSR) skips to the next movement; SHIFT and CRSR go back to the one before.
- **SID:** the suite is made for the 8580 (the C64C's SID). On a 6581 it is playable: the demo tells the two
  chips apart at the start and uses its 6581 setting.
- **In our emulator:** the C64 exhibit, once the suite is in its library.

## Licence

The code (the player, the visuals, the loader and the tools) is MIT (`LICENSE`), our own work, except:

- **The note text** of the four movements is after the LilyPond edition by Nicolas Sceaux
  (github.com/nsceaux/nenuvar at commit 4a3ac1ba1992). The files are `demo/src-nsceaux/` and
  `shared/messiah-score/src-nsceaux/`, unchanged; each folder's `SHA1SUMS` lists them. They are
  **CC BY-SA 4.0**, and so is the music data built from them.
- **The chorale** is transcribed from the Bach-Gesellschaft edition XII/1 (1863), and its music data is CC0.
- **The portrait** in the credits (`demo/data/portrait.asm`, a hires bitmap) is derived from a photograph
  used with the family's agreement. The photograph itself is not published.
- Inspired by the light art of the ZERO era.

## Provenance

Imported on 25 Nov 2026 from the calculator and computer museum project's repository: branch
`c64/messiah-demo` at 6f4ff85d7 (`c64/demos/{messiah,pifa,suite,bach-chorale,sid-player}`). Built from
this repository, the disk is byte for byte the suite's release `messiah-suite-2026-11-25c.d64`.

The demo's scroll text, written into the disk, ends with the project's short name and the year. This stays
as it is in this release.
