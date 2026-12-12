# Changelog

## 2026.2, 12 Dec 2026: Xaver 1; the disk, a ROM cartridge and CHESS.BIN

- **Engine Xaver 1**, named so on the title screen, the help page and in the PGN tags (2026.1 showed "LEO IV+"):
  CHESS64's LEO V null-move pruning ("null2"), node for node; Z80/R800 speed work, every step searching the same
  trees (depth-4 gate set: Z80 -11.5 % T-states a node, R800 -14.8 % cycles a node); in self-play at equal time
  0.35 plies deeper than 2026.1, an even score in 20 games.
- **Fixed: a draw by repetition claimed at the second occurrence (#4042).** The threefold test compared 16-bit
  position keys, which collide (17,381 times in 54,055 positions of 200 random games); it now compares the
  search's 32-bit keys (0 collisions), and stops at the game's first ply.
- **Turbo R starts on the R800 (#4043).** The program switches the CPU to the R800 itself (CHGCPU, R800 with the
  ROM in place, the mode F10 has always chosen): the panel reads "R800 7.16 MHz" without a key. F10 still
  switches. The disk is no longer bootable, so the turbo R starts its MSX-DOS 2 kernel instead of its DOS 1
  compatibility mode on the Z80.
- **Fixed: the program hung under MSX-DOS 2 while loading its data** ("Loading the opening book and the endgame
  tables"): its disk calls patched DOS 1's abort cell F1E6h, which under DOS 2 is the target of a jump in the
  kernel's table. The program now asks the DOS version (BDOS 6Fh) and leaves that cell alone under DOS 2.
- **New: the ROM cartridge**, a 128 KB MegaROM on the ASCII 8 KB mapper; no disk drive needed; starts at BASIC's
  first "Ok". **New: CHESS.BIN**, the whole program in one file for `BLOAD"CHESS.BIN",R` from any disk.
- MSX1 is not supported (unchanged); the cartridge steps aside on one.
- `build.sh` rebuilds the three media byte for byte.

## 2026.1, 12 Dec 2026: the released disk, and its source in retro-software

- The engine Xaver at CHESS64's "LEO IV+" stage (the disk still shows that name; Xaver appears from 2026.2), the
  MSX2 / turbo R program around it, and the 720 KB disk; one engine code for the Z80 and the R800, F10 switching
  between them during a game.
- `build.sh` rebuilds every file on the disk and the disk itself byte for byte.
