# CalcSim Chess C64 – 2026.8: design

This note describes the program as released: engine LEO VII.2 in the exhibit and the program around it, on a stock C64
(PAL or NTSC) with a 1541. The match form of 2026.8 plays with LEO VIII NN8, whose evaluation is a small network
(`../../leo/engine/DESIGN.md`, section 4, LV 80); of section 5 below only the count of material holds for it and, in end
games, the passed pawns and the mop-up. The bot form plays with LEO VII.5, described in the same place. The sources say
the same thing routine by routine; this is the map. `HISTORY.md` says how it came to be, `LESSONS.md` what was learned on
the way, `BUILD-NOTE.md` how it is built.

## 1. Constraints and choices

- **The machine as sold.** A 6510 at 0.985 MHz (PAL) or 1.023 MHz (NTSC), 64 KB of RAM, the VIC-II, the SID, two
  CIAs, one 1541. No memory expansion, no cartridge, no fast loader. The KERNAL loads the program and, after a game,
  its two overlays.
- **Native code, not a translation.** The engine started from CalcSim Chess Poly-88's algorithm (the Poly-88 edition
  of MicroChess's line, `../../../poly88/calcsim-chess-poly88/`), rewritten for the 6510. A mechanical 8080-to-6502
  translation was drafted and dropped on the first day: every 8080 instruction becomes a zero-page sequence three to
  five times slower, and the hard parts (the undo records, the generator's dispatch) needed hand work anyway.
- **Identity first, then strength.** The first 6510 engine (B0) had to search CalcSim Chess Poly-88's trees exactly: the
  same move, score and node count on every test position. Only then was it allowed to diverge, and every divergence
  had to win a sequential probability ratio test in self-play before it was kept.
- **One source, three forms.** The museum's exhibit, the online bot and the match program are built from the same
  sources by three build files (`BUILD-NOTE.md`, section 3). Their engine is the same.

## 2. Board and position

- **0x88 board in one page** (`BRD`, $6000): square = rank × 16 + file, a1 = $00, h8 = $77; a square is off the board
  when `sq & $88` is not 0. `BRD[sq]` holds the piece: 0 empty, bits 0-2 the type (1 pawn, 2 knight, 3 king,
  5 bishop, 6 rook, 7 queen), bit 3 set for Black. The half of each rank row that is off the board holds the piece's
  slot in the piece list, at `BRD + $88 + sq`; the other off-board cells hold a sentinel ($FF) that the unrolled
  sliding loops test with one `BMI`.
- **Piece list:** 32 slots, the square of each piece, or $CC when it has been captured.
- **State:** side to move, castling rights (4 bits), the en-passant square, the half-move clock, the score.
- **Zobrist keys** of 32 bits, from a fixed 8-bit xorshift generator (`engine/zinit.a`): one per piece code and
  square, one per castling state, one per en-passant file, one for the side to move. The key is updated with every
  piece added or removed, and restored, not recomputed, on unmake. The game's keys are kept for the repetition test.
- **The score** is kept incrementally in two parts: SCORE, the middle-game sum of material and piece-square values,
  and SCOREE, the end game minus the middle game. Both change with every move by table lookups.

## 3. Move generation

- **Pseudo-legal generation** per piece from the piece list, with a page-aligned jump table per piece code
  (`engine/tabgtr.a`); sliders walk their rays unrolled, with SBX steps for the verticals and diagonals.
- **Move entries** in byte planes (from, to, flag, order score) on a move stack of 704 entries at $7500, one window per
  ply, so a node needs no 16-bit index arithmetic.
- **Flags:** bits 0-2 the promotion piece, $20 a double pawn step, $40 castling, $80 en passant.
- **Legality:** a move is made, then the king is tested. The in-check test is tied to the last move: a position can be
  in check only from the piece that moved or along the line it left; castling and en passant take the full test.
- **Staged generation:** at full-width nodes the transposition-table move first, then the captures (ordered by
  victim and attacker), then, only if no capture cut off, the quiet moves. The quiet stage reuses the full generator
  with the capture store routine switched off by a self-modified first byte. Its union with the capture stage is
  exactly the full move list; a debug build once checked that at every staged node.
- **Make and unmake** keep an undo record of 16 byte planes of 64 (`UNDO`, $6E00): every field at one absolute,X
  address. Unmake restores everything from the record; nothing is recomputed.

## 4. Search

THINK runs iterative deepening from depth 1 to the time limit (or a depth limit); SEARCH is a fail-hard negamax
alpha-beta with per-ply frames in page-aligned planes ($7200) instead of a recursion stack.

- **Root:** an aspiration window of ±50 around the last iteration's score from depth 3; a failure re-searches with the
  full window.
- **Transposition table:** 14 pages at $B000, two slots per bucket, a depth-preferred slot and an always-replace slot;
  a replaced depth-preferred entry moves to the second slot ("TwoBig1", Breuker, Uiterwijk and van den Herik 1994).
  Bounds cut off at any window, exact entries only at a null window; no stores from an iteration the clock cut short,
  and none of path-dependent draw scores.
- **Repetitions** in the search, back to the last irreversible move and into the game's record, score as draws.
- **Null-move pruning** (Donninger 1993): R = 2 from DEPTH 2, not in check, not right after a null move, not without a
  piece other than pawns, and only when the static score reaches BETA. The node's saved cells go on the 6510 stack.
- **Reverse futility pruning:** at DEPTH 1 to 3, a node returns BETA when its static score less 100 cp per ply still
  reaches BETA.
- **Futility pruning** one ply from the leaves (margin 150 cp); the quiet stage is skipped altogether when every one of
  its moves would be pruned, except, since LEO VII, the moves that give check, which are searched.
- **Late-move reductions:** quiet moves from the fourth on, from DEPTH 2, not in check, not giving check and (since LEO
  VII) not threatening a capture that wins material, are reduced by R = floor(0.75 + ln d × ln m / 2.5), since LEO VII
  read as move-number thresholds per depth; a reduced move that comes back above ALPHA is searched
  again at full depth.
- **Check extension:** a move that gives check is searched one ply deeper, but since LEO VI.1 only when the checking
  piece cannot simply be won (the static exchange says so) or the check is discovered.
- **Move ordering:** the table move, queen promotions, captures by most valuable victim and least valuable attacker,
  two killers per ply (Akl and Newborn 1977), then the history heuristic (Schaeffer 1989) by piece and target square.
- **Quiescence:** captures and queen promotions with a stand pat; delta pruning (margin 200 cp); captures that lose
  material by static exchange evaluation are pruned; at the frontier the quiet checks of a futile node are kept and the
  first quiescence ply in check searches every evasion, so a mate in the leaves is seen.
- **Static exchange evaluation:** the swap algorithm, least valuable attacker first, values P 1, N 3, B 3, R 5, Q 9,
  K 40; since LEO VI.1 the attackers of each side are listed once per call, and since LEO VII the attack geometry
  comes from one table, SATK, indexed by the 0x88 difference of the two squares.
- **Time:** the 15 s level is an average: 14.0 s of credit a move (13.5 s up to LEO VI.1), at most 32 s for one
  move, and a debt that may not grow beyond 14.8 s × the moves searched. The clock is the machine's own, counted in
  frames (50 a second on PAL, 59.826 on NTSC). The match form allots R / 16 + the increment on the increment level,
  from move 40 R / 12.8 + the increment, with a guard of 5 s.
- **Pondering:** on the visitor's time the program searches the position after its expected reply; when the visitor
  plays that move, the search goes on as the real one (a ponder hit).
- **Speed with the same search (LEO VII.2):** the capture generator's slot loop is unrolled (4 copies in the exhibit
  and the bot, 16 in the match form, with no count and no end test); the exchange evaluation's attacker filter reads
  the attack table before the board, so a slot that no piece of its kind could use costs 15 cycles, not 30; the
  passed-pawn scan visits only the slots that held a pawn at the root and keeps each pawn's file and rank; the white
  pawns are tested in the same pass; a king move reuses the list of the last full test's passed pawns; the king
  distances come from a 256-byte table in the match form; loop ends are patched immediates; the hottest cells live in
  zero page $E0-$EF. Each part is checked to leave every move, score and node count of the gate positions unchanged.
- **Rule draws (LEO VII.2):** a node at the hundredth half-move without a capture or a pawn move is a draw, unless the
  side to move is in check; then the search goes on, so a mate on that move counts. Known approximation: an evasion
  that captures or moves a pawn is searched on, although the game is already drawn.
- **Repetitions while pondering (LEO VII.2):** a ponder search starts one ply past the game's record, because the
  expected reply is made on the board only. The program says so to the repetition test by one patched operand (RPOFF)
  for as long as that search runs.
- **The avoid list (LEO VII.2, the bot form):** before the root moves are sorted, THINK takes out every move that the
  list names for the root position's Zobrist key, unless it is the last legal move. The 16 entries are the first
  errors the online bot repeated in lost games (`../../leo/engine/avoid.a`); every other search is unchanged. About 350
  cycles a search, nothing per node.

## 5. Evaluation

- **Material and piece-square tables** in two sets, middle game and end game, tuned by Texel's method (Österlund
  2014) on about 81,000 quiet positions labelled by Stockfish 19 as a black box. They started from Tomasz Michniewski's
  "Simplified Evaluation Function". The two scores are blended by the phase (the minor and major pieces left on
  the board). LEO VI.1's middle-game set adds a penalty for pushing the pawns in front of the castled king.
- **Passed pawns** by rank, in the end game; since LEO VII also by the kings' distances to the square in front of the
  pawn (the defending king's counts twice), with the term cached across king moves.
- **Pawn endings** (LEO VII): with only kings and pawns on the board, the pawn count, and the rule of the square for a
  passed pawn the defending king cannot catch. The rule of the square counts the side to move, so the cached term is
  kept only for the side to move it was made for (LEO VII.1).
- **Mop-up:** with mating material against a lone king, a bonus for driving the king to the edge and bringing the kings
  together.
- **50-move pressure:** when the score is clearly ahead, a growing penalty with the half-move clock, so the program
  makes progress instead of shuffling.
- **Dead material** (LEO VII.2): king against king, king and one minor piece against king, and king and two knights
  against king are draws. The test sits on the path for the last phase of the game only, so no other evaluation pays.
- **Opening books** in RAM: White 33 lines (509 bytes), Black 66 lines (997 bytes), front-coded, chosen from the CC0
  ECO list by the scores of a deep analysis of every line end (`src/book/`).

## 6. Memory

The program runs with the BASIC ROM banked out ($01 = $35), so $A000-$BFFF is RAM. `tools/memmap.txt` declares
every range with its live time (the whole run, searches only, between searches, start-up only), and the build fails
on any two ranges live at once that overlap. In outline:

| Range | What |
|---|---|
| $0002-$008F | the engine's zero page; $0090-$00F7 the shell's, the tapered score's cells among them |
| $0400-$07FF | the cold input routines (the C64's default screen, free once the VIC shows bank 3) |
| $0801-$57FE | the code window: engine, shell, tables |
| $5800-$58FF | SATK: the attack geometry of the 0x88 board, one table for the exchange evaluation and the threat test |
| $5900-$5BFF | VTAB2, the end-game difference table |
| $5C00-$5FFF | the font (the character ROM's second set, copied at start) |
| $6000-$74FF | board, line-direction table, game record (400 plies, 3 bytes each), undo planes, search frames |
| $7500-$7FFF | the move stack (outside a search also the overlays' run area: the SAN parser, the statistics) |
| $8000-$8C7F | the move list's text |
| $8C80-$8F7F | the resident high block: the clock, the hint, the statistics' counting; the SEE lists from $8E00 |
| $9000-$9FFF | the Zobrist keys |
| $A000-$ABFF | the game's keys, per-ply and scalar search cells |
| $AC00-$AFFF | the history counters |
| $B000-$BDFF | the transposition table |
| $BE00-$BFFF | the king tables and the generator's jump page, SEE arrays, pawn files |
| $C000-$CFFF | the VIC bank: screen, sprites, the value table VTAB |
| $D000-$DFFF | under I/O: the opening books, the help and status texts, the SAN parser's stored copy |
| $E000-$FF3F | the hires bitmap (under the KERNAL ROM) |
| $FF40-$FFF9 | the user interface's cold part |

The one-time start-up code runs in place at the end of the load image and is overwritten afterwards; the statistics'
display and the score file's disk work are overlays loaded from the play disk after a game.

## 7. The program around the engine

- **Display:** a 320 × 200 hires bitmap: white and orange squares in a brown frame, the figurines (drawn for this
  program in the style of the FIDE diagrams) in the bitmap itself, a panel with the clocks, the trays of captured
  pieces and the move list in figurine notation. The font is the C64's own second character set, copied from the
  character ROM at start. Eight sprites carry the input line in the opened lower border and one the cursor. An
  interrupt chain opens the border and splits the colours; its cost was measured against the search with every
  change (no interface change may cost the search more than 0.05 % of its cycles a node). Moves appear at once: the
  gliding pieces of the first releases gave their bytes to the engine.
- **Input:** the keyboard and the joystick are scanned in the interrupt into a 32-key queue. A typed move is parsed
  as standard algebraic notation by the same validator that checks the cursor and the hint (SANPARSE, against the
  engine's legal moves). The command keys act only on an empty input line, so `-`, `+` and `=` still belong to the
  move inside one.
- **Rules:** the FIDE Laws of 2023: castling conditions, en passant on the next move only, promotion by choice,
  threefold repetition and the 50-move rule by claim, fivefold repetition and the 75-move rule automatically, dead
  positions, flag fall.
- **Game record:** 400 plies; a longer game drops its first plies and plays on.
- **Disk:** the boot loader shows the title, asks the player's name and loads `CHESS64.MAIN` with the KERNAL from the
  drive it came from. After a game the program loads the statistics overlay and writes a score file to the play disk.

## 8. References

- Akl, S. G. and Newborn, M. M. (1977), "The principal continuation and the killer heuristic", *Proceedings of the
  ACM Annual Conference*, 466-473.
- Breuker, D. M., Uiterwijk, J. W. H. M. and van den Herik, H. J. (1994), "Replacement schemes for transposition
  tables", *ICCA Journal* 17(4), 183-193.
- Donninger, C. (1993), "Null move and deep search: selective-search heuristics for obtuse chess programs", *ICCA
  Journal* 16(3), 137-143.
- Jennings, P. (1976), *MicroChess* for the KIM-1; <https://www.benlo.com/microchess/index.html>.
- Michniewski, T., "Simplified Evaluation Function", Chess Programming Wiki.
- Österlund, P. (2014), "Texel's tuning method", Chess Programming Wiki.
- Schaeffer, J. (1989), "The history heuristic and alpha-beta search enhancements in practice", *IEEE Transactions on
  Pattern Analysis and Machine Intelligence* 11(11), 1203-1212.
- Zobrist, A. L. (1970), "A new hashing method with application for game playing", Technical Report 88, Computer
  Sciences Department, University of Wisconsin.
