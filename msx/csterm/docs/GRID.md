# CSTERM's character grid

CSTERM keeps what it shows in a character grid in RAM, beside the picture in VRAM. An outside
checker (a reference renderer fed the same bytes) can read it from the emulated machine's memory
and compare it cell by cell. This page is the grid's contract.

## Where it is

- **Memory:** the CPU's address space, page 3 (C000h-FFFFh), which is always RAM while CSTERM
  runs. On the MSX2, MSX2+ and turbo R this is the memory mapper's segment 0 (the BIOS's
  arrangement), so `address - C000h` is the offset into segment 0. Read it from main RAM, not
  through the slot bus: CSTERM makes inter-slot calls, during which pages 1 and 2 belong to other
  slots (page 3 stays RAM, but a read from outside should not depend on the moment).
- **Address:** the symbol `grid` in the assembler's symbol file (`z80asm … -s csterm.sym`; the
  the project's emulator checks get it from `rom_serial` / `rom_with_replay_sym`). Today it is C000h
  in both the 32 KB ROM and the MegaROM, which share one RAM layout. Resolve it per build all the
  same.
- **Around it:** the grid is the first part of the RAM CSTERM keeps in page 3 (C000h-DDFFh): the
  grid C000h-CEFFh, the variables to D1FFh, the transfers' window D200h-D9FFh, the receive ring
  DA00h-DAFFh (256 bytes; 512 until 6 December 2026), the page-3 code DB00h-DBEFh (the busiest
  loops and the receive interrupt at 38400 and 57600 bit/s, copied there at the start), the
  line's variables DBF0h-DBFFh, the stack's room DC00h-DDFFh. The build note's §3.5 and §3.6
  give the reasons. Page 2 (8000h-BFFFh) is the cartridge's (in the MegaROM bank 1, the texts
  and tables); for a moment during a ZMODEM receive it is page 2 of the RAM slot, the 16 KB
  window (§3.9), and bank 1 again before anything is drawn. At 38400 and 57600 the ring is filled by an interrupt routine, so a reader
  that takes from it (ring_take) does so with interrupts off.
- **Shape:** 80 columns x 24 rows, row-major, **2 bytes a cell, 160 bytes a row**:
  cell (row r, column c) is at `grid + r * 160 + c * 2`, 3840 bytes in all.
- **The status row** (screen row 25) is not in the grid. Lines scrolled off the top leave the
  grid (there is no scrollback yet).

## A cell

| Byte | Holds |
|---|---|
| 0 | the character byte as received |
| 1 | the attribute |

**The character byte.**
- A single-byte character: the byte received. In Shift-JIS mode that is ASCII (20h-7Eh) or
  half-width katakana (A1h-DFh); in the single-byte mode (code page 437) any byte 20h-FFh except
  7Fh.
- A full-width (Shift-JIS) character takes two cells: the **lead byte** in the left cell, the
  **trail byte** in the right cell, whose attribute has bit 7 set. The bytes are the ones
  received, whatever the screen shows for them (the kanji ROM's glyph, CSTERM's own drawing, or
  the geta mark 〓 where no glyph exists: the BUILD-NOTE's section 3.3 lists which).
- A lead byte not followed by a trail byte: the pair shows 〓 and holds 81h ACh (〓's own code);
  the byte that broke the pair is read again as a new character.
- An empty or erased cell: 20h (a space) with the attribute in force when it was erased.
- Control characters are not stored: C0 codes act (CR, LF, BS, HT, BEL, FF) or are ignored.

**The attribute.**

| Bits | Holds |
|---|---|
| 0-3 | the colour the glyph is drawn in, 0-15 |
| 4-6 | the background colour, 0-7 |
| 7 | 1: this cell is the right half of a full-width character |

Colours are the ANSI order: 0 black, 1 red, 2 green, 3 yellow, 4 blue, 5 magenta, 6 cyan,
7 white; 8-15 their bright forms. They are the colours on the screen: SGR 7 (reverse) swaps
foreground and background first, then SGR 1 (bold) brightens the colour the glyph is drawn in, so
the background is always 0-7. Blink is not kept. Underline (SGR 4) is drawn but not kept in the
grid: the attribute has no bit left for it. Hidden text (SGR 8) is kept with the glyph colour set
to the background colour, as it shows (white on blue hidden: attribute 44h).

**The defaults.** Before any SGR, and after SGR 0, the glyph colour is 7 and the background 0,
neither bold nor reverse: attribute **07h**. The grid starts as 1920 spaces with attribute 07h.
SGR 39 sets the glyph colour back to 7, and SGR 49 sets the background back to 0.

**Bright colours.**
- SGR 90-97 set the glyph colour to 8-15.
- SGR 100-107 set the background to 0-7, the normal form of the same colour (the nearest the
  3-bit background can hold, and the screen shows exactly that).
- A bright glyph colour that SGR 7 turns into the background shows as its normal form too
  (glyph colour 11 reversed: background 3).

SGR 38 and 48 change nothing, together with their arguments (`38;5;n` and `38;2;r;g;b`).
Every other code CSTERM does not know (5, 6, 9, …) changes nothing either.

## Under PETSCII

In the PETSCII mode ( CTRL+F1 after code page 437, in both forms) the grid holds
the Commodore screen instead:

- **Shape:** 40 columns x 25 rows, row-major, **2 bytes a cell, 80 bytes a row**: cell (row r,
  column c) is at `grid + r * 80 + c * 2`, 2000 bytes in all. The key line is screen row 26
  (`strow` = 25).
- **Byte 0: the screen code**, as the C64 keeps it in its screen memory: printable PETSCII
  20h-3Fh as they are, 40h-5Fh minus 40h, 60h-7Fh minus 20h, A0h-BFh minus 40h, C0h-FEh minus
  80h, FFh as 5Eh; bit 7 set when reverse was on. Which glyph it shows depends on the character set
  in force for the whole screen (`pet_case`: 0 upper case and graphics, 1 lower and upper case),
  as on the C64.
- **Byte 1: the colour**, 0-15 in the C64's order (0 black, 1 white, 2 red, 3 cyan, 4 purple,
  5 green, 6 blue, 7 yellow, 8 orange, 9 brown, 10 light red, 11 dark grey, 12 grey, 13 light
  green, 14 light blue, 15 light grey) in bits 0-3; bits 4-7 are 0 (the background is black).
- **Empty cells:** 20h in the colour in force; at the start, light blue (14).
- `cur_x` is 0-39, `cur_y` 0-24; there is no deferred wrap: a character in column 40 moves the
  cursor to the next line at once, and past the 25th line the screen scrolls up.
- Switching back to Shift-JIS clears the screen, and the grid is the 80 x 24 one again.

## The cursor and the moment to read

| Symbol | Holds |
|---|---|
| `cur_x` | the cursor's column, 0-79 (1 byte) |
| `cur_y` | the cursor's row, 0-23 (1 byte) |
| `wrapnext` | 1 when a character was written in column 80 and the cursor waits there: the next printable character goes to column 1 of the next row first (deferred wrap) |
| `charset` | 0 Shift-JIS, 1 single-byte (code page 437), 2 PETSCII: how the bytes are read now. F6 switches it at run time; cells written before keep their bytes, so a checker that follows a switch should note when it happened |
| `done` | 0 while received bytes are being shown, 1 when CSTERM is idle |

Read the grid when `done` is 1: nothing received is waiting, and the grid matches the screen.

## Compared with a reference renderer

A reference renderer fed the same bytes should keep the same grid if it follows these rules:
80 x 24, deferred wrap at column 80, a full-width character that does not fit in the last
column moves whole to the next row (the left-over cell stays as it was), erase in the current
background, scrolling fills the new bottom row with spaces in the current background, and the
Shift-JIS pairing above.
