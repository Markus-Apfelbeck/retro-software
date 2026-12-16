# Changelog

Release 2026.1 was the first public release of the program; 2026.2 brings the engine LEO VII. The engine went
through six named versions in five days up to 2026.1, LEO I to LEO VI.1; each was a cut of the development line that passed the full set of release tests and went
into the museum's exhibit. The Elo figures are self-play results of sequential probability ratio tests (SPRT) with
their 95 % intervals, each against the version or the reference before it; the time control is 15 s a move unless
stated. `docs/HISTORY.md` tells the story behind them.

## 2026.2, 15 Dec 2026: engine LEO VII

- **Engine LEO VII** (15 Dec): LEO VI.1 with these steps, all in the three forms:
  - kept after a self-play test that gained: the kings' distances to each passed pawn's stop square in the end
    game's passed-pawn term (the defender's king counts twice); no late move reduction for a quiet move that
    threatens a winning capture; the checks of a futile node one ply from the horizon searched;
  - kept after a self-play test that showed no loss: pawn-ending knowledge (in pure king-and-pawn endings the pawn
    count, and the rule of the square for a passed pawn the defending king cannot catch);
  - kept after a check that the search stays the same, node for node: a cache for the passed-pawn term across king
    moves, the attack geometry from one table of the 0x88 board (SATK) in the exchange evaluation and the threat
    test, the exchange evaluation's two most-read cells in zero page, and the late move reductions' table as
    thresholds.
  Measured figures from the release series follow on Thursday.
- **The forms.** The exhibit as before (the books in RAM, the 15 s average level, pondering on at start, no 1541
  co-processor); the panel reads "CHESS64 LEOVII", the loader and the score file "CHESS64 LEO VII". The bot form
  unrolls ATTKD's rays for the rooks only (all eight do not fit beside its code): the same search, a little slower.
  The match form is the frozen LEO VII match build of 15 Dec 2026 (with its build id from this release's commit),
  which also allots its clock differently from move 40 on (the remaining time / 12.8 plus the increment) and keeps
  no 16-bit game keys (the arbiter counts repetitions).
- `build.sh` reproduces the play disk `calcsim-chess-c64-2026.2.d64`, the PRG and the other forms byte for byte; the
  images of 2026.1 stay in `c64/images/`.
- The loader's line that ranks the program among the C64's chess programs is unchanged here; it is not a measured
  claim, and it goes in the next release.

## 2026.1, 13 Dec 2026: the first public release, engine LEO VI.1

- **Engine LEO VI.1** (13 Dec): LEO VI with three changes, together **+13.2 Elo [+4.8, +21.5]** against LEO VI in
  4,332 games at a time control like the match's:
  - the check extension only for a check whose piece the side in check cannot simply win (by exchange), or a
    discovered check;
  - a middle-game penalty for pushing the pawns in front of the castled king (the "ks" table set);
  - the static exchange evaluation through attacker lists built once per call: the same trees, about 3 % less time a
    node.
  The clock, the hint and the statistics' counting moved into a resident block at $8C80 to make room.
- **No 1541 co-processor any more.** The exhibit before LEO VI.1 could load a helper program into the 1541 and serve
  further opening moves from a book on the disk. The new search code needed the room, and the stronger engine was
  chosen over the helper. The opening books in RAM are unchanged; the status row no longer shows "1541", F4 only
  reports that there is no drive helper, and the play disk holds the loader, the program and its two overlays.
- The three forms (exhibit, bot, match) built from one source; `build.sh` reproduces the play disk, the PRG and the
  other forms byte for byte.

## Engine versions within 2026.1

### LEO VI, 12 Dec 2026

- A speed bundle that searches the same trees (a sentinel board and SBX steps for the rays, an inline move pick).
- The program's move time ends when its reply is on the board, not after a captured piece has slid into its tray;
  NTSC machines count the clock at 59.826 frames a second.
- The ponder search takes the expected reply from the transposition table when it holds a legal one: **+18.3 Elo
  [+8.2, +28.5]** in self-play with pondering on.
- Against LEO V.1 in self-play: **+33.0 Elo [+18.9, +47.2]**. In a 100-game rehearsal against Quirkafleeg beta 11
  at 15 min + 10 s it scored 44 of 100.

### LEO V.1, 11 Dec 2026

- The time per move as an average with a bounded debt (the 15 s level: 13.5 s of credit, at most 32 s for one move),
  pondering on by default (**+12.2 Elo [+4.3, +20.2]** with pondering against LEO V), and the increment level
  "15 min + 10 s" on the machine's own clock, tuned for matches under an arbiter.

### LEO V, 11 Dec 2026

- Static exchange evaluation in the capture search: **+35.6 Elo [+20.9, +50.5]** against LEO IV.
- Null-move pruning (R = 2, from depth 2): **+12.9 Elo**; the null move's saved cells on the 6510 stack.
- A stronger mop-up of a lone king (no harm in self-play, faster mates: K+Q in 13 plies instead of 21).
- Speed work that searches the same trees (vertical rays by SBX, LAX in the slot loops).
- The moves appear at once instead of gliding; the bytes went to the engine.

### LEO IV, 11 Dec 2026

- The transposition table uses its corrected bounds at any window, exact entries only at a null window, and keeps a
  replaced entry in its second slot: **+31.6 Elo [+17.8, +45.5]** against LEO III.

### LEO III, 11 Dec 2026

- Texel-tuned tapered evaluation (middle-game and end-game tables blended by the material): **+79.5 Elo
  [+56.5, +103.3]**.
- The aspiration window at the root: **+15.8 Elo [+6.5, +25.1]**.
- Fixed: the transposition table had stored a wrong bound since its first version (the bound came from the wrong
  byte); found when the MSX engine was matched node for node against this one.
- The interface of 10 Dec: the last move and the hint marked on the board, the thinking information, the statistics
  after a game, the player's name and the score file on the play disk. (These were developed as "LEO II", which was
  never released on its own.)

### LEO I, 10 Dec 2026

- A code-efficiency pass that searches the same trees with 27.1 % fewer cycles a node: **+60.3 Elo [+40.6, +80.5]**
  at 15 s.
- The conversion package: the mop-up of a lone king and a pressure against the 50-move rule when ahead (conversion
  suite 45 of 50 won positions won).
- The title screen and boot loader; the clock checked at every node; the 1541 co-processor with the disk book.
- The search as kept from the first two days (9-10 Dec, each step an SPRT at 5 s): repetitions as draws (+28.2),
  quiescence pruning (+37.3), staged move generation (+13.8), reverse futility pruning (+42.2), late-move reductions
  (+45.0), the transposition table (+10.3), and passed pawns, checks at the quiescence frontier, the whole move time
  and the history heuristic together (+27.4).

### B0, 9 Dec 2026

- The first 6510 engine: a native rewrite of CHESS8080-2026 that searches its trees exactly (perft 24 of 24; the
  same move, score and node count on 36 positions at depths 2 and 3, 102,608 nodes).
