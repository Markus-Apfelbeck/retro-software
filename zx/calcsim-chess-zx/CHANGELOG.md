# Changelog

## 2026.4, in test: the engine Xaver IV on the 48K tape and the cartridge

- **Fixed: captures before the first search** (calcsim #4557). The program could overlook captures at its first move when
  memory was not empty at the start, and could refuse a legal capture before it. The engine now clears the byte concerned
  when it starts (`FQS0`).
- **Three corrections.** The fifty-move rule counts inside the search: a position with a half-move clock of 100 is a draw
  unless the side to move is in check (calcsim #4519). King against king, king and one minor piece against king, and king
  and two knights against king are draws in the evaluation (#4520). The guard of the move list asks whether the list of
  the position at hand still fits (#4521).
- **Faster, with the same trees:** 11,703 T-states a node on 1,000 game positions against 12,992 (2,048 nodes a position, the
  engine alone), 9.9 % fewer. A quiet move at the last ply that cannot raise the score is settled without making it on the
  board; a capture's child is checked for check and for its standing score before its search frame is built; the exchange
  on a square ends at the first defender where that decides its sign.
- **Piece tables that know the position's pawn files** (`FRTF`). At the start of each search the rook tables take a bonus
  for files without pawns (28 centipawns) or without pawns of the rook's side (12), and the king tables a penalty for
  missing pawns on the king's file and the two beside it (20 each), in the middle game. The tables keep the files as they
  were at the root. Their gain was measured on the MSX form of the engine; their place in the 48K's is under test.
- **A shorter way past the limit** (`FPOLL`). The engine reads the clock every 32 nodes instead of every 64. The longest time
  between two readings in 1,000 game positions is 0.49 s (2026.3: 0.80 s); with the way out of the search 0.53 s (0.84 s).
- **Room on the 48K.** The engine leaves 370 bytes of its window to the program (2026.3: 562). The opening book's walker and
  the bitbase's probe, which the Spectrum programs never used, are left out of it; the pawn-file code and part of the
  key page stand in their place (`src/textkeys.asm` is new). Keys, screen and levels are unchanged.
- **The 128K tape** is still 2026.3's, byte for byte.

## 2026.3, in test: the engine Xaver III.1

- **The engine Xaver III.1**, the engine of CalcSim Chess MSX 2026.6, from the same source, on every image. Two of
  its four changes reach the Spectrum:
  - `FSPD2`, faster attack, exchange and check tests with the same search trees: 2.3 % fewer T-states a node on 1,000
    game positions and 3.8 % fewer on 36 test positions (48K build, 2,048 nodes a position);
  - `FSEEO`, losing captures searched after the quiet moves.
- **Not on the Spectrum:** the root's avoid list (`FAVD`): the 128K engine's window has no room for it (31 bytes too
  many), and the 48K's program needs its 305 bytes. The bitbase inside the search (`FKPS`) is in the engine but never
  acts, because no bitbase is loaded.
- **Checked node for node:** on the 36 + 1,000 test positions at 2,048 nodes the 48K engine gives the results of the MSX
  build with the same options and the same 3.5 KB table, and the 128K engine those of the MSX build with a 128 KB
  mapper; the port gates (perft, key and score, depths 2 to 4, mates, undo, repetition, key collisions, the soft stop)
  agree too.
- **Fixed (128K):** the table's clearing loop in `xaver/engine/src/tt.asm` compared its page counter with a wrong bound
  (calcsim #4514). 2026.2's 128K tape, in test and never released, has the fault; the 48K images never used the loop.
- **Room on the 48K:** the program's variables of `game.asm` moved out of the program's block into the hidden rows, its
  stack is 80 bytes (44 used at most, measured with every command), and the title line and the set-up's FEN writer
  moved into the program (`src/textwarm.asm`) in exchange for two status lines. Nothing on the screen changes.

## 2026.2, 19 Dec 2026: the 48K tape released

The tape `calcsim-chess-zx-2026.2.tap` (retro-software 9b36064). The 128K tape and the Interface 2 cartridge below are
built from the same commit and stay in test: the 128K tape until its self-play test against the 48K tape has a
verdict, the cartridge until the exhibit has its slot (calcsim-native #1048).

- **The engine's transposition table on the 48K** (`xaver/engine`, `-DZXTT=1`): CalcSim Chess C64's 3.5 KB table at
  5B00h-68FFh, node for node the MSX build with the same table on 1,036 test positions; +27.4 Elo [+10.5, +44.4] at
  2,048 nodes a move in self-play against 2026.1's engine on the 48K model (1,030 games).
- **AVG levels as averages:** CalcSim Chess C64's average-time manager (soft and hard limits from a bank of saved
  time); +47.1 Elo [+23.6, +71.0] at 10 s a move against a fixed 10 s limit (self-play, 48K model).
- **The screen:** the program in the upper 17 rows, framed in blue (the rows below hold the variables and the game
  record, unseen): the panel beside the board with the name, clocks, level, sides, the last six moves and two status
  lines; the title and key pages shortened to 17 rows, every key still on the key page; messages shortened.
- The program at 6900h; the title and key pages and the set-up's FEN writer in the engine's free bytes (a third code
  block on the tape).
- Measured at equal time on the 48K model: the table +40.7 Elo [+19.1, +62.7] at 10 s a move (634 games); 2026.2
  against 2026.1 at AVG30 +128.0 [+99.6, +158.1] (400 games); self-play, sequential tests, 95 %.
- **The 128K tape** (`calcsim-chess-zx128-2026.2.tap`, a tape of its own): the engine's 128K build (`MACH 2`) with its
  transposition table in RAM banks 4 and 6 (32 KB; node for node the MSX2 128 KB build on 1,036 test positions); rows
  17-23 an analysis strip (evaluation bar and score, depth, nodes, time, the principal variation); a tone on the AY
  when the engine moves; the record in bank 7, the title and key pages in bank 0; a refusal on a machine without
  paging.
- **The Interface 2 cartridge** (`calcsim-chess-zx-2026.2.rom`, 16 KB): the 48K tape's program and engine
  ZX0-compressed (13,996 bytes) with ZX0's standard decoder and a character set drawn for it. It shows its title
  page 0.7 s after power-on, and its engine is node for node the tape's on 1,036 test positions.
- The title page is drawn before the engine starts (on the 48K about 0.85 s of table building), on the tapes too.

## 2026.1, 19 Dec 2026: the first release

The tape `calcsim-chess-zx-2026.1.tap`: a BASIC loader, the program (6000h) and the engine (8100h).

- **The engine Xaver III**, the engine of CalcSim Chess MSX 2026.5, from the same source (`xaver/engine`) built
  for the Spectrum (`-DMACH=1`: everything 8000h higher, in the uncontended RAM). Without a transposition table, a
  bitbase or a book, as on an MSX with no free memory segment; node for node that MSX build on 1,036 test positions
  at 2,048 nodes and in every port gate.
- **The keys of Quirkafleeg 48K v2.9** (owner's decision, 19 Dec 2026): moves as from and to square, the commands N
  B R S T E H M C F P with ENTER, SPACE to move at once, 0 to delete, its eleven time controls in its order; plus `I`
  (or `?`) for the key page and the cursor keys for moving pieces.
- **The screen:** the board in 16 x 16 squares without attribute clash, the last move, check and cursor marked; both
  clocks; the last ten moves in long algebraic notation; the engine's depth and best move while it thinks.
