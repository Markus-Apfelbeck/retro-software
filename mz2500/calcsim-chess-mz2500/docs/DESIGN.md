# CalcSim Chess MZ-2500 – 2026.1: design

The machine: the Sharp MZ-2500 (1985), a Z80B at 6 MHz with one WAIT state per opcode fetch from RAM, eight 8 KB
windows onto 256 blocks of RAM, VRAM and ROM, 640 x 200 graphics in 16 colours, a text layer with its own character
RAM (the PCG), a YM2203, and 3.5-inch 2DD floppy drives. The MZ-2531 has 256 KB of main RAM and 128 KB of graphics
VRAM; the MZ-2521 has half of each. The sources of the design are Sharp's published documentation of the MZ-2500
(its I/O map), the project's own disassembly of the IPL ROM, the disks of the period, and runs on the project's
machine core. No other program's code was read.

## 1. The engine on the MZ-2500 (M-001, M-004, M-010, M-014)

Xaver's only contact with the machine is "page 2 (8000h-BFFFh) shows segment A". `engine/src/plat.asm` defines it as
the macro PG2SEL, which keeps every register and flag:

| MACHINE | A segment is | PG2SEL | Cost |
|---|---|---|---|
| 1, the MSX | a memory-mapper segment number | `OUT (0FEh),A` | 12 T |
| 2, the MZ-2500 | the first 8 KB block of a 16 KB pair (even) | `CALL MZSEG`: B4h = 4, B5h = A, B5h = A + 1 | 124 T |

On the MZ-2500 the program names the engine's segments (ENG_INIT, B bit 2); the MSX mapper probe is not assembled.
The clock is the TIMER cell, counted by the program's interrupt. Two entries follow the API's jump table, in the
MZ-2500 edition only:
- **ENG_SETTK (012Ah):** a routine the search calls at its clock check, every 64 nodes, with the program's memory
  mapped in. The program redraws its clocks there.
- **ENG_SETEMM (012Dh):** a table backend (load, store, clear) for the EMM.

Rules for the program: its interrupt handler never writes B4h or B5h (MZSEG's three writes are not atomic), uses at
most 256 bytes of the engine's stack, and leaves page 2 alone while the engine runs.

## 2. Memory at play (MZ-2531)

| Window | Block | Use |
|---|---|---|
| 0-1 (0000h-3FFFh) | 0Ch, 0Dh | page 0 (boot, the IM 2 vector at 0080h) and the engine from 0100h (code to 2FEEh, tables to 3FFFh) |
| 2-3 (4000h-7FFFh) | 00h, 01h | the engine's RAM and stack |
| 4-5 (8000h-BFFFh) | 02h/03h, or an engine segment, or VRAM | page 2: the engine maps its segments in while it thinks; the program maps the game record, the text or the graphics VRAM in to draw |
| 6 (C000h-DFFFh) | 0Eh | the program's code; the EMM backend at DC00h |
| 7 (E000h-FFFFh) | 0Fh | the program's data and stack (loaded into 0Ah, copied to 0Fh at boot: the IPL itself runs in 0Fh) |

The engine's segments: 04h, 06h, 08h, 0Ah, 10h, 12h, 14h, 16h (the table: 8 x 16 KB = 16,384 entries), 18h (the
bitbase, side to move), 1Ah (the bitbase, defender), 1Ch, 1Eh. The program's book lies in the extended graphics VRAM,
blocks 28h-2Ch, which the 640 x 200 picture does not use. On the MZ-2521 the engine gets 04h, 06h, 08h, 0Ah: a table
of 4,096 entries and no bitbase, and there is no book.

## 3. Boot (M-002, M-003, M-008)

The IPL reads record 0 (cylinder 0, head 1: the side select is inverted) into F000h, checks "IPLPRO", reads the
program into the blocks of its load list, 8 KB a block, sets windows 0-6 from the run map, and jumps. The load list:
0Ch, 0Dh, 02h, 03h, 0Eh, 0Ah (the program and the engine), 18h-1Bh (the bitbase), 28h-2Ch (the book): 15 blocks,
the most the list holds. The board is up 17.2 s after power-on. At start the program sets the 50 Hz clock (the 8253's
channel 0, mode 3, 625 counts of 31.25 kHz, through the I/O controller's timer interrupt in IM 2), the 80-column
text window, and its font: the PCG is blank after the IPL, so the program builds 8 x 8 characters from the kanji
ROM's ANK set (8 x 16, line pairs OR-ed).

## 4. The screen

The board: 8 x 8 squares of 56 x 24 dots at 640 x 200 in 16 colours, the pieces as three 1-bit masks each
(silhouette, outline, inner lines), written plane by plane (B, R, G, I) through page 2. The last move and the cursor
are coloured squares. The panel (columns 60-79 of the text layer): the program's name and release, the engine, the
table size and the book, both clocks with "CPU" and "you", the level, the status ("Your move", "Thinking", "Book
move", the result), the typed move, the move list in SAN, the keys, and the MicroChess credit.

## 5. The opening book (M-011, M-013)

The book is the program's, outside the engine: 32-bit Zobrist keys over the board, the side to move and the castling
rights (xorshift32 tables, seed 20261213), buckets by the key's top byte, entries of 6 bytes (the key's low 24 bits,
from, to, weight). Every position of the CC0 ECO list to ply 20 offers each move within 30 centipawns of the best
by Stockfish 19's depth-16 score (and within 80 of the best by the tree's own value), weighted 1 + (30 - loss) // 6.
Plies 1 and 2 come only from book/whitelist.txt (the main lines of the *Encyclopaedia of Chess Openings*). The tick
count at the moment of the player's move picks among the weighted moves; the engine checks every book move before it
is played.

## 6. The EMM table (M-014)

With an EMM (ports ACh and ADh: the address latch, then one byte at a time with its low address on A15-A8), the
table moves there: 16-byte buckets, the RAM table's two slots in its own byte order, 65,536 buckets on 1 MB, 32,768
on 640 KB. The engine loads the position's bucket into a scratch bucket in RAM before each probe and writes it back
after a store; its own table code is unchanged. A bucket copy costs about 420 T; the search is 1.5 % slower, and in
200 games at 5 s a move the larger table made no measurable difference (+9 Elo, 95 % interval -31 to +48).

## 7. Sound (M-015)

SSG channel A of the YM2203 (C8h/C9h; 500 kHz, a tone of period TP at 31,250 / TP Hz): 868 Hz for 80 ms on the
computer's move, 220 Hz for 160 ms on an illegal move, 440 Hz for 0.5 s at the end. The interrupt handler ends a
tone. F3 turns the tones off and on.
