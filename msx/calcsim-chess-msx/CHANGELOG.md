# Changelog

## 2026.3 cartridge revision 2, 15 Dec 2026: the cartridge starts without MSX-BASIC

Only the cartridge changes (`calcsim-chess-msx-2026.3-r2.rom`); the disk, CHESS.BIN, the engine Xaver 1 and its
data are 2026.3's byte for byte, and the program the cartridge starts shows the same title, "2026.3".

- **Fixed: on C-BIOS the cartridge did not start (calcsim #4176).** C-BIOS is a free BIOS without MSX-BASIC and
  without a disk ROM. The cartridge waited for BASIC's first "Ok" (the hook H.READ), which never comes there:
  INIT returned, and C-BIOS 0.29a reported "Cannot execute a BASIC ROM" and "No cartridge found". INIT now asks
  whether the main ROM holds MSX-BASIC (BASIC's fixed entry CHRGTR at 4666h begins with CALL H.CHRG, CD 48 FF,
  on every maker's ROM measured, MSX1 to turbo R; C-BIOS has zeros there) and, without it, starts the program at
  once. With BASIC the start is as before: on the NMS 8245, FS-A1WSX, FS-A1ST and FS-A1GT the title, the first
  move and the computer's reply come at the same frame as with the first cartridge, and every frame compared is
  identical.
- **Without a disk drive, saving answers "No disk drive"** ("Kein Laufwerk", "ドライブなし", kana "ﾄﾞﾗｲﾌﾞ ﾅｼ")
  instead of "No disk". Save, load and the PGN export never call the absent disk system: the file shim refuses
  every file that is not one of the cartridge's own.
- Measured on C-BIOS 0.29a (the NMS 8245 and HX-34 rows of the project's desktop app): the title after 9 s
  (NMS 8245, 50 Hz) and 8 s (HX-34, 60 Hz); 1.e4 played and answered from the book. On the HX-34 with C-BIOS,
  which has no Kanji ROM, Japanese is shown in half-width kana.

## 2026.3, 13 Dec 2026: the game holds 400 plies and ends drawn at the limit; PGN lines under 80 characters

- **Fixed: a game past 300 plies corrupted itself (#4068).** The program kept the move list's text (8 bytes a
  ply) and the game record (3 bytes a ply) side by side for 300 plies, and nothing stopped a game there. A Lichess
  game between two bots reached ply 310: the text of ply 300 onwards overwrote the record's first plies, the record
  ran into the board's mirror, and the move typed as f6d7 read back as f6a1. The game now holds 400 plies, the
  engine's own limit (MAXGP is taken from the engine's MAXNP at build time), and ends drawn at the 400th ply:
  "Draw: 200 moves", "Remis: 200 Züge", "200手で引分" (kana "200ﾃﾃﾞ ﾋｷﾜｹ"), on the status line and in the
  statistics block. Mate, stalemate and the rules' draws come first. DOMOVE refuses a move past the limit even when
  the game's end is cleared from outside. The move list's text moved to VRAM (page 1 at 1C000h, one 16 KB bank);
  the record stays in RAM with GAME.SAV's header built in front of it, so a save is written in one piece.
- **GAME.SAV keeps format version 1.** 2026.3 loads every saved game of 2026.1 and 2026.2; the older releases load a
  2026.3 game of up to 300 plies and refuse a longer one with "Bad save file", their own game untouched.
- **Fixed: a PGN line of more than 79 characters (#4070).** When the 512-byte write buffer filled exactly on the
  space before a move, the flush through BDOS lost the token's length in B, and the line ran on (82 characters in a
  score file of the 400-ply test game). PGNCH now keeps BC; Export PGN and the score file both write through it.
- The name on the title, the help page and in the PGN tags: "CalcSim Chess MSX – 2026.3". The engine is Xaver 1,
  byte for byte as in 2026.2 (CHESSENG.BIN, KPKA.BIN, KPKD.BIN, BOOK.BIN unchanged).
- Known, unchanged from 2026.2: take back and replay walk the whole game from its start (#4069), about 54 s a step
  at ply 300 on the Z80 and 10 s on the R800; in Japanese, the move list can keep remnants of the statistics block
  after F6 or a take back from a finished game (#4071).
- The program's resident part now fills its 16 KB to the byte (it ends at C000h).
- `build.sh` rebuilds the three 2026.3 media byte for byte (`SOURCE_DATE_EPOCH` 1797120000 by default).
- `docs/shots/`: the draw at the limit in English (NMS 8245) and Japanese (FS-A1GT, kanji).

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
