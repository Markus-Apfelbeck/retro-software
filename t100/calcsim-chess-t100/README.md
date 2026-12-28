# CalcSim Chess T100 – 2027 RC1

A chess program for the **Toshiba T100** and the **Toshiba Pasopia PA7010**, on one self-starting 5.25-inch disk for both
machines. The engine is **Xaver III.2**, without a neural network: Xaver III.1, the engine of CalcSim Chess MSX 2026.6 revision 2, with two changes in the
search of the first move (see *Playing strength*), assembled for these machines from the same source (`../../xaver/engine`). The opening
book and the table lie elsewhere than on the MSX. The program around it was written for this hardware: a board in eight colours from the video memory,
the keyboard read from its matrix, the clocks on the Z80 CTC, games on the program's own disk.

- **Machine:** a Toshiba T100 or Pasopia PA7010 with 64 KB of RAM, a disk drive as drive 1 and a colour monitor of 80 columns.
- **Images:** `../images/calcsim-chess-t100-2027-rc1.d88.bin` (D88, the form emulators load) and `.imd` (ImageDisk, the form that tools
  for real disks write); `sh build.sh` makes the same files in `build/`.
- **Licence:** MIT (`LICENSE`), with the MicroChess reference Copyright 1976 Peter Jennings; `NOTICE` lists the parts.

> **Checked in the project's emulator only.** No run on a real T100 or Pasopia is known. One point deserves a doubt: the finer board
> style, 160 x 200 dots, is described in one book (ASCII, *Pasopia no naibu kouzou*, 1983, 3-5-1) and **has not been confirmed on real
> hardware**. The program does not depend on it: title and questions appear in the ordinary 80-column text mode, the program asks for
> the style once, and if no board appears the key **V** changes to the standard 160 x 100 style, which the T100 Technical Reference documents
> (pp. 34-43). The square colours, too, were chosen in the emulator, not on a real monitor.

## Run it

**In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/t100-rust?software=t100.software.calcsim-chess-t100-2026&do=start) opens the
T100 with the disk in drive 1 and switches it on.

**On the machine:** write `calcsim-chess-t100-2027-rc1.imd` to a double-sided double-density 5.25-inch disk, for example with a
Greaseweazle, put it into drive 1 and switch the machine on (or press RESET). The loading screen shows its progress; then choose the language
and the board style. You play White against the computer at 10 seconds a move on average; **PF8** shows all keys.

## Keys

| Key | Function |
|---|---|
| `e2e4` | a move as from and to square, played with the fourth character; castling as the king's move (`e1g1`); the program asks for the piece a pawn becomes |
| arrows, SPACE or RETURN | the cursor: take a piece, put it down |
| DEL, ESC | the last typed character; the whole move, the taken piece, the hint |
| `?` | a hint, searched for half the level's time, at most 30 s; RETURN plays it |
| `-`, `+` | back to your last turn, forward again (one half-move with two players); after a game's end too |
| SPACE or BREAK while the computer thinks | it moves at once |
| PF1 | the computer plays the side to move |
| PF2 | two players; again: the computer plays the side not to move |
| PF3, PF4 | turn the board; sound on or off |
| PF5 | the time control |
| PF6 | statistics of the computer's searches: moves, average depth, positions a second, longest and average time |
| PF7 | a new game |
| PF8 | all keys |
| `S` | set up a position: arrows, `P N B R Q K` (with SHIFT: Black's), SPACE empties, `C` clears, `I` starting position, `X` the other side to move, RETURN done, ESC gives up |
| `W`, `L` | write the game to one of eight places on the disk, load it |
| `V` | the other board style |
| `T` | the language |

The keyboards of the two machines differ in a few legends: `+` is the key right of `L` (or the one right of it), `-` the key right of `0` or the
keypad's, `?` the key left of the right SHIFT. SHIFT is needed only for Black's pieces in the set-up.

A position is accepted when each side has one king, no pawn stands on the first or last rank and the side not to move is not in
check. Castling rights follow from kings and rooks on their home squares.

## Languages

English and German on both machines, and on the Pasopia Japanese in half-width katakana. **The Japanese text is a machine translation that no
reader of Japanese has checked.** It appears only when it is chosen; the key T changes the language at any time. Corrections are welcome.

## Time controls

| Control | The computer's time for a move |
|---|---|
| 1, 2, 5, 10, 30, 60 s average | an average over the game: a move may take up to about twice as long when earlier moves saved time |
| 5, 10, 30, 60 s, 3 min fixed | that time; a book move or the only legal move comes at once |
| 40 moves in 2 h or 1 h | the time left divided by the moves to the control plus one; every 40th move adds the period |
| the game in 60, 30, 10 or 5 min | 3/4 s is kept back for every move the program may still have to play, up to 200; a move gets a thirty-first of the rest |
| infinite | until SPACE, or about 8 min 24 s: then the engine's largest time budget (32,767 ticks) is used up and it moves |

Under the countdown controls a flag that falls ends the game. The other clocks count up and stop at 9:59:59.

A game ends by checkmate, stalemate, threefold repetition, fifty moves, too little material, a flag, or after 400 half-moves, the
length of the record. Resigning and draw offers are not in the program; PF7 starts a new game at any time.

## The disk

The program writes **only when you press W** and only to the track of the chosen place (cylinders 7 to 11) of its own disk. It reads the disk's
label first, asks before it replaces a game, looks at the disk again before every record it writes, and reads the written game back.
Settings are not stored. Games written by 2026.1 revision 3 can be loaded, also from its own disk.
**Never change the disk while the program writes:** if the disk is out of the drive for less than 0.2 seconds while
the drive waits for a sector, one record can land on the other disk (measured in the project's emulator; the real drive was not measured).
If a place can be read but not written, its old game is lost; the program then says "Disk error" and the running game goes on.
A **write-protected disk works**: everything but W is as usual, and W answers "Write-protected". Without the disk in the drive
a game goes on; W, L and T then answer "Disk error" after about two seconds.

A game is stored with its moves (those taken back included), start position, sides, time control and clocks. A damaged game is
refused and the running game stays.

## Measured

In the project's emulator, on both models, in time of the emulated Z80 (3.9936 MHz, one wait state in each instruction fetch). The wait state
was set by benchmark times of real T100s; the Pasopia's timing has not been measured on a machine and is assumed equal.

| What | Result |
|---|---|
| positions a second, five test positions, clock and panel running | 264 |
| the 65 interrupts a second (clock, keyboard) during a search | 1.1 % of the processor |
| the same while the program waits for a key | 7.2 % (the whole keyboard is read) |
| 1, 2, 5, 10 s average, 24 moves each from one opening | 1.06, 2.05, 5.17, 9.85 s a move; the longest 1.3, 4.2, 8.2, 20.1 s |
| 5 and 10 s fixed, 6 moves each | 5.08 and 10.2 s |
| from the last key of a move to the finished screen | 0.17 s (160 x 200), 0.15 s (160 x 100) |
| the whole board, after a turn or for a new game | 1.5 s (160 x 200), 0.9 s (160 x 100) |

## Playing strength

The project's own engine against its own engine: this version's against that of the released 2026.1 revision 3, in the project's emulator at 10 s a
move on average, without the opening book, 2,000 start lines with both colours, fixed length, registered before the first game:

| Games | Score | Elo, 95 % |
|---|---|---|
| 3,998 (+1,735 =738 -1,525) | 52.63 % | +18.3 [+9.2, +27.4] |

- **What changed:** after the first move, each move of the position on the board is first searched only for whether it is better than the best one so
  far (a null window). If the time runs out while such a move is searched a second time, the program plays it; the first search has already
  shown that it is better.
- One pair of games was left out, by the registered rule, because one of its games reached 400 half-moves; it had ended 1 to 1. An independent rules
  check replayed all games without a mismatch. The new engine used 0.26 % less time a move.
- In a C model of the engine on the program's own clock the change also gained at shorter times: +25.1 [+18.6, +31.6] at 1 s, +14.6 [+8.1, +21.1] at 2 s
  (4,000 pairs of games each).
- Nothing is claimed about other programs. Not measured: other opponents, other levels on the assembled engine, a real machine.

At 10 s a move the program searches about 2,640 positions a move.

## Differences from CalcSim Chess MSX 2026.6 revision 2

- **Other levels:** the levels from 1 to 60 s are averages (in that release a limit); the rule is the one written for CalcSim Chess MSX's next version.
- **Added:** fixed times, tournament and whole-game controls, infinite, position set-up.
- **Not here:** mouse and joystick, gliding pieces (the video memory takes one byte a scan line), the game as a PGN file (the disk has no file system), the
  processor switch, and the 24 KB table for king and pawn against king (no room in 64 KB; the engine searches these endings instead).
- **The table** has 2,048 entries; the MSX2 edition with 128 KB has 4,096, the 64 KB edition none.

## Build it

`sh build.sh` (sjasmplus 1.21.0 and Python 3) assembles the engine and checks its signature, then makes the texts, the pieces, the
program and the disk images in `build/`.

| File | What it holds |
|---|---|
| `src/boot.asm`, `stage.asm` | the boot sector, the loading screen |
| `src/main.asm` | the memory map, the start, the tick, the clocks, the keyboard |
| `src/video.asm`, `board.asm` | the video memory, text, the panel; the squares and pieces |
| `src/game.asm`, `level.asm` | the game, the computer's move; the time controls, the statistics |
| `src/pages.asm`, `disk.asm` | title, questions, pages, set-up; games and languages on the disk |
| `src/hw.inc`, `fdc.inc` | ports with their sources; what lies where on the disk |
| `tools/pieces.py`, `strings.py`, `mkdisk.py` | the drawings, the texts in three languages, the disk images |
