# Changelog

Changes to the interface are additive, or named here under "Interface".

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
