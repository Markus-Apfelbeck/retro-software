# Notes: The Machine and Its Story (the opening demo disk for the Toshiba T100 and Pasopia PA7010)

New software for a 1981 machine: a self-starting 5.25-inch disk in Z80 machine code. Two disks are built: `t100-hello` (A1:
boot, type, tune, motion) and `t100-demo`: the language choice, a title drawn to the music, the
six history chapters in English and Japanese (`src/chapters.ts`), and between them the
demonstrations: a picture in the 160 x 200 eight-colour mode with a boat and a glint that move;
the list of chapters and the credits scrolled by the CRT controller's start address (R switches
to a redrawn scroll, so that a real machine shows which works); the machine itself in the same
mode, typing a program on its own small screen (`src/machine-picture.ts`). A closing page says
what the disk is, names its tools and tells how it is written to a real disk.

Since 15 Nov 2026 every chapter is followed by a demonstration, and the disk runs by itself:

- **The disk runs by itself.** Nothing has to be typed: the language page goes on in English
  after 20 s, every page stands for its time (`DWELL_SECONDS` in `src/demo-data.ts`), and after
  the closing page the round begins again (5 min 6 s since 1.5.0). The first key that turns a page or
  chooses a language takes over; S (the sound) does not.
- **Bars of colour** (after chapter 2): the one background colour of a text screen is set anew
  in the horizontal retrace of every scan line of the upper half: three bars glide through one
  another 59.9 times a second while nothing is written to the video memory and the tune plays
  on. Found by the busy flag and the vertical sync flag, never by counted instructions.
- **Large letters that pass** (after chapter 5): PASOPIA, T100, PASOPIA 5, 7 and 16 in letters
  seven rows high, 30 cells a second, by writing only the cells at the letters' edges (93 writes
  a step on average, where a redraw of the rows would need 560); a step's changes are listed
  first and written in one burst from the vertical sync, so that no frame shows a step half made.
- **A plotted curve** (after chapter 6): two sines draw a woven figure dot by dot in the
  160 x 200 mode, 1,600 dots a second, in seven colours; the speaker plays the note of the pen's
  height, so the curve is its own tune.

Version 1.5.0 (15 Nov 2026), after a visitor test of the tour on the exhibit site:

- **A picture page never shows an older page**: the 160 x 200 picture is written with
  the picture off, every cell the mode shows (each raster's column 0 too), and switched on whole
  after about 1.1 s of black. Before, it was switched on first and wiped in from the top, and for
  a second the rasters not yet written showed what an older page had left in blocks 1 to 7 of the
  video memory (the language page or a Japanese chapter under the sunrise, the machine before
  the curve).
- **The passing letters no longer tear**: see above; they stand lower (text rows 14 to
  20) so that the burst is over before the beam returns to them.
- **For a newcomer**: the language page stands 20 s (was 8) and says that the
  demonstrations are explained in English; the scroll list stops 3 s with the credits in view;
  the closing page says, while the disk runs by itself, that it begins again; the Japanese pages'
  foot says they are drawn at the machine's own pace.
- **Memory**: the Japanese glyphs are stored as the font's 12 rows of dots and widened to their
  36 screen bytes when drawn (a 768-byte table): the program is about 29 KB in eight tracks
  (was 36.7 KB in nine).

The emulator's tools measure the three and record the disk as a movie with its
sound; `TESTER.md` is the sheet for whoever tries the disk on a real machine.

The chapters are written only from the research note `documentation/t100/RESEARCH-2026-11-14.md`,
the README of the pack `t100.collection.press-and-brochures` and `t100/README.md`; every page
names its sources at its foot.

**The Japanese text is machine-written and has not been reviewed by a Japanese reader**
(project decision of 14 Nov 2026). The disk's language page says so in both languages. The text
is in `src/chapters.ts`; it was written from the same facts as the English and checked by
translating it back from the Japanese alone.

Japanese is drawn as glyphs (the machines have no kanji): the k8x12 font by Num Kadoma, 8 x 12
dots, each font dot three screen dots wide in the 640 x 200 mode: a Japanese character is a cell
of 24 x 12 dots, Latin letters and digits in the font's full-width forms (project decision,
after trying the font's half-width glyphs and the machine's own small type); a line holds 26
cells and never breaks inside a number or a Latin word. A screen has a top margin, a heading set
apart by a rule and up to ten lines, 16 rasters apart; a chapter's lines are spread evenly over
as many screens as it needs (two each; a screen may end between two sentences of a paragraph),
and a list of names (the bundled software, the programs of chapter 4, the tools) is set as a
list, line by line as written in `src/chapters.ts`, so that long Latin names do not leave ragged
lines; the sources stand in the machine's own type at the foot.
Each language has its own list of pages; E and J go to the same place in the other one. The font and its licence ("free software ... unlimited permission ... to use, copy, and
distribute") are in `font/k8x12/` (see its SOURCE.md); the build reads the BDF as data, pinned
by its sha256, and puts only the glyphs the text uses on the disk. On the Pasopia the
title's lines and the foot of a Japanese page are in the machine's own katakana.

## For another program on the same loader

`makeDisk({ boot, fields, program, load, entry, extra, stage })` in `src/disk.ts`. The boot sector loads
`program` (whole tracks of 4096 bytes, anywhere below CFC0h) and jumps to `entry` with the ROM
switched out, interrupts off, the motor off and BC = the ROM bytes at 0327h and 0328h (the
model). With `stage` it loads and enters that first stage instead (one track, on track 1), and
the stage loads the program from track 2 on: `asm/loader.z80` is the demo's, and the contract
of the loader it calls is at the head of `asm/progload.inc`. Later the program can read more tracks itself: motor on (port E6h = 40h), wait about a
second by a timer, then `call BOOT_READ` with HL = destination, E = first track, B = tracks;
carry = error. Track t is cylinder 1 + t/2, side t mod 2; D000h-D0FFh must be left alone.
