# Speed on the ESP32

**Everything on this page is an estimate.** No real board has run the engine yet.
The bench in `port/examples/board_bench` measures it; its report will replace the
numbers here.

## The estimate

Positions searched in a second, ESP32 at 240 MHz, one core, 108 KB arena, full
strength, compiled with `-O2`:

| | unfavourable | likely | favourable |
|---|---|---|---|
| middle game (four positions) | 18,000 | 41,000 | 55,000 |
| endgame (two positions) | 32,000 | 74,000 | 99,000 |
| all six together | 21,000 | 48,000 | 64,000 |

`-Os` instead of `-O2` makes the program about 3.3 KB smaller and, in the likely
case, about 7 % slower. With 20,000 positions a search instead of 3,000 the likely
figure is 50,000.

## How it is made

There are two parts, and they are not equally certain.

**The instructions are counted.** The engine is compiled for the chip, and
Espressif's emulator executes the chip's own code: six searches of 3,000
positions each. The emulator lists every block of instructions it executes, and
`sim/lx6cost.c` follows this list. One position takes 2,787 instructions on
average. An earlier state of the engine was counted a second time by the
emulator's own counter; the two counts differed by 0.02 %. The searches give the
same move, value, depth and number of positions as a desktop.

**What an instruction costs is assumed.** The emulator does not model time. The
program adds these costs, in cycles of the processor:

| | favourable | likely | unfavourable | basis |
|---|---|---|---|---|
| any instruction | 1 | 1 | 1 | one starts in each cycle, in order |
| wait for a loaded value, at most | 1 | 2 | 2 | pipeline, see below |
| wait for a product, at most | 1 | 1 | 1 | pipeline |
| taken branch, jump, call, return | 2 | 3 | 4 | pipeline |
| the same to an unaligned target | +1 | +1 | +1 | instructions are fetched four bytes at a time |
| a line of 32 bytes from flash | 200 | 260 | 520 | 64 clocks for the data on four lines and some 20 for the command, at 80 MHz; at 40 MHz twice that |
| other tasks empty the flash cache | never | every 2 ms | every 1 ms | assumption |
| innermost functions in internal memory | yes | yes | no | `SIMON_IN_IRAM` |

ESP-IDF's configuration of the processor (`xtensa/config/core-isa.h`) says that the
ESP32 has the longer pipeline of seven stages (`XCHAL_DATA_PIPE_DELAY` is 2) and
fetches four bytes at a time (`XCHAL_INST_FETCH_WIDTH`). The waits that follow
from it, and the shape of the flash cache (32 KB for each core, two ways, lines of
32 bytes), are the author's knowledge of the published manuals. They have not been
checked against them page by page.

Left out: the second core using the same memory at the same moment, interrupts,
and constant tables read from flash.

To repeat it: `XTENSA=xtensa-esp32-elf QEMU=qemu-system-xtensa sim/estimate.sh`.

## Where the time goes

Likely case, all six positions, 4,927 cycles a position:

| Function | Share | Cycles a position |
|---|---|---|
| `simon_evaluate` | 37 % | 1,810 |
| `simon_search_run`, with the choice of the next move | 15 % | 757 |
| `simon_captures` | 8 % | 410 |
| `simon_make` | 7 % | 357 |
| `pawn_terms`, pawn positions not met before | 7 % | 347 |
| `take_best`, the best move of a list | 6 % | 308 |
| `least_attacker`, for exchanges | 6 % | 280 |
| `simon_unmake` | 3 % | 143 |
| all others | 11 % | 515 |

Waiting makes up more than two fifths of all cycles: 22 % after taken branches,
11 % for loaded values, 10 % for flash. Code without branches therefore gains more
here than on a desktop.

One detail for whoever thinks of a small neural network: a sum of 16-bit products
costs 6.1 cycles a product in plain C, although the compiler already uses the
chip's accumulator, and 1.2 cycles in the hand-written loop of the bench (256
products, likely costs).

## Size, memory, stack

These are properties of the compiled program and hold on the chip as they stand
(GCC 8.4.0):

- Program and constants: 23,933 bytes with `-Os`, 27,254 with `-O2`; the optional
  chess clocks (`src/simon_clock.c`) add 2,822 or 3,019.
- Memory outside the arena: two pointers, 8 bytes.
- Stack: at most 400 bytes for any call with `-O2`, 432 with `-Os`, computed from the call graph
  (`sim/stack_bound.py`); interrupts and the firmware's clock function come on top.

## Lateness of a slice

`op_engine_step` looks at the clock once in eight positions. On the emulator,
counting one cycle for each instruction, the latest of
639 slices of 2 ms ended 0.25 ms after its time, and three ended more than 0.2 ms
late. On a board this will be longer; the bench reports it.
