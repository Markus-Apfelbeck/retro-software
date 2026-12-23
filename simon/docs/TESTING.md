# Testing

What is tested, how to run it, and what the results do not show.

`sh build.sh` builds everything for the desktop and runs all tests of the first
table; it takes a few minutes. It needs make and a C and C++ compiler with the
32-bit C library. The figures on this page are those of version 0.2.

## On the desktop

| Test | Command | What it shows |
|---|---|---|
| Rules | `build/perft-fast 5` | The number of positions after 1 to 5 half-moves from 19 starting positions, 594,535,501 in all, equals the known numbers: every legal move is found and no other. |
| Board | `build/perft 3` | On the way, every position after a move and after taking it back is compared with one built afresh: keys, sums, piece lists, check. |
| Engine | `build/api build/simon.book` | Settings, book, clock, repetition, mate and stalemate, a first depth within 10,000 positions on a board full of queens, through the public functions. |
| Games | `build/game` | Five complete games between levels; every move legal, every game ends. |
| Time | `build/timeuse 3` | The engine keeps within its time in seven time controls, with pauses, motors and thinking on the person's time. |
| Clocks | `build/clock 20000` | See below. |
| Clock and engine | `build/together 3` | The engine plays on `simon_clock.h` in five pairings of time controls, and its flag never falls. |
| Interface | `make -C tests/abi` | The conformity test, next section. |
| Referee | `make -C tools check` | The separate rules of the match runner, and that its statistics err as rarely as they promise. |
| First game | `build/first_game` | The program of `FIRST-GAME.md` plays a whole game with takeback, hint and a wrong move. |
| Example | `build/board_loop` | The game loop of `port/examples/board_loop` with a made-up board: wrong moves, takeback, "move now", and how long it goes without a pause. |

Tests of the engine and the clocks run with the compiler's checks for undefined
behaviour and for memory errors, except the large move count.

Documents: `make docs` (needs python3) compares `REFERENCE.md` with the headers and
the settings, compiles the program text in `CLOCKS.md`, and looks in every document
for names and files that do not exist.

### Conformity

`tests/abi/abi_test.c` sees the engine as a firmware does. 94 checks, or 42 with the
received header alone, among them: nothing outside the memory block is written, the
C stack stays below its limit, damaged FENs are refused, slices end on time, moves
are legal in the judgement of a second set of rules. It is built

- for 64 bits, and for 32 bits without any C library and without floating-point
  registers, so that a floating-point number in the engine would not compile;
- with the checks for undefined behaviour;
- as C++ (the headers);
- for the chip, below.

### Time

`build/timeuse 300` was run once for version 0.2.1: 2,100 games, 300 in each of seven time
controls, among them 1 s for a whole game, 20 s + 3 s with motors that take 2 s a move,
and 10 moves in 5 s again and again. No flag fell. The least time left on a clock in
any game was 24 ms, in the last of these. The clock there is made up and moves on a
little with every look at it, so this shows the arithmetic, not a real board.

### Clocks

`tests/clock/clock.c` has worked examples for each kind of time control, then random
games: random time controls, thinking times from nothing to 70 minutes, pauses,
moves taken back, time given, counters that wrap, moves within a microsecond of the
flag. After each step all values are compared with those of a second clock, written
only for the test. It keeps 64-bit time and a list of all turns and works everything
out from the start of the game. 600,000 games (three starting numbers) gave no
difference.

Both clocks were written by the same author from the same reading of the rules. The
comparison finds slips, not a misunderstanding; against that stand the worked
examples, which can be checked by head.

## Tests of the tests

A test that cannot fail shows nothing. Errors are therefore planted on purpose:

- `make -C tests/abi faults`: a small stand-in engine with 17 built-in errors. The
  conformity test finds each of them, and passes the one without.
- `make faults`: 30 errors planted one by one in copies of `src/simon_clock.c`. The
  clocks' test finds each of them.

## On the emulated chip

With the ESP32 compiler and Espressif's emulator, whose names are given as
`XTENSA` and `QEMU`:

| Command | What it shows |
|---|---|
| `make -C tests/abi esp32` | the conformity test, compiled for the chip |
| `make clock-esp32` | the clocks' test, 20,000 games; the figures it prints are the desktop's |

The example `first_game` was built from the package as an ESP-IDF 4.4.8 project and
played its game on the emulator with 110,592 bytes; its task used 1.8 KB of the 4 KB
of stack. With the made-up time of `desktop.c` the chip's program plays the same game
as the desktop, move for move.

The Arduino sketches `board_bench` and `board_loop` were compiled from the packed
library with Espressif's cores 2.0.17 (ESP-IDF 4.4.7, GCC 8.4) and 4.0.0 (ESP-IDF 6.1,
GCC 15.2), without a warning, and ran on the emulator with both. The bench: 94 checks,
0 failed, six searches equal to the desktop's. The game loop: moves typed over the
serial port, a wrong one among them, and a takeback.

One start of the game loop with core 2.0.17 crashed on the emulator, while the core was
starting the second processor and before any code of Simon ran. An empty sketch crashed
once in the same place in up to 40 starts. Whether a real chip does so is not known.

The bench checks real time, and so needs an emulator that counts it by instructions
(`-icount shift=2`). Without that a busy computer makes slices late, and the check
"real slices end within 500 us" fails.

The emulator executes the chip's instructions correctly but not at the chip's
speed. How fast the engine will be is estimated in `SPEED.md`.

## Playing strength

`tools/match.c` plays two versions or two levels against each other. Its own rules
check every move, and with `-t` it stops as soon as the result is sure enough by a
bound fixed before the first game. Results are given with their uncertainty. They
compare Simon with itself and say nothing about a rating. See `LEVELS.md`.

## What is not shown

- **Nothing has run on a real board yet.** Speed, the lateness of slices, and the
  behaviour beside WiFi, Bluetooth and motors are unknown. The bench in
  `port/examples/board_bench` is made to find out.
- Time in all tests is made up: a counter that moves on when it is read. Real
  interrupts are less regular.
- The levels are compared with each other, not with people.
