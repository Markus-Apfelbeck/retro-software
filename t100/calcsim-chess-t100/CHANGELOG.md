# Changelog

## 2027 RC1, not released yet: long games keep their time, a corrected book

The engine is **Xaver III.2, without a neural network**, as in 2026.2. The disk images are `calcsim-chess-t100-2027-rc1.d88.bin` and `.imd`.

- **Fixed: the program could lose a long game on time** in the levels by the game (5, 10, 30 and 60 minutes). 2026.2 took at least a second for
  every move, and in a game of 5 minutes it lost on time after 87 and after 89 moves. Now it keeps 3/4 s back for every move it may still have to
  play, up to the 200 that its record holds. Measured in the emulator: a game of 5 minutes over 200 moves ended with 10 s left on the program's clock, and
  none of nine further games was lost on time. For the two longest, the program's draws by repetition, fifty moves and too little material had been switched
  off in the test machine. The first moves of a game of 5 minutes now take about 5 s instead of 10 s; what that means for the playing strength
  was not measured. From about move 60 on the moves of such a game get little time, about a second and less, and are searched less deeply.
- **The opening book** has 23 wrong moves less. In 20 positions a better move stands in their place, three positions no longer arise. In a model of the engine, from each of the 20 positions
  200 different starts with the new and with the old move, the new book scored +5.3 points of 100 [+3.3, +7.2] at 10 s a move.
  That holds for games that pass through one of these positions; over all games the effect is smaller. One of the 20 (1.e4 d5) the released program already avoided;
  without it the figure is +5.3 [+3.3, +7.3].
- **Fixed: a forced mate could be thrown away for a stalemate** when one side had very much more material. A mate now counts for more than any
  material.
- **Fixed: with many queens on both sides, the engine could write past the end of its list of moves,** into its own working data. In a model of the
  engine this happened on 14 of 400 made-up boards with 3 to 9 queens a side at 60 s a move, and on none of 245 ordinary boards. The engine now stops
  such a line before the list is full. No wrong move or crash caused by it was seen (calcsim #4521).
- **What the evaluation learned from.** The engine's tables were fitted also on positions from games against Quirkafleeg and Colossus Chess 4. No code
  of these programs was read or used. **Correction:** the notice of 2026.2 did not say so.
- **Bishop and knight against a king is rarely won:** 9 of 100 won positions against an exact defender, in the model at 10 s a move.
- **Still open, as in 2026.2:** the two disk faults (calcsim #4670, #4680, #4682). **Never change the disk while the program writes.**
- **Checked:** on the T100 and the Pasopia: the engine against its model, equal on ordinary boards, on mates and on boards with many queens; no list of moves past
  its end on 400 boards with many queens at up to 600 s a move; the texts of every page in the languages of each machine; games, navigation, keys and
  shift; the start with 26 different contents of the memory; saved games on two pictures of the disk. The two open disk faults show in this version as in 2026.2.
  A game of 5 minutes over the whole record and one of 10 minutes were not lost on time; 2026.2 lost the first of them.

## 2026.2, 28 Dec 2026: the engine Xaver III.2

The disk images `calcsim-chess-t100-2026.2.d88.bin` and `.imd`. The engine and the version number changed; the disk code is that of revision 3, and
games written by revision 3 can be loaded, also from its own disk (tested in both directions, on both models).

- **The engine is Xaver III.2** (`../../xaver/engine`, profile `t100p.bin`): Xaver III.1 with null windows for the later moves of the position on
  the board (`FPVS`), and a search that ends inside the second search of such a move plays that move (`FRSTP`). 59 bytes more code.
- **Strength:** 52.63 % of 3,998 games against the engine of the released revision 3 at 10 s a move on average, +18.3 Elo [+9.2, +27.4]: the project's own
  engine against its own engine, in its emulator, registered beforehand. Nothing is claimed about other programs (README, *Playing strength*).
- **Checked** in the project's emulator, both models: the checks of the program were repeated on this disk (whole games, texts, keys,
  set-up and take-back, finished games, RAM at power-on, disk, planted faults), and those of the engine (26 move counts, 3,670,016 leftover table moves,
  the search trees on 66 positions). All passed but the disk check named next. Not repeated: the 32 games on each model through the ranking's adapter.
- **Still open, as in revision 3:** if the disk is out of the drive for less than 0.2 seconds while a game is being written and another disk is put
  in, one record can land on that disk, and the program says "Disk error". 790 disk cases on both models: three on each model fail, the same as
  in revision 3, none is worse. The real drive was not measured. **Never change the disk while the program writes** (calcsim #4670, #4682).
- **Still open, as in revision 3:** if a place can be read but a later record of it cannot be written, or the disk is taken out during the
  writing, the old game is lost and the new one is not stored (calcsim #4680).

## 2026.1 revision 3, 20 Dec 2026: the engine no longer depends on what RAM held at power-on

The disk images `calcsim-chess-t100-2026.1-r3.d88.bin` and `.imd`. Only the engine changed (`../../xaver/engine/src/tt.asm`, the flag
`FTTE` of the profile `t100.bin`). Boot sector, loading screen, program, texts and pieces are those of revision 2 byte for byte. The title
still reads "2026.1".

- **Fixed: the time of a move, and so possibly a move, depended on the RAM at power-on.** At the start the engine empties its
  table of 2,048 entries by clearing only the depth byte of each slot; the other bytes keep what RAM held. When it looked for a position,
  it compared the check bytes before the depth, so a slot never written could be found by its leftover bytes. Its leftover move was then
  tried first, or a new entry went to the other slot. In the project's emulator the same game, with another fill of RAM at power-on, took
  3,712 nodes instead of 3,648 for one move on the Pasopia, 10 frames longer; five bytes of the table caused it (calcsim #4710). The
  released revision 2 is itself affected at the fill the project's tests use: one search there takes 5,184 nodes where the clean engine
  takes 5,120.
- **Now** a slot whose depth byte is 0 is empty and is never found. A stored entry never has that byte 0 (nothing is stored at depth 0,
  and every entry has a bound). The start is as fast as before; a look into the table costs 48 T-states more.
- **Checked** in the project's emulator, both models: the same game at three fills of RAM gives the same node count and the same time for
  every move; 26 fills give the same moves and the same machine time to the T-state; 66 test positions at depth 4 give the same moves,
  scores and node counts as revision 2's engine in RAM that was zero. Revision 2's engine fails the first two checks.
  Every other check of revision 2 was repeated on this disk.

## 2026.1 revision 2, 20 Dec 2026: a game is no longer written to another disk put in during W

The disk images `calcsim-chess-t100-2026.1-r2.d88.bin` and `.imd`. Only the writing of a game changed (`src/disk.asm`), so the program's
later code moved; boot sector, loading screen, engine, texts and pieces are the same byte for byte. The title still reads "2026.1".

- **Fixed: a game could be written to another disk.** W read the disk's label, then asked whether the game in the chosen place may be
  replaced. A disk put in while this question stood got the game: the first seven records of the chosen place's track (cylinders 7 to
  11), and the program said "Game written" (calcsim #4670).
- **Now** the game is written a record at a time, and before every record and every new try the program looks at the disk again:
  before the first two records at its label, and at the place's first record, which must be the one the question was about, and later
  the new game's. Each record is read back and compared as soon as it is written. A disk changed in between gets nothing; the program
  says "Not the program disk" or "Disk error", and the game goes on. A disk that cannot be read, or a record that does not read back
  as written, counts as a failed try, five in all, as in 2026.1: the program's own disk taken out and put back within about a second
  is still written. Another copy of the program's disk whose place holds another game makes the program ask again, about that game. A change of the
  drive's READY seen by the controller after the program has looked refuses the write too.
- **Anyone with 2026.1 is advised to update.** Never change the disk while the program writes.
- **Still open:**
  - If the disk is out of the drive for less than 0.2 seconds while the drive waits for a sector, one record can land on the other disk;
    from 0.33 seconds on nothing is written. Measured in the project's emulator, whose disk controller does not notice READY during a
    command (calcsim #4682); the real T100's drive was not measured.
  - When a place can be read but a later record of it cannot be written, or the disk is taken out while it is written, the old game is
    lost and the new one is not stored. The program says "Disk error"; the running game is not affected (calcsim #4680). 2026.1 does the same.
- **Checked** in the project's emulator, both models, against 2026.1 case by case: 790 cases, each of the seven records and every
  moment, the instant changes included. Revision 2 does worse than 2026.1 in none and better in 407; it fails only the case named
  open above, with at most one record on the other disk. Engine games, both pictures, every text, random RAM at the start and
  the planted faults of the disk code were checked again on this build.
- **Writing a game** now takes about 6.5 seconds into a used place and about 8 into an empty one, the reading back included; 2026.1
  took about 3 and 5.

## 2026.1, December 2026

The first edition for the Toshiba T100 and the Toshiba Pasopia PA7010: one self-starting 5.25-inch disk for both.

- **Engine:** Xaver III.1, the engine of CalcSim Chess MSX 2026.6 revision 2, with a transposition table of 2,048 entries and the
  opening book (`../../xaver/engine`, profile `t100.bin`). At equal table size its searches are those of the MSX engine, node for node, on
  66 test positions.
- **Board** in eight colours, drawn in two styles: 160 x 200 and 160 x 100 dots. The program asks once, in text, and the key V
  changes it at any time.
- **Play:** moves typed or with the cursor, all special moves, opening book, hint, take-back and forward, two players, position set-up,
  board turn, 18 time controls, clocks, statistics, sound.
- **Eight games** can be written to the program's own disk and loaded again.
- **Languages:** English and German; on the Pasopia also Japanese in half-width katakana (a machine translation, not yet
  checked by a reader of Japanese).
