# Simon, a chess engine for embedded devices

Simon is a small chess engine in portable C for devices with little memory and no operating system to lean on. Its
first target is the ESP32 inside a robotic chess board: one core at 240 MHz and one block of about 108 KB of memory.
It implements the engine interface of the OpenPhantom firmware, `include/openphantom_engine.h`.

**Status: version 0.4, in development.** The rules, the search, the levels, the settings, the opening book, chess clocks
and thinking on the person's time work.
Changes to the interface are additive or named in [`CHANGELOG.md`](CHANGELOG.md).

| What a firmware has to know | |
|---|---|
| Language | C11, freestanding, C interface; also compiles into Arduino and ESP-IDF projects |
| Code and constants | about 46 KB (`-Os`) or 52 KB (`-O2`), 18 KB of them the network's weights; 25 or 29 KB when built without the network (`-DSIMON_NET=0`); and 3 to 6 KB more for each optional part that is used: chess clocks, coach, game record; ESP32 compiler GCC 8.4.0 |
| Memory | one block handed over by the firmware, about 108 KB on the ESP32 (its largest single block); about 40 KB at least, 34 without the network; two pointers outside it |
| Allocation, files, floating point | none |
| Outside functions | `memcpy`, `memmove`, `memset` |
| C stack | at most 480 bytes for a call, whatever the depth |
| Thinking | in one call, or in slices of a few milliseconds that give the processor back |

## Start here

1. [`docs/FIRST-GAME.md`](docs/FIRST-GAME.md): one page to read before the first game, with a complete example: level,
   book, chess clocks, takeback, hint. It runs on a desktop in a minute.
2. [`docs/INTEGRATION.md`](docs/INTEGRATION.md): step by step into a firmware, for Arduino and ESP-IDF: memory, task,
   slices, errors.
3. [`docs/API-CHANGES.md`](docs/API-CHANGES.md): for the authors of the firmware's interface: what the received header
   does, and what Simon adds.
4. [`docs/REFERENCE.md`](docs/REFERENCE.md): every function, structure, setting and error of the headers.
5. [`docs/CLOCKS.md`](docs/CLOCKS.md): chess clocks for person and engine, from bullet to tournament and days per move,
   and thinking on the person's time.
6. [`docs/LEVELS.md`](docs/LEVELS.md) and [`docs/BOOK.md`](docs/BOOK.md): the 21 levels and what makes them weak, the
   opening book in three sizes, names of openings, repertoires.
7. [`docs/PGN.md`](docs/PGN.md): the game written down and read back, and moves in short notation.
   [`docs/COACH.md`](docs/COACH.md): checking a position that was set up, reasons for a hint, a word on the last move.
8. [`docs/TESTING.md`](docs/TESTING.md): what is tested, how, and what is not shown.
9. [`docs/DESIGN.md`](docs/DESIGN.md) and [`docs/SPEED.md`](docs/SPEED.md): why the engine is built as it is, and the
   speed to expect.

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
- **Clocks.** The chess clocks, against a second clock written for the test, and the engine playing on them.
- **Referee.** The match runner has its own set of rules, written separately, and checks every move of a game.

## What is not known yet

- **Speed and strength on a real board.** The engine has run on an emulated ESP32, which plays exactly like the desktop
  but does not show the chip's speed.
- **The levels against people.** The distances between levels are measured in games of Simon against itself; no level
  stands for a rating.

## Directories

| Directory | Contents |
|---|---|
| `include/` | `openphantom_engine.h`, the interface as received; `simon.h`, the additions; `simon_clock.h`, chess clocks; `simon_pgn.h`, the written game; `simon_coach.h`, the coach |
| `src/` | the engine |
| `docs/` | guide, reference, clocks, tests, design |
| `port/` | the ESP32 component and its example |
| `book/` | the opening book: hand-written lines, the compiler for them, the format |
| `tests/` | rules, conformity, time, clocks, documents |
| `tools/`, `tune/` | desktop programs, match runner, tuning |

MIT licence, see [`LICENSE`](LICENSE); origin in [`PROVENANCE`](PROVENANCE).
