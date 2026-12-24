# Chess clocks

`simon_clock.h` keeps the clocks of both players for the firmware: it counts,
adds what is due after a move, notices the flag, takes moves back, and tells the
engine how much time it has. It is optional. A firmware with clocks of its own
fills in `remaining_ms`, `increment_ms` and `moves_to_go` of `simon_limits_t`
itself.

The clock is one structure of 160 bytes (on a 32-bit processor) that belongs to
the caller. It lies outside the engine's memory block of 110,592 bytes. There is
no timer in it: every call brings the present reading of the microsecond counter,
the same one that `simon_set_clock` wants.

## In a game

```c
static simon_clock_t clock;
static const simon_time_control_t person = { { { 600000, 5000, 0 } }, SIMON_TIME_INCREMENT };
static const simon_time_control_t engine = { { { 180000, 2000, 0 } }, SIMON_TIME_INCREMENT };

void begin_game(void)                      /* the person has White, 10 min + 5 s */
{
    op_engine_new_game();
    simon_clock_setup(&clock, &person, &engine);
    simon_clock_start(&clock, 0, now_us());
}

int person_has_moved(const op_move_t *move)
{
    int result = simon_make_move(move);
    if (result < 0) return result;         /* not legal: the clock runs on */
    if (!simon_clock_move(&clock, now_us())) {
        simon_undo_move();
        return 0;                          /* the flag fell first */
    }
    return 1;
}

int engine_moves(uint8_t level)
{
    simon_limits_t limits = { { 0, 0, level }, 0, 0, 0, 0 };
    op_move_t move;
    int result;

    if (!simon_clock_limits(&clock, now_us(), &limits)) return 0;
    if ((result = simon_begin(&limits)) <= 0) return result;
    while ((result = op_engine_step(2000, &move)) == 0) pause_briefly();
    if (result < 0) return result;

    simon_clock_pause(&clock, now_us());   /* decided: the arm costs nobody time */
    simon_make_move(&move);
    drive(&move);
    if (!simon_clock_move(&clock, now_us())) return 0;
    simon_clock_resume(&clock, now_us());
    return 1;
}
```

Three things to know:

- **Look at a running clock at least once an hour.** The counter wraps after 71
  minutes. Any call with `now_us` will do; a display does it by itself. A paused
  clock may wait as long as it likes. A reading up to a minute older than one
  already used counts as no time and does no harm.
- **Pause while the arm moves.** `simon_clock_move` on a paused clock passes the
  turn without starting the other side. Otherwise the person pays for the way of
  the engine's piece. What is still lost while the engine's clock runs, such as
  the pauses between the slices, belongs into the setting `reserve`. (A pause on the
  ESP32: `simon_esp32_pause`, see [INTEGRATION.md](INTEGRATION.md).)
- **Measure what a move loses, and set `reserve` to it**, above all for very fast
  games. Too little risks the flag. Too much costs strength only where the time per
  move is about as long as the reserve: with pauses of up to 20 ms, 25 ms in place of
  the preset 100 gained 33 Elo points [+23, +43] in 3,000 games at 10 s + 0.1 s, and
  nothing measurable at 60 s and at 60 s + 0.6 s, in 1,000 games each.
- **The time controls are not copied.** They stay where they are, as constants or
  in memory, for as long as the clock is used.

## Thinking on the person's time

While the person's clock runs, the engine can think about its answer to the reply
it expects:

```c
op_move_t persons_move;

int wait_for_person(uint8_t level)         /* right after engine_moves */
{
    simon_limits_t limits = { { 0, 0, level }, 0, 0, 0, 0 };
    op_move_t unused;
    int thinking = simon_ponder(&limits, NULL);

    while (!person_moved(&persons_move)) { /* the firmware's sensors */
        if (thinking == 1) op_engine_step(2000, &unused);   /* 0 every time */
        pause_briefly();
        if (simon_clock_flag(&clock, now_us())) return 0;
    }
    return person_has_moved(&persons_move);
}
```

Nothing else changes. If the person makes the expected move, the next `simon_begin`
goes on with that search and counts the time already spent, so the engine often
answers at once and saves its own clock. If not, it starts afresh. The level must
be the same both times. The setting `ponder` switches it off; `simon_ponder` then
returns 0 and the loop only waits.

## Kinds of time control

`left` in the tables is what `simon_clock_left` gives after the move. The numbers
are those of the examples in `tests/clock/clock.c`.

### Increment

`SIMON_TIME_INCREMENT`: `bonus_ms` is added after each move, used or not, so a
quick move wins time. With `bonus_ms` 0 it is the plain clock for a whole game.

3 min + 2 s:

| Thinks | Left |
|---|---|
| | 3:00 |
| 5 s | 2:57 |

The other side answers in 1 s and has 3:01.

The first increment comes after the first move. Where the rules give it before,
add it to `time_ms`.

### Delay

`SIMON_TIME_DELAY`: the clock waits `bonus_ms` in every turn before it runs. Time
is never won. `simon_clock_delay` gives what remains of the wait, for the display.

1 min with 5 s delay:

| Thinks | Left | |
|---|---|---|
| 3 s so far | 1:00 | 2 s of the delay remain |
| 7 s | 0:58 | 7 less 5 |
| 63 s | flag | 5 s delay and the 58 s left |

### Bronstein delay

`SIMON_TIME_BRONSTEIN`: the clock runs at once, and after the move the time used
comes back, at most `bonus_ms`. After a move it has the same value as with the
simple delay. The difference is the flag: the bonus comes only with the move, so
the time on the clock is all there is for this turn.

1 min with 5 s:

| Thinks | Left | |
|---|---|---|
| 3 s so far | 0:57 | |
| 3 s | 1:00 | all of it back |
| 7 s, from 1:00 | 0:58 | 5 of 7 back |
| 60 s, from 1:00 | flag | with the simple delay it falls after 65 s |

### Several periods

Up to four, each with its time, its bonus and its number of moves. When the moves
of a period are made, the time of the next one is added to what is left. If the
last period has a number of moves, it repeats; if that number is 0, it lasts for
the rest of the game.

40 moves in 2 h, then 1 h (`tournament-120-60`): who takes one minute for each
move has 80 min left after move 40, and 60 more: 2:20 h.

3 moves in 60 s, then again and again 2 moves in 30 s + 1 s:

| Move | Thinks | Left | |
|---|---|---|---|
| 1 | 10 s | 0:50 | |
| 2 | 10 s | 0:40 | |
| 3 | 10 s | 1:00 | 30 s kept, 30 s new |

The bonus belongs to the moves of its period: here the first second comes after
move 4.

### Time per move

`SIMON_TIME_PER_MOVE`: `time_ms` for each single move; what is left is lost. For
quick play and for drills, and just as well for correspondence with days per move
(`days-3`). The longest time any clock can hold is 49 days.

For the engine `simon_clock_limits` sets `max_millis` and keeps back one
sixteenth and 2 ms, because the flag falls at the very end of the time. With
slices of 2 ms and pauses of 1 ms that was enough down to 50 ms per move: no flag
fell in 140,715 moves, half of them with 50 ms and half with 100, on a made-up
clock. A firmware with longer pauses should keep them well below a sixteenth of the
time.

### No limit, and different times

`NULL`, or a control of zeros, means no limit: nothing ever falls, and only the
time used is counted (`simon_clock_used`). `simon_clock_limits` then sets no time
and the engine's settings decide.

White and Black each have their own control, and any two kinds go together: ten
minutes for the person against one for the engine, or no limit for the person and
10 s a move for the engine.

## The flag

It falls when the clock reaches 0, not a moment later: a move at exactly 0 is too
late. Before that at least 1 ms is left, so a display that rounds **up** to full
seconds shows 0:00 only when the flag has fallen.

After that both clocks stand still. What it means is a question of the rules of
chess: it loses, unless `simon_can_mate` is 0 for the opponent; then the game is
drawn. At home one may also wish to go on: `simon_clock_give` gives the fallen
side more time and raises the flag, `simon_clock_resume` lets it run.

## Taking back

`simon_clock_takeback` restores both clocks to where they were when the turn of
the move taken back began, across the end of a period too. The thinking since
then costs nobody anything. The clock is paused afterwards, since the pieces have
to go back first. To take back the engine's move and the person's own, call it
twice, together with `simon_undo_move`.

32 half-moves are remembered. Beyond them it returns `SIMON_E_MOVE` and changes
nothing; ask it before `simon_undo_move`, and clock and game stay together.

Time given with `simon_clock_give` stays given when moves are taken back.

## Accuracy

The clock counts whole milliseconds. How often it is looked at does not change
the result: a rest below 1 ms is kept for the next look. Only at a pause and at
the end of a turn such a rest is dropped, in favour of the player.

## Switching off

A paused clock is plain data and may be stored. After the restart copy it back,
let `control[0]` and `control[1]` point to the time controls again, and resume.

## Ready-made time controls

`simon_time_preset(i)` lists them for a menu; store the choice by name.

| Name | Title |
|---|---|
| `none` | No limit |
| `bullet-1` | Bullet, 1 min |
| `bullet-2-1` | Bullet, 2 min + 1 s a move |
| `blitz-3-2` | Blitz, 3 min + 2 s a move |
| `blitz-5` | Blitz, 5 min |
| `rapid-10` | Rapid, 10 min |
| `rapid-15-10` | Rapid, 15 min + 10 s a move |
| `rapid-25-delay` | Rapid, 25 min, 5 s delay |
| `classical-60` | Classical, 60 min |
| `classical-90-30` | Classical, 90 min + 30 s a move |
| `tournament-90-30` | Tournament, 40 moves in 90 min, then 30 min, + 30 s a move |
| `tournament-120-60` | Tournament, 40 moves in 2 h, then 1 h |
| `move-10` | 10 s for each move |
| `move-30` | 30 s for each move |
| `days-3` | Correspondence, 3 days for each move |
