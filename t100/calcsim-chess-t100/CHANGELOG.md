# Changelog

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
