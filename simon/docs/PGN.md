# The game written down

`simon_pgn.h` writes the game as PGN, the text form that chess programs and web
sites read, and reads it back. It also turns a move into the short notation
("Nbxd7+") and back. It is optional, needs no memory of its own, and adds about
6 KB to the program (6,176 bytes under ESP-IDF 4.4.8, reading and writing together).

## Writing

```c
static uint16_t left[300];                     /* clock times: 150 moves of each side */
static simon_pgn_times_t times = { left, 300 };

void game_begins(void)
{
    op_engine_new_game();
    simon_pgn_times_clear(&times);
}

void move_made(simon_clock_t *clock, int side) /* after simon_make_move and simon_clock_move */
{
    simon_pgn_time(&times, simon_clock_left(clock, side, now_us()));
}

static void to_file(void *context, const char *text) { fputs(text, context); }

int save_game(FILE *file, const simon_time_control_t *control)
{
    simon_pgn_tags_t tags = { .event = "At home", .date = "2026.12.23",
                              .white = "Ann", .black = op_engine_name(),
                              .control = control, .times = &times };

    return simon_pgn_write(&tags, to_file, file);
}
```

This gives, for example:

```
[Event "At home"]
[Site "?"]
[Date "2026.12.23"]
[Round "?"]
[White "Ann"]
[Black "Simon 0.6"]
[Result "0-1"]
[TimeControl "180+2"]

1. f3 {[%clk 0:03:01]} 1... e5 {[%clk 0:03:00]} 2. g4 {[%clk 0:02:58]} 2... Qh4#
{[%clk 0:02:59]} 0-1
```

- **No buffer.** The text goes out in short pieces through the function the firmware
  gives: into a file, a web page or a serial port. The call returns when all is
  written. The engine's share is about 1.1 million instructions for 200 half-moves,
  counted on the emulated ESP32: at 240 MHz not less than 5 ms. The time has not been
  measured on a chip, and a slow port adds its own.
- **At any time.** During a search, too: neither the game nor the search is touched.
- **What is not known** is left out or written as `?`. All members of the tags may be
  zero, and instead of the tags `NULL` will do.
- **The result** is taken from the board: mate, or one of the draws the engine sees,
  else `*`. After a fallen flag, a resignation or an agreed draw say it with `result`:
  `SIMON_RESULT_WHITE`, `SIMON_RESULT_BLACK` or `SIMON_RESULT_DRAW`.
- **Times** are optional. The array is the caller's, two bytes for each half-move. If
  the game is longer, the last times are kept. After a takeback nothing needs to be
  done, because the entries go by the number of the move. Times of more than 18 hours
  are left out.
- **Time controls:** a delay cannot be expressed in PGN and appears as `?`.
- **The opening** is named if the book knows it.
- **A set-up position** is written as FEN, and the numbers go on from there.
- **Very long games.** The engine keeps the last 448 half-moves at least, 512 at most.
  Of a longer game the first moves are gone; the record begins with the position after
  them, as FEN.

## Reading

```c
static void on_tag(void *context, const char *name, const char *value)
{
    (void)context;
    printf("%s: %s\n", name, value);           /* both texts are gone afterwards */
}

int load_game(FILE *file)
{
    static simon_pgn_reader_t reader;          /* 148 bytes */
    char piece[64];
    size_t n;
    int result = 0;

    simon_pgn_read_start(&reader, &times, on_tag, NULL);
    while (!result && (n = fread(piece, 1, sizeof piece, file)) > 0)
        result = simon_pgn_read(&reader, piece, n);
    if (!result) result = simon_pgn_read(&reader, NULL, 0);     /* the text is over */
    if (result == SIMON_E_MOVE) printf("not a move: %s\n", reader.text);
    return result;                             /* 1 = there it stands */
}
```

The moves are made in the engine's own game. Afterwards everything is as if the game
had been played: go on, take back, ask for a hint. The chess clocks are not set by it.

- **Pieces of any size**, down to a single character.
- **Passed over:** comments, variations, marks such as `!?` and `$1`. Clock times in
  comments go to `times`.
- **The old game stays** until the first tag or move of the new one is read.
- **An error ends the reading.** After `SIMON_E_MOVE` the game stands before the wrong
  move, and `reader.text` holds its word. After `SIMON_E_FEN` the starting position was
  impossible.
- **Several games in one text:** when the function returns 1, `reader.used` says how many
  bytes of the last piece belonged to this game. Call `simon_pgn_read_start` again and
  begin behind them.
- **Chess960 and other variants** are not known.

## One move

| Call | |
|---|---|
| `simon_move_text(&move, text, sizeof text)` | `g1f3` becomes `Nf3`; 8 bytes suffice |
| `simon_move_from_text("Nf3", &move)` | and back; for a web page or a voice |

Both go by the present position. The second also takes `Ng1f3`, `0-0`, `e2e4`, `e8Q` and
missing signs for capture and check. If two pieces could be meant it returns
`SIMON_E_MOVE` and does not guess.
