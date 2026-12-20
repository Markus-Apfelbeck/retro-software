# Changelog

## 2026.2, @DATE@: engine LEO VII.2

- **The engine is LEO VII.2**, the engine of CalcSim Chess C64 2026.4: LEO VII.1's search in fewer cycles. On 1,000
  positions from games at depth 4 it needs 5.7 % less machine time, on the 36 test positions 3.8 %, with the same move,
  score and node count everywhere. At a timed level the program looks at that many more positions in the same time.
- **Two corrections in the search** (calcsim #4517). The search now knows the fifty-move rule: the hundredth half-move
  without a capture or a pawn move is a draw unless the side to move is in check. And king against king, king and one
  minor piece against king, and king and two knights against king are draws in its judgement; a bishop alone had been
  valued at about three pawns. They change 1 of the 36 and 15 of the 1,000 positions at depth 4, as on the C64. LEO VII.2's
  third correction concerns thinking on the opponent's time, which this program does not do.
- **The 40-column screen is black.** At 2 MHz the VIC-IIe shows only its border colour over the whole screen; 2026.1 left
  the colour that the machine starts with, 2026.2 sets black. A visitor with a 40-column monitor sees a dark screen, not
  an empty coloured one.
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
  moves, the program on either side or both, two players, seven levels (2 s to 3 min a move on average, or depth 5),
  a move back, move now.
- Checked in emulation only, PAL and NTSC; no report from a real C128 yet.
