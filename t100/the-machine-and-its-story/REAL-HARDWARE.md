# What this software relies on, and the checklist for a real machine

Hard requirement: the disk must run on a real Toshiba T100 and a real Pasopia PA7010 (64 KB, one
PA7200U drive, colour or monochrome monitor, no options). **Verified on a real machine by us:
nothing yet.** Everything below is either documented, or observed on the real ROMs running on the
project's emulator, or assumed; the table says which.

Sources: TR = Toshiba T100 Technical Reference (Toshiba Australia, 1985); DS = the chip's data
sheet (Z80 CTC, Z80 PIO, 8255, HD46505S, uPD765); OBS = observed black-box on the ROM
(observed and pinned in the emulator's test harness); the ROM was run, never disassembled.

| # | Behaviour relied on | Source | Status |
| --- | --- | --- | --- |
| 1 | With a disk in FD1 the IPL reads cylinder 1, side 0, record 1 (256 bytes, MFM) to D000h and jumps to D000h | OBS, both ROMs (they differ in 41 bytes, none in this path) | observed on the emulator; real machines boot CP/M and T-DISK BASIC the same way |
| 2 | It enters the sector only if its first byte is F3h; no checksum, cylinder 0 not read | OBS | observed |
| 3 | At the entry: interrupts off, IM 2, ROM mapped, motor on, controller specified (03 3F 03), SP DFFEh | OBS | observed; the boot sector sets its own stack and relies only on "interrupts off" and "motor on" |
| 4 | About 7.7 s pass from power-on to the boot sector's entry | OBS | emulator figure; **to be timed on a real machine** |
| 5 | Floppy ports E0h/E2h (terminal count off/on), E4h status, E5h data, E6h bit 6 motor | TR p.17 | documented; used as the ROM was seen to use them |
| 6 | uPD765 in non-DMA mode: READ DATA of one record (N = 1, EOT = 16, GPL = 0Eh, DTL = FFh) ended by terminal count after its 256th byte; SEEK ended by SENSE INTERRUPT STATUS polling | DS; OBS: the IPL reads so, and so do Toshiba's CP/M (104 reads up to A>) and T-DISK BASIC (191 reads) loaders: never more than one record a command | the way every real T100 reads; the program's loader sends the same command bytes |
| 6a | Sixteen such commands in a row read a track in one turn of the disk (the next command is sent within the gap before the next record) | measured on the emulator: one track in 0.39 s including the seek | emulator figure; on a real drive a missed record costs one more turn (0.2 s), nothing else: **time the load** |
| 7 | The polled read keeps up: 64 T-states a byte against 128 available (250 kbit/s) | DS, own count | calculated; holds with and without WAIT states |
| 8 | OUT 3Ch with bit 1 switches the ROM out (64 KB RAM); writes always reach RAM | TR pp.10-13, 17 | documented; the T100's own CP/M does it |
| 9 | ROM bytes 0327h and 0328h tell the models apart: 00 00 (T100), CA 12 (Pasopia T-BASIC 1.1) | the two ROM dumps compared | holds for the two dumps at hand; **another ROM version would be named "of the PA7010 family" or, with two zero bytes there, T100** |
| 9a | When a track cannot be read in five tries: "DISK ERROR" at the top left, motor off, stop. The message is written into the 36-column text screen the IPL leaves (video memory cells 1 to 10) | OBS for the screen's state at the entry (CRTC start address 0, 36 x 24); TR pp.39-43 for the access | tested on the emulator with a missing record and with a data CRC error on record 6 of the program's track (five tries, then DISK ERROR) |
| 10 | Video 8255s: control words 82h (ports 08h-0Bh) and 89h (00h-03h) | TR p.35 (directions); OBS (the ROM writes these) | documented and observed |
| 11 | 80 x 25 text: HD46505S R0-R11 = 113, 81, 93, 38h, 31, 6, 25, 28, 50h, 7, -, 7 | TR p.38; OBS (WIDTH 80 writes them) | documented and observed |
| 12 | R8 = F0h blanks the picture, R10 = 20h hides the cursor | DS (HD46505S skew and cursor bits); OBS for F0h (the ROM uses it while it sets the registers) | data-sheet behaviour; **look on a real monitor** |
| 13 | A text row is 81 video memory cells: a colour byte (F8h + G R B), then 80 characters; the ninth bit reverses a character | TR pp.27-39 | documented |
| 14 | Video memory access: set address, data and the write signal, read port 09h to force "busy", wait until bit 6 is 0, then until it is 1; one access per horizontal retrace | TR pp.39-43 (flowchart and sample routine) | documented; the program's routine keeps the read signal high while the parameters change, so an access that falls in between writes nothing (the program's own precaution) |
| 15 | The clock is 3.9936 MHz | TR pp.6-8 | documented |
| 16 | CTC channel 2 as a timer (prescaler 256, constant 156) interrupts 100 times a second; vector = base + 2 x channel; RETI ends the service | DS; TR p.16 | data-sheet behaviour; in the ROM's use channel 2 is a timer too |
| 17 | The speaker sounds at 3 993 600 / prescaler / constant / 2 Hz from CTC channel 1 while PIO A7 is 1 | TR pp.16, 25, 26 (table: 239 at prescaler 16 is "523 Hz") | documented; **pitch never compared with a real machine** |
| 18 | PIO port A all outputs (CFh, 00h, 07h), port B all inputs without interrupt (CFh, FFh, 07h) | DS; OBS (the ROM's own words for port A) | data-sheet behaviour |
| 19 | Nothing depends on instruction timing: note lengths and motion count CTC ticks | by construction; the emulator's test runs with and without the emulator's WAIT per M1 and gets the same picture and tune | tested on the emulator |
| 20 | Readable on a monochrome monitor: colour only decorates | by construction | **look**; the picture page's bands become shades of one colour: its black mountain and white sun must still read |
| 21 | **"Mode 1.5"**: port 08h with both graphics bits (E0h) shows 160 x 200 dots, one video memory byte a raster holding two dots of any of eight colours (bits 6-4 and 2-0, ninth bit set); raster r of text row t is at r x 2048 + t x 81 | ASCII, *Pasopia no naibu kouzou* (1983), section 3-5-1; TR pp.27-37 for the two modes it combines | from the book only; **never seen on a real machine by us: the first thing to look at**. No BASIC statement selects it. If it does not show, the fallback is 160 x 100 (SCREEN 1) |
| 22 | Keyboard: a scan line is driven by its block bit (PIO A4-A6) and line bit (A0-A3); a key down pulls its return line on port B low. The demo selects one line a tick and reads it at the next (10 ms to settle). Lines used: 18h (right arrow, bit 0), 21h (left arrow bit 5, SPACE bit 7), 14h (RETURN bit 7), 44h (S bit 1) | TR pp.16, 18-22; ASCII book fig. 1-2-8 for the key positions | documented; the positions are those the emulator's keyboard uses with the real ROM |
| 23 | The speaker bit and the scan lines share PIO port A: the tick writes both together | TR p.16 | documented |
| 24 | The video writer makes one access a scan line: 15,300 bytes a second measured on the emulator, with and without WAIT (the picture's 16,000 bytes in 1.05 s) | measured in the emulator's tests | emulator figure. Since 1.5.0 a picture is written with the picture off (16,200 writes, every cell the mode shows, each raster's column 0 too) and switched on whole: **time the black pause before the picture on a real machine: about 1.1 s expected** (before 1.5.0: written with the picture on, the rasters not yet written showed an older page for a second) |

| 25 | The 640 x 200 mode (port 08h = A0h): a byte with the ninth bit set is eight dots, raster r of text row t at r x 2048 + t x 81; a byte F8h+colour without the ninth bit sets the colour of what follows on the raster; a character code without the ninth bit shows that raster of the machine's own character | TR pp.27-39; this is BASIC's SCREEN 2 | documented; Japanese text is drawn so (glyphs of 24 x 12 dots), with a foot line in the machine's own type |
| 26 | The Pasopia's character generator has JIS X 0201 katakana at A1h-DFh; the T100's has Greek letters and signs there | the Pasopia CG-ROM dump; T100 Programmer's Reference, Appendix C | katakana lines are shown only when the ROM's signature says Pasopia; **on a T100 with Japanese chosen, check that no Greek letters appear** |

| 27 | **Scrolling by the CRT controller**: HD46505S registers 12 and 13 (start address) set to step x 81 move the text picture up by whole rows without a write to the video memory; register 6 = 13 shows 13 of the 25 rows; register 7 = 22 (instead of 28) puts them in the middle of the screen. The picture never reaches beyond cell 2024, so it does not depend on how the machine treats addresses outside block 0 | DS (HD46505S); TR p.38 for the registers; the emulator's reading of the Technical Reference's sample (the start address masked to 2 KB) | data-sheet behaviour, **never seen on a real T100**: the scroll page has the key R, which switches to the same list redrawn row by row under a fixed red row. If the list jumps, tears or stands still before R and moves after it, report that |
| 28 | Port 09h bit 5 is 1 during the vertical sync: the start address is written then, or after three ticks if the flag does not come | TR p.14 (the bit); polarity as the emulator has it | assumed; if it is wrong the scroll still works, a step may then show as a torn frame |
| 29 | The machine picture's movement is a list of writes of at most 1,764 bytes (the small screen's clearing, 0.12 s), each a number of ticks after the one before | by construction; `src/machine-picture.ts` | tested on the emulator |

| 30 | **The loading screen is written into the screen the IPL leaves**: 36 columns by 24 rows of text, a row being 37 video memory cells (a colour byte, then 36 characters) from cell 0, blank, the CRT controller's start address 0. A character with the ninth bit set is reversed: a reversed blank is the progress line's block. The cursor is switched off by register 10 | OBS on both ROMs: before it reads the disk the ROM writes exactly the cells 0 to 887 (24 x 37) and leaves register 1 at 37, register 6 at 24, port 08h at 00h; TR pp.27-39 for the row's structure and the ninth bit | observed on the emulator, not documented as a layout; **if the title, LOADING and the line do not stand centred under each other on a real machine, a row is not 37 cells there: report what is seen** (the disk loads all the same) |
| 31 | The program does not clear the video memory when it starts: every page writes all it shows with the picture off | by construction; the golden frames of every page are the same with and without the clear that was there until 15 Nov 2026 | tested on the emulator; **stray dots or characters on the first pages of a real machine would mean cells are shown that a page does not write** |

| 32 | **Bars of colour**: the background colour (port 08h bits 2-0) is set anew in the horizontal retrace of 105 scan lines of every frame. The retrace is found as the video writer finds it (port 09h bit 6 falls; the read signal is on, so the access each reading asks for writes nothing); the frame by port 09h bit 5 (vertical sync): its beginning with interrupts on, its end with them off. Interrupts stay off for 9.1 ms of each frame (measured); the tick is served late, never lost. Nothing is counted in instructions | TR p.35 (the port's bits), pp.39-43 (the busy flag), p.14 (bit 5); DS (Z80 CTC: an interrupt request waits until it is accepted) | on the emulator: 59.9 tables a second, the same with and without WAIT, no tick lost. **Never seen on a real machine.** What may differ there: (a) the colour is written 26 to 56 T-states after the retrace begins and the picture's first cell begins 47 T-states after it, so a bar's edge may be ragged over the two or three leftmost cells, or in the left border; (b) if bit 5 is not the vertical sync or never changes, the bars stand elsewhere or roll (the program then goes on after three ticks); (c) whether the border takes the background colour is not known. The emulator's picture was corrected for this page: a line is drawn in the colour that stood at the end of its displayed part (t100/src/video/video.ts; before, a colour set in the blanking coloured the line just drawn) |
| 33 | **Large letters that pass**: text cells only (reversed blanks, row colours), 94 writes a step on average, 140 at most, 30.0 steps a second; the longest burst 144 scan lines against 150 from the sync to the letters' first line (measured). Since 1.5.0 a step's changes are listed first and written in one burst from the start of the vertical sync (port 09h bit 5, the same flag as row 28), top row first, one write a scan line, every second frame; the letters stand in text rows 14 to 20, so the burst is over before the beam is back at them (before 1.5.0: written whenever the tick allowed, 6 of 10 pictures caught a step half made) | as rows 13, 14, 28 | tested on the emulator: every frame the beam draws shows one whole step, both machines, with and without WAIT; **on a real machine: letters with a missing or extra edge cell mean the flag or the burst's speed differ** (without the flag the page goes on after three ticks, possibly torn) |
| 34 | **The plotted curve**: the 160 x 200 mode of row 21, one byte written a dot (1,600 dots a second); the speaker's channel (CTC 1, prescaler 16) is written by the page itself, with interrupts off, when the pen's height reaches another note | as rows 17, 21 | tested on the emulator; depends on "mode 1.5" as the two pictures do |
| 35 | **The disk runs by itself**: until the first key that turns a page or chooses a language, the tick turns to the next page when a page has stood for its time (the language page 20 s since 1.5.0, then English) | by construction | tested on the emulator on both machines; S does not end it |
| 36 | **The first stage tries a track three times five**: after the boot sector's five tries (each with its seek) it waits 8192 scan lines (0.52 s) and takes the same track again, three rounds in all; then DISK ERROR and "CYLINDER nn SIDE n" | by construction; the wait is counted in horizontal retraces | tested on the emulator with a missing record (15 seeks to that track, the line names it) |

Not used: undocumented Z80 instructions (the proof tests cover the documented set only), ROM
routines, the LCD.

## Writing the disk

`npm run build -w @retro-software/t100-the-machine-and-its-story` writes two disks to `dist/`, `t100-hello` (milestone
A1, described below and in the first checklist) and `t100-demo` (milestone A2, the second
checklist), each in two forms:

- `t100-hello.img`, the sector image for emulators. **The disk has 35 formatted cylinders**
  (cylinders 0 to 34, 2 sides, 16 records a track), as the Technical Reference says of the
  PA7200U on p.54 ("double-sided, double density with 35 tracks on each side. Each track
  consists of 16 sectors of 256 bytes. The formatted capacity of a disk is 286,720 bytes"; the
  page was read again on 15 Nov 2026; the emulator's source cites the Maintenance Manual's
  Table 1.3.2 for the same figure) and as the archived T100 disks have: their 327,680-byte
  images hold cylinders 35 to 39 as zeros. The demo itself lies on cylinders 1 to 6. The image file
  is 327,680 bytes, the size emulators expect for the drive's 40 cylinders: 4096 bytes a track,
  the last five cylinders zero (not formatted); cylinder 0 side 0 is single density, 16 records
  of 128 bytes in the first 2048 bytes of its slot.
- **`t100-hello.imd`, the image a Greaseweazle writes directly**: an ImageDisk file, which names
  each track's recording mode and so carries the single-density cylinder 0 side 0 (FM, 16 x 128)
  beside the double-density rest (MFM, 16 x 256), 35 cylinders, 2 sides.

From Greaseweazle's documentation (its wiki, read on 14 Nov 2026; its source was not read):

- "Supported Image Types" lists IMD ("IBM sectors") among the types that are read and written
  with verification, and says that EDSK, IMD and TD0 are self-describing and need no `--format`.
  A raw `.img` would need a `--format`, and no ready-made one for this mixed-density layout was
  looked for; D88 is listed as import only. Hence IMD.
- "Drive Select": `--drive A` (the default) is a drive on a cable with the twist, `B` one on a
  straight cable, `0` to `2` Shugart drives.
- "Specifying Tracks": `--tracks` takes `c=<set>`, `h=<set>` and `step=<n>` ("number of
  physical head steps between cylinders"); its example for a 40-cylinder disk in an 80-cylinder
  drive is `c=0-39:h=0:step=2`.

The invocation, for a 5.25-inch drive on a PC cable:

```
gw write --drive=A --tracks="c=0-34:h=0-1" t100-hello.imd            (a 40-track drive)
gw write --drive=A --tracks="c=0-34:h=0-1:step=2" t100-hello.imd     (an 80-track drive)
```

The second line is for a **PC-side 80-track (96 tpi) drive that writes this 40-track-pitch disk
by stepping twice for each cylinder**; the disk still has 35 cylinders at 48 tpi, and the T100's
own drive reads it as such. The raw image, the D88, the ImageDisk file and both lines agree: 35
cylinders, numbered 0 to 34 (the tests read all three forms back).

**To be confirmed**, because the pages read do not say it: (1) the general form `gw write
[options] file` itself (the wiki's "Getting Started" page only links to tutorials; the form is
from memory, check `gw write --help`); (2) whether `--tracks` is needed at all with an IMD file
or the file's own 35 cylinders are taken; (3) that the IMD writer accepts FM at 250 kbit/s (mode
2) on cylinder 0 side 0 next to MFM (mode 5) elsewhere: the documentation says "IBM sectors"
and no more; (4) a disk written at 80-track width on a blank (never 40-track-formatted) disk
reads in a 40-track drive; on a used disk it may not. Use a double-density (48 tpi, not HD) disk.

## One-page checklist (T100 and Pasopia, each)

1. **Boot.** Disk in FD1, power on. Time from power-on to the picture (emulator: 8.1 s; the last
   0.4 s is the program's loader reading one track of 16 records). Does the drive motor stop when the
   picture appears? If "DISK ERROR" appears at the top left instead: note it, and try a second
   written copy.
2. **Picture.** HELLO in large block letters in three bands (cyan, white, yellow), four centred
   text lines, a dotted track with a small block. Does the second line name the right machine?
   On a monochrome monitor: is everything readable? Any flicker, snow or wrong characters while
   the block moves? Is the cursor absent?
3. **Motion.** The block crosses the track (58 cells) in 2.32 s and returns: 10 crossings in
   23.2 s by a stopwatch.
4. **Tune.** It starts with the picture and repeats every 7.68 s (10 passes in 76.8 s). Pitch
   against a tuner: the last long note of each pass is C7, expected 2080 Hz; the first note of
   each bar is low: C4 260 Hz, F3 173 Hz, G3 195 Hz. Does it keep playing evenly while the block
   moves?
5. **Report back:** the three times, the measured pitches, a photograph of the screen on each
   monitor, and anything that differs between the two machines.

## Checklist for the demo disk (`t100-demo.imd`; T100 and Pasopia, each)

1. **Boot.** The figures below were measured on the emulator at original speed on 14 Nov 2026
   with the emulator's measuring tool (both machines gave the same boot times). Time from
   power-on to the loading screen (THE MACHINE AND ITS STORY in yellow, LOADING, a line of 24
   dots, all in the large type of the 36-column screen): emulator 8.1 s, of which the ROM's IPL
   takes about 7.7 s and the boot sector's one track the rest. The line fills from the left,
   three cells for each of the program's eight tracks, one every 0.2 to 0.4 s; the screen goes
   dark and the tune begins when the eighth is read: emulator 10.5 s. Does the line advance
   evenly, and is every part of the loading screen in its place (title, LOADING and line centred
   under each other)? Time from power-on to the complete language page: emulator 13.1 s (2.6 s
   after the program's entry). Without a key the disk goes on by itself after 20 s (in English),
   page by page, and round again; E, J or a page key takes over. A real drive may need longer to come up to speed: report the three times. (Until
   15 Nov 2026 the disk had no loading screen: the screen stayed blank until 10.5 s and the
   language page was complete at 13.8 s.) If "DISK ERROR" appears, say where: at the top left
   (the first track) or in LOADING's place, and how far the line had come.
2. **Title.** The machine's own name (T100 or PASOPIA) appears dot by dot, row by row, in step
   with the tune: four dots to each short note. From the key E (or J) on the language page: the
   first dot after 0.19 s, the name complete after 2.0 s (T100) or 3.4 s (PASOPIA), the title
   with its four typed lines complete after 3.0 s (T100) or 4.4 s (PASOPIA). With the key
   pressed at once that is 16.1 s (T100) or 17.6 s (PASOPIA) from power-on; with no key the
   title begins 30.3 s after power-on. A block then runs on
   a dotted track. Any flicker or snow?
3. **Keys.** SPACE, RETURN and the right arrow go to the next page, the left arrow back, at any
   moment, also while a page is being drawn. Is any key press lost or taken twice? S switches
   the sound off and on; the tune must come back at the place it would have reached.
4. **Chapter page.** A large yellow 1, the text typed at 200 characters a second: complete 4.4 s
   after the key (chapters 2 to 6: 4.5, 4.5, 4.6, 4.8, 4.7 s; the closing page 4.1 s). Readable on the
   monochrome monitor?
5. **Picture page: the important one.** Does a picture appear at all (if not: "mode 1.5" does not
   exist on this machine: report exactly what is seen)? Expected: a blue, magenta, red and yellow
   sky in bands, a black mountain with a white cap, a white sun, yellow dashes on a blue sea, a
   small white boat that crosses to the left in 7.5 s, one dash at a time blinking. The screen is
   black for about 1.1 s after the key, then the picture appears whole; nothing of the page before
   may show in that second. Count the colours: eight with black. Photograph it on both monitors.
6. **Tune.** As on the hello disk: 7.68 s a pass; C7 at the end of each pass 2080 Hz; it must not
   stumble when pages are drawn.
7. **Language and Japanese.** The disk opens with a language page in drawn letters (E English,
   J Japanese), complete 2.6 s after the program's entry (13.1 s after power-on). J on any page switches to Japanese, E
   back. With J: on the Pasopia the title's lines are in the machine's own katakana; the chapter
   page is redrawn in Japanese glyphs, one a tick (2.8 s for chapter 1's first screen). **Can the Japanese be read
   on the colour monitor and on the monochrome one?** Name the characters that cannot.
8. **Second tune.** The chapter and picture pages play another tune, 30.7 s a pass (16 bars); its
   lowest note is A2, expected 109.9 Hz.
8a. **The chapters.** Six chapters in each language, a large digit beside the English ones, the
   sources in small type at the foot. Japanese: two screens a chapter; the first screens of
   chapters 1 to 6 are complete 2.8, 2.8, 3.3, 3.0, 3.2 and 2.8 s after the key, the closing
   page's 3.2 s (the second screens 2.8 to 3.6 s). The pictures: the sunrise and the machine 1.35 s,
   the scroll 0.3 s.
8b. **The scroll page (after chapter 3): the second important one.** A list in 13 text rows in
   the middle of the screen; after 1.5 s it moves up one row every 0.4 s, twelve times, waits and
   comes back. Does it move at all, cleanly, by whole rows, and is the picture in the middle of
   the screen (if it sits high or low or rolls: register 7)? Then press R: a red first row
   stands still and the list is rewritten under it, visibly from top to bottom. R again goes
   back. Say which of the two ways works.
8c. **The machine picture (after chapter 4).** A white monitor, floppy unit and keyboard before a
   blue wall on a cyan desk; green dots are typed on its screen behind a cursor, a character every
   0.06 s; the drive's light goes red, seven colour bars appear one every 0.36 s; after 2.5 s the
   small screen clears and it begins again (11.8 s a pass).
8d. **Bars of colour (after chapter 2): the third important one.** The upper half of the screen
   blue with a large black Z80A, and three bars of twelve scan lines (red-yellow-white,
   green-cyan-white, magenta-yellow-white) that glide up and down through one another, 60 steps a
   second; text below on black. Do they stand still sideways, or do their edges flicker? Is
   their left end ragged, and over how many cells? Does the border take the colours? Does the
   tune stumble? If the bars roll through the picture, the vertical sync flag is not where it
   was assumed.
8e. **Large letters (after chapter 5).** PASOPIA, T100, PASOPIA 5, 7 and 16 pass from right to
   left in seven coloured rows below the text, 30 cells a second, without holes or leftovers: a
   letter with an edge cell missing or one too many, even for a moment, is the finding.
8f. **The plotted curve (after chapter 6).** A black screen; a woven figure grows dot by dot,
   blue first, then red, magenta, green, cyan, yellow, white (1.28 s each), then the next figure
   (four in all). The speaker plays a note for the pen's height (thirteen notes, C7 at the top to
   B4 at the bottom): does it follow the pen?
9. **Report back:** the times of 1, 2, 5 and 7, the photographs, lost keys, and any difference
   between the two machines.
