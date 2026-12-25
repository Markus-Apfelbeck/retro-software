# Changelog

Changes to the interface are additive, or named here under "Interface".

## 0.6 (25 December 2026)

- **Levels in even steps.** All rows between the lowest and the highest level are set anew, and
  levels 14 to 16 in a smoother way: depth, oversights and positions now change little by little
  there. Measured in 46,800 games between levels of Simon, on new openings and with the rows fixed
  before: 130 Elo points a step on average, 112 to 147, each to about 15 points (0.5: 80 to 178,
  each to about 25). Level 20 is 2,593 ± 46 above level 0 (`docs/LEVELS.md`). The levels keep
  their names; at the same `seed` they play other moves than those of 0.5.
- The engine at full strength, its memory and the interface are unchanged.

## 0.5 (24 December 2026)

- **A new network**, wider and trained on better games: 32 sums instead of 24, from 500,000
  games that Simon played with a network instead of the hand-set evaluation. No other engine
  had a part in it (`docs/NETWORK.md`). Against 0.4, on openings made and judged by Simon:

  | 0.5 | 0.4 | Elo points | Games |
  |---|---|---|---|
  | 57,600 positions a move | 60,000 | +87 [+75, +100] | 2,000 |
  | 10 seconds a game and 0.1 a move | the same | +72 [+54, +90] | 1,000 |
  | 60 seconds a game | the same | +101 [+83, +119] | 1,000 |

  Both sides have the same work on an ESP32, by an estimate of the cycles (`docs/SPEED.md`).
  The clock is made up and moves on with the positions searched; no game was lost on time.
  **No real board has confirmed that speed.**

- **It costs a little more** than 0.4: 6 to 7 KB of flash, 2 KB of the memory block (at least
  42,495 bytes instead of 40,383) and 32 bytes of stack. The block of 108 KB holds as before. A
  position takes about 4 % more cycles, by the estimate.
- **Training can be interrupted:** `tune/nettrain.c` keeps its state in a file if it is given one,
  and goes on from there with the same result.
- **Levels** spaced and measured again with the wider network: 133 Elo points a step on average,
  80 to 178, in 15,600 games between levels of Simon (`docs/LEVELS.md`). The steps are less even
  than in 0.4; each level is stronger than the one below it. They play differently from those of
  0.4, and their names stay.
- **The Arduino example `board_loop` says when it is ready.** A line typed before that could be
  lost, and the sketch then stayed silent.
- **A false alarm of the conformity test on the chip is gone.** An interrupt during the test's
  reference measurement could make the check of the stack fail, in about one run out of 25. The
  test was wrong, not the engine.
- Interface: unchanged.

## 0.4 (23 December 2026)

- **A small neural network values the positions**, in the place of the hand-set evaluation.
  It was trained from Simon's own games and scores only (`docs/NETWORK.md` tells how, and
  how to do it again). Against 0.3, on openings made and judged by Simon:

  | Network | 0.3 | Elo points | Games |
  |---|---|---|---|
  | 76,400 positions a move | 60,000 | +198 [+177, +221] | 1,000 |
  | 12,000 | 12,000 | +152 [+126, +180] | 600 |
  | 6,000 | 12,000 | -50 [-76, -25] | 600 |

  The first line gives both the same work on an ESP32, by an estimate of the cycles
  (`docs/SPEED.md`). **No real board has confirmed that speed.** The other two show what
  the network is worth if the estimate is wrong.
  With chess clocks, 1,000 games each: +221 [+200, +244] at 10 seconds a game and 0.1 a
  move, +222 [+200, +245] at 60 seconds a game, no game lost on time. That clock is made up
  and moves on with the positions searched, at the estimated speeds.
- **It costs memory:** 21 to 22 KB more flash and at least 6 KB more of the memory block,
  40,383 bytes instead of 34,047. The block of 108 KB holds as before. Built with
  `-DSIMON_NET=0` the engine keeps the hand-set evaluation and its size.
- **Levels** spaced and measured again with the network: 130 Elo points a step on average,
  90 to 161, in 15,600 games between levels of Simon (`docs/LEVELS.md`). They play
  differently from those of 0.3, and their names stay. Built with `-DSIMON_NET=0` the
  engine has the same rows, but the distances were not measured for that build.
- Interface: unchanged.

## 0.3 (23 December 2026)

- **Stronger than 0.2.1**, in games from openings made and judged by Simon:

  | Each side has | Elo points | Games |
  |---|---|---|
  | 30,000 positions a move | +115 [+98, +133] | 1,200 |
  | 90,000 positions a move | +144 [+118, +171] | 600 |
  | 300,000 positions a move | +144 [+111, +181] | 300 |
  | 10 seconds a game and 0.1 a move | +89 [+78, +100] | 3,000 |
  | 60 seconds a game | +123 [+105, +141] | 1,000 |

  The first three are about 1, 3 and 10 seconds a move on an ESP32, estimated with the
  unfavourable figure for the middle game (`docs/SPEED.md`). The games with chess clocks ran on
  a made-up clock, pauses included, before the change of the reductions, the last of the
  single changes below. No game was lost on time in 12,400 more, at eight time controls.
- **Levels** spaced and measured again with the new search: 120 Elo points a step on
  average, 87 to 154, in 15,600 games between levels of Simon (`docs/LEVELS.md`). They
  keep their names, but each plays a little differently from 0.2.1.
- **Coach** (`simon_coach.h`, optional): what is wrong with a position that was set up,
  what speaks for a move, and whether the last move was good (`docs/COACH.md`).
- **Game record** (`simon_pgn.h`, optional): moves in the usual short notation, PGN written
  and read in small pieces (`docs/PGN.md`).
- **A level that follows the person**: the setting `adapt` and `simon_game_over`.
- **Arduino**: a third sketch, the first game, which also writes the game down as PGN. The
  three busy files of the engine ask for speed where Arduino compiles for size: 8 to 10 %
  more positions a second on the emulated chip, for 940 to 1,528 bytes of flash.
- A small ESP-IDF firmware grew by 6,176 bytes with the game record and by 5,024 with the
  coach, library functions included (`docs/SPEED.md` has the size of the parts alone).
- The evaluation knows the kings' distance to passed pawns, pieces attacked by
  pawns, and outposts: +45 Elo points [+34, +55]. Near the leaves of the search late quiet
  moves are left out: +19 [+9, +30]. Each is measured against the same version without it,
  in 3,000 games at 12,000 positions a move, from openings made and judged by Simon.
- The search of captures uses what the transposition table knows, and a position the table
  does not know is searched less deep at first: +31 [+20, +41], measured in the same way.
- The search of captures has a limit of its own in every position. In 3,000 games it cost
  no measurable strength: +10 [0, +20]. Together with the change before it: +32 [+22, +43],
  and +43 [+21, +65] in 600 games at 60,000 positions a move.
- Quiet moves that cannot make up a deficit are left out in the last six plies instead of
  two: +13 [+3, +23].
- Late quiet moves are searched less deep where they never succeeded before or where the
  table names a better move, and deeper where they often succeeded: together +12 [+5, +19]
  in 6,000 games. Neither of the two alone showed a gain beyond doubt.
- **Defect of 0.2 removed:** with 50 ms for each move the engine's flag fell in about one
  move out of 25,000, because only a sixteenth of the time was kept back.
  `simon_clock_limits` now keeps back 2 ms more.

## 0.2.1 (23 December 2026)

- **Levels measured.** The numbers behind levels 0 to 19 are new, and `docs/LEVELS.md`
  gives the distance of each level from the one below, from 15,600 games between levels:
  116 Elo points a step on average, 67 to 189. These are distances between levels of
  Simon, not ratings.
- **Changed behaviour:** the levels keep their names, but play differently. The caps of
  the upper levels are lower: level 19 stops at 53,300 positions instead of 200,000.
- **Defect of 0.1 and 0.2 removed:** in positions with many queens on both sides the
  search of captures did not come to an end, so that not even the first depth was
  finished, after 5,000,000 positions in some of them. Limits on time and positions
  still held, but the move played then was a poor one. Such positions arise when they are
  set up by hand, hardly ever in a game. The first depth now takes under 10,000 positions
  in the four positions of the test. This limit does not touch
  ordinary play: 19,829 searches in games at all levels gave the same moves, values and
  numbers of positions with it as without it.
- **Time use, changed behaviour:** a depth once begun may now use the time up to the
  hard limit for the move, with a chess clock as with a fixed time per move. Before, it
  was cut off earlier, and the time spent on it was often lost. Moves can therefore take
  somewhat longer than in 0.2, but never longer than allowed. Against the same version
  with the old rule it gained 66 Elo points [+52, +81] in 1,400 games at 10 seconds a
  game and 0.1 a move, on a made-up clock. No game was lost on time in 3,600 more, at
  six time controls from 1 second a game to 10 seconds and 0.1 a move, with pauses of up
  to 20 ms. With a fixed time per move the gain has not been measured.
- **Arduino:** the sketch `board_bench` did not compile in 0.2, because Arduino
  leaves out one of its files. Both sketches are now compiled with Espressif's cores
  2.0.17 and 4.0.0 and run on the emulated chip.
- Interface: unchanged.

## 0.2 (23 December 2026)

**Changed behaviour:** `simon_state`, `simon_legal_moves` and `simon_get_fen` now answer
about the game while a search runs. In 0.1 they returned `SIMON_E_BUSY`; a firmware
that took this answer as a sign that the engine is thinking has to ask
`simon_side_to_move` instead, or remember it. Everything else is added.

- **Chess clocks.** `simon_clock.h` keeps the clocks of both sides: a time for the
  game, increment, delay, several periods, time per move, a different time for
  each side, flag fall, takeback (`docs/CLOCKS.md`).
- **Time use.** With a chess clock the engine thinks longer when its best move
  changes or its value drops, and shorter when there is one legal move or a clear
  recapture. The setting `reserve` stands for motors, network and pauses.
- **Thinking on the person's time.** `simon_ponder`, in the same slices.
- **Levels** have names (Beginner, Casual, Club, Strong, Full strength). Weak levels
  avoid moving to and fro.
- **Opening book** in three sizes, with more lines, the names of the openings
  (`simon_opening`) and four kinds of openings to choose from (setting
  `repertoire`). The form of the bytes is extended; books of the first form still
  work.
- **Settings** `reserve`, `ponder`, `resign`, `draws`.
- `simon_can_mate`: whether a flag fall loses or draws.
- Faster: about 4,900 cycles a position instead of 6,200, both estimated for the ESP32
  (`docs/SPEED.md`): a board with a rim, values of pawn positions kept, cheaper walks
  along lines. On a desktop another tenth in the middle game, from an evaluation that
  stops early when the result cannot matter.
- Interface: the smallest block accepted is now 33,991 bytes; ask `simon_arena_min()`.
- Documents: [the first game on one page](docs/FIRST-GAME.md),
  [integration](docs/INTEGRATION.md), [reference](docs/REFERENCE.md),
  [clocks](docs/CLOCKS.md), [levels](docs/LEVELS.md), [opening book](docs/BOOK.md),
  [speed](docs/SPEED.md), [testing](docs/TESTING.md).
- Interface: the setting `level` is of the kind `SIMON_CHOICE`, with a text for each
  value; its numbers are the same.

## 0.1 (23 December 2026)

- First complete engine: rules, search, evaluation, levels, settings, opening
  book, all inside one arena.
