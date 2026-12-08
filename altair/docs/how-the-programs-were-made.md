# How the Altair programs of 2026 were made

Build notes for the Altair 8800 programs in this repository: the rules inside each program, the limits of the
machine and the Teletype that shaped them, and what was measured. Every program is 8080 assembly, assembled by
ASM80 1.11.14 (Martin Maly, MIT) through a small TypeScript build that also sets each tape's check byte. Nothing of
anyone else's code was read or used; the hardware's behaviour comes from its manuals.

## The Teletype's limits the programs keep

From the Teletype manuals (TOV = Section 574-100-101TC, *33 Teleprinter Sets: General Description*; TTH = Section
574-121-100TC, *Theory of Operation*):

- upper case only, the 64 glyphs 20H-5FH (TOV PDF p. 21, 3.16; TTH PDF p. 3, Figure 3);
- 72 columns (TOV 3.16), ten characters a second (TOV PDF p. 8, 1.03);
- a carriage return takes two character times ("a two character buffer is required ... otherwise, printing during
  carriage return will occur", TOV PDF p. 21, 3.19): a new line is CR LF NUL, a return to strike the same line
  again is CR NUL NUL;
- a non-parity keyboard's eighth bit is always marking (TTH PDF p. 1, 1.04): keys are read ANDed with 7FH.

The tests check every byte the programs send against these rules.

## The tape and its bootstrap

The bootstrap (`../altair-programs/asm/boot.a80`, 39 bytes at 0000H) reads the 88-SIO's Rev 1 status (bit 0 of port 00H is 0 when a
byte has come in, 88-SIO manual p. 5), skips the blank leader, takes the number of 16-byte blocks, stores the
blocks from 0100H and jumps to 0100H. It has no room for a check; each program checks the 8-bit sum of its own
image, which the build makes zero with the image's last byte. Every tape is 40 blank rows, the block count, the
blocks and 40 blank rows.

In the emulator the bootstrap is keyed in through the panel's own switch operations, the tape is read through the
88-SIO at 110 baud, and everything the Teletype receives is held to a committed golden output.

## Altair Sings Christmas Carols

- **Source:** `../altair-programs/asm/play.a80` with `tty.inc` (the Teletype on the 88-SIO) and `play.inc`, the note events.
  `play.inc` is written by `../altair-programs/play-inc.ts` from the score of Poly-88 Sings Christmas Carols (carol 6, `for-unto-us`),
  compiled by the same `score.ts` to the same note events.
- **Hardware:** the MITS 88-PIO manual (the status, interrupt and data channels, pp. 2-4); MITS's note on loading
  BASIC with the 88-PIO (the standard address 004 octal); PAiA's article on the 8780 (D0-D5 the semitone, D6 the
  trigger flag).
- **Timing:** a tick is 1,385 turns of a 24-state loop plus the tick's own work, about 33,300 states (the 8080 data
  sheet's instruction states), a sixtieth of a second at 2 MHz.
- **Measured:** the tape through the bootstrap, then the carol to its end in 251 seconds, its first note at the
  card's pitch. Since version 1.0.4 the program waits for RETURN after the load, so the carol starts when the
  listener is ready.

## The Altair's Christmas Card

- **The tree:** `../altair-programs/picture/tree.py` draws it on the print's grid of 36 x 16 cells: three tiers, a lighter garland
  across each, baubles, a star, the trunk, snow. It is lit from the right on purpose: the darker side is on the
  left, so the second and third strikes of a line end sooner and the card prints faster (each pass prints only up
  to its last strike). The snow is light enough to be a single strike.
- **The big letters:** `../altair-programs/asm/bigtext.inc` prints a text seven lines high from the project's 5 x 7 font
  (`../altair-programs/picture/font.py`), each dot as the letter's own character; spaces are sent only before a dot, so a line ends at
  its last dot.
- **Measured** (the emulator, 110 baud): tape and card 391 seconds of machine time, the tape 130 of them. The last
  bytes are BEL NUL NUL three times.

## Teletype Compositions

- **The rules:** the number n (the sense switches A15-A8) seeds a Galois shift register (taps B400H, the seed
  n x 101H XOR 5A3CH, stirred 16 steps). From it come the ground's character, three figure characters, the
  ground's kind, the number of figures (3-6) and each figure's kind, character, centre and size (3-14). A cell is
  computed when its line is printed, with no frame buffer: the ground first, then each figure that covers it, up to
  three strikes. Squares for the discs and rings come from a table the program makes at start (64 entries, by
  adding the odd numbers).
- **Measured** (the emulator, 110 baud): composition 37 (switches 00100101) 209 seconds of machine time;
  composition 195 (11000011) 62 seconds. Two seeds give different compositions; RETURN again on 11000011 gives
  composition 196; a fresh machine on 37 gives the same bytes.

## The Altair at Ten Characters a Second

- **The picture:** `../altair-programs/picture/panel.py` draws the panel on the print's own grid of 60 x 15 cells (each 0.1 x 1/6
  inch, so 2.40 : 1 like the 8800's front with its frame). Each lamp and switch sits in the cell nearest its
  measured place. The paper stands for the panel's face: a dark face would be all overstrikes and slow, so the
  print reads as a drawing. The lamps show a running moment: MEMR, M1 and WO lit, address 000400, data 041.
- `../altair-programs/picture/picture.py` converts it without dithering (the drawing is already on the cell grid): 318 bytes of
  picture data, 16 inks of up to three strikes. The program is 800 bytes, the tape 881.
- **The format:** 16 inks of 3 bytes (strike 1, 2, 3; a space is no strike), then each line as a byte n and n bytes
  `ink << 4 | run - 1`; n = 0 ends. `../altair-programs/asm/overstrike.inc` decodes a line into a buffer and prints up to three
  passes.
- **Measured** (the emulator, 110 baud): tape and print 257 seconds of machine time, the tape 88 of them.

## The Paper-Tape Banner

- **The tape rule:** `../altair-programs/picture/font.py` holds the 64 glyphs of the 33's printing set (20H-5FH) as 5 x 7 dots and
  fails the build if any column, as a punched byte (row r in bit r), is 05H (WRU, the answer-back), 07H (BEL), 0AH
  (LF), 0DH (CR) or 11H-14H (DC1-DC4, the automatic reader's and punch's controls; TOV PDF p. 21, 3.12, p. 19,
  3.11). Twelve glyphs were redrawn for it (", #, $, %, *, 4, 7, <, >, =, K, X).
- **The paper banner:** six letters to a row, each dot two columns wide (1/5 inch), each letter made of its own
  character: up to two rows of seven lines.
- **Measured** (the emulator, 110 baud): the tape 114 seconds. `HELLO ALTAIR`, typed with a slip taken back by RUB
  OUT and every key with the eighth bit marking: 164 punched bytes equal to the golden output, 38 of them printing
  (inside the 72 columns); from RETURN to the next question 127 seconds, including the pauses for the punch's
  buttons.

## Altair Speaks

- **Sources:** `../altair-speaks/` (the Altair's side and the loader) and Poly-88 Speaks' engine
  (`../../poly88/poly-88-speaks/asm/`: `normal.inc`, `engine.inc`, `isr.inc`, and the tables its build writes). The
  Altair adds one dictionary word, ALTAIR (`'AE L T EH R`), to its own tables only.
- **The tape:** the program is 16,818 bytes at 0200H to 43B2H and the loader 97 bytes at 0100H. The tape is 17,014
  bytes: 40 blank rows, the bootstrap's block count, the loader's 7 blocks, the program's length (low, high), its
  bytes, a check byte that makes their 8-bit sum zero, and 40 blank rows.
- **Shared code stays shared:** moving `normal.inc` and `isr.inc` out of Poly-88 Speaks' main source left Poly-88
  Speaks' tape byte for byte as before.
- **Measured** in the emulator: the tape loads in 1,700 machine-seconds; the program waits for RETURN and the card
  is silent until then; both voices greet; "MERRY CHRISTMAS 1976" prints as "MERRY CHRISTMAS ONE THOUSAND NINE
  HUNDRED SEVENTY SIX" in the 2026 voice, the SC-01's phoneme names below it.
- **One trap on the way:** ASM80's symbols ignore case, so a label `rst7` was the EQU `RST7` (0038H), and the
  interrupt vector jumped to itself. The handler's label is `intr`.

## Reproducible

The build gives the same bytes from the same sources on any machine with Node.js 22.18 or newer; `../build.sh`
rebuilds every program and compares each tape with the image in `../images/`, byte for byte.

*This document is licensed CC BY 4.0.*
