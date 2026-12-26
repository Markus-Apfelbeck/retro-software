# Changelog

## 2026.3, 25 Dec 2026: engine LEO VIII NN8

- **A small neural network judges the position**, the one of CalcSim Chess C64 2026.8 (`../../leo/net`): 8 sums for each side,
  6,144 weights of one byte, no multiplication. The rest of the evaluation (material and, in end games, passed pawns and
  mop-up) and the rules of the search are that program's as well.
- **Measured against 2026.2** (engine LEO VII.2): 68.12 % [66.17, 70.03] in 2,000 games (+1,231 =263 -506), +132 Elo
  [+117, +147], 95 % intervals. 1,000 opening lines of 8 moves a side, each with both colours, about 10 s a move as on level
  3, books off; conditions registered before the first game, the score read once. It was engine against engine in a test
  program that models the C128's processor and memory, not the finished program with its screen and keyboard. It says nothing
  about other programs or other levels.
- **The engine is faster, with the same tree:** sixteen steps in `../../leo/engine` that the C64's match form does not have
  (`core.a` names them).
- **The disk holds one packed program** and its unpacker, because the engine is 8,704 bytes longer than before. In the VICE
  emulator the board appears about 18 seconds after power-on with a 1571 and about 72 with a 1541 (2026.2: 19 and 71).
- **Repaired:** the move typed after SPACE ("move now") was refused as "NOT A LEGAL MOVE", because the space stood in front of
  it. 2026.1 and 2026.2 have this fault; there the move is taken when it is typed again.
- Nothing else in the program changes: the board, the keys, the levels and the opening book are 2026.2's. The sources still
  give 2026.2 and 2026.1 byte for byte (`build.sh`, step 8), and their disks stay in `../images`.
- **Known limit:** levels 5 and 6 show "1 MIN" and "3 MIN" on the screen, but think about 24 s a move, no longer than level 4
  (measured: 24.0 s a move on both). 2026.2 has the same fault.
- Checked in emulation only, PAL and NTSC; no report from a real C128 yet.

## 2026.2, 20 Dec 2026: engine LEO VII.2

- **The engine is LEO VII.2**, the engine of CalcSim Chess C64 2026.4: LEO VII.1's search in fewer cycles. On 1,000
  positions from games at depth 4 it needs 5.7 % less machine time, on the 36 test positions 3.8 %, with the same move,
  score and node count everywhere. At a timed level the program looks at that many more positions in the same time.
- **Two corrections in the search** (calcsim #4517). The search now knows the fifty-move rule: the hundredth half-move
  without a capture or a pawn move is a draw unless the side to move is in check. And king against king, king and one
  minor piece against king, and king and two knights against king are draws in its judgement; a bishop alone had been
  valued at about three pawns. They change 1 of the 36 and 15 of the 1,000 positions at depth 4, as on the C64. LEO VII.2's
  third correction concerns thinking on the opponent's time, which this program does not do.
- **The 40-column screen is black instead of light green.** The game is on the 80-column screen only, in 2026.1 as in
  2026.2. At 2 MHz the VIC-IIe shows nothing but its border colour over the whole 40-column screen: 2026.1 left the light
  green that the machine starts with, 2026.2 sets black. There is no picture and no hint on that screen in either.
- **The program sets four things it used to take as the RAM held them at power-on**: the generation of the transposition
  table, two flags of the shell (the clock to be drawn again, a key just released) and the 256 bytes below the board, which
  the attack test and the captures read before they test whether the square exists. In the tests no move, score or node count
  at a fixed depth depended on them, but the time did, and with it the node at which a timed search ended. 2026.1 has the
  same reads.
- For the curious: the C128's own start leaves a counter of its 60 Hz interrupt unset (`$0A1D`-`$0A1F`), so the moment the
  program starts differs from one switch-on to the next, and with it the opening move the program picks from its book. That
  is wanted variety, not a fault; 2026.1 does the same.
- The disk takes 2.6 seconds longer to start (72.1 against 69.5 machine seconds): the engine file is 905 bytes longer.
- Nothing else in the program changes: the board, the keys, the levels and the opening book are 2026.1's. The sources
  still give 2026.1 byte for byte (`build.sh`, step 8), and its disk stays in `../images`.
- No games between 2026.2 and 2026.1 were played. Checked in emulation only, PAL and NTSC; no report from a real C128 yet.

## 2026.1, 19 Dec 2026: the first release, engine LEO VII.1

- A chess program for the Commodore 128 in C128 mode: the 80-column screen, the 8502 at 2 MHz all the time, a disk
  that boots itself or loads with `LOAD"CHESS128",8`.
- The engine is LEO VII.1, the search and evaluation of CalcSim Chess C64 2026.3, built from LEO's one source
  (`../../leo/engine`, machine 1), with the transposition table in the second 64 KB bank: 4,096 entries, eight times
  the C64's (+35.5 Elo [+20.8, +50.4] in 1,168 self-play games at 24 s a move, measured with LEO VII).
- The program: a board of 7 x 3 character squares, both clocks, the last eight moves and the search's figures; typed
  moves, the program on either side or both, two players, seven levels (marked 2 s to 3 min a move on average, or depth 5),
  a move back, move now.
- Checked in emulation only, PAL and NTSC; no report from a real C128 yet.
