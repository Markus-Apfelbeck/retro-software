# Putting Simon into a firmware for the ESP32

For ESP-IDF 4.4 and for Espressif's Arduino core. The interface itself is described
in `include/simon.h`, and the additions to the received contract in
`docs/API-CHANGES.md`.

What has been tried: the three examples were compiled with ESP-IDF 4.4.8 and as
Arduino sketches with the cores 2.0.17 and 4.0.0, and ran on Espressif's emulator.
No real board has run anything. Reports are welcome.

## 1. Add the engine

```sh
port/pack.sh /some/new/directory/simon
```

This makes one directory that serves both build systems.

- **ESP-IDF:** put it into the project's `components/` and add `simon` to `REQUIRES`
  of the component that uses it, if that component lists its requirements.
- **Arduino:** put it into `libraries/`. The sketches then are under File, Examples,
  Simon. Core 2.0.17 needs Python's module `serial` on Linux.

Then `#include "simon.h"` for the engine and `#include "simon_esp32.h"` for the
helpers used below.

## 2. Run the bench once

`examples/board_bench` checks the interface, compares six searches with a desktop
and measures the speed. It prints about 30 lines at 115200 baud. Everything between
the two `=====` lines is worth sending back: until then all speeds in
`docs/SPEED.md` are estimates.

With ESP-IDF, inside `examples/board_bench`: `idf.py set-target esp32`, then
`idf.py flash monitor`. With Arduino, open `board_bench.ino`.

## 3. Memory

Take the engine's block **first, before WiFi and Bluetooth start, and keep it**:

```c
size_t bytes;
void *arena = simon_esp32_take_arena(&bytes);   /* 108 KB, or less with a message */
simon_set_clock(simon_esp32_clock);
if (!arena || op_engine_init(arena, bytes) < 0) { /* play without the engine */ }
```

108 KB is the largest size to count on, because the chip's ROM keeps data of its own
at 0x3FFE0000 and 0x3FFE3F20 and so cuts the data memory in two: the upper part has
113,840 bytes, and the lower part also holds the program's variables and, if it is
in use, Bluetooth's 64 KB.

With less than 108 KB the hash table shrinks and the engine plays a little weaker;
nothing else changes. The least it accepts is `simon_arena_min()`, about 40 KB, or 34 when built
without the network.

Check what is left for the radio. After WiFi and Bluetooth have started, print
`heap_caps_get_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT)` and
`heap_caps_get_minimum_free_size(...)` during play. If it gets tight, give the
engine 64 KB instead: call `heap_caps_malloc` yourself and pass that size.

The innermost functions go to instruction memory. If the linker reports that
`iram0_0_seg` is full, build with `SIMON_IN_IRAM=0`; the engine then runs from flash
alone, and slower.

## 4. Task

```c
xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1);
```

- **One task** makes all calls. The engine is not reentrant: requests from the web
  server go to this task through a queue.
- **Core 1**, because ESP-IDF puts the WiFi task on core 0 unless told otherwise.
- **Priority 1**, below motors and sensors. They then interrupt the engine whenever
  they have work, whatever the length of a slice.
- **4 KB of stack.** The engine itself needs at most 480 bytes; the rest is for the
  task's own code, `printf` and interrupts.

## 5. Think in slices

```c
simon_limits_t lim = { .base = { .max_millis = 5000, .skill = SIMON_SKILL_FROM_SETTINGS } };
op_move_t move;
int r = simon_begin(&lim);
while (r >= 0 && (r = op_engine_step(2000, &move)) == 0) {
    simon_esp32_pause();
    if (move_now_pressed()) { r = simon_abort(&move); break; }
}
```

If there is no legal move, `simon_begin` returns 0 and the first `op_engine_step`
returns `SIMON_E_NO_MOVE`, so the loop ends by itself.

**Always give a limit on time or on positions.** A limit on depth alone does not bound
the work: in positions with many queens on both sides, such as only a set-up board
shows, a depth after the first can take millions of positions.

**Beware of `vTaskDelay(1)` after every slice.** ESP-IDF's tick is 10 ms long unless
`CONFIG_FREERTOS_HZ` says otherwise. The engine would work 2 ms and then sleep up to
10. `simon_esp32_pause` gives way after each slice and sleeps one tick in 25 slices,
which keeps the watchdog of the idle task content.

A slice can end late, by a quarter of a millisecond on the emulator; allow for 0.5 ms
until a board has been measured. Whatever must not wait that long belongs in a task
of higher priority.

While the person thinks, `simon_ponder` lets the engine think on, in the same
slices. For chess clocks see `docs/CLOCKS.md`: pause the clock while the arm moves,
or tell the engine with the setting `reserve` what a move costs outside of it.

## 6. Tell the engine the whole game

`op_engine_new_game()` once, then `simon_make_move()` for every move of **both**
sides. Only so can the engine see repetitions. `op_engine_bestmove` and
`op_engine_step` do not make the move they return.

`examples/board_loop/game_task.c` has the complete loop: checking the person's move,
thinking, "move now", takeback, end of the game. It knows no hardware; a firmware
fills in five functions and a clock. `desktop.c` beside it plays the loop on a
desktop.

## 7. Settings

Build the settings page from `simon_setting_count()` and `simon_setting(i)`. Store
values under their `name` (all fit the 15 characters of an NVS key), and set them
again after every `op_engine_init`, which goes back to the presets:

```c
for (int i = 0; i < simon_setting_count(); i++) {
    const simon_setting_t *s = simon_setting(i);
    int32_t value;
    if (nvs_get_i32(nvs, s->name, &value) == ESP_OK)
        simon_set(s->name, value);            /* out of range: refused, preset stays */
}
```

With Arduino, `Preferences` has `getInt(name, preset)` and `putInt(name, value)`.

## 8. When a call fails

| Result | Meaning | What to do |
|---|---|---|
| `SIMON_E_STATE` | `op_engine_init` has not succeeded | a mistake in the order of calls; offer play without the engine |
| `SIMON_E_ARENA` | no memory, or less than `simon_arena_min()` | take the block earlier, before the radio starts |
| `SIMON_E_FEN` | the position is impossible, for example a king is missing | a piece was misread: show the board, ask the person to check; the old position stays |
| `SIMON_E_MOVE` | the move is not legal, or nothing is left to take back | do not play it; show `simon_legal_moves(square, ...)` and restore the board from `simon_get_fen` |
| `SIMON_E_ARGUMENT` | null pointer, unknown setting, value out of range | after an update a stored value may be out of range: keep the preset |
| `SIMON_E_BUSY` | `simon_make_move`, `simon_undo_move` or `simon_ponder` during a search | finish it or call `simon_abort` first; questions such as `simon_state` and `simon_legal_moves` are allowed at any time |
| `SIMON_E_NO_MOVE` | the side to move has no legal move | the game is over: `simon_state()` tells mate from stalemate |

After any of these the engine can still be used. If moves are refused again and
again, compare `simon_get_fen` with the board: the two have drifted apart, and
`op_engine_set_position_fen` brings them together (at the price of the game's
history).
