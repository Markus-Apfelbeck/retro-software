# Changelog

## The next version, in test: every key is taken once, 48K and 128K (calcsim #4611)

- **Fixed: a shift let go before its key was taken as a second key.** An arrow also left a 5, 6, 7 or 8 in the typed line,
  DELETE took two characters and `?` gave "?c".
- **Fixed: keys that overlap in fast typing.** When the second of two keys went up first, the key still held was taken again
  ("e2" became "e2e"), or the second key was missed ("h5" became "h").
- **The cause of both:** the program kept one key, the last found in the matrix, and took every change of it for a new
  key. `KSCAN` (`src/main.asm`) now remembers the eight half-rows and takes a key when its own contact closes. The arrows
  and DELETE repeat as before, while CAPS SHIFT is held with them. 9 bytes more in each program.
- **Checked** on the emulated 48K and 128K, by the screen. Eight keys with a shift, at the board and in the set-up, the shift
  let go 1, 2, 4 and 10 frames before the key: 64 of 64 cases right on each tape (2026.3: 16 of 64). Ten pairs of overlapping
  keys in both orders: 20 of 20 (2026.3: 10 of 20). Held arrows, DELETE and letters, and SPACE in the search: as before.
- **Played:** a whole game on each of the 48K tape, the 128K tape and the cartridge (129 and 148 plies, both to mate), typed
  as a person types: keys rolling and crossing, a shift let go early, DELETE, the last key held for a second and ENTER held
  into the search. Every line right before its ENTER; 2026.2 revision 2 fails at the first crossed pair.
- **In memory that is not empty at the start:** the program on the cartridge and the 48K tape, 8 of 8 random fills each, and
  the 128K tape on four positions play and search as in zeroed memory; older builds with known faults fail the same tests.
- **The 48K's engine gets the cure of #4593 as well** (`-DFTTOB=1`, as the 128K's has it): a leftover entry of the table in
  memory that was not empty at the start cannot lead it to address 0. Four bytes differ; on 1,036 positions moves, scores,
  nodes and T-states are equal. No way into the fault is known on the 48K tape, which clears its whole table at the start.

## 2026.3, @RELEASE_DATE@: the 128K tape, with the engine Xaver IV

The tape `calcsim-chess-zx128-2026.3.tap`, the first release for the ZX Spectrum 128K and +2. The keys, levels and board are
the 48K tape's.

- **The table in two RAM banks:** 32 KB in banks 4 and 6, paged in only inside the table's own routines.
- **The analysis strip** below the board: an evaluation bar with the score, the depth, nodes and seconds, and the moves the
  engine expects. A short tone tells that it has moved.
- **The engine Xaver IV**, new against the Xaver III.1 of CalcSim Chess MSX 2026.6:
  - **Faster, with the same trees:** 13,319 to 11,654 T-states a node on 250 positions from games (12.5 % fewer), contention
    and interrupt counted. Among the steps: a quiet move at the last ply that cannot raise the score is settled without
    making it on the board (`FPMK`); a capture's child is checked for its standing score before its search frame is built
    (`FCH0`); the exchange on a square ends at the first defender where that decides its sign (`FSEEF`); the engine's stack
    lies in memory the ULA does not slow (`FSTK`).
  - **Piece-square tables for the position's pawns and kings** (`FRTB`), filled at the start of each search from table sets
    in RAM bank 3.
  - **Three corrections.** The fifty-move rule counts inside the search: a position with a half-move clock of 100 is a draw
    unless the side to move is in check (calcsim #4519). King against king, king and one minor piece against king, and king
    and two knights against king are draws in the evaluation (#4520). The guard of the move list asks whether the list of the
    position at hand still fits (#4521).
  - **Two corrections for memory that is not empty at the start.** The engine clears the byte that could hide captures
    before its first search (#4557), and a leftover entry of its table no longer leads it to address 0 (#4593).
  - **Not on the Spectrum:** Xaver III.1's avoid list, for which the engine's window has no room, the K+P v K bitbase and the
    opening book.
- **Measured.** @P14_CHANGELOG@ Against the project's own previous engine, Xaver III.1 on the same machine (not a released
  version of this program): +77.7 Elo, 95 % interval +64.1 to +91.5 (998 pairs of games, AVG10).
- **Known point: a shift let go before its key is taken as a second key** (calcsim #4611). An arrow then also leaves a 5,
  6, 7 or 8 in the typed line, DELETE takes two characters and `?` gives "?c". No move is made by it; ENTER as a rule answers
  "Not a move or a command" and clears the line. To avoid it, let go of the key first, then the shift. Measured on this tape with
  eight keys at the board and in the set-up: with the shift up 2, 4 or 10 frames early in 48 of 48 cases, with 1 frame in
  none of 16.
- **The 48K tape stays 2026.2 revision 2.** A 48K tape and an Interface 2 cartridge with Xaver III.1 are built from the same
  source as tests; they call themselves 2026.x and are not released. In them the program's variables moved into the hidden
  rows, its stack is 80 bytes (44 used at most, measured with every command), and the title line and the set-up's FEN writer
  moved into the program (`src/textwarm.asm`).

## 2026.2 revision 2, 20 Dec 2026: the 48K tape, captures before the first search (calcsim #4557)

The tape `calcsim-chess-zx-2026.2-r2.tap`. The engine is 2026.2's byte for byte; the program grows by 4 bytes. The title
still reads "2026.2".

- **Fixed: until the program's first search, captures could be missing from the list of legal moves.** One byte of the
  engine's memory (`QSTG`, C488h, the stage of the move generator) was set only by a search. With any other value than
  0 there, a legal capture was answered "Illegal move" with two players (M) or in a position set up with E, and the
  program's first search from a set-up position did not see its captures. The first search of any kind, a hint
  included, cured it.
  - The 48K's ROM clears the byte at power-on and at a reset, so a tape loaded right after either plays correctly. It
    stays as another program left it when this one is loaded with LOAD "" and no reset between, or after NEW when that
    program had lowered RAMTOP (CLEAR).
  - An ordinary game from the start position is not affected: the program's first reply is a search, and no capture is
    possible before it.
- The program now clears the byte once, after it has started the engine (`src/main.asm`, `START2`).
- **Checked** on the emulated 48K with every byte from 6900h to FF57h random before LOAD "": the tape takes the capture
  that 2026.2 refuses, and in two games against scripted moves (15 and 8 replies) its replies are those of 2026.2.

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
