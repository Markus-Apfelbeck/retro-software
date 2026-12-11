# HP41CV.app: an HP-41CV for OPENSTEP 4.2

A native OPENSTEP 4.2 application that is an HP-41CV, Hewlett-Packard's programmable calculator of 1980. Its
processor, the HP-41's "Nut", is modelled in portable C89, one instruction at a time. It runs HP's own firmware,
which the user supplies (see [ROMs](ROMs/README.md)). The face is drawn in Display PostScript.

- **Display.** The LCD has twelve 14-segment characters, slanted as on the calculator, with their punctuation and the
  annunciator row.
- **Keyboard.** The key legends are printed in gold and blue. The keys work with the mouse and with the computer's
  keyboard; in ALPHA mode the letters type ALPHA characters.
- **Speed.** The calculator runs at its real speed (about 6,300 instructions a second), or *Fast*.
- **Peripherals:**
  - the 82143A thermal printer, with its paper on screen and printing through the NeXT print panel;
  - the 82104A card reader, with cards as files;
  - the 82182A Time Module's timer chip;
  - the Math Pac and the Stat Pac.
- **System.** BEEP sounds through SoundKit. The X register can be copied and pasted, and the app offers Services.
  Continuous memory is kept in `~/Library/HP41CV/Memory.hp41`.

The HP-41CV and its firmware are Hewlett-Packard's. The application is the project's own work, written from HP's
published documents (MIT).

Version **1.0.1** (18 Nov 2026). See [CHANGELOG.md](CHANGELOG.md).

![HP41CV.app on OPENSTEP 4.2: the calculator with the 82143A printer's paper after PRSTK](docs/screenshots/hp41cv-printer.png)

## Run it

**Run online: not yet public.** In the project's NeXT exhibit on exhibit.nullo.de, HP41CV.app is installed on the
*OPENSTEP 4.2 Ultimate* disk. That disk is not open to the public yet, and this page will link to it once it is.
On that disk:

- **In the Dock.** HP41CV.app sits in the Dock of both users, `me` and `root`: one click starts it.
- **Installed.** The app is in `/LocalApps`. Its module files sit in `/LocalLibrary/HP41CV/ROMs`, so the
  calculator runs at once.
- **Built in the guest.** The disk's install script built the app from its source, version 1.0, which is what the
  screenshots show. It used OPENSTEP's own Developer tools, inside the emulated NeXTstation. Its self-test then ran
  as the gate (see *Tests*).

![HP41CV.app started from the Dock on the exhibit's OPENSTEP 4.2 disk; its icon is the last one in the Dock](docs/screenshots/hp41cv-dock.png)

**On a NeXT, real or emulated.** OPENSTEP 4.2 on a NeXT (68040). The app is built for OPENSTEP's AppKit and
Foundation, so it does not run on NeXTSTEP 3.3 or earlier, whose AppKit is a different API. The core and its test
program `hp41test` are plain C89 and build there as well.

1. **Install the app**, either the prebuilt bundle (*Install it*) or your own build (*Build it*).
2. **Supply the ROM images** in `~/Library/HP41CV/ROMs` or `/LocalLibrary/HP41CV/ROMs` ([ROMs/README.md](ROMs/README.md)).
3. **Start it.** Double-click `HP41CV.app` in the File Viewer, or drag it into the Dock.

**What the screen shows.** The calculator's window shows the LCD on top and the keyboard below it. The menu has
these entries:

| Menu | What it does |
|---|---|
| *Info* | the info panel, and *Preferences...*, which plugs in the printer, the card reader, the Math Pac, the Stat Pac and the Time Module |
| *Card* | inserts a card, saves a card |
| *Printer* | shows the paper, prints it, tears it off; the PRINT and ADV keys |
| *Calculator* | *Fast*, *Reset Memory...* |

**Keys:**
- the calculator's keys: mouse clicks, or the computer keyboard;
- Command-F: *Fast* on and off;
- Command-C and Command-V: copy and paste X;
- Command-Q: quit (continuous memory is saved).

## Install it

**The prebuilt bundle.** It is `next/images/HP41CV-1.0.1.tar`, a tar archive of `HP41CV.app`, with its sha256 in
`next/images/SHA256SUMS`. The executable is for the NeXT's 68040 (m68k): the guest build makes no other
architecture. **It contains no HP ROM** (*Provenance*), so the ROM images are needed exactly as with a build of
your own.

Copy the archive and the folder `install/` into `/tmp/hp41` on the NeXT, then as root:

```
cd /tmp/hp41
gnutar xf HP41CV-1.0.1.tar          # makes HP41CV.app
mkdir ROMs && cp <your ROM images> ROMs/
sh install/hp41cv.sh /tmp/hp41      # -> /LocalApps/HP41CV.app, /LocalLibrary/HP41CV/ROMs, self-test
```

The installer:
1. copies the app to `/LocalApps`;
2. copies the `*.MOD` and `*.rom` files in `ROMs/` to `/LocalLibrary/HP41CV/ROMs`;
3. runs the self-test and prints its last line, `summary 34 checks, 0 failures` (log in `/usr/adm/hp41cv-selftest.log`).

## Build it

**Tools.**

| Tool | Version | Where it comes from |
|---|---|---|
| NeXT's C / Objective-C compiler `cc` (gcc 2.7.2 with Objective-C) and `make` | OPENSTEP 4.2 Developer | NeXT's Developer CD (not free software) |
| AppKit, Foundation, SoundKit | OPENSTEP 4.2 | the operating system |
| a C89 compiler and Python 3 | any | on the host, for the checks (optional) |

OPENSTEP 4.2 and its Developer tools are proprietary. They are not in this repository and cannot be downloaded
from it. The legal way to get them is an original OPENSTEP 4.2 user and developer licence with its media, sold
second-hand with the machines and as boxed copies.

**In the guest.** Copy `next/hp41cv` to the NeXT, for example on a disk image or over the network. Then:

```
cd hp41cv
make                       # HP41CV.app (cc ... -framework AppKit -framework Foundation -framework SoundKit) and hp41test
make install               # as root: copies HP41CV.app to /LocalApps
```

The Makefile links the icon (`HP41CV.tiff`, with `HP41CV.iconheader`) into the executable's `__ICON` segment, as
NeXT's `app.make` does: the File Viewer and the Dock read it there. The bundle is `HP41CV.app/HP41CV`, plus
`HP41CV.app/HP41CV.tiff` and `HP41CV.app/Resources/vectors41.txt`.

**Reproducibility.** The published bundle was built this way inside the emulated NeXTstation, and was then built a
second time from the same sources. The two executables are equal byte for byte (CHANGELOG). To compare a build of
your own with the published one:

```
cmp HP41CV.app/HP41CV <the published bundle>/HP41CV.app/HP41CV
```

On the host, `python3 -I next/hp41cv/tools/mktar.py <folder with HP41CV.app> <archive>` packs a guest build into
an archive that equals `next/images/HP41CV-1.0.1.tar` byte for byte when the app is the same.

Using the same compiler (OPENSTEP 4.2 Developer with Patch 4) and the same `CFLAGS` matters.

**On the host, without the NeXT tools.** `sh next/hp41cv/check.sh` does three things:
1. it draws the icon again (`tools/gen-icon.py`) and compares it with `GENERATED.sha256`;
2. it compiles the core and `hp41test` with the host's `cc` as strict C89 (`-std=c89 -pedantic -Werror`, what
   OPENSTEP's compiler accepts);
3. it verifies the prebuilt bundle against `next/images/SHA256SUMS`.

With `HP41_ROMS=<folder with your ROM images>` it also runs the test vectors and compares their transcript with the
recorded one, line for line.

**Platform notes.**
- `check.sh` needs a POSIX `sh`, `cc`, `sha256sum` and Python 3. It needs no network.
- The sources are C89 and Objective-C as gcc 2.7.2 reads them: no `//` comments in C, no declarations after
  statements.

## Tests

`tests/vectors41.txt` holds the HP-41CV test vectors: 34 checks of the display and the printer. Each one plays keys
on a freshly started calculator. The checks cover:
- arithmetic, the stack, programs and ALPHA;
- the printer's lines;
- cards written and read back;
- the Math Pac.

Two programs run them on the same core, and both write the same transcript:
- `hp41test` (`core/hp41test.c`), on any host;
- `HP41CV -selftest`, inside OPENSTEP without a window server.

`tests/vectors41.expected.txt` is the recorded transcript; it holds only the calculator's display text and verdicts
(CC0). Three machines gave the same transcript:
- the browser HP-41 the core was ported from;
- the host;
- OPENSTEP 4.2 in the emulated NeXTstation.

The vectors need the ROM images (`HP41_ROMS`), and are skipped without them.

## Files

| Path | What |
|---|---|
| `core/nut.c`, `core/nut.h` | the Nut processor |
| `core/hp41.c`, `core/hp41.h` | the 41CV machine. It has: ROM pages and bank switching, MOD files, data storage, the LCD driver, the keys, the 82143A printer, the 82104A card reader, the Time Module's timer chip, continuous memory, and card files (JSON) |
| `core/tables41.h` | the printer's 5 x 7 characters (after the 82143A Owner's Handbook's table) and the LCD's segment shapes, both the project's own drawings, as C tables |
| `core/selftest41.c`, `core/selftest41.h`, `core/hp41test.c` | the test vector runner |
| `HP41CV_main.m` | the entry point, and `-selftest` |
| `HP41Face.m`, `HP41Face.h` | the LCD and the keyboard in Display PostScript, mouse and computer keyboard |
| `HP41Controller.m`, `HP41Controller.h` | the timing, menus, preferences, paper and print panel, cards, BEEP, Services, copy and paste, continuous memory |
| `HP41Paper.m`, `HP41Paper.h` | the thermal paper (168 dot columns a line) |
| `HP41CV.tiff`, `HP41CV.iconheader`, `tools/gen-icon.py` | the application icon (the project's own drawing) and its generator |
| `Makefile` | the build in the guest |
| `install/hp41cv.sh` | the installer (OPENSTEP's `sh`) |
| `ROMs/README.md` | the ROM images the app needs, and where it looks for them |
| `tests/vectors41.txt`, `tests/vectors41.expected.txt` | the test vectors and their recorded transcript |
| `check.sh`, `GENERATED.sha256` | the host-side checks |
| `tools/mktar.py` | packs a built `HP41CV.app` into the published archive, the same bytes for the same app |
| `docs/screenshots/` | screenshots from the project's NeXT exhibit |
| `../images/HP41CV-1.0.1.tar` | the prebuilt bundle |

Comments in the sources name the files of the project's browser HP-41 (for example `hp41/src/cpu/nut.ts`) that
the native core was ported from. That browser model is not part of this repository.

## Licence

The code is MIT (`LICENSE`), the project's own work. The documents and screenshots are CC BY 4.0. The recorded
test transcript is CC0. HP's firmware is not included; see [NOTICE](NOTICE).

## Provenance

See [PROVENANCE](PROVENANCE).
