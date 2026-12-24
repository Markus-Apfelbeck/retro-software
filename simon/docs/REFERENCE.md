# Reference

Every function, structure, setting and error of the public headers. How to
put them together is told elsewhere: `INTEGRATION.md` for the firmware,
`CLOCKS.md` for chess clocks, `PGN.md` for the written game, `LEVELS.md` for the playing strength, `BOOK.md` for
the openings.

`tests/docs/check_docs.py` compares this file with the headers and the code:
declarations, members, values, ranges and presets.

| Header | Contents |
|---|---|
| `openphantom_engine.h` | the interface as the firmware defined it |
| `simon.h` | everything the engine offers beyond it; includes the former |
| `simon_clock.h` | the players' chess clocks, optional; includes `simon.h` |
| `simon_coach.h` | help for the person, optional; includes `simon.h` |
| `simon_pgn.h` | short notation and the written game, optional; includes `simon_clock.h` |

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
| `SIMON_MOVE_TEXT_MAX` | 8 | bytes for a move in short notation |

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
int simon_game_over(int person);
```

- `simon_setting` describes setting 0 to `simon_setting_count() - 1`, and gives
  `NULL` beyond. Both work before `op_engine_init`.
- `simon_get` and `simon_set` go by name. `SIMON_E_ARGUMENT` for an unknown name or
  a value out of range; the old value stays.
- A value holds from the next search on, until changed or until `op_engine_init`.
  Store settings by name: names stay, the order may change.
- `simon_game_over` tells the result of a game: 1 = the person won, 0 = drawn, -1 = lost.
  With the setting `adapt` on, `level` goes up by one after a win and down by one
  after a defeat, by two from the third equal result in a row on. Returns the level for
  the next game; store it. With `adapt` off nothing changes.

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
| `adapt` | 0 | 1 | 0 | the level follows the person's results, see `simon_game_over` |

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

## Coach

In `simon_coach.h`; [COACH.md](COACH.md) explains it with examples.

```c
int simon_check_fen(const char *fen, simon_fault_t *fault);
const char *simon_fault_text(int kind);
int simon_why(const op_move_t *move, simon_why_t *out, int max);
int simon_why_text(const simon_why_t *why, char *buffer, size_t bytes);
int simon_judge_start(simon_judge_t *judge, const simon_limits_t *limits);
int simon_judge_step(simon_judge_t *judge, uint32_t budget_micros);
int simon_judge_cancel(simon_judge_t *judge);
const char *simon_verdict_text(int verdict);
```

- `simon_check_fen` returns 0 if the position is possible, 1 if not, with the reason in
  `*fault`. Neither the game nor a search is touched.
- `simon_fault_text` and `simon_verdict_text` return an English text, `""` for a number
  that has none.
- `simon_why` writes at most `max` reasons for a legal move in the present position, the
  most important first, and returns how many. `SIMON_E_MOVE` if the move is not
  legal. A search under way is not disturbed.
- `simon_why_text` writes one reason, at most 48 bytes; a smaller buffer gets a cut text.
- `simon_judge_start` begins to judge the last move of the game and takes it back for a
  while. `limits` holds for each of two searches; `NULL` means 1 s. `SIMON_E_MOVE`
  if there is no last move, `SIMON_E_BUSY` during a search.
- `simon_judge_step` works for the given time. 1 = finished, 0 = not yet, negative = error;
  after 1 and after an error the game is as before. `SIMON_E_ARGUMENT` if the limits were
  too small to value anything.
- `simon_judge_cancel` ends the judging and restores the game. Harmless if none is
  under way.

### `simon_fault_t`

| Member | Meaning |
|---|---|
| `kind` | what is wrong, see `simon_fault_kind_t` |
| `side` | whose pieces, 0 = White, 1 = Black |
| `square` | where, or `""` |

### `simon_fault_kind_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_FAULT_NONE` | 0 | the position is possible |
| `SIMON_FAULT_TEXT` | 1 | not a FEN |
| `SIMON_FAULT_NO_KING` | 2 | a king is missing |
| `SIMON_FAULT_KINGS` | 3 | more than one king of a colour; `square` is one of them |
| `SIMON_FAULT_PAWN_ROW` | 4 | a pawn on the first or last row |
| `SIMON_FAULT_PAWNS` | 5 | more than eight pawns |
| `SIMON_FAULT_PIECES` | 6 | more pieces than promotions can explain |
| `SIMON_FAULT_KINGS_TOUCH` | 7 | the kings stand next to each other |
| `SIMON_FAULT_CHECK` | 8 | the side that is not to move is in check |
| `SIMON_FAULTS` | 9 | how many there are |

### `simon_why_t`

| Member | Meaning |
|---|---|
| `kind` | the reason, see `simon_why_kind_t` |
| `moves` | with `SIMON_WHY_MATE`: in how many moves |
| `piece` | the piece it is about, `'p'`, `'n'`, `'b'`, `'r'`, `'q'`, or 0 |
| `square` | its square, or `""`; with `SIMON_WHY_SAVES` the one it stood on before the move |

### `simon_why_kind_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_WHY_NOTHING` | 0 | not used in answers |
| `SIMON_WHY_MATE` | 1 | mates, or forces mate |
| `SIMON_WHY_WINS` | 2 | takes this piece and comes out ahead |
| `SIMON_WHY_PROMOTES` | 3 | a pawn becomes a piece |
| `SIMON_WHY_THREATENS_MATE` | 4 | mate next move if nothing is done |
| `SIMON_WHY_SAVES` | 5 | this piece was about to be lost |
| `SIMON_WHY_THREATENS` | 6 | could win this piece next |
| `SIMON_WHY_EXCHANGES` | 7 | takes this piece and comes out even |
| `SIMON_WHY_CHECK` | 8 | gives check |
| `SIMON_WHY_CASTLES` | 9 | castles |
| `SIMON_WHYS` | 10 | how many there are |

### `simon_judge_t`

| Member | Meaning |
|---|---|
| `verdict` | see `simon_verdict_t` |
| `played` | the move that was judged |
| `better` | the engine's own choice |
| `played_cp` | value of the played move in hundredths of a pawn, for the side that made it |
| `better_cp` | value of the engine's choice, likewise |
| `phase` | the engine's own |
| `hopeless` | the engine's own |
| `hopeless_at` | the engine's own |
| `limits` | the engine's own |

### `simon_verdict_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_MOVE_BEST` | 0 | the engine would have played it |
| `SIMON_MOVE_GOOD` | 1 | nearly as good |
| `SIMON_MOVE_INACCURACY` | 2 | costs a little |
| `SIMON_MOVE_MISTAKE` | 3 | costs about a pawn in an even game |
| `SIMON_MOVE_BLUNDER` | 4 | costs more |

## The written game

```c
int simon_move_text(const op_move_t *move, char *buffer, size_t bytes);
int simon_move_from_text(const char *text, op_move_t *move);
void simon_pgn_times_clear(simon_pgn_times_t *times);
int simon_pgn_time(simon_pgn_times_t *times, uint32_t left_ms);
int simon_pgn_write(const simon_pgn_tags_t *tags, void (*put)(void *context, const char *text), void *context);
void simon_pgn_read_start(simon_pgn_reader_t *reader, simon_pgn_times_t *times, simon_pgn_tag_fn tag, void *context);
int simon_pgn_read(simon_pgn_reader_t *reader, const char *text, size_t length);
typedef void (*simon_pgn_tag_fn)(void *context, const char *name, const char *value);
```

- `simon_move_text` writes a legal move of the present position in short notation.
  `SIMON_E_MOVE` if it is not legal, `SIMON_E_ARGUMENT` if `bytes` is less than
  `SIMON_MOVE_TEXT_MAX`. Allowed during a search.
- `simon_move_from_text` finds the legal move that is meant. `SIMON_E_MOVE` if there is
  none, or more than one. Allowed during a search.
- `simon_pgn_times_clear` forgets all times; for a new game.
- `simon_pgn_time` notes the time left of the side that has just moved, after
  `simon_make_move`. `SIMON_NO_LIMIT` means not known.
- `simon_pgn_write` writes the game through `put`. `tags` may be `NULL`. Allowed during
  a search. `SIMON_E_ARGUMENT` if `put` is `NULL` or the result is no `simon_result_t`.
- `simon_pgn_read_start` gets ready for one game. `times` and `tag` may be `NULL`.
- `simon_pgn_read` reads the next piece of the text; `length` 0 says that it is over.
  1 = the game is complete, 0 = more is needed, or there was no game. `SIMON_E_MOVE`
  and `SIMON_E_FEN` at an error in the text, `SIMON_E_STATE` if the reader has finished
  or failed before. It ends a search under way.
- A `simon_pgn_tag_fn` gets each tag of the text; both strings are gone after the call.

### `simon_pgn_times_t`

| Member | Meaning |
|---|---|
| `left_s` | the caller's array: seconds left, 65535 = not known |
| `room` | entries in it |

### `simon_pgn_tags_t`

| Member | Meaning |
|---|---|
| `event` | text, `NULL` = not known; so for the next five |
| `site` | place |
| `date` | as `"2026.12.23"` |
| `round` | round |
| `white` | name |
| `black` | name |
| `termination` | how the game ended, such as `"time forfeit"`, or `NULL` |
| `control` | time control, or `NULL` |
| `times` | clock times, or `NULL` |
| `result` | a `simon_result_t` |

### `simon_result_t`

| Name | Value | Meaning |
|---|---|---|
| `SIMON_RESULT_BOARD` | 0 | as the board says |
| `SIMON_RESULT_WHITE` | 1 | White has won |
| `SIMON_RESULT_BLACK` | 2 | Black has won |
| `SIMON_RESULT_DRAW` | 3 | draw |
| `SIMON_RESULT_OPEN` | 4 | not finished, or not known |

### `simon_pgn_reader_t`

May be read, but is written by the functions only.

| Member | Meaning |
|---|---|
| `times` | as given to `simon_pgn_read_start` |
| `tag` | the same |
| `context` | the same |
| `used` | bytes of the last piece that belong to this game |
| `moves` | half-moves read |
| `result` | a `simon_result_t`, when the game is complete |
| `text` | after `SIMON_E_MOVE` the word that is no move |
| `name` | the reader's own |
| `seconds` | the same |
| `number` | the same |
| `state` | the same |
| `begun` | the same |
| `depth` | the same |
| `clock` | the same |
| `length` | the same |
| `line_start` | the same |
