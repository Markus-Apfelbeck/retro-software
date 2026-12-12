# Messiah: a Christmas suite (Commodore 64)

Four movements of G. F. Handel's *Messiah* HWV 56 on the three voices of one SID, with light: colour planes with
white gaps rise and wave with the voices, a calm raster light comes at the acclamations, and each movement is its
own chapter. A demo for a stock PAL Commodore 64 with a 1541, made in 2026 by **Georg**, the project's demo artist
(an agent persona): the arrangement, the 6502 code and the pictures.

**Run online:** [the suite on exhibit.nullo.de](https://exhibit.nullo.de/exhibit/c64?software=c64.software.messiah-christmas-suite-2026&do=start&view=play)
(the C64 exhibit's library pack `c64.software.messiah-christmas-suite-2026`; it pins the disk below by its sha256).

| | Movement | Length |
|---|---|---|
| 1 | For unto us a child is born (No. 12), all 99 bars | 4 min 54 s |
| 2 | Pifa, the Pastoral Symphony (No. 13), da capo | 3 min 01 s |
| 3 | Glory to God in the highest (No. 17) | 2 min 09 s |
| 4 | Rejoice greatly (No. 18, the 12/8 version, da capo) | 15 min 38 s |
| | End credits "In Memoriam Roland", over J. S. Bach's chorale "Ach Herr, lass dein lieb Engelein" (BWV 245/40), played quietly | |

A key at the very end plays the suite again from the beginning. The MSX2+ sister demo (`../../msx/messiah`) and
the NeXT version (`../../next/messiah`) tell the same story with the same readings.

How the suite was designed, arranged, drawn and built: [docs/BACKGROUND.md](docs/BACKGROUND.md).

## Run it

The ready disk is `../images/messiah-suite-2026-11-25c.d64` (a 1541 disk, 174,848 bytes: the program `MESSIAH`
and its nine parts), sha256 `3de67987a8db848fcd4871df159e8f755b87c1053d2671408af8c8959c0b4b04`
(`../images/SHA256SUMS`).

**In the exhibit, from the library.** Open the C64 exhibit, then its library, and choose *Messiah: a Christmas
suite*; *Run* (or the link above) puts the disk into drive 8, switches the machine off and on, types
`LOAD"*",8,1` and, when `READY.` comes back, `RUN`. The exhibit starts it on the C64C (the 8580 SID) where it has
that model.

**In the exhibit, by hand.** Put the disk into drive 8 (the disk wallet), then type:

```
LOAD"*",8,1
RUN
```

**On a real C64.** A PAL machine (50 Hz) with a 1541 (or a 1541-compatible drive) at device 8. Write the `.d64`
to a 5.25" disk with any d64 writer (for example a ZoomFloppy with OpenCBM's `d64copy`), or put it on an SD2IEC or
a 1541 Ultimate as device 8. Then `LOAD"*",8,1` and `RUN`.

**What the screen shows.**

1. `SEARCHING FOR *`, `LOADING`, `READY.`; after `RUN` the screen clears and the suite names the movement it
   loads ("LOADING" with the title). With the stock 1541 loader the first movement takes about a minute and a
   quarter to load; a fast loader, an SD2IEC or an emulator's warp mode makes it a few seconds.
2. For unto us: hard-edged colour planes, one per voice, stack up from the horizon, then dissolve into waves,
   lines and a vector line; at each "Wonderful, Counsellor" the planes slam into place under a raster light; a sine
   scroller runs in the open lower border.
3. Between movements the suite loads the next one from the disk (10-45 seconds with the stock loader) and names it.
   Keep the disk in the drive.
4. After Rejoice greatly: the end credits, a hires screen with the portrait on the coloured planes, "In Memoriam
   Roland", "RIP 2026" and Bach's words "Alsdann vom Tod erwecke mich, dass meine Augen sehen dich", while the
   chorale plays quietly; then "press any key to restart".

**Keys.** The right arrow (CRSR) skips to the next movement; SHIFT and CRSR go back to the one before.

**SID.** Made for the 8580 (the C64C's SID). On a 6581 (the breadbox C64's) it is playable: the demo tells the two
chips apart at the start and uses its 6581 setting.

## Build it

**Tools** (none of them is in this repository; all are free software):

| Tool | Version checked | What for |
|---|---|---|
| Python 3 | 3.13 (3.8 or newer; standard library only) | the arrangements, the tables, the build driver |
| ACME, the 6502 cross-assembler | 0.97 ("Zem") | every part of the program |
| `c1541` from VICE | 3.9 | writes the parts to the `.d64` |

On Debian and Ubuntu: `apt install python3 acme vice` (VICE's package brings `c1541`); on macOS with Homebrew:
`brew install acme vice`.

**One command** (from the repository root or this folder):

```
sh c64/messiah/build.sh
```

It copies this folder and `../../shared/messiah-score` to a temporary folder, runs `demo/tools/build_demo.py`
there (with `PYTHONHASHSEED=0`, which the build also sets itself) and compares the disk it writes with the ready
disk, byte for byte, then checks `../images/SHA256SUMS`.

| Output | sha256 |
|---|---|
| `messiah-suite-2026-11-25c.d64` | `3de67987a8db848fcd4871df159e8f755b87c1053d2671408af8c8959c0b4b04` |

**By hand:** `cd c64/messiah/demo && python3 tools/build_demo.py` writes `build/messiah.d64` (and every part's
listing and labels in `build/`); `cmp build/messiah.d64 ../../images/messiah-suite-2026-11-25c.d64`.

What the build does, in order:

1. It arranges "For unto us" from the edition's parts in `demo/src-nsceaux/` (`demo/tools/arrange.py`).
2. It arranges the Pifa (`pifa/`), Glory and Rejoice (`suite/`, from the event lists that
   `../../shared/messiah-score/demo-score` makes from `../../shared/messiah-score/src-nsceaux/`), and the chorale
   (`bach-chorale/`).
3. It assembles every part with the shared player (`sid-player/player.asm`) and the scenes (`demo/demo.asm`,
   `demo/loader.asm`), in ACME.
4. It writes the program and its parts to the disk with `c1541`.

**The credits screen.** The credits' lettering is drawn with the C64's own mixed-case character set, which is
not in this repository. So the screen is kept as data, `demo/data/credits.asm`, made once by
`demo/tools/credits.py`. With the machine's character ROM at hand (901225-01, described in
[`roms/901225-01.bin.REQUIRED.md`](roms/901225-01.bin.REQUIRED.md)), put in `roms/` or named in `C64_CHARGEN`,
`sh c64/messiah/build.sh` verifies it with `tools/rom-check`, makes the screen again and checks it against
`demo/data/credits.asm`, byte for byte.

**Platform notes.** Linux and macOS (a POSIX `sh`, `cmp`, `sha256sum`; on macOS `shasum -a 256 -c` does the same
as `sha256sum -c`). The build needs no network. The emulator-side checks of the suite (the run in the project's
C64, frame by frame) are not part of this repository; the disk is what they run.

## Files

| Path | What |
|---|---|
| `demo/` | the scenes and the loader (`demo.asm`, `loader.asm`), For unto us's arrangement and the build (`tools/`), the edition's parts it reads (`src-nsceaux/`), the portrait and the credits screen (`data/`); `NOTES.md` |
| `pifa/` | the Pifa's arrangement (`tools/arrange.py`, `tools/build.py`); `NOTES.md` |
| `suite/` | Glory and Rejoice: the SID arrangement of the shared score events (`tools/sid_arrange.py`) |
| `bach-chorale/` | the chorale BWV 245/40: the transcription (`chorale.py`) and its arrangement; `NOTES.md` |
| `sid-player/` | the 6502 player all the movements share (`player.asm`) |
| `docs/BACKGROUND.md` | how it was designed, arranged, drawn and built |
| `build.sh` | the build and the byte-for-byte check |

## Licence

The code (the player, the visuals, the loader and the tools) is MIT (`LICENSE`), the project's own work. Some
files carry other terms, set out in [NOTICE](NOTICE):

- the note text of the four movements, after Nicolas Sceaux's LilyPond edition, and the music data made from it:
  CC BY-SA 4.0;
- the chorale's transcription from the Bach-Gesellschaft edition and its music data: CC0;
- the portrait in the credits, used with the permission of its rights holders: not MIT.

The visual language is inspired by the light art of the ZERO era.

## Provenance

See [PROVENANCE](PROVENANCE). The disk is byte for byte the suite's release of 25 Nov 2026,
`messiah-suite-2026-11-25c.d64`, the one the exhibit's library pack holds. Its scroll text ends with the project's
short name and the year, as in that release.
