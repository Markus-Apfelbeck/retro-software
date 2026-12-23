# Reference

Every function, structure, setting and error of the three public headers. How to
put them together is told elsewhere: `INTEGRATION.md` for the firmware,
`CLOCKS.md` for chess clocks, `LEVELS.md` for the playing strength, `BOOK.md` for
the openings.

`tests/docs/check_docs.py` compares this file with the headers and the code:
declarations, members, values, ranges and presets.

| Header | Contents |
|---|---|
| `openphantom_engine.h` | the interface as the firmware defined it |
| `simon.h` | everything the engine offers beyond it; includes the former |
| `simon_clock.h` | the players' chess clocks, optional; includes `simon.h` |

## Common to all calls

- One engine, one calling task. The calls must not overlap.
- No call allocates memory, waits, prints or uses the operating system.
- 0 or a positive number is success, a negative one an error of the next table.
- Squares are `"a1"` to `"h8"`, sides 0 = White and 1 = Black, times
  milliseconds unless the name says `us` or `micros`.
- Before `op_engine_init` has succeeded, every call that returns an `int` and
  needs the engine gives `SIMON_E_STATE`.

### Errors

| Name | Value | Meaning |
|---|---|---|
| `SIMON_OK` | 0 | no error |
| `SIMON_E_STATE` | -1 | `op_engine_init` has not succeeded yet; for a clock: not now |
| `SIMON_E_ARENA` | -2 | memory block missing or too small |
| `SIMON_E_FEN` | -3 | not a FEN, or not a possible position |
| `SIMON_E_MOVE` | -4 | move not legal, or none to take back |
| `SIMON_E_ARGUMENT` | -5 | null pointer, unknown name, value out of range |
| `SIMON_E_BUSY` | -6 | a search is under way: finish it or call `simon_abort` |
| `SIMON_E_NO_MOVE` | -7 | only from `op_engine_step`: mate or stalemate |

### Constants

| Name | Value | Meaning |
|---|---|---|
| `SIMON_API` | 2 | grows by one whenever `simon.h` gains something |
| `SIMON_SKILL_FROM_SETTINGS` | 255 | as `skill`: use the setting `level` |
| `SIMON_PV_MAX` | 8 | moves in `simon_info_t.pv` |
| `SIMON_PERIODS` | 4 | periods in a time control |
| `SIMON_CLOCK_TAKEBACK` | 32 | half-moves the clock can take back |
| `SIMON_NO_LIMIT` | 4294967295 | time left on a clock without a limit |

## Start

```c
int op_engine_init(void *arena, size_t arena_bytes);
void op_engine_new_game(void);
const char *op_engine_name(void);
size_t simon_arena_min(void);
size_t simon_arena_used(void);
void simon_set_clock(simon_clock_fn now_us);
typedef uint32_t (*simon_clock_fn)(void);
```

- `op_engine_init` takes the memory block, sets every setting to its preset and
  begins a game. `SIMON_E_ARENA` if the block is missing or smaller than
  `simon_arena_min()`. The block need not be aligned and must stay in place. May
  be called again. The book has to be handed over again afterwards, the clock not.
- `op_engine_new_game` sets up the normal starting position, forgets what was
  learned in the last game and ends a running search. Settings and book stay.
  Without effect before `op_engine_init`.
- `op_engine_name` gives name and version, also before `op_engine_init`.
- `simon_arena_used` gives the bytes in use, transposition table included; 0
  before `op_engine_init`.
- `simon_set_clock` names a function that returns a free-running counter of
  microseconds, 32 bits, which may start anywhere and wrap. `NULL` takes it away.
  May be called at any time before a search. Without a clock, time is estimated
  from the positions searched and is only roughly right.

## The game

```c
int op_engine_set_position_fen(const char *fen);
int simon_make_move(const op_move_t *move);
int simon_undo_move(void);
int simon_state(void);
int simon_in_check(void);
int simon_side_to_move(void);
int simon_can_mate(int side);
int simon_legal_moves(const char *square, op_move_t *out, int max);
int simon_get_fen(char *buffer, size_t bytes);
```

- `op_engine_set_position_fen` begins a game from a position and ends a running
  search. `SIMON_E_FEN`, `SIMON_E_ARGUMENT`: the old position stays.
- `simon_make_move` makes a move of either side for good. A promotion without a
  letter means a queen. `SIMON_E_MOVE` if it is not legal, `SIMON_E_BUSY` during a
  search; while the engine thinks on the person's time it is allowed.
- `simon_undo_move` takes back the last move. The last 448 half-moves at least can
  be taken back. `SIMON_E_MOVE` if there is none, `SIMON_E_BUSY` as above.
- `simon_state` gives a `simon_state_t`.
- `simon_in_check` gives 1 if the king of the side to move is attacked, else 0.
- `simon_side_to_move` gives 0 for White, 1 for Black.
- `simon_can_mate` gives 1 if the side could still give mate by some series of
  moves, else 0. If the other side's flag falls and this is 0, the game is drawn.
- `simon_legal_moves` writes at most `max` moves of the piece on `square`, or of all
  pieces with `NULL`, and returns how many there are, which may be more than
  `max`. `out` may be `NULL` to count only. A promotion counts as four moves. No
  position has more than 218. `SIMON_E_ARGUMENT` if `square` is no square.
- `simon_get_fen` writes the position; 90 bytes always suffice.
  `SIMON_E_ARGUMENT` if there are too few.

The questions, from `simon_state` on, may be asked during a search too and are
about the game, not about what the engine looks at.

### `op_move_t`

| Member | Meaning |
|---|---|
| `from` | square, `"e2"` |
| `to` | square; castling is the king's move, `"e1"` to `"g1"` |
| `promo` | `'q'`, `'r'`, `'b'`, `'n'` for a promotion, else 0 |

### `simon_state_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_ONGOING` | 0 | the game goes on |
| `SIMON_CHECKMATE` | 1 | the side to move has lost |
| `SIMON_STALEMATE` | 2 | drawn: no legal move and no check |
| `SIMON_DRAW_REPETITION` | 3 | the position is there for the third time |
| `SIMON_DRAW_FIFTY` | 4 | fifty moves of each side without capture or pawn move |
| `SIMON_DRAW_MATERIAL` | 5 | neither side can give mate any more |

## Thinking

```c
int op_engine_bestmove(const op_engine_limits_t *lim, op_move_t *out);
int op_engine_step(uint32_t budget_micros, op_move_t *out);
int simon_begin(const simon_limits_t *limits);
int simon_abort(op_move_t *out);
int simon_ponder(const simon_limits_t *limits, op_move_t *guess);
int simon_info(simon_info_t *out);
```

- `op_engine_bestmove` thinks until the limits are reached. 1 = move in `*out`,
  0 = no legal move. It does not make the move. `lim` may be `NULL`: the settings
  decide.
- `simon_begin` starts a search and returns at once. 1 = started, 0 = no legal
  move. `NULL` as above. A search still under way is dropped.
- `op_engine_step` thinks for about `budget_micros`. 1 = done, move in `*out`;
  0 = call again; `SIMON_E_NO_MOVE` = mate or stalemate. Without `simon_begin` it
  begins a search by itself, with the settings.
- `simon_abort` ends the search now. 1 = best move so far in `*out`, always a legal
  one; 0 = no search was under way or finished.
- `simon_ponder` lets the engine think on the person's time, after its own move has
  been made. It guesses the reply, writes it to `*guess` (which may be `NULL`) and
  thinks about its own answer. `op_engine_step` then works on and returns 0 each
  time. The firmware goes on as usual: `simon_make_move`, then `simon_begin` or
  `op_engine_bestmove`. After a right guess the search goes on and the time
  already spent counts. 1 = thinking, 0 = nothing to think about or the setting
  `ponder` is off, `SIMON_E_BUSY` during a search. The level in `limits` must be
  the one used afterwards, or the work is lost.
- `simon_info` tells about the search under way or the last one. All zero if there
  was none since the last move.

### `op_engine_limits_t`

| Member | Meaning |
|---|---|
| `max_millis` | longest time for this move, 0 = none |
| `max_depth` | half-moves to look ahead at most, 0 = no limit |
| `skill` | level 0 to 20, higher values count as 20; or `SIMON_SKILL_FROM_SETTINGS`. 0 is the weakest level, not "unset" |

### `simon_limits_t`

| Member | Meaning |
|---|---|
| `base` | the three above |
| `remaining_ms` | time until the flag of the side to move falls, 0 = no chess clock |
| `increment_ms` | what comes back after the move, also with a delay |
| `max_nodes` | positions to search at most, 0 = no limit |
| `moves_to_go` | moves to the next time control, 0 = rest of the game |

Whatever is reached first ends the search; the level has limits of its own. Only
if `max_millis`, `max_depth`, `max_nodes` and `remaining_ms` are all 0, the settings
`move_time`, `depth` and `nodes` take their place.

### `simon_info_t`

| Member | Meaning |
|---|---|
| `score_cp` | value in hundredths of a pawn, positive = good for the side to move |
| `mate_in` | moves to mate, positive = giving it, negative = receiving it, 0 = none seen |
| `depth` | last depth finished, in half-moves |
| `seldepth` | longest line looked at |
| `nodes` | positions searched |
| `micros` | time used, 0 without a clock |
| `from_book` | 1 = the move comes from the opening book |
| `resign` | 1 = the engine gives up: it stood 9 pawns or more behind after each of its last three searches, and the setting `resign` is on |
| `accept_draw` | 1 = the engine takes a draw if offered now, as the setting `draws` says |
| `pv_length` | moves in `pv` |
| `pv` | the line expected; the first is the move itself |

## Settings

```c
int simon_setting_count(void);
const simon_setting_t *simon_setting(int index);
int simon_get(const char *name, int32_t *value);
int simon_set(const char *name, int32_t value);
```

- `simon_setting` describes setting 0 to `simon_setting_count() - 1`, and gives
  `NULL` beyond. Both work before `op_engine_init`.
- `simon_get` and `simon_set` go by name. `SIMON_E_ARGUMENT` for an unknown name or
  a value out of range; the old value stays.
- A value holds from the next search on, until changed or until `op_engine_init`.
  Store settings by name: names stay, the order may change.

| Name | Least | Most | Preset | Meaning |
|---|---|---|---|---|
| `level` | 0 | 20 | 8 | playing strength, used with `SIMON_SKILL_FROM_SETTINGS`; `choices` has the names, "Beginner 1" to "Full strength" |
| `move_time` | 50 | 3600000 | 5000 | ms per move, if the limits give nothing else |
| `depth` | 0 | 60 | 0 | half-moves to look ahead at most, 0 = no limit; as above |
| `nodes` | 0 | 1000000000 | 0 | positions per move at most, 0 = no limit; as above |
| `seed` | 0 | 2147483647 | 0 | another value than 0: the same game each time, if the limits count positions or depth and not time |
| `book` | 0 | 1 | 1 | play from the opening book, if there is one |
| `variety` | 0 | 1 | 1 | draw among the book's moves; 0 = always its first choice |
| `repertoire` | 0 | 4 | 0 | kind of openings: 0 = Any, 1 = Classical, 2 = Sharp, 3 = Quiet, 4 = Rare |
| `reserve` | 0 | 30000 | 100 | ms lost per move outside the engine while its chess clock runs; counts with `remaining_ms` only |
| `ponder` | 0 | 1 | 1 | think on the person's time, when the firmware calls `simon_ponder` |
| `resign` | 0 | 1 | 1 | give up when hopeless; shown by `simon_info` |
| `draws` | 0 | 2 | 1 | accept a draw: 0 = Never, 1 = When not better, 2 = Always; shown by `simon_info` |

### `simon_setting_t`

| Member | Meaning |
|---|---|
| `name` | stable, for storage and requests |
| `title` | for people |
| `choices` | with `SIMON_CHOICE` one text for each value from `min` to `max`, else `NULL` |
| `min` | least value |
| `max` | greatest value |
| `preset` | value after `op_engine_init` |
| `kind` | a `simon_kind_t` |

### `simon_kind_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_SWITCH` | 0 | off or on |
| `SIMON_NUMBER` | 1 | a number from `min` to `max` |
| `SIMON_CHOICE` | 2 | one of `choices` |

## Opening book

```c
int simon_set_book(const void *bytes, size_t length);
const char *simon_opening(void);
```

- `simon_set_book` hands over the bytes of a book, which are read where they are
  and must stay there. `NULL` takes the book away. After `SIMON_E_ARGUMENT`, the
  bytes being no book, there is none, not even the one before. Call it after
  `op_engine_init` and before the first move, since names count from there.
- `simon_opening` gives the name of the opening for a display, such as "Sicilian,
  Dragon": plain ASCII, at most 63 letters. It becomes more exact as the game goes
  on and then stays. `NULL` while there is no name, and before `op_engine_init`.

## Chess clocks

```c
int simon_clock_setup(simon_clock_t *clock, const simon_time_control_t *white, const simon_time_control_t *black);
int simon_clock_start(simon_clock_t *clock, int side, uint32_t now_us);
int simon_clock_move(simon_clock_t *clock, uint32_t now_us);
int simon_clock_pause(simon_clock_t *clock, uint32_t now_us);
int simon_clock_resume(simon_clock_t *clock, uint32_t now_us);
int simon_clock_takeback(simon_clock_t *clock);
int simon_clock_give(simon_clock_t *clock, int side, uint32_t ms, uint32_t now_us);
uint32_t simon_clock_left(simon_clock_t *clock, int side, uint32_t now_us);
uint32_t simon_clock_used(simon_clock_t *clock, uint32_t now_us);
uint32_t simon_clock_delay(simon_clock_t *clock, uint32_t now_us);
int simon_clock_flag(simon_clock_t *clock, uint32_t now_us);
int simon_clock_limits(simon_clock_t *clock, uint32_t now_us, simon_limits_t *limits);
int simon_time_preset_count(void);
const simon_time_preset_t *simon_time_preset(int index);
```

These functions need no `op_engine_init`. `clock` must not be `NULL`; that is not
checked. `now_us` is the counter of `simon_set_clock`.

- `simon_clock_setup`: both clocks full and paused, White's turn. `NULL` = no limit.
  The controls must stay in place. `SIMON_E_ARGUMENT` if a control makes no sense;
  then nothing is changed.
- `simon_clock_start`: the game begins with this side. `SIMON_E_STATE` once the clock
  has run or a move was made.
- `simon_clock_move`: the side to move has moved. 1 = done, 0 = its flag had fallen
  and nothing is changed. A paused clock passes the turn and stays paused.
- `simon_clock_pause`, `simon_clock_resume`: no harm if it is paused, or running,
  already. Resuming gives `SIMON_E_STATE` after a flag has fallen.
- `simon_clock_takeback`: both clocks as at the beginning of the turn taken back,
  flag up, paused. `SIMON_E_MOVE` if no move is remembered.
- `simon_clock_give`: more time for a side, its fallen flag up again and paused.
  `SIMON_E_ARGUMENT` for 0 ms or a side without a limit.
- `simon_clock_left`: time to display, or `SIMON_NO_LIMIT`. 0 only when the flag has
  fallen.
- `simon_clock_used`: time used in this turn, without pauses.
- `simon_clock_delay`: what remains of the delay in this turn, 0 with all other
  kinds.
- `simon_clock_flag`: a `simon_flag_t`.
- `simon_clock_limits`: fills in the time in `*limits` for the side to move and
  leaves the rest alone. 1 = done, 0 = the flag has fallen.
- `simon_time_preset`: ready-made time control 0 to `simon_time_preset_count() - 1`,
  `NULL` beyond. `CLOCKS.md` lists them.

### `simon_time_control_t`

| Member | Meaning |
|---|---|
| `period` | up to four, in their order; one with `time_ms` 0 ends the list |
| `kind` | a `simon_time_kind_t` |

### `simon_period_t`

| Member | Meaning |
|---|---|
| `time_ms` | added to the clock when the period begins |
| `bonus_ms` | increment or delay for the moves made in it |
| `moves` | moves to make in it, 0 = rest of the game; a last period with a number repeats |

### `simon_time_kind_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_TIME_NONE` | 0 | no limit |
| `SIMON_TIME_INCREMENT` | 1 | the bonus is added after each move |
| `SIMON_TIME_DELAY` | 2 | the clock waits for the length of the bonus before it runs |
| `SIMON_TIME_BRONSTEIN` | 3 | the time used comes back after the move, at most the bonus |
| `SIMON_TIME_PER_MOVE` | 4 | the time of the one period for each single move |

### `simon_time_preset_t`

| Member | Meaning |
|---|---|
| `name` | stable, for storage |
| `title` | for people |
| `control` | the time control; may be handed to `simon_clock_setup` as it is |

### `simon_clock_t`

May be read, but is written by the functions only.

| Member | Meaning |
|---|---|
| `control` | the time controls of White and Black |
| `left_ms` | time of each side at the beginning of the turn |
| `used_ms` | time used in this turn, as of the last look |
| `counted_us` | reading of the counter up to which that is counted |
| `before_ms` | for taking back |
| `moves` | moves made by each side |
| `kept` | half-moves that can be taken back |
| `side` | whose turn it is |
| `running` | 0 = paused |
| `fallen` | a `simon_flag_t` |

### `simon_flag_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_FLAG_NONE` | 0 | both have time |
| `SIMON_FLAG_WHITE` | 1 | White's flag has fallen |
| `SIMON_FLAG_BLACK` | 2 | Black's flag has fallen |
