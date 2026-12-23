# Changes to the engine interface

For the authors of the firmware. The received contract, `openphantom_engine.h`,
is implemented as it stands: a firmware that includes only that header links
and plays. Everything below is additional and lives in `include/simon.h`.

## Three points in the received contract

1. **Include guard.** `openphantom_engine.h` has none, so a file that includes it
   twice, directly and through `simon.h`, does not compile. The copy here has a
   guard; please take it over. It is the only change.
2. **`op_engine_step` without a legal move.** Its 1 means "move in `*out`" and its
   0 means "call again", so mate and stalemate had no answer and the firmware
   would call for ever. It now returns the negative `SIMON_E_NO_MOVE` (-7).
3. **`skill` 0 is the weakest level.** A limits structure filled with zeros
   therefore plays as badly as possible. `simon.h` adds the value
   `SIMON_SKILL_FROM_SETTINGS` (255): use the level set with `simon_set`.

## What a firmware should do first: give the engine a clock

The contract asks for `max_millis` and says that the engine owns no clock. Both
together need one function from the firmware:

```c
static uint32_t now_us(void) { return (uint32_t)esp_timer_get_time(); }

simon_set_clock(now_us);                 /* before or after op_engine_init */
op_engine_init(arena, sizeof arena);
```

It counts **micro**seconds, because the budget of `op_engine_step` is given in
microseconds. It may wrap. Without a clock the engine still stops, but it counts
positions instead of time, at an assumed rate, and is only roughly on time.

## Thinking in slices

```c
simon_limits_t lim = { .base = { .max_millis = 5000, .skill = 12 } };
op_move_t move;
int r = simon_begin(&lim);               /* 1 started, 0 no legal move      */
if (r == 1) {
    while ((r = op_engine_step(2000, &move)) == 0)
        vTaskDelay(1);                   /* motion, network, buttons        */
    /* r == 1: move is valid; r < 0: error */
}
```

- `simon_begin(NULL)` takes level and time from the settings.
  `op_engine_step` without `simon_begin` does the same by itself.
- `max_millis` runs from `simon_begin` on, pauses between the slices included.
- `simon_abort(&move)` ends the search at once and gives the best move so far. It
  is always a legal move, even before the first step ("move now" button).
- `op_engine_new_game` and `op_engine_set_position_fen` end a running search;
  all other calls that need the position return `SIMON_E_BUSY` meanwhile.
- Chess clocks: `remaining_ms`, `increment_ms` and `moves_to_go` in the limits.
- The search keeps its whole state in the arena and does not call itself, so the
  task needs little stack however deep the search goes.

## The game, and draws

A FEN has no memory: from FENs alone the engine cannot see that a position comes
up for the third time, and may repeat moves in a won game. Better: set the
starting position once, then report every move of both sides.

```c
op_engine_new_game();
simon_make_move(&persons_move);          /* SIMON_E_MOVE if not legal       */
op_engine_bestmove(&lim, &move);         /* does not make the move itself   */
simon_make_move(&move);
```

- `simon_undo_move()` takes back the last move reported (up to 448 half-moves are
  always kept).
- `simon_state()` tells ongoing, checkmate, stalemate, and draws by repetition,
  by the fifty-move rule and by material. `op_engine_bestmove` returning 0 does
  not distinguish mate from stalemate.
- `simon_legal_moves("e2", list, max)` gives the moves of one square, for the
  lights and for checking what was put down; `NULL` gives all moves.
- `simon_in_check()`, `simon_side_to_move()`, `simon_get_fen()`.

## Hints and display

`simon_info()` gives value, distance to mate, depth, positions searched and the
line expected. A **hint** for the person is an ordinary search on the person's
turn with `skill = 20`; the move is not made. `resign` and `accept_draw` in the
same structure are suggestions with preliminary limits.

## Settings

`simon_setting_count()` and `simon_setting(i)` describe every setting (name,
title, kind, range, preset), so that a web page can build its form without
knowing them; `simon_set(name, value)` and `simon_get(name, &value)`. Store them
by name. Settings hold until changed or until `op_engine_init`.

| Name | Range | Preset | Meaning |
|---|---|---|---|
| `level` | 0..20 | 8 | playing strength (preliminary until calibrated) |
| `move_time` | 50..3600000 | 5000 | ms per move, if the limits give nothing else |
| `depth` | 0..60 | 0 | half-moves to look ahead at most, 0 = no limit |
| `nodes` | 0..10^9 | 0 | positions per move at most, 0 = no limit |
| `seed` | 0.. | 0 | fixed value: repeatable games; 0: different each time |
| `book` | 0, 1 | 1 | play from the opening book, if there is one |
| `variety` | 0, 1 | 1 | draw among the book's moves; 0: always its first choice |

A setting is listed only once it works. Planned next: playing style, draw offers.

## Opening book

`simon_set_book(bytes, length)` after `op_engine_init`. The bytes may lie in flash
as a constant array or in a buffer read from the file system; they are read in
place and must stay there. The present book has about 15 KB. Weak levels know
fewer moves of it. `simon_info` tells with `from_book` that a move came from it.

## Memory

`simon_arena_min()` is the smallest arena accepted (about 30 KB); everything
beyond it becomes transposition table. `simon_arena_used()` gives the bytes in
use. The arena need not be aligned. Outside of it the engine has two pointers.
