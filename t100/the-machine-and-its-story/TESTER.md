# The Machine and Its Story: a tester's sheet for a real T100 or Pasopia

New software of 2026 for the Toshiba T100 and the Pasopia PA7010: one self-starting 5.25-inch
disk in Z80 machine code. **It has never run on a real machine.** Every time below was measured
on the project's emulator at the machine's own speed; where a real machine differs, that is the
finding. The full list of what the program relies on, with its sources, is `REAL-HARDWARE.md`.

## What you need

- A T100 or a Pasopia PA7010 with 64 KB, the floppy unit PA7200U, a colour or a monochrome
  monitor. No options, no ROM pack.
- One double-density 5.25-inch disk (48 tpi, not HD), and a Greaseweazle with a 5.25-inch drive.
- The file `the-machine-and-its-story-1.5.0.imd` of the pack `t100.disk.opening-demo` (an
  ImageDisk file; 35 cylinders, 2 sides, 16 records of 256 bytes, cylinder 0 side 0 in single
  density with 16 records of 128 bytes).

## Writing the disk

```
gw write --drive=A --tracks="c=0-34:h=0-1" the-machine-and-its-story-1.5.0.imd           (a 40-track drive)
gw write --drive=A --tracks="c=0-34:h=0-1:step=2" the-machine-and-its-story-1.5.0.imd    (an 80-track drive)
```

- **35 cylinders, 0 to 34**: the Technical Reference (Toshiba Australia, 1985), p.54, says of
  the PA7200U: "double-sided, double density with 35 tracks on each side. Each track consists of
  16 sectors of 256 bytes. The formatted capacity of a disk is 286,720 bytes." The program
  itself lies on cylinders 1 to 6.
- **The second line is for a PC-side 80-track (96 tpi) drive**: it writes this 40-track-pitch
  disk by stepping twice for each cylinder. The disk still has 35 cylinders. Such a disk reads
  best when it was blank (bulk-erased or never formatted at 40 tracks).
- `--drive=A` is a drive behind the cable's twist; a straight cable is `B`.
- Not confirmed, because the tool's documentation does not say it: that `gw write` takes this
  file as given (single density on cylinder 0 side 0 beside double density elsewhere). If it
  refuses cylinder 0: the machine never reads cylinder 0 when it starts this disk; write
  `c=1-34` and say so in the report.

## What you should see (times from power-on, on the emulator)

| When | What |
| --- | --- |
| 0 to 7.7 s | the machine's own start: a blank screen, the drive runs |
| 8.1 s | **the loading screen**: THE MACHINE AND ITS STORY (yellow), LOADING, a line of 24 dots, in large type |
| to 10.5 s | the line fills from the left, three cells for each of eight tracks |
| 13.1 s | **the language page** in drawn letters: E English, J Japanese; the tune plays |
| 30.3 s | with no key (the language page stands 20 s): **the title** begins by itself. T100 or PASOPIA (the machine's own name) appears dot by dot in time with the tune |
| from 42.5 s | chapter 1, the sunrise, chapter 2, the bars ... one page after the other; the whole round takes 5 min 6 s and begins again |

Keys at any time: SPACE, RETURN or the right arrow: next page; the left arrow: back; S: sound
off and on; E, J: English, Japanese; R on the scroll page: the other way of scrolling. After
the first page key the disk no longer turns pages by itself.

## The pages, and what to look at

| Page | Expected | Look at |
| --- | --- | --- |
| Chapters 1 to 6, closing (English) | text typed at 200 characters a second, a large yellow digit, sources at the foot | readable on the monochrome monitor? |
| The same in Japanese (J) | drawn characters of 24 x 12 dots, two screens a chapter. **The Japanese is machine-written and unreviewed** | which characters cannot be read? |
| Sunrise (after chapter 1) | about 1.1 s of black after the key, then a picture in 160 x 200 dots and eight colours, whole: banded sky, black mountain with snow, white sun, a boat that sails left | **does a picture appear at all?** This mode is known from one book only. Does anything of the page before show in the black second? |
| Bars (after chapter 2) | upper half blue with a black Z80A; three bars of colour glide through one another 60 times a second | steady or flickering? a ragged left end? does the border take the colours? does the tune stumble? |
| Scroll (after chapter 3) | a list moves up a row every 0.4 s without being rewritten; R redraws it instead | does it move cleanly? is it in the middle of the screen? |
| The machine (after chapter 4) | the T100 drawn in eight colours, typing on its own small screen | as the sunrise |
| Large letters (after chapter 5) | PASOPIA, T100, PASOPIA 5, 7, 16 pass in seven coloured rows below the text, 30 cells a second | holes or leftovers in the letters, even for a moment? |
| Plotted curve (after chapter 6) | a woven figure grows dot by dot in seven colours; the speaker plays the note of the pen's height | does the sound follow the pen? |

Sound: one square-wave voice. The title's tune repeats every 7.68 s and ends on C7 (2080 Hz);
the chapters' tune takes 30.7 s, its lowest note is A2 (109.9 Hz). Nobody has listened to
either: say what it sounds like.

## If it does not start

| Seen | Meaning |
| --- | --- |
| the machine's BASIC appears | the first record of cylinder 1, side 0 was not read or does not begin with F3h: the disk was not written as expected |
| DISK ERROR at the top left of a blank screen | the boot sector could not read the first stage (cylinder 1, side 1) in five tries |
| DISK ERROR in LOADING's place, and CYLINDER nn SIDE n under the line | that track was not read in three rounds of five tries, half a second apart. The line shows how many tracks came in before it |
| the loading screen's three lines are not centred under each other | the 36-column screen has another row length on this machine than on the emulator; the disk loads all the same |

Try a second written copy before concluding anything from a DISK ERROR.

## Please report

1. The machine (T100 or Pasopia, any ROM version shown), the monitor, the drive that wrote the
   disk and the `gw` line used.
2. The times: power-on to the loading screen, to the language page, to the title.
3. For each row of the table of pages: as expected, or what was seen instead. A photograph of
   the sunrise, the bars and one Japanese page on each monitor.
4. Lost or doubled key presses; anything that differs between the two machines.

## The three things most likely to differ on a real machine

1. **The 160 x 200 eight-colour mode** (sunrise, machine, plotted curve): from one book, never
   seen by us.
2. **The bars**: they depend on the vertical sync flag's meaning and on where in the scan line
   the colour lands.
3. **The disk itself**: whether the Greaseweazle writes the mixed-density file as given, and
   whether a real drive reads sixteen records in one turn of the disk as the emulator does (if
   not, loading only takes longer).
