# Before the first game

Everything a firmware needs to know to play one complete game, on one page. The
program that goes with it is `port/examples/first_game/first_game.c`, about 200
lines: level, opening book, chess clocks, takeback, hint, thinking on the person's
time, and the game written down as PGN at the end. It runs on a desktop and on the
chip as it stands, with a made-up person at the board.

## 1. Try it at the desk

```sh
make -C book
cc -std=c11 -O2 -Iinclude -Ibuild -Iport/examples/first_game -o build/first_game \
   port/examples/first_game/*.c src/*.c build/simon_book_data.c
build/first_game 8
```

The number is the level, 0 to 20. These are all the files the engine needs: `src/`,
`include/`, and for the opening book the array that `make -C book` has written.

## 2. Bring it to the chip

`sh port/pack.sh DIRECTORY/simon` writes a component for ESP-IDF, which is an Arduino
library at the same time, with the book inside. In it, `examples/first_game` is a
complete ESP-IDF project and an Arduino sketch. [INTEGRATION.md](INTEGRATION.md) has
the details: memory, task, watchdog, settings page.

For your own board write the eight functions of `first_game.h`, in place of
`person.c`:

| Function | Does |
|---|---|
| `board_now_us` | gives a free-running counter of microseconds; it may wrap |
| `board_pause` | lets other tasks work; on the ESP32 `simon_esp32_pause` |
| `board_look` | tells what the person has done: nothing, a move, takeback, hint |
| `board_drive` | moves a piece |
| `board_restore` | puts the pieces back to a position, given as FEN |
| `board_times` | shows both clocks |
| `board_say` | shows a text |
| `board_record` | takes the finished game as PGN text, piece by piece, for a file or a web page |

## 3. The order of calls

Once, before WiFi and Bluetooth start: take the memory block, 110,592 bytes.

For each game:

1. `simon_set_clock`, `op_engine_init`, `simon_set_book`, `simon_set("level", ...)`
2. `op_engine_new_game`, `simon_clock_setup`, `simon_clock_start`
3. In turn, until `simon_state` is no longer `SIMON_ONGOING` or a flag falls:

| The person's turn | The engine's turn |
|---|---|
| `simon_ponder`, then `op_engine_step` again and again | `simon_clock_limits`, `simon_begin` |
| the person moves: `simon_make_move` | `op_engine_step` until it returns 1 |
| `simon_clock_move`, `simon_pgn_time` | `simon_clock_pause`, `simon_info`, move the piece |
| | `simon_make_move`, `simon_clock_move`, `simon_pgn_time`, `simon_clock_resume` |

4. `simon_pgn_write`, if the game is to be kept.

## 4. What surprises

- **The engine does not make its move.** It returns it. Report every move of both
  sides with `simon_make_move`.
- **Level 0 is the weakest, not "unset".** Limits filled with zeros play as badly as
  possible. Put `SIMON_SKILL_FROM_SETTINGS` into `skill`.
- **`op_engine_init` forgets the settings and the book.** Set both again after it.
  `op_engine_new_game` keeps them.
- **`op_engine_step` begins a search by itself** if none is under way. On the person's
  turn call it only while `simon_ponder` has returned 1, and after a takeback or a
  hint call `simon_ponder` again first.
- **Ask `simon_info` before `simon_make_move`.** After it there is nothing to tell
  until the next search.
- **Castling is the king's move**, `e1` to `g1`. The firmware moves the rook, and takes
  the captured pawn off the board after a capture en passant.
- **A promotion needs its letter** in `promo`. Without one the pawn becomes a queen.
- **A move that is not legal changes nothing.** `simon_get_fen` tells how the pieces
  have to stand.
- **Taking back is two half-moves**, the engine's and the person's own. Ask the clock
  first: it remembers 32 half-moves, the game more than 400.
- **A hint is an ordinary search** with `skill` 20 on the person's turn, whose move is
  only shown. It ends the thinking on the person's time.
- **Pause the clock while pieces are moved by the board**, or somebody pays for the arm.
- **The list of all legal moves takes 1.5 KB.** On a task with 4 KB of stack make it
  `static`, or ask for one square.
- **One task makes all calls**, those for the clock included.

## 5. Read on

[REFERENCE.md](REFERENCE.md) for every function and setting,
[CLOCKS.md](CLOCKS.md) for time controls, [PGN.md](PGN.md) for the game record, [BOOK.md](BOOK.md) for the three sizes of
the book, and [API-CHANGES.md](API-CHANGES.md) for what differs from the received
interface.
