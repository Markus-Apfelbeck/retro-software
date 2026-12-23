# Changelog

Changes to the interface are additive, or named here under "Interface".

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
