# Testing

What is tested, how to run it, and what the results do not show.

`sh build.sh` builds everything for the desktop and runs all tests of the first
table; it takes a few minutes. It needs make and a C and C++ compiler with the
32-bit C library. The figures on this page are those of version 0.5, unless
another is named; 0.6 differs from it only in the table of the levels.

## On the desktop

| Test | Command | What it shows |
|---|---|---|
| Rules | `build/perft-fast 5` | The number of positions after 1 to 5 half-moves from 19 starting positions, 594,535,501 in all, equals the known numbers: every legal move is found and no other. |
| Board | `build/perft 3` | On the way, every position after a move and after taking it back is compared with one built afresh: keys, sums, piece lists, check. |
| Engine | `build/api build/simon.book` | Settings, book, clock, repetition, mate and stalemate, a first depth within 20,000 positions on a board full of queens, through the public functions. |
| Games | `build/game` | Five complete games between levels; every move legal, every game ends. |
| Time | `build/timeuse 3` | The engine keeps within its time in seven time controls, with pauses, motors and thinking on the person's time. |
| Clocks | `build/clock 20000` | See below. |
| Clock and engine | `build/together 3` | The engine plays on `simon_clock.h` in five pairings of time controls, and its flag never falls. |
| Written game | `build/pgn 100` | See below. |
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

`build/timeuse 300` was run once for version 0.5: 2,100 games, 300 in each of seven time
controls, among them 1 s for a whole game, 20 s + 3 s with motors that take 2 s a move,
and 10 moves in 5 s again and again. No flag fell. The least time left on a clock in
any game was 28 ms, in the last of these. The clock there is made up and moves on a
little with every look at it, so this shows the arithmetic, not a real board.

There is a limit. A move costs 1 to 2 ms at least, on this clock. With one second for the whole
game and the setting `reserve` at 0, the time comes to an end if a game is long enough: it
happened once in 1,200 such games of version 0.5, at half-move 388, and not in 1,200 of 0.4, none of
which was longer than 350. The test therefore ends these games after 300 half-moves. With the
preset reserve of 100 ms no flag fell in 1,200 games of one second with either version, and at least
175 ms were left.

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

### Written game

`tests/pgn/pgn.c` compares whole texts letter for letter, reads texts with comments,
variations and errors in pieces of every small size, and writes during a search, which
must go on as if nothing had been asked. In random games every move is written twice:
by `simon_move_text`, and by a second writer that finds the shortest clear text by
trying. Each game is written, read back to the same position, and written again.
1,200 games with 406,000 half-moves gave no difference; 302 of them were longer than
the engine keeps. The same test runs on the emulated ESP32: 100 games, no difference.
Damaged texts must do no harm to the memory.

Texts by other programs, which are not part of this repository, were read as well:
9,040 games with 1,000,015 half-moves and 171,418 clock times. An independent chess
library found the same number of moves, final positions, results and clock times in all
of them. Only one of the games was written by a web site, Lichess; the others come from
programs that play or run matches.

## Tests of the tests

A test that cannot fail shows nothing. Errors are therefore planted on purpose:

- `make -C tests/abi faults`: a small stand-in engine with 17 built-in errors. The
  conformity test finds each of them, and passes the one without.
- `make faults`: errors planted one by one, 30 in copies of `src/simon_clock.c` and 32 in
  copies of `src/simon_pgn.c`. The tests of the clocks and of the written game find each
  of them.

## On the emulated chip

With the ESP32 compiler and Espressif's emulator, whose names are given as
`XTENSA` and `QEMU`:

| Command | What it shows |
|---|---|
| `make -C tests/abi esp32` | the conformity test, compiled for the chip |
| `make -C tests/xtensa esp32` | the loops in assembly against their C twins, on random boards |
| `make -C tests/net esp32` | the network's output layer in assembly against its C twin, on 200,000 sets of random sums |
| `make clock-esp32` | the clocks' test, 20,000 games; the figures it prints are the desktop's |

The bench `board_bench`, built as an ESP-IDF 4.4.8 project and run on the emulator with
110,592 bytes:

| Build | Conformity | Six searches | Slices of 2 ms | The latest ended |
|---|---|---|---|---|
| with the network | 94 checks, 0 failed | equal to the desktop's | 504 | 0.20 ms after its time |
| hand-set evaluation, sources of 0.3 | 94 checks, 0 failed | equal to the desktop's | 649 | 0.18 ms after its time |

The clocks and the game record do not depend on the evaluation; their tests on the chip
are those of 0.3.

The test of the game record (`tests/pgn/pgn.c`), compiled for the chip, writes and reads
its 100 games there and prints the desktop's figures.

The example `first_game` was built from the package as an ESP-IDF 4.4.8 project and
played its game on the emulator with 110,592 bytes; its task used 1.8 KB of the 4 KB
of stack. With the made-up time of `desktop.c` the chip's program plays the same game
as the desktop, move for move.

The three Arduino sketches were compiled from the packed library with Espressif's
Arduino core 2.0.17 (ESP-IDF 4.4.7, GCC 8.4) and 4.0.0 (ESP-IDF 6.1, GCC 15.2), without
a warning, with the network. On the emulator:

| Sketch | Core | Result |
|---|---|---|
| `first_game` | 2.0.17, 4.0.0 | a whole game to mate, then its record |
| `board_bench` | 2.0.17, 4.0.0 | 94 checks, 0 failed; six searches equal to the desktop's with the same arena |
| `board_loop` | 2.0.17, 4.0.0 | moves typed over the serial port, a wrong one among them, and a takeback |

In `board_bench` the largest free block of memory was 110,544 bytes with both cores, 48 fewer than the
108 KB for which the bench knows the check sums. One of the six searches therefore ends
differently, and the bench calls the searches "not comparable". A desktop with 110,544
bytes gives the chip's result in all six.

Some starts crash on the emulator while the Arduino core is starting the second
processor, before any code of Simon runs. With core 4.0.0 this happened in 7 of 100
starts of the game loop and in 2 of 100 of an empty sketch, each time in the same
function of the core; in a later series on a busy computer in 4 of 60 starts of the game
loop, and in 15 of 60 with core 2.0.17. After such a crash the chip starts again by
itself. Whether a real chip crashes in this way is not known.

`board_loop` prints "ready" when it listens; a line typed before that can be lost. In 60
starts with the first move typed two seconds after the boot message, 23 lost it; typed
again, it was always answered. In 60 starts with the first move typed after the sketch had
answered a test line, none was lost.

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
