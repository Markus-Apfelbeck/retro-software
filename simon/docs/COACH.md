# For the person at the board

`include/simon_coach.h` and `src/simon_coach.c` answer three questions of a person who
plays, or sets up a position:

- Is the position set up right?
- What speaks for the move the engine suggests?
- Was my last move good?

The files are optional: the engine does not use them. All texts are English, and each
has a number beside it, so that a firmware can show its own words in another language.

## Is the position set up right?

A board that reads its pieces makes mistakes, and so does a person who sets up a
position. `simon_check_fen` says what is wrong, for whom, and where if it is one square.
It does not touch the game, and may be asked at any time.

```c
int position_is_ready(const char *fen)
{
    simon_fault_t fault;

    if (simon_check_fen(fen, &fault) == 0)
        return op_engine_set_position_fen(fen) == SIMON_OK;
    show(simon_fault_text(fault.kind));           /* "A king is missing." */
    if (fault.square[0])
        light_up(fault.square);
    return 0;
}
```

It is stricter than `op_engine_set_position_fen`, which also accepts positions that no
game can reach, such as nine white pawns.

Of several faults the first is told, White's before Black's. The most useful one is
`SIMON_FAULT_CHECK`: the side that is not to move stands in check. Either a piece was
misread, or the wrong side is to move; a firmware can try the other side and offer it.

## What speaks for this move?

A hint is an ordinary search at level 20 on the person's turn. `simon_why` gives reasons
for its move, or for any legal move:

```c
void show_hint(const op_move_t *move)
{
    simon_why_t why[3];
    char text[48];
    int n = simon_why(move, why, 3);

    for (int i = 0; i < n; i++)
        if (simon_why_text(&why[i], text, sizeof text) == SIMON_OK)
            show(text);                           /* "wins the knight on e5" */
}
```

Ask before the move is made. The most important reason comes first:

| Reason | Said when |
|---|---|
| mate, mate in 3 | the move mates, or the last search found a forced mate with it |
| wins the knight on e5 | it captures, and comes out ahead when everything on that square is exchanged |
| promotes | a pawn becomes a piece |
| threatens mate | the next move would mate if the other side did nothing |
| saves the rook on a1 | the other side could have won this piece, and no longer can |
| threatens the queen on d8 | the next move could win this piece, and could not before |
| exchanges the bishop on c4 | it captures and comes out even |
| gives check, castles | |

The reasons are found on the board, one move ahead. They are true as far as that goes,
but they are not always why the engine chose the move: that may lie many moves deeper.
Many good moves are quiet ones; for those the answer is 0 reasons, and it is better to
say nothing than something wrong. An attack on a piece that is pinned, or by a piece
that is itself needed elsewhere, can be judged wrongly.

## Was the last move good?

`simon_judge_start` after a move, then `simon_judge_step` in slices until it returns
something other than 0:

```c
void judge_last_move(void)
{
    static simon_judge_t judge;
    simon_limits_t limits = { .base = { .max_millis = 500 } };
    int result = simon_judge_start(&judge, &limits);

    while (result == 0) {
        result = simon_judge_step(&judge, 2000);
        pause_briefly();
    }
    if (result == 1 && judge.verdict >= SIMON_MOVE_INACCURACY) {
        show(simon_verdict_text(judge.verdict));  /* "mistake" */
        show_move("better was", &judge.better);
    }
}
```

The engine first looks for the best move in the position before, then values the
position after the move that was played, each within the given limits. In between, the
game stands one move earlier for a while; ask nothing about it until the judging is
over. `simon_judge_cancel` ends it at any time. Afterwards the game, the settings and
the count for giving up are as they were.

Values are turned into prospects before they are compared, since a pawn matters more in
an even game than in one that is won:

> prospects = 1000 · v / (|v| + 400), with v in hundredths of a pawn, at most 1000 either way

| Verdict | Prospects lost | From an even position that is |
|---|---|---|
| best move | the engine's own choice | |
| good move | under 60 | under a quarter of a pawn |
| inaccuracy | under 150 | under 0.7 pawns |
| mistake | under 300 | under 1.7 pawns |
| blunder | 300 and more | |

The limits of the table are a choice, not a measurement. A verdict is as good as the
search behind it: with half a second a move the engine misses deep points. It is best
shown for clear cases, "mistake" and "blunder", and with the better move beside it.

Judging takes the time of two searches. While the engine's clock runs, that time is the
engine's; judge during the pause of the clocks, or after the game, move by move with
`simon_undo_move`.
