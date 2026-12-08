# The Machine and Its Story (the T100 Tour)

A self-starting disk in Z80 machine code for the Toshiba T100 and the Pasopia PA7010: the machines' history in six
chapters, in English and Japanese, with music and a demonstration after each chapter. The demonstrations are bars of
colour set in the horizontal retrace, large letters that pass, a plotted curve that plays its own tune, and a picture
in the 160 x 200 eight-colour mode with a boat and a glint that move. `NOTES.md` describes it in full.
`REAL-HARDWARE.md` lists every hardware behaviour it relies on and what is verified. `TESTER.md` is the sheet for a
test on a real machine. `ASSEMBLER.md` says how the assembler is pinned and tested.

## Run it

**Needs:** a Toshiba T100 or Pasopia PA7010 with a 5.25-inch drive as drive A; colour display for the
demonstrations.

**In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/t100-rust?software=t100.disk.opening-demo&do=start) opens
the T100 with the disk in drive A and switches it on; or the Library's *The Machine and Its Story* and *Run*. By
hand: insert `the-machine-and-its-story-1.5.0.d88.bin` into drive A and switch the machine off and on.

**On the real machine:** write `the-machine-and-its-story-1.5.0.imd` (ImageDisk) to a double-sided double-density
5.25-inch disk, for example with a Greaseweazle. Put it in drive A and switch on. The IPL loads the boot sector, the
boot sector loads a first stage (346 bytes at B000H, track 1), and the first stage loads the program (29,180 bytes at
0100H, eight tracks from track 2). `REAL-HARDWARE.md` has the drive settings and the expected timings.

**What it shows:** the language page (English or Japanese; after 20 s it goes on in English), a title drawn to the
music, then the six chapters, each followed by a demonstration, a scrolled list of the chapters and credits, the
machine drawn in the 160 x 200 mode typing a program on its own small screen, and a closing page that says what the
disk is and how to write it to a real disk. Nothing has to be typed: every page stands for its time, and after the
closing page the round begins again (5 min 6 s). A key turns a page or chooses a language; `S` switches the sound;
`R` switches the scroll to a redrawn one.

## Build it

**Tools (pinned, in this repository):** Node.js 22.18 or newer, which runs the TypeScript build as it is; the ASM80
assembler 1.11.14 (Martin Maly, MIT) in `tools/asm80`; the font k8x12 in `font/k8x12/` (its BDF, read as data).
Nothing is installed.

**One command** (from the repository's root): `sh t100/build.sh`. In this folder `node build.ts` (also `npm run
build`) writes to `dist/`: `t100-demo.d88`, `t100-demo.imd` and `t100-demo.img` (this disk), `t100-hello.*` (the
small first disk of the project's milestone A1, not published as an image), the listings and the symbols.

| Built file | Image (`../images/`) | SHA-256 |
|---|---|---|
| `dist/t100-demo.d88` | `the-machine-and-its-story-1.5.0.d88.bin` (D88, for emulators) | `4262c0129c924dd5e95a25bb54a2587a12670f39f3b8b631d92b2790c7ed765b` |
| `dist/t100-demo.imd` | `the-machine-and-its-story-1.5.0.imd` (ImageDisk, to write a real disk) | `0a30ed03908ee979148f7d10933ff871ba9d18dbcec3f566fde77e73553c6bc9` |

**Verify:** `sh t100/build.sh` compares both files with the images and checks `../images/SHA256SUMS`. `npm test`
(after `npm ci`, for vitest) runs `src/assembler-forms.test.ts`: all 696 documented Z80 instruction forms assembled
by the pinned ASM80 and compared byte for byte.

**Linux, macOS, Windows:** `node build.ts` runs the same on all three; `build.sh` needs a POSIX shell (macOS:
`shasum -a 256 -c`; Windows: Git Bash or WSL, or `certutil -hashfile <file> SHA256`).

**In this version:** the disk's version is 1.5.0. A chapter says "the internal ROM", meaning the machine's own
ROM. The text is part of the pinned bytes; the next version says "the built-in ROM".

## Licence

MIT (`LICENSE`), the project's own work of 2026, except **the font k8x12** (`font/k8x12/`): Copyright (C) 2015-2021
Num Kadoma, under its own free licence ("Unlimited permission is granted to use, copy, and distribute them, with or
without modification", quoted in full in `font/k8x12/SOURCE.md`). The Japanese pages use its glyphs. The disk holds
nothing of Toshiba's.

## Provenance

`PROVENANCE`. The images are byte for byte the media of the library pack `t100.disk.opening-demo` 1.5.1 (disk
version 1.5.0).
