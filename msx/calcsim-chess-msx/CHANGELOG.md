# Changelog

## 2026.10, 29 Dec 2026: levels that take the time of their name, less time in decided games, a corrected book

**One disk, two strengths.** With 128 KB of mapped RAM or more, on the MSX2 and the turbo R, the engine is **Xaver V NNUE 32**, with the
neural network. On an MSX2 with 64 KB it is **Xaver IV**, without a network, and weaker. The help page (F8) and saved games name
the engine that plays. The title says only "Xaver", because it is drawn before the program knows how much memory there is.

- **The levels take the time of their name.** The time of a move is now counted from the player's last key to the computer's answer. Up to
  2026.9 it covered the search alone; drawing and the sliding piece came on top. The levels are averages over a game, as before.
- **The short levels therefore play weaker than before, at 1 to 5 s. Anyone who wants the old strength takes the next level up.** In a model of the
  engine, engine against engine, 16,000 games each, new clock against the old one:

  | Level | Time a move, new | Time a move, 2026.9 | Elo |
  |---|---:|---:|---|
  | MSX2, 2 s | 2.0 s | 3.1 s | -106.9 [-112.0, -101.8] |
  | MSX2, 5 s | 5.0 s | 6.1 s | -30.3 [-34.9, -25.7] |
  | turbo R, 1 s | 1.0 s | 1.5 s | -101.9 [-107.0, -96.9] |
  | turbo R, 2 s | 2.0 s | 2.5 s | -32.5 [-37.2, -27.9] |
  | turbo R, 5 s | 4.9 s | 5.5 s | -3.9 [-7.4, -0.4] |

- **The shortest level on the MSX2 is called "1.7 s".** It still searches a full second, and that is what a move takes with everything beside it.
- **Moves at full time can take a little longer than the level's name says,** in whole games by up to 9 % (turbo R on its Z80, 5 s: 5.4 s). At 60 s on the
  MSX2 they took 64.7 s on average, 7.8 % more (five games); over all moves, with the quicker ones in decided games, the average was 49.4 s.
- **Less time in decided games.** When two searched moves in a row show a game as won or lost, a move gets a quarter of the level's time, as long
  as a pawn is on the board. The time goes to the games that are still open. At 10 s, in the model: -4.2 Elo [-6.4, -2.0] on the MSX2 against a
  clock that uses 8 % more time, and +7.8 [+5.1, +10.5] on the turbo R. With the same mean time on both sides the rule is worth +19.8 [+16.8, +22.7] and
  +17.1 [+14.2, +20.1].
- **The network's values are read in a smaller size at the longer levels,** with a wider margin around them: from 10 s on the Z80 and from 5 s on the
  R800. At 10 s, in the model, against 2026.9's values: +10.4 Elo [+5.7, +15.1] on the MSX2, +19.2 [+14.6, +23.8] on the turbo R.
- All these figures are self-play in a model of the engine, no matches on the machine, and say little about other programs.
- **The opening book** has 23 wrong moves less. In 20 positions a better move stands in their place, three positions no longer arise. The
  64 KB machine plays without a book. In a model of the engine, from each of the 20 positions
  200 different starts with the new and with the old move, the new book scored +2.8 points of 100 [+0.8, +4.7] on the MSX2 and
  +5.6 [+3.7, +7.5] on the turbo R at 10 s a move.
  That holds for games that pass through one of these positions; over all games the effect is smaller. One of the 20 (1.e4 d5) the released programs already avoided;
  without it the figures are +2.4 [+0.4, +4.4] and +5.4 [+3.4, +7.3].
- **Fixed: a forced mate could be thrown away for a stalemate** when one side had far more material than any ordinary game shows. A mate now counts for
  more than any material. With 128 KB and the network the fault did not occur; it concerned the 64 KB machine.
- **With 64 KB** the clock is that of 2026.9: neither the true times nor the shorter time in decided games.
- **Known weakness: very much material,** as in 2026.9. With three or more queens, or a whole army against king and pawns, the evaluation can be
  off by one to three pawns.
- **What the evaluation learned from.** The network was taught also on positions and results of ranking games, among them games against
  Quirkafleeg. The hand-set tables of Xaver IV, for 64 KB, were fitted also on positions from games against Quirkafleeg and Colossus Chess 4. No code
  or network of these programs was read or used. **Correction:** the notes on 2026.9 spoke only of "other programs", and the program's own notice did not name the
  network's teaching at all.
- **Bishop and knight against a king is rarely won:** of 100 won positions against an exact defender, 11 were won on the MSX2 and 15 on the turbo R,
  in the model at 10 s a move.
- **Checked:** every level in whole games on an MSX2 and on a turbo R with either processor, 18 of 18 with the moves at full time within 10 % of the level's name and
  every limit as the rule gives it (nine planted faults were all found); the engine against its model, 16 of 16 searches equal; the program's 30 tests;
  saved games, damaged ones among them, on three machines; the start from disk and cartridge on four machines; repetitions of a position, in the search and as the end of a game.
  With queen, rook or two bishops against a king, all 100 won positions were won against an exact defender on both machines.

## 2026.9, 28 Dec 2026: the engine Xaver V NN32, with a neural network from 128 KB on

What a player notices: on a machine with 128 KB of mapped RAM or more the computer plays with a new engine, Xaver V NN32. The help
page (F8) names the engine that plays, and its last line says whether the network is in use. Keys, menus, levels and saved games are as in
2026.8. The cartridge has 256 KB instead of 128 KB; its mapper is still ASCII8.

- **The network** takes the place of the hand-set evaluation. NN32 stands for its 32 sums for each side. It is the network
  of CalcSim Chess ZX Spectrum 128K 2026.6, the same file.
  It was trained on positions labelled by **Stockfish 19** and **Rebel 17**, both run as separate programs. The network learned from
  7,360,645 positions; 184,472 more only checked the training. They come from games of the project's engines against themselves and
  each other and from games in which another program played, most of them of the project's ranking. At least 473,361 of the
  positions it learned from (6.4 per cent) were taken from games in which another program played: at least 315,627 of these from
  games of Quirkafleeg, and at least 112,174 from games between two other programs, some of them with Quirkafleeg. A further 593,653
  (8.1 per cent) lie one or two random moves beside a game position; from which game was not recorded. (Corrected on 29 December
  2026: before, this entry did not name the ranking games, the games between two other programs or the positions beside games.) No
  code and no network of another program was read or is in this one.
- **The network needs 128 KB of mapped RAM.** With 64 KB the program plays Xaver IV, 2026.8's moves in fewer cycles, and the help page says
  "Network: off, too little RAM". No match was played there: from empty memory the engine searches 2026.8's trees, move for move and node for node.
- **Memory.** With 128 KB the network takes three of the four free 16 KB segments (the opening book shares one of them), the transposition table
  one. The K+P v K bitbase, which 2026.8 used there, now needs seven free segments (the FS-A1GT has 22, the FS-A1ST 6).
- **The search** needs fewer cycles for the same tree, and looks at the root's later moves with a zero-window search, which passed its registered
  self-play test on the turbo R, at 10 s a move.
- **The root stop rule.** The clock often ends a search while it looks at such a move for the second time. The first look has then already shown the move to be better than the best one so far; the released build plays it, the earlier build threw it away.
- **Strength of the released build,** engine against engine, no book, 500 opening lines with both colours, fixed in length, registered before the first game, except the turbo R's match at 1 s: its registration was written when one of its 500 lines had been played and no score had been read:
  - MSX2 with 128 KB, 1 s a move on average, against 2026.8's engine: 59.3 % of 1,000 games (+546 =94 -360), +65.4 Elo [+44.9, +86.4].
  - MSX2 with 128 KB, 2 s, against 2026.8's engine: 63.3 % of 996 games (+578 =105 -313), +94.7 Elo [+73.7, +116.4]. 2 line pairs with a game of 400 half-moves left out.
  - turbo R (R800, 256 KB), 1 s, against 2026.8's engine: 68.6 % of 990 games (+627 =104 -259), +135.6 Elo [+114.1, +158.2]. 5 line pairs with a game of 400 half-moves left out.
  - turbo R, 2 s, against 2026.8's engine: 70.1 % of 998 games (+646 =107 -245), +147.9 Elo [+127.0, +170.0]. 1 line pair with a game of 400 half-moves left out.
  - MSX2 with 128 KB, 10 s, against the earlier build named next: 52.0 % of 1,000 games (+421 =198 -381), +13.9 Elo [-3.7, +31.5].
- **An earlier build** without the root stop rule, never released, played the two matches at 10 s against 2026.8. In a C model of the engine it lost, on the MSX2 at 1, 2, 5 and 10 s a move and on the turbo R at 1 s, to the
  same engine without the zero-window search, which is why the rule was added; the README has the figures.
- **Strength of the earlier build, MSX2 with 128 KB (Z80):** 66.8 % of 1,000 games (+609 =118 -273) against 2026.8's engine, +121.5 Elo, 95 % interval +100.8 to
  +143.0. Engine against engine, 10 seconds a move on average, no book, 500 opening lines with both colours, registered before the first game, fixed in
  length. The figure belongs to that whole build. It is self-play, which says little about other opponents.
- **Strength of the earlier build, turbo R (R800, 256 KB):** 72.6 % of 994 games, +169.6 Elo, 95 % interval +148.2 to +192.2, under the same conditions on other
  opening lines. 3 line pairs with a game of 400 half-moves were left out. A first match had scored 73.3 % over 990 games and counts as not
  shown, because its rule wanted both sides' mean time within 1.0 % of each other and the new engine had used 1.62 % less; it is not added
  in.
- **Known weakness: men still at home.** With White to move in `rnbqkbnr/P1ppppp1/8/7p/8/8/1PPPPPPP/RNBQKBNR` the engine does not take the
  knight on b8, up to 40,000 nodes; 2026.8 does. The network was trained on few such positions.
- **Known weakness: very much material.** With three or more queens, or a whole army against king and pawns, the evaluation can be off by
  one to three pawns.
- **End games.** King and queen, king and rook, and king and two bishops against a king were mated in 40 of 40 positions each; king,
  bishop and knight in 1 of 40: the program does not know this mate.
- **Repetitions:** in both engines every key given to the repetition test was right and none was missed, with either side to move (26 searches a
  machine; MSX2, both turbo Rs, 64 KB), and the program ends the game at the third occurrence.
- **From a loader** such as SofaROM the cartridge plays Xaver IV with its book, without the network: its files are read into video memory first, and
  the network does not fit there. Power the machine on with the cartridge in its slot for the network.
- The README has the section on the average levels in Japanese. It and the screen texts on the levels were reviewed by a second AI model, 26 Dec 2026.
  The four new Japanese texts on the network have had no review yet. No Japanese text was checked by a native speaker.
- **Still open:** the transposition table is cleared only in part at the start (calcsim #4715); two disk faults (calcsim #4668, #4690).
- **Not measured:** the released build against 2026.8 at 5 s and more a move, the turbo R's Z80, other opponents, a real machine. Every test ran in emulation.
- **Gates on these bytes:** the program's 30 tests: 30 of 30 passed (games by the average rule on five models and all three media, every
  reply legal; menus; finished games; SHIFT; the key queue; forward; hold; the black-box start tests; SPACE at the start of a search).

## 2026.8, 21 Dec 2026: the engine Xaver IV, with table sets from 128 KB on

What a player notices: on a machine with 128 KB of mapped RAM or more, the computer plays with a new engine, Xaver IV.
The help page's last line says whether its tables are in use. Keys, menus, levels, saved games and the media are as in
2026.7 revision 2.

- **The engine is Xaver IV** (`../../xaver/`, profile `msxiv`). Against 2026.7's engine Xaver III.1 it brings:
  - *Corrections* in the search: the fifty-move rule counts inside the search, king and two knights against king and
    the smaller endings without mating material are draws there, and the move list is guarded where it can overflow
    (calcsim #4519 to #4521). A search asked for in a position without a legal move ends at once with no move
    (calcsim #4621); the program never asks for one, as before.
  - *Speed.* 13,529 Z80 cycles a node against 14,863 for 2026.7's engine (-9.0 %), and 4,866 R800 cycles against
    5,326 (-8.6 %), on 1,000 positions from games at 2,048 nodes each, the engine alone (the Z80 with 128 KB, the R800
    with 256 KB).
  - *Table sets for the root's pawns and kings* (`FRTB`). Nine sets of piece-square tables, chosen at the start of a
    search by the wings the kings stand on and filled once a move; a node costs what it did before. They come from a sixth
    data file, `TABLES.BIN` (8,960 bytes), on the disk, in the cartridge and inside `CHESS.BIN`.
- **Memory.** With 128 KB (four free mapper segments) the transposition table has one segment (2,048 entries, half of
  2026.7's), the table sets one, the K+P v K bitbase and the book two. With 256 KB and more, every turbo R among them, the
  table keeps 2026.7's size and the sets take a segment that was spare; with six free segments the table has two instead
  of four. With 64 KB (the FS-A1WSX, the HX-34) Xaver IV plays without table, bitbase, book and sets, as 2026.7 did
  without the first three.
- **The help page** (F8) names the engine and, in its last line at the right, the tables' state: "Tables: in use",
  "Tables: off, too little RAM" (64 KB), or "Tables: off, not loaded" (`TABLES.BIN` missing, empty, too short, too long
  or damaged, on the disk or in the cartridge). In both "off" cases the engine plays with its plain tables. The
  cartridge started from a loader such as SofaROM reads its files through a stage with no room for the sets and plays
  without them; that start was not tested with 2026.8.
- **The data loader** waits in video memory and runs once, at the start, from the text line buffer, to make room in the
  resident part for the new line. Nothing else in the program changed.

**Strength.** Measured in self-play, engine against engine, on the project's emulated machines. Both sides played
level 4 as the program plays it, 10 seconds a move on average and up to about 20 seconds for one move, without the
opening book; 500 opening lines, each played with both colours; registered before the first game, fixed at 500 game pairs
with no early stop. Against 2026.7's engine (Xaver III.1 with the correction of calcsim #4593):

| Machine | Games | Score | Elo, 95 % |
|---|---|---|---|
| MSX2 with 128 KB, Z80 at 3.58 MHz (8 mapper segments) | 1,000 | 57.0 % | +49.0 [+29.5, +68.7] |
| turbo R, R800 (16 mapper segments, 256 KB) | 1,000 | 58.75 % | +61.4 [+43.3, +79.9] |

- In both matches every game was replayed by an independent rules check without a mismatch, no pair was void, and
  Xaver IV played every searched move of all 1,000 games with its table sets in use. Its mean time a move was 0.53 %
  (128 KB) and 0.66 % (turbo R) below the old engine's.
- The harness ran the engines, not the program. Against the program itself, move by move on the NMS 8245 and the FS-A1GT,
  it chose the same move in 98.9 to 100 % of the searches.
- Not measured: 64 KB, the turbo R's Z80, the other levels, the program with its book.

**Known limits.**
- **Still open** (calcsim #4715): with a mapper the transposition table is cleared only in part when the engine starts,
  so a slot that was never written can be found with what RAM held at power-on. In the same engine on the T100 this
  changed the time of a move, not the move, in one measured game; on the MSX it is not measured. The cure of the T100 and
  the ZX Spectrum 128K 2026.4 (`FTTE`) is not in 2026.8; the matches above were played with these bytes, from zeroed memory.
- **Still open** (calcsim #4668, #4690): the two disk faults named under 2026.7 revision 2.
- The Japanese texts are machine-drafted and have not been checked by a native speaker.

Media: `calcsim-chess-msx-2026.8.dsk`, `calcsim-chess-msx-2026.8.rom`, `calcsim-chess-msx-2026.8/CHESS.BIN`.
`XAVERIV=0 sh build.sh` builds 2026.7 revision 2, byte for byte.

## 2026.7 revision 2, 20 Dec 2026: a failed disk call on a turbo R (calcsim #4657)

What a player notices: saving on a damaged disk no longer stops the program on a turbo R. Nothing changes in normal play.

- **Fixed: after a disk call that failed, the program jumped to a wrong place on machines with MSX-DOS 2**, the turbo R
  models FS-A1ST and FS-A1GT. It happened when a game was saved, loaded or exported, or a score file written, with no disk
  in the drive, on a write-protected disk when writing, and on a disk with a damaged sector.
- **2026.7 can stop for good through it.** On the FS-A1ST, started from the disk or with `CHESS.BIN`, it stayed on "saving"
  and took no more keys when a game was saved over a `GAME.SAV` whose data could not be read. The game on the board is then
  lost with the reset. From the cartridge, and on the FS-A1GT in all three starts, it came back in this case; so did
  2026.6 revision 2 in every start on both models.
- In the other tested cases the program came back, showed the right message and took keys. That was luck: what happens after
  the jump depends on the bytes that stand there. The most that was found changed in memory was one wrong byte in the table
  that widens text, until the next start.
- **Still open** (calcsim #4668): when a save over an older `GAME.SAV` fails because of a damaged sector, the older
  save is left empty and one cluster of the disk stays marked as used; after a reported disk error, save to another disk.
- **Still open** (calcsim #4690): on the FS-A1ST and the FS-A1GT, changing the disk while a save or an export finishes
  writes a directory sector of the first disk onto the second, and damages the second disk's files. Do not change the disk
  while the status says "saving". Measured in the emulator, whose drive has no disk-change signal, without the `CHESS.BIN`
  start; a real drive is untested.
- **The cause.** The disk ROM keeps the address of a cell at F325h, and the cell holds the address of the routine for an
  aborted call. The program wrote the routine's own address there (`program/src/disk.asm`). MSX-DOS 2 leaves through this
  exit whenever a disk call is aborted, so it took the routine's first two bytes for an address. MSX-DOS 1 leaves through
  another cell, which was right. Earlier versions were not tested for it.

Media: `calcsim-chess-msx-2026.7-r2.dsk`, `calcsim-chess-msx-2026.7-r2.rom`, `calcsim-chess-msx-2026.7-r2/CHESS.BIN`. The
engine Xaver III.1 and its data files are 2026.7's byte for byte, and the title still reads "2026.7".

## 2026.7, 20 Dec 2026: a level's time is an average, and keys typed early keep their SHIFT

What a player notices:

- **The time of a level is now an average, no longer a limit.** Level 4 takes about 10 seconds a move on average, and
  **a single move may take up to about twice that**, about 20 seconds. The program moves early when the move is clear
  and spends the time it saved where the choice keeps changing. The Level menu names both figures ("Level 4: 10 s
  average, up to about 20 s"), the panel the average ("Lv 4  10 s avg."), the help page the rule.
- **Fixed: a key typed while the screen was drawn could lose its SHIFT, or gain one** (calcsim #4603). SHIFT+F2 (new
  game) could change the language instead. F2 (language) with SHIFT pressed right after it could start a new game, and
  the game on the board was lost. F6 to F10, `+` on Japanese keyboards and capitals in the player's name had the same
  fault.
- **Fixed: SPACE held as "move now" could pick up a piece** (calcsim #4591).
- **Fixed: a menu opened by key could light another item than its first** (calcsim #4642). With a mouse connected, the item
  under the pointer was lit although the mouse had not been moved, and RETURN chose that one. 2026.6 revision 2 and earlier
  versions have the fault when the pointer has been left where a menu opens.
- **`+` (forward) is quick at any point of a game** (calcsim #4589). At move 30 it took up to 22 seconds on the NMS 8245,
  now about a quarter of a second. `-` (back) still rebuilds the game from its first move.
- **Anyone with a version before 2026.6 revision 2 is advised to update.** A correction that came with that revision is in
  2026.7 too (calcsim #4593): in earlier versions, leftover values in memory could end a search early, in rare cases with
  another, still legal move. In a test with random memory contents, 1 of 480 searches of 2026.6 showed it; it was not seen
  in a game.

Media: `calcsim-chess-msx-2026.7.dsk`, `calcsim-chess-msx-2026.7.rom`, `calcsim-chess-msx-2026.7/CHESS.BIN`. The engine
Xaver III.1 and its data files are 2026.6 revision 2's byte for byte.

- **Strength.** In self-play at 10 seconds a move on a 128 KB MSX2's Z80, the average levels scored +52.6 Elo
  [+27.6, +78.3] (95 %) against the same engine with a fixed limit, over 266 game pairs at the stop of a sequential test
  registered before its first game. A figure at an early stop tends to be too high. The average side used 0.3 % more time.
  Both sides ran 2026.6's engine, without revision 2's 4 changed bytes. The turbo R's R800 and the other levels were not
  matched.
- **The rule.** The program keeps an account of the time its moves save and lends an eighth of it to the next move, the rule
  of CalcSim Chess C64's and the ZX Spectrum program's average levels (`program/src/avg.asm`). The engine has had its half
  of the rule, the stop between two iterations when the move is settled, since 2026.2; the program did not ask for it. The
  longest single move is twice the level's time, plus the time until the engine looks at the clock again. The hint keeps
  its limit of half the level's time.
- **SHIFT.** Keys typed into a drawing wait in a queue, and the program looked at SHIFT only when it took a key out. SHIFT is
  now noted with the key at the moment it goes down (`KQPUT`, `KGSH`).
- **SPACE.** During a search the program looks at SPACE alone, so a SPACE still down when the search ended counted as a new
  press. It is now ignored until it is released (`THKEND`).
- **Forward** plays the next recorded move on the position that is there (`STEPFWD`); up to 2026.6 it rebuilt the game from
  move 1. The engine keeps no moves to undo, so "back" cannot do the same.
- **Texts.** With two players the panel shows "2P" in place of the average. The space before the sound-off arrow is one
  column narrower, and "F3" moved one line down on the help page. The longer texts would not have fitted the language
  tables' place in video memory; a text that is the end of another one now shares its bytes, which saves about 400 bytes
  (`program/tools/strings.py`, `shared_tails`).
- **The Japanese texts, the new ones included, are machine-drafted and have not been checked by a native speaker.**
- **Room.** The new code lies in memory behind the board's copy, because the program's resident part is full: it waits in
  video memory while the files load and is then copied to its place (`AVPUT`, `main.asm`). The resident part ends at C000h,
  its limit: 8 bytes are left in front of the last tables, and 8 in the page-0 block of the frame interrupt. A longer
  addition needs space first; the build stops when either limit is passed.
- `AVGLV=0 sh build.sh` builds 2026.6 revision 2 byte for byte, without the fixes named above.
- **Known limits:**
  - The keyboard is read once a frame. A key let go and pressed again between two readings counts as one press; F2 and then
    SHIFT+F2 that fast change the language once and start no new game. 2026.6 revision 2 does the same.
  - During a search only SPACE is looked at; other keys pressed then have no effect.

## 2026.6 revision 2, 20 Dec 2026: two faults with memory that is not empty at the start (calcsim #4557, #4593)

All three media are revision 2 (`calcsim-chess-msx-2026.6-r2.dsk`, `calcsim-chess-msx-2026.6-r2.rom`,
`calcsim-chess-msx-2026.6-r2/CHESS.BIN`). The engine Xaver III.1 is changed in 4 bytes (`FTTOB` below) and the program in
13; its data files and the language tables are 2026.6's byte for byte. The title still reads "2026.6".

- **Fixed: until the program's first search, captures could be missing from the list of legal moves.** One byte of the
  engine's memory (`QSTG`, the stage of the move generator) was set only by a search. When memory was not empty at the
  start and the byte was not 0:
  - a legal capture was refused, with two players or against the opening book's replies (1.d4 d6 2.c4 e5 3.dxe5);
  - the program's own first search did not see its captures: after 1.e4 c5 2.d4 it played 2...d5 instead of
    2...cxd4 (NMS 8245 and FS-A1ST, random memory at power-on).
  - The first search of any kind, a hint included, cured it until the next start. 2026.1 to 2026.6 have the fault. The
    earlier tests started from an emulator's zeroed memory, where it cannot show.
- **Fixed in the engine: a leftover table move could make it jump to address 0.** The transposition table's memory is
  not cleared whole, so a slot never written can offer a move from a square off the board. Of 3,670,016 such values
  tried on 56 positions, 933,226 made 2026.6's engine jump to 0000h; with the cure none did. It was not seen in a
  game. The games ran in emulated memory that is empty at the start, where the case cannot arise. The move generator's
  two table entries for "no piece" now lead to a return (`xaver/engine/src/tables.asm`, `GTAB`, option `FTTOB`); no
  other byte changes. Played through both engines, 21 recorded games gave the same answers, search trees and memory
  after every search (Z80, 128 KB of mapper memory); on the turbo R's processor 37 positions were compared, no whole
  games.
- The program now clears the byte `QSTG` once, after it has started the engine (`program/src/engapi.asm`, `ENGSTART`). One
  16-bit store in place of two 8-bit ones makes the room.
- **Checked:** with random memory at power-on, all three media take the capture on the NMS 8245, HX-34, FS-A1WSX,
  FS-A1ST and FS-A1GT. In four games of up to 14 moves against scripted moves (two on the NMS 8245, two on
  the FS-A1ST) the program's replies and depths equal those of 2026.6 in zeroed memory, and the node counts in 37 of
  38 timed searches; one search on the FS-A1ST stopped 64 nodes earlier (6,721 against 6,785).
- **Known points, as in 2026.6:**
  - SPACE held a little longer than needed for "move now" picks up the piece under the cursor after the reply; ESC puts
    it back (calcsim #4591).
  - "Forward" and "back" rebuild the game from its first move, which takes over 10 s late in a long game on the Z80
    (calcsim #4589).

## 2026.6, 19 Dec 2026: the engine Xaver III.1

All three media are new (`calcsim-chess-msx-2026.6.dsk`, `calcsim-chess-msx-2026.6.rom`,
`calcsim-chess-msx-2026.6/CHESS.BIN`). The engine is **Xaver III.1**. The program changes only in its name strings
(the title, the help page and the PGN tag read "2026.6" and "Xaver III.1"), and it drops one jump that only fell
through to the next instruction (`program/src/game.asm`, before `CLRDRAW`). With the longer name and the jump, the
resident part ended at C010h, 16 bytes into the game buffers (its end is aligned to 16 bytes); without the jump it
ends exactly at `GAMEBUF` (C000h), with no byte to spare. One engine serves the MSX2's Z80 and the turbo R's R800, as
before; it lives in `../../xaver/`.

Xaver III.1 is Xaver III with four changes (`xaver/engine/src/core.asm`, the option set `XV 4`, the default). Each one
was kept after its own test against Xaver III in self-play at equal time on a 128 KB MSX2 model (Z80, 3.58 MHz).
Every Elo interval in this entry is a 95 % interval computed in one way from the raw game records (the variance of
the game pairs' scores):

- **New: losing captures after the quiet moves** (`FSEEO`). At a full-width node a capture that loses material by
  the static exchange evaluation is searched after the quiet moves instead of before them. At 10 seconds a move its
  sequential test (bounds [0, 10] Elo) stopped with H1 at +19.6 [+5.9, +33.5] (1,470 games); the whole run, 1,000
  game pairs (2,000 games), gave +17.6 [+5.6, +29.5]. It costs about 3 % more Z80 time a node.
- **New: faster attack, exchange and check tests, the same trees** (`FSPD2`: `FAKK`, `FSEG`, `FCKD`).
  - `FAKK`: the attack test asks whether the other king attacks a square with one table look-up instead of eight
    steps.
  - `FSEG`: the exchange evaluation finds the next attacker by looking outward from the target square.
  - `FCKD`: the check test judges a pawn's double step and a promotion itself.
  - On 36 test positions and 1,000 positions from games, 2,048 nodes each, Xaver III.1 with and without them gives the
    same move, score, depth, node count and tree fingerprint, on the Z80 and the R800. With them it needs 2.6 % (Z80)
    and 3.1 % (R800) less time a node on the game positions, and 4.4 % and 5.1 % less on the test positions.
- **New: the root's avoid list** (`FAVD`, `xaver/engine/src/avoid.asm`). The list is in `xaver/engine/data/avoid.txt`,
  and `xaver/engine/tools/avoidgen.py` turns it into `src/avtab.asm`.
  - It holds 29 (position, move) pairs. Each move was the first error in two or more lost games of the program's bot
    on Lichess (353 games analysed). In exactly those positions the move is taken out of the root moves, unless it is
    the only legal move. That includes a book move: after 1.e4 d5 the book's 2.Nf3, the first error of 14 games, is
    not played, and the engine searches instead.
  - Positions not on the list give the same move, depth and node count as before. The list check costs about 3,300
    to 3,500 Z80 T-states a move and nothing a node.
  - It was adopted as a non-regression, not as an Elo gain: it removes recurring first errors of the bot's lost games
    (at 2,048 nodes on the Z80 Xaver III.1 avoids all 29 listed moves; Xaver III, without the list, avoids 16), and
    two tests measured no loss of strength. Both were registered non-regression sequential tests (bounds [-3, 1] Elo)
    at 10 seconds a move on the same build, whose list held the first 28 entries (the 29th came from the same
    analysis afterwards):
    - the first: -2.0 [-5.6, +1.7] over 1,400 games, no verdict at its cap of 700 game pairs;
    - the second, on other opening lines with a cap of 2,000 pairs: H1 (no regression) at its stop, +0.6 [-2.2, +3.4]
      over 1,726 games; the 658 games played after the stop gave -2.6 [-6.1, +0.8], its 2,384 games together -0.3
      [-2.5, +1.9];
    - all 3,784 games of both tests: -0.9 [-2.9, +1.0].

    The list never acted in those games: a listed position arose only inside the fixed opening lines, never at an
    engine's move.
- **New: the K+P v K bitbase inside the search** (`FKPS`, `xaver/engine/src/kpk.asm`). Below an end-game root of
  PHASE 4 or less (a rook each, or two minor pieces each, at most), every K+P v K node of the search takes its value
  from the bitbase, not only a K+P v K root. At 10 seconds a move from end-game starts its sequential test stopped at
  +7.7 [+2.2, +13.2] (904 games). The whole run, 2,000 game pairs (lines 0-1999), gave +4.3 [+1.8, +6.9] over 3,998
  games: one pair (line 460) is void under the harness's rule, set before the test, because a move was refused in its
  second game.
- **Measured, Xaver III.1 against Xaver III, Elo with its 95 % interval.** Self-play in the project's cycle-counting
  harness, 10 seconds a move of emulated machine time, no book, game pairs with colours exchanged. Every game was
  refereed move by move by python-chess. Each test was registered with its opening lines, budgets and fixed number
  of games before its first game, on opening lines no earlier test had played:

  | Machine | Games | Score | Elo |
  |---|---|---|---|
  | MSX2, Z80, 128 KB | 2,000 | 0.526 | +18.1 [+5.7, +30.5] |
  | turbo R, R800, 256 KB | 600 | 0.510 | +6.9 [-15.4, +29.4] |

  No run of 1,000 unplayed opening lines was left, so the Z80 test was registered as two parts on two runs of lines
  (808 and 192 game pairs) and pooled as planned. The parts gave +20.0 [+6.2, +33.9] (1,616 games) and +10.0
  [-18.6, +38.7] (384 games); pooled, +18.1 [+5.7, +30.5] over 2,000 games. Both tests are fixed samples, read once
  at their planned size, not sequential verdicts. The turbo R test is inconclusive at its size: its interval holds
  both zero and the Z80 result. These are self-play results on Xaver's own scale; they say nothing direct about the
  strength against another program.
- **Cost a node.** In the Z80's 10-second games Xaver III.1 spent 14,712 T-states a node against Xaver III's 14,623
  (+0.6 %): `FSEEO`'s cost is nearly all paid back by `FSPD2`. It searched 2,333 nodes a move against 2,349 and
  reached a mean depth of 4.04 plies against 4.02. In the R800's games it spent 5,209 cycles a node against 5,147
  (+1.2 %) and searched 13,293 nodes a move against 13,469; both reached a mean depth of 6.06 plies.
- **Xaver III, II and 1 stay buildable byte for byte:** `-DXV=3` assembles Xaver III (sha256 `2e95a4e7...`), `-DXV=2`
  Xaver II and `-DXV=1` Xaver 1; `xaver/build.sh` checks every engine against `xaver/engine/SIGNATURES`. The depth-4
  gate set takes 87,475 nodes with Xaver III.1 (Xaver III: 96,320), because `FSEEO` changes the trees.
- **Tested in this cycle, not adopted:**
  - a check extension only for checks not lost by exchange: at 10 seconds a move its sequential test stopped with H0
    at -4.1 [-15.0, +6.7] (1,510 games); the whole run, 1,000 game pairs (2,000 games), gave +2.6 [-6.9, +12.1],
    no gain shown;
  - for errors just beyond the horizon, a one-reply extension, a check extension capped per line, and quiet checks
    searched at futile nodes. On 168 such positions from lost games none of them avoided the error in more than one
    position more than Xaver III did, at 2,048 or at 16,384 nodes, so none was played. More depth did help: Xaver III
    itself avoided 66 of the 168 at 2,048 nodes and 89 at 16,384;
  - in the end game, a draw scaling, a rook behind a passed pawn, doubled passed-pawn values and an extension for a
    pawn reaching the seventh rank. None of them passed its test;
  - under the engine's average-time manager, a longer soft limit when the best move changed and in the end game:
    -36.7 from normal openings and -16.4 from end-game starts; the end-game part alone -29.6;
  - a pawn hash for the passed-pawn term, and a form of it without a table. The second was 0.9 % faster a node but
    did not fit beside the four changes above.

## 2026.5, 19 Dec 2026: the engine Xaver III

All three media are new (`calcsim-chess-msx-2026.5.dsk`, `calcsim-chess-msx-2026.5.rom`,
`calcsim-chess-msx-2026.5/CHESS.BIN`). The engine is **Xaver III**; the program changes only in its name strings
(the title, the help page and the PGN tag read "2026.5" and "Xaver III"). One engine serves the MSX2's Z80 and the
turbo R's R800, as before.

- **New: Xaver III searched the same trees as Xaver II in every one of 1,036 test positions at 2,048 nodes, in a
  fifth to a quarter less time a node in game positions (Z80 -23 to -24 %, R800 -20 to -22 %)**
  (`engine/src/core.asm`, the option set `XV 3`, the default: Xaver II's options, the fourteen speed options of
  `FSPEED` and the layout `FOVL`). On 36 test positions and on 1,000 positions taken from games, 2,048 nodes each,
  Xaver III gives Xaver II's move, score, depth and node count and the same tree fingerprint (at every node the ply,
  the depth, the window and the move, at full-width nodes the position key), on the Z80 and on the R800; Z80 and R800
  search node for node alike at the same table size; the depth-4 gate set takes 96,320 nodes, as with Xaver II. The
  playing strength at a fixed number of nodes is therefore Xaver II's, and every gain at equal time comes from speed.
  The speed options, each checked on its own against that fingerprint:
  - `FPPX`, `FPPF`, `FPPL`, `FPPS`: the passed-pawn term is kept across captures that leave the pawns alone, its
    recompute scans only the slots that hold pawns once, with per-file masks of the furthest advance, and its
    side-to-move key counts only in pawn endings, the one place it is read. Before, the recompute alone was 17 % of a
    node in the positions games reach.
  - `FKEV`: the kings' table values live in the evaluation's value pages, so the evaluation no longer looks them up.
  - `FEVI`: the evaluation calls the fifty-move term only when the half-move clock is above 0, and negates for
    Black inline.
  - `FMK1`: one ply from the horizon, a move that leaves the half-move clock below 3 is made without updating the
    position key, which the search below it does not read in that case.
  - `FGCU`, `FGCJ`: the capture generator's loop over the piece slots unrolled, its handlers reached through a table
    of jumps.
  - `FSEU`: the static exchange evaluation's walk over the attackers unrolled; it tests the direction before the
    piece's code.
  - `F88`: the attack tests read the board's off-board marker instead of testing the square's index.
  - `FATK`: the attack test skips the knight steps and the rays of piece kinds the attacking side no longer has.
  - `FTHV`: the threat test of 2026.4's `FTHR` stores the victim's square only for a piece the mover can reach.
  - `FEVF`: in check, a move that cannot end the check (22 % of the moves made in Xaver II) is skipped before it is
    made.
- **New: room for the next changes** (`FOVL`, `engine/src/ovl.asm`). The engine's code must fit below 3000h; Xaver II
  left 370 bytes there, Xaver III leaves 914, with every speed option in. The opening book's walker and the bitbase
  probe now run from two pages of the key tables that only the evaluation's set-up reads (3400h and 3C00h; the
  piece-square source tables they held travel in the file's tail and are copied for that one read). The principal
  variation walk, the insufficient-material test and the game state run from the top of the search's undo area
  (5280h-53FFh), above the records the deepest search can use, copied there at ENG_INIT. No code moves into a
  mapper segment: the engine still plays on machines that give it none. The engine file grows from 15,360 to 16,128
  bytes (0100h-3FFFh) and ENG_INIT takes 20,296 T-states more (a third of a frame); the search's time a node does
  not change with this layout alone.
- **Measured, Elo with its 95 % interval** (self-play in the project's cycle-counting harness, 10 seconds a move of
  emulated machine time, no book, game pairs with colours exchanged, every game refereed move by move by
  python-chess; registered with its opening lines, budgets and stop rule before its first game, fixed number of
  games):

  | Test | Machine | Games | Score | Elo |
  |---|---|---|---|---|
  | Xaver III v Xaver II | MSX2, Z80, 128 KB | 2,000 | 0.586 | +60.2 [+47.7, +72.8] |
  | Xaver III v Xaver II | turbo R, R800, 256 KB | 598 | 0.591 | +64.0 [+40.6, +88.1] |
  | Xaver III v Xaver 1 | MSX2, Z80, 128 KB | 1,000 | 0.692 | +140.6 [+121.3, +160.8] |

  The opening lines of these tests had been played by no earlier test. The turbo R test was registered with 600
  games; one pair is void because a game reached the 400-ply limit that applies to both engines. An earlier build
  with ten of the fourteen speed options (without `FTHV`, `FEVF`, `FEVI`, `FGCJ` and the vector-first test of `FSEU`)
  scored +47.2 [+27.3, +67.3] against Xaver II at 10 seconds on the Z80 (800 games). These are self-play results:
  they measure Xaver III against its predecessors on one scale and say nothing direct about the strength against
  another program. Nor do they add up: Xaver II's +30.0 against Xaver 1 (2026.4) and Xaver III's +60.2 against Xaver
  II are less than the +140.6 measured directly, by more than their intervals allow; the cause is not established,
  and the direct test is the figure for Xaver III against Xaver 1. In its games Xaver 1 spent 17,783 Z80 T-states a
  node and reached 3.78 plies, Xaver III 14,545 and 3.95.
- **Cost a node,** in T-states of the Z80 and cycles of the R800:

  | Measure | Z80, Xaver II → Xaver III | R800, Xaver II → Xaver III |
  |---|---|---|
  | in the 10-second games above (R800: all 600 games) | 18,927 → 14,568 (-23.0 %) | 6,386 → 5,132 (-19.6 %) |
  | 1,000 positions from games, 2,048 nodes each | 19,535 → 14,789 (-24.3 %) | 6,802 → 5,322 (-21.8 %) |
  | 36 test positions, 2,048 nodes each | 16,269 → 14,375 (-11.6 %) | 5,702 → 5,169 (-9.4 %) |

  In the Z80's 10-second games Xaver III searched 2,350 nodes a move against 1,825 and reached a mean depth of 4.02
  plies against 3.71; in the R800's (all 600 games, the void pair included), 13,469 nodes against 10,879 and 6.09
  plies against 5.83.
- **Xaver II and Xaver 1 stay buildable byte for byte:** `-DXV=2` assembles Xaver II (sha256 `b3163348...`) and
  `-DXV=1` Xaver 1 (`171b6130...`); `build.sh` checks all three engines against `engine/SIGNATURES`.
- **Tested in this cycle, not adopted:** a fork term in the quiescence's stand-pat score (+0.9 [-8.8, +10.5] at
  2,048 nodes, 2,000 games), a penalty for an early queen move (+2.8 [-4.4, +10.0], 2,000 games), null-move pruning
  from depth 3 (-3.0 [-16.1, +10.2], 1,998 games); for the turbo R, at 16,384 nodes a move, a larger transposition
  table (-0.6 [-22.4, +21.3], 600 games), a deeper null-move reduction from depth 6 (+5.8 [-7.9, +19.5], 1,198
  games), late-move pruning, a transposition-table probe in the quiescence and history aging (each stopped with a
  negative estimate); two new opening books, one chosen with a stronger engine's help and one by Xaver II's own
  deeper search (-3.6 [-12.3, +5.0] and -12.5 [-22.3, -2.8] against the 2026.1 book at 10 seconds a move on the
  Z80, 2,000 games each). The 2026.1 book stays.
- **Checked:** perft, the incremental key and score against a recomputation, the undo, repetition, key-collision,
  table, bitbase, API and soft-stop tests; the three media started on an emulated Philips NMS 8245 (MSX2) and
  Panasonic FS-A1ST (turbo R) in the project's MSX core, each playing two engine moves from a typed opening; the 17
  cases of `tests/openmsx/blackbox.py` on the 2026.5 cartridge.

## 2026.4 revision 2, 18 Dec 2026: the help page's heading clear of the name line

All three media are revision 2 (`calcsim-chess-msx-2026.4-r2.dsk`, `calcsim-chess-msx-2026.4-r2.rom`,
`calcsim-chess-msx-2026.4-r2/CHESS.BIN`). The engine Xaver II and its data are 2026.4's byte for byte, and so is the
program's code (CHESSMSX.BIN of the disk and of the cartridge); only the language tables changed. The title still
reads "2026.4".

- **Fixed: the help page's heading ran under the name line in German (calcsim #4440).** The help page (F8) has its
  heading at the left of its first row and the program's name line at the right. 2026.4 lengthened the name line by
  one character ("Xaver 1" to "Xaver II"), and in German "Tasten und Maus" then ran 5 pixels under "CalcSim Chess
  MSX – 2026.4 Xaver II", which covered the "s" of "Maus". In English "Keys and mouse" left 4 pixels, less than a
  space, and the two read as one; in Japanese "キーとマウス" left 2.
  - The heading is now the menu bar's own word for the page: "Help", "Hilfe", "ヘルプ"
    (half-width kana "ﾍﾙﾌﾟ" without a Kanji ROM). That leaves 74 (Japanese) to 108 pixels before the name line; a name longer by one
    more character ("Xaver III") would still fit. No new translation was needed.
  - **Build guard:** `strings.py` (`check_help_title`) reads the name line from `panel.asm` and measures the heading
    on the program's font in English, German, Japanese with the Kanji ROM and in half-width kana. The build stops
    unless one Latin space (7 pixels) is left before the name line, and also when a help line runs past the page's
    right margin (pixel 496; the widest, German "Pfeile: Cursor   SPACE/RETURN: aufnehmen, absetzen", ends at 492).
    `tests/test_help_title.py` holds the check to the measured 2026.4 row; `msx/build.sh` runs it.
  - Measured on the project's headless MSX driver: the help page in all three languages on the FS-A1GT (Kanji ROM)
    and on the NMS 8245 (Japanese in kana) is clear of the name line; revision 1's German row on the FS-A1GT shows the
    overlap.

## 2026.4, 18 Dec 2026: the engine Xaver II

All three media are new (`calcsim-chess-msx-2026.4.dsk`, `calcsim-chess-msx-2026.4.rom`,
`calcsim-chess-msx-2026.4/CHESS.BIN`). The engine is **Xaver II**; the program changes only in its name strings
(the title, the help page and the PGN tag read "2026.4" and "Xaver II"). One engine serves the MSX2's Z80 and the
turbo R's R800, as before.

- **New: Xaver II is Xaver 1 with five options and one code layout** (`engine/src/core.asm`, the option set `XV 2`,
  the default). Each change set was kept only after a sequential test (PSTV 2 + FPPK + PEND 3 as one package; FPPC
  inside the 10 s package; FCOLD is node-identical by gate): a sequential probability ratio test (SPRT, bounds
  [0, 10] Elo, alpha = beta = 0.05, game pairs with colours exchanged) against Xaver 1's search on a 128 KB MSX2
  (Z80 at 3.58 MHz, 8 mapper segments, no book), played in the project's cycle-counting harness and refereed move
  by move by python-chess:
  - `PSTV 2`: a king-side pawn shield in the middle-game pawn table (a pawn on g3 -12 centipawns, on g4, g5, h4 or
    h5 -20; mirrored for Black). Data only.
  - `FPPK`: in the end game, both kings' distances to each passed pawn's stop square (`ppk.asm`).
  - `PEND 3`: pawn endings: each pawn more earns 64 centipawns, and a passed pawn the defending king cannot catch
    (the rule of the square, the side to move counted) 512.
  - `FPPC`: FPPK's passers and pawn part kept between evaluations, so that a change of king squares or of the side
    to move costs only the king terms. The same values on every position, 6.0 % fewer Z80 T-states a node on
    identical searches.
  - `FTHR`: late-move reductions leave a quiet move unreduced when it threatens a winning capture (`THRT`,
    `search.asm`; the static exchange evaluation decides "winning").
  - `FCOLD`: code that runs only between moves (THINK's set-up, the legal-move list, the bitbase's set-up, PERFT and
    ENG_PLAY) moves to 4C00h-4DFFh (`cold.asm`), copied there at ENG_INIT, so that FTHR fits below 3000h.
- **Measured, each against Xaver 1's search, Elo with its 95 % interval:**

  | Test | Budget a move | Games | Score | Elo | Verdict |
  |---|---|---|---|---|---|
  | PSTV 2 + FPPK + PEND 3 | 2,048 nodes | 478 | 0.572 | +50.5 [+26.2, +75.3] | H1 |
  | PSTV 2 + FPPK + PEND 3 + FPPC | 10 s of Z80 time | 1,110 | 0.540 | +27.6 [+10.5, +44.8] | H1 |
  | FTHR | 2,048 nodes | 1,106 | 0.542 | +29.0 [+11.3, +46.8] | H1 |
  | FTHR | 10 s of Z80 time | 1,200 | 0.540 | +27.6 [+10.4, +44.9] | H1 |
  | Xaver II (all of the above) | 2,048 nodes | 400 | 0.593 | +65.0 [+37.1, +93.8] | H1 |
  | Xaver II, other opening lines | 2,048 nodes | 452 | 0.592 | +64.5 [+36.3, +93.6] | H1 |
  | Xaver II | 10 s of Z80 time | 2,000 | 0.543 | +30.0 [+16.9, +43.1] | fixed n, no SPRT |
  | Xaver II | 10 s of R800 time (turbo R, 256 KB) | 400 | 0.554 | +37.5 [+9.0, +66.5] | fixed n, no SPRT |

  Every match was registered with its opening lines, budgets and stop rule before its first game. The other three
  Xaver II rows share their opening lines with the second row's test, which helped select the evaluation options,
  so they may lean slightly in Xaver II's favour; the row "other opening lines" repeats the fixed-node test on lines
  no earlier test had played. These are self-play results: they measure Xaver II against Xaver 1, on one scale,
  and say nothing direct about the strength against another program.
- **Cost a node.** Xaver II spends more time a node than Xaver 1, mostly for FTHR's threat test and the end-game
  terms: in the 2,048-node games 19,659 against 18,649 Z80 T-states a node (+5.4 %), in the 10-second games 18,905
  against 17,882 (+5.7 %, and 0.09 plies less depth on average); in the R800's 10-second games 6,304 against 5,922
  cycles (+6.5 %, 0.21 plies less); on the depth-4 gate set's first 2,048 nodes of each of the 36 positions 16,196
  against 15,385 T-states (+5.3 %) on the Z80 and 5,675 against 5,401 cycles (+5.1 %) on the R800. The equal-time
  rows above include that cost.
- **Xaver 1 stays buildable byte for byte:** `-DXV=1` assembles it (sha256 `171b6130...`), and `build.sh` now checks
  both engines against `engine/SIGNATURES`. Any other choice of the options names itself "Xaver dev".
- **Built, tested at the gates, not adopted** (off by default, flags in `core.asm`): `FLMP` (late-move pruning),
  `FQTT` (the transposition table probed in the quiescence), `FSEEO` (losing captures after the quiet moves).
- **Program:** the name "Xaver II" took the resident part one byte past BDF0h, where the 16-byte alignment of the
  next table would have pushed its end past C000h; a `JP SPRHIDE` to the next instruction (`program/src/vdp.asm`)
  now falls through instead, and the resident part ends at C000h again in all three editions.
- **Checked:** perft, the API and undo tests, Z80 and R800 searching node for node alike, the soft stop; the three
  media started on an emulated Philips NMS 8245 (MSX2) and Panasonic FS-A1ST (turbo R) in the project's MSX core,
  each playing two engine moves from a typed opening; the 17 cases of `tests/openmsx/blackbox.py`.

## 2026.3 revision 5, 18 Dec 2026: castling by mouse drag; the status line keeps inside its box

All three media are revision 5 (`calcsim-chess-msx-2026.3-r5.dsk`, `calcsim-chess-msx-2026.3-r5.rom`,
`calcsim-chess-msx-2026.3-r5/CHESS.BIN`). The engine Xaver 1 and its data are 2026.3's byte for byte, and the title
still reads "2026.3". Both faults were reported from real machines: a turbo R FS-A1ST with a Carnivore2 and a PS/2
mouse adapter (also with an original MSX mouse), and a Philips MSX2.

- **Fixed: a mouse drag onto rank 1 never dropped the piece (calcsim #4412).** In the reported position (1.e4 c5
  2.d3 d5 3.Be2 e5 4.Nf3 Nc6, White to move) the king dragged to g1 went back to e1; with the cursor keys O-O
  worked.
  - Measured in openMSX 20.0 used as a black box (FS-A1ST, the mouse driven at the program's interface right
    after MSREAD): revision 4 never castles White by drag, O-O or O-O-O, with the board turned or not. Every
    other drag onto rank 1 fails the same way (Bc4-f1). Castling by clicks works in revision 4.
  - Cause: MSPOLL kept the square the button was pressed on in B across PT2SQ, which returns the pointer's column
    in B. The release square was thus compared with its own file, equal exactly on rank 1, and every release there
    counted as a click on the pressed square. The code dates from 2026.1.
  - A second fault of the same comparison: a second click on a picked-up piece is meant to put it back. Off rank 1
    the release came as a drop onto the same square, which does nothing, so the piece stayed up.
  - MSPOLL now compares the release square with MSDOWN in memory, and B carries the release square for the click
    and the drop alike (7 bytes shorter). Revision 5 castles by drag and by clicks, both sides and both colours,
    with the board turned or not, and a second click puts a piece back on every rank.
  - Castling is the king's move to g1 or c1 (g8, c8), the square the program marks. A king dropped on its own rook
    is an illegal move here, as before.
- **Fixed: the status line ran past its box (calcsim #4413).** The box is 164 pixels wide and cuts off whatever
  runs past its edge, mid-glyph.
  - After the computer's move the status word was followed by its search depth and its move, whatever the room:
    "Your move" with depth 12 and Nbxd7+ ends at pixel 204. These are now drawn only where both fit, else the move
    alone, else neither (SFIT in `program/src/panel.asm`, with a 4-pixel margin on the right, as on the left).
  - Seven lines did not fit on their own (widths in pixels, 156 fit): German "Kein erlaubter Zug" (170) is now
    "Kein gültiger Zug", "Tipp: RETURN spielt ihn" (199) "RETURN spielt ihn", "Ergebnis gesichert" (166) "Bilanz
    gesichert"; English "Hint: RETURN plays it" (183) "RETURN plays it"; Japanese with the Kanji ROM, 24 pixels a
    character, "ヒント:RETURNで指す" (213) "RETURNで指す", "ディスクエラー" (168) "ディスク異常", and "ステイルメイト" (168) the
    half-width "ｽﾃｲﾙﾒｲﾄ". The half-width kana line for the hint follows ("RETURNﾃﾞ ｻｽ").
  - `program/tools/strings.py` now measures every status line on the program's font in all three languages and
    both Japanese tables and stops the build on one wider than the box. The Japanese review sheet's limit for a
    panel line is corrected from 7 full-width characters to 6.
  - Measured in openMSX's video memory: in revision 4 the box's last 4 pixels held ink in 6 of 8 cases (English and
    German depth and move, the German illegal-move line, the Japanese hint line); in revision 5 in none.
- **New: tests.** `tests/test_status_lines.py` (unittest, run by `../build.sh`) holds the status-line check to the
  measured lines of revision 4. `tests/openmsx/blackbox.py` plays 17 cases in openMSX used as a black box (the
  castling matrix, the drag onto rank 1, the put-back, the status box's edge) and checks the machine's memory and
  video memory: revision 5 passes all 17, revision 4 five. It needs openMSX and the FS-A1ST's ROMs and is not run
  in CI.
- Unchanged and measured again in openMSX: the disk and CHESS.BIN start on the FS-A1ST and play from the book;
  the cartridge starts from SofaROM `/D0` and `/D14` (Carnivore2) on the FS-A1ST and `/D1` on the FS-A1GT, loads its
  bitbases and plays from the book.
- The resident part still ends at C000h to the byte on the disk and in CHESS.BIN (5 bytes free on the cartridge).
  `build.sh` writes the three revision-5 media (`SOURCE_DATE_EPOCH` 1797552000, 18 Dec 2026); the earlier images
  stay in `../images`.

## 2026.3 cartridge revision 4, 17 Dec 2026: the cartridge also runs from SofaROM's "Memory mapper" device

Only the cartridge changes (`calcsim-chess-msx-2026.3-r4.rom`). The disk and CHESS.BIN are revision 3's byte for
byte, and so are the engine Xaver 1 and its data; the title still reads "2026.3".

- **Fixed: SofaROM's "Memory mapper" device (calcsim#4361).** This device is also SofaROM's choice for
  "turboR mapper" on a 256 KB turbo R. Revision 3 started there but stopped at the title or before it.
  - Measured in openMSX 20.0 used as a black box (SofaROM 3.2 under Nextor 2.1).
  - SofaROM keeps the cartridge in the machine's own memory mapper and reads its banks from the disk while the
    program runs. Its bank cache is in segments 4 and up, and MSX-DOS 2 has no free segment left: the mapper
    routines answer "0 free" with every SofaROM device.
  - The program needs that memory for its engine. The engine's copy to 0100h took the TPA's page 0, and the next
    bank SofaROM read from the disk never arrived.
  - After a loader's start the cartridge therefore reads everything it needs while the loader still works: the
    engine, the bitbase and the book, 41 KB, go into VRAM page 1 (`program/src/fshim.asm` gives the map). This
    happens at the engine's open, before anything is written to RAM.
  - Only then does it take the memory: the program moves into the TPA's page-2 segment, the engine gets the TPA's
    page 0 and page 1, and its table probes segments 4 and up, as on a machine without MSX-DOS 2. From then on the
    three data files are read from VRAM, and DATLOAD checks their length and sum as for a disk.
- **After a loader's start, saving answers "No disk drive".** The loader's memory is gone by then, and with it
  possibly the disk system's segments, so the disk is not called. A start by the BIOS (a flash cartridge without a
  loader, a real cartridge) saves as before.
- **Measured in openMSX:** the game comes up and plays 1.e4 c5 2.Ne2 Nc6 from the book. The bitbase tables lie
  byte for byte in the engine's segments, and the engine reports both loaded. This holds with SofaROM `/D0` (also
  `/O0` and `/O2`) on the 256 KB FS-A1ST, `/D0` and `/D1` on the FS-A1GT, `/D14` (Carnivore2) on the FS-A1ST and
  the FS-A1WSX (MSX2+), and `/D0` on the FS-A1WSX.
- **The BIOS's start is unchanged** (the project's core, NMS 8245, FS-A1WSX, FS-A1ST on R800 and Z80).
  - TAKEOVR and the title's wait come on the same frames as with revision 3; the program's palette comes one frame
    later on three of the five rows.
  - A disk whose AUTOEXEC.BAS never ends keeps its turn.
  - GAME.SAV is written to disk.
  - C-BIOS, a second 1 MB mapper, a Nextor IDE and an expanded slot start as before.
  - The V9958's R#25-R#27 are cleared.

## 2026.3 revision 3, 17 Dec 2026: the cartridge starts from a loader; VRAM writes spaced for real chips

All three media are revision 3 (`calcsim-chess-msx-2026.3-r3.dsk`, `calcsim-chess-msx-2026.3-r3.rom`,
`calcsim-chess-msx-2026.3-r3/CHESS.BIN`). The engine Xaver 1 and its data are 2026.3's byte for byte, and the title
still reads "2026.3".

- **Fixed: the cartridge did not start from SofaROM (calcsim #4359).** It was reported from real machines, a turbo R
  FS-A1ST and a Sanyo FD-70, where SofaROM 3.2 loaded it through a Carnivore2, a Carnivore2+ and an MSXpico.
  Nothing started, and one machine held a still screen. SofaROM calls a cartridge's INIT with the address of the
  hook H.STKE as INIT's return, so a cartridge that returns from INIT runs H.STKE next, as after the BIOS's slot
  scan. The cartridge returned and waited for BASIC's first "Ok" (H.READ), which never comes under a loader. H.STKE
  held a RET, which took the loader's own data for a return address. INIT now recognises this start: when H.STKE's
  address is among the 16 words above its return address, it starts the program at once. The BIOS's start is
  unchanged.
  - Measured with SofaROM 3.2 under Nextor 2.1, in openMSX 20.0 used as a black box.
    - With the device "Carnivore 2 - RAM", which SofaROM picks when a Carnivore2 is present: revision 2 stays on
      an empty screen on the FS-A1ST and on the FS-A1WSX (an MSX2+ like the FD-70). Revision 3 shows the title
      and the game on both (R800 on the FS-A1ST).
    - The same start, rebuilt on the project's core as INIT called through CALSLT with H.STKE's address pushed,
      shows the same result. It also covers the NMS 8245 and the FS-A1ST on the Z80, and a game saved to disk
      afterwards.
- **Known: SofaROM's RAM devices** ("turboR mapper", "Memory mapper") still do not run the cartridge. They hold
  the cartridge in the machine's own memory mapper, the one the program needs for itself, and SofaROM's handling of
  disk calls leaves another segment in page 1. With them, revision 3 starts but stops before the title (openMSX,
  FS-A1ST). Use the Carnivore2's own device (SofaROM's /D14 or /D10), or write the ROM to the flash cartridge and
  start the machine with it.
- **The BIOS's start is unchanged**, measured on the project's core (NMS 8245, FS-A1WSX, FS-A1ST on R800 and Z80)
  against revision 2.
  - The program's palette, the title and the title's wait come on the same frames.
  - A disk whose `AUTOEXEC.BAS` never ends keeps its turn.
  - A second 1 MB mapper, a Nextor IDE, or an expanded slot holding the cartridge, an IDE and a 1 MB mapper changes
    nothing.
  - C-BIOS starts the program at its slot scan, as before.
- **Hooking H.STKE was measured and rejected.** The disk ROM's boot looks at H.STKE, and a hooked H.STKE takes the
  place of `AUTOEXEC.BAS`: such a cartridge took the turn of a disk that starts something of its own.
- **Fixed: two VRAM writes 12 T-states apart** (72 VDP clocks) in the mouse pointer's update. A real V9938 or V9958
  can hold a CPU access for up to 86 VDP clocks in a bitmap mode with sprites on and keeps only one waiting, so the
  second byte could be lost and the pointer drawn wrong. A NOP now parts the two writes (17 T-states), as in the
  sprite set-up.
- **New: the V9958's R#25-R#27 are cleared at start** on an MSX2+ and a turbo R. These registers hold the YJK and
  YAE colour modes, the border mask and the horizontal scroll, and a loader's screen can leave them set. Measured on
  the core: with R#25-R#27 left at 1Ah, 05h and 03h, the board was drawn shifted; revision 3 draws it in place.
- `build.sh` writes the three revision-3 media (`SOURCE_DATE_EPOCH` 1797465600, 17 Dec 2026). The 2026.3 disk and
  CHESS.BIN and the revision-2 cartridge stay in `../images`; the tags `msx-calcsim-chess-2026.3` and
  `msx-calcsim-chess-2026.3-r2` rebuild them.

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
