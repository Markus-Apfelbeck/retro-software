# Simon, a chess engine for embedded devices

Simon is a small chess engine in portable C for devices with little memory and no operating system to lean on. Its
first target is the ESP32 inside a robotic chess board: one core at 240 MHz and one block of about 108 KB of memory.
It implements the engine interface of the OpenPhantom firmware, `include/openphantom_engine.h`.

**Status: version 0.1, in development.** The rules, the search, the levels, the settings and the opening book work.
Changes to the interface are additive or named in [`CHANGELOG.md`](CHANGELOG.md).

| What a firmware has to know | |
|---|---|
| Language | C11, freestanding, C interface; also compiles into Arduino and ESP-IDF projects |
| Code and constants | about 19 KB (`-Os`) or 21 KB (`-O2`), ESP32 compiler GCC 8.4.0 |
| Memory | one block handed over by the firmware, about 108 KB on the ESP32 (its largest single block); about 30 KB at least; two pointers outside it |
| Allocation, files, floating point | none |
| Outside functions | `memcpy`, `memmove`, `memset` |
| C stack | under 400 bytes for a call, whatever the depth |
| Thinking | in one call, or in slices of a few milliseconds that give the processor back |

## Start here

1. [`docs/API-CHANGES.md`](docs/API-CHANGES.md): for the authors of the firmware. What the received interface does,
   what Simon adds, and the one thing to do first, which is to give the engine a clock.
2. [`include/simon.h`](include/simon.h): the additions themselves: levels 0 to 20 and other settings, slices, "move
   now", takeback, legal moves of a square, the state of the game, opening book.
3. [`port/component/README.md`](port/component/README.md): the ESP32 side, for Arduino and ESP-IDF.
   [`port/examples/board_loop`](port/examples/board_loop) shows a complete game loop.
4. [`docs/DESIGN.md`](docs/DESIGN.md): why the engine is built as it is.

The smallest use, with the received interface alone and one addition, the clock:

```c
#include "simon.h"

static uint8_t arena[108 * 1024];
static uint32_t now_us(void) { return (uint32_t)esp_timer_get_time(); }

op_engine_limits_t limits = { .max_millis = 3000, .max_depth = 0, .skill = 8 };
op_move_t move;

simon_set_clock(now_us);
op_engine_init(arena, sizeof arena);
op_engine_set_position_fen("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1");
if (op_engine_bestmove(&limits, &move) == 1)
    play(move.from, move.to, move.promo);
```

## Build and test it on a desktop

```
sh simon/build.sh
```

It needs make and a C and C++ compiler with the 32-bit C library (`gcc-multilib` on Debian and Ubuntu). It writes to
`simon/build/`: the opening book `simon.book`, `simon-uci` (a UCI program for any chess window) and `simon-fen` (a
position in, a move out).

What it checks:

- **Rules.** Move counts from 19 positions against known values.
- **Interface.** The conformity test, on 64 bits, on 32 bits without a C library, with the undefined-behaviour checker,
  and with the received header alone. It also runs on Espressif's emulator of the ESP32 (`make -C tests/abi esp32`,
  with the ESP32 toolchain).
- **Memory.** Nothing outside the block is written, and the C stack stays within its bound.
- **Referee.** The match runner has its own set of rules, written separately, and checks every move of a game.

## What is not known yet

- **Speed and strength on a real board.** The engine has run on an emulated ESP32, which plays exactly like the desktop
  but does not show the chip's speed.
- **The levels.** In first matches the higher level won, but the distances between levels are uneven and no
  level stands for a rating yet.
- **The evaluation's numbers** are set by hand so far.

## Directories

| Directory | Contents |
|---|---|
| `include/` | `openphantom_engine.h`, the interface as received, and `simon.h`, the additions |
| `src/` | the engine |
| `docs/` | the additions explained, and the design |
| `port/` | the ESP32 component and its example |
| `book/` | the opening book: hand-written lines, the compiler for them, the format |
| `tests/` | rules, conformity |
| `tools/`, `tune/` | desktop programs, match runner, tuning |

MIT licence, see [`LICENSE`](LICENSE); origin in [`PROVENANCE`](PROVENANCE).
