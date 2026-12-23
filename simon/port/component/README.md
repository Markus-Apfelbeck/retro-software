# Simon for the ESP32

`sh port/pack.sh DIRECTORY` puts the component together in a new directory, which is
then at the same time an Arduino library (copy it into `libraries/`) and an ESP-IDF
component (copy it into the project's `components/`). In it:

- `src/openphantom_engine.h` is the interface as the firmware defined it,
  `src/simon.h` the additions: clock, slices, game state, settings, book.
- `examples/board_loop` shows a complete game loop: a person's moves are checked,
  the engine thinks in slices of 2 ms, "move now", takeback, end of the game.
  `desktop.c` beside it runs the same loop on a desktop with a made-up clock.
- In preparation: `examples/board_bench`, which runs the conformity test and measures
  the speed on a real board.

What the engine needs:

| | |
|---|---|
| Memory | one block of 96 to 128 KB in internal RAM; from about 30 KB on it works |
| Task | its own, pinned to the core without the radio, priority 1, 4 KB of stack |
| Clock | `simon_set_clock`, microseconds |

A block of 128 KB in one piece is hard to get once WiFi and Bluetooth are up:
allocate it first, before they start (`heap_caps_malloc(n, MALLOC_CAP_INTERNAL |
MALLOC_CAP_8BIT)`), and check with `heap_caps_get_largest_free_block`.

If instruction memory runs short, build with `-DSIMON_IN_IRAM=0`.
