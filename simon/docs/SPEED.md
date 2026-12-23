# Speed on the ESP32

**Everything on this page is an estimate.** No real board has run the engine yet.
The bench in `port/examples/board_bench` measures it; its report will replace the
numbers here.

## The estimate

Positions searched in a second, ESP32 at 240 MHz, one core, 108 KB arena, full
strength, compiled with `-O2`:

| | unfavourable | likely | favourable |
|---|---|---|---|
| **with the network** (as built by default) | | | |
| middle game (four positions) | 36,000 | 62,000 | 90,000 |
| endgame (two positions) | 49,000 | 78,000 | 116,000 |
| all six together | 39,000 | 66,000 | 97,000 |
| **with the hand-set evaluation** (`SIMON_NET` 0) | | | |
| middle game | 32,000 | 43,000 | 58,000 |
| endgame | 56,000 | 76,000 | 103,000 |
| all six together | 37,000 | 51,000 | 68,000 |

The same in cycles a position, all six together:

| | unfavourable | likely | favourable |
|---|---|---|---|
| network | 6,104 | 3,617 | 2,462 |
| of these, for weights in flash | 1,588 | 349 | 21 |
| hand-set evaluation | 6,444 | 4,741 | 3,551 |
| positions with the network for one without | 1.06 | 1.31 | 1.44 |

With 20,000 positions a search instead of 3,000 the likely case gives 3,614 and 4,602
cycles, 1.27 positions for one: 1.36 in the middle game, 1.04 in the endgame. The two
builds search different trees, so this compares averages, not the same work done twice.

**The network depends on the flash.** It reads 105 bytes of weights for a position. In
the likely case one line of the cache a position is missing and has to be loaded. The
price in the table is the difference to a count in which the weights cost no time; it
holds these lines and the code they push out of the cache. In the unfavourable case it
takes most of the network's lead in speed, and in the endgame the network is then the
slower of the two. What fewer positions mean for the playing
strength is in `NETWORK.md`. With the weights in internal memory, 18 KB, the
unfavourable case would come to 4,516 cycles.

`-Os` instead of `-O2` makes the program smaller by 5.6 KB with the network and 3.7 KB
without. In the likely case it is then 2 % slower, or 9 %.

The setting of the flash chip, with likely costs otherwise; the cache is lost every 2 ms,
or as often as the slower flash allows:

| Flash | Cycles for a line of 32 bytes | Positions a second, network | hand-set evaluation |
|---|---|---|---|
| QIO, 80 MHz | 258 + 40 | 66,300 | 50,600 |
| DIO, 80 MHz | 462 + 40 | 55,800 | 46,300 |
| QIO, 40 MHz | 510 + 40 | 55,400 | 46,200 |
| DIO, 40 MHz (what ESP-IDF 4.4 presets) | 918 + 40 | 52,000 | 45,500 |

Earlier versions, hand-set evaluation, likely case: 0.3 took 4,739 cycles a position,
0.2.1 took 5,033.

## How it is made

There are two parts, and they are not equally certain.

**The instructions are counted.** The engine is compiled for the chip, and
Espressif's emulator executes the chip's own code: six searches of 3,000
positions each. The emulator lists every block of instructions it executes, and
`sim/lx6cost.c` follows this list. One position takes 2,034 instructions on
average with the network and 2,826 without. An earlier state of the engine was
counted a second time by the emulator's own counter; the two counts differed by 0.02 %. The searches give the
same move, value, depth and number of positions as a desktop.

**What an instruction costs is assumed.** The emulator does not model time. The
program adds these costs, in cycles of the processor:

| | favourable | likely | unfavourable | basis |
|---|---|---|---|---|
| any instruction | 1 | 1 | 1 | one starts in each cycle, in order; assumption |
| wait for a loaded value, at most | 1 | 2 | 2 | assumption, from the length of the pipeline |
| wait for a product, at most | 1 | 1 | 1 | assumption |
| taken branch, jump, call, return | 2 | 3 | 4 | assumption, from the length of the pipeline |
| the same to an unaligned target | +1 | +1 | +1 | four bytes are fetched at a time [4] |
| a line of 32 bytes from flash | 260 | 300 | 960 | computed, see below |
| other tasks empty the flash cache | never | every 2 ms | every 4 ms | assumption, see below |
| innermost functions in internal memory | yes | yes | no | `SIMON_IN_IRAM` |

What the manuals say about it:

- **Pipeline.** Seven stages; a 32-bit multiplier and a 40-bit accumulator [1,
  p. 26]. ESP-IDF's description of the processor agrees (`XCHAL_DATA_PIPE_DELAY`
  is 2, "7-stage") [4]. How many cycles an instruction waits for a loaded value, a
  product or after a taken branch is in neither of Espressif's manuals: those four
  rows remain assumptions until the bench has run on a board.
- **Cache.** 32 KB for each processor, two ways, lines of 32 bytes [1, p. 29;
  2, p. 71]. The estimate uses exactly this shape. The cache occupies internal
  memory of its own [2, p. 71], and a hit is as fast as internal memory [3].
- **A line from flash.** The flash chip's clock is at most that of the peripheral
  bus [2, p. 361], 80 MHz while the processor runs at 240 [2, pp. 168-169]: three
  cycles for one clock. A read has a command, an address, waiting clocks and the
  data [2, pp. 361-362]. ESP-IDF sets 8 clocks for the command on one line, 32 bits
  of address and 6 waiting clocks for QIO at 80 MHz [5]: 8 + 8 + 6 + 64 for the
  data on four lines = 86 clocks = 258 cycles. DIO at 80 MHz takes 8 + 14 + 4 + 128 =
  154 clocks, QIO at 40 MHz 85 clocks of six cycles, DIO at 40 MHz 153. The time
  the cache itself needs is documented nowhere; the likely case assumes 40 cycles
  for it. The unfavourable case is DIO at 40 MHz.
- **Loss of the cache.** Whoever displaces 32 KB has to load 1,024 lines first. At
  960 cycles a line this takes 4 ms, so a more frequent loss is impossible there.

Sources:

1. Espressif, *ESP32 Series Datasheet*, version 5.3.
2. Espressif, *ESP32 Technical Reference Manual*, version 5.9.
3. Espressif, *ESP-IDF Programming Guide*, version 4.4.8, "Memory Types".
4. ESP-IDF 4.4.8, `xtensa/config/core-isa.h`: `XCHAL_INST_FETCH_WIDTH`,
   `XCHAL_DATA_PIPE_DELAY`.
5. ESP-IDF 4.4.8, the values `SPI0_R_QIO_DUMMY_CYCLELEN` and their neighbours in the
   ROM's header for the flash, and the bootloader's flash configuration.

Left out: the second core using the same memory at the same moment, interrupts,
and constant tables read from flash, except the network's weights.

Arduino compiles everything for size (`-Os`), the component under ESP-IDF for speed
(`-O2`). With Arduino the files of the search, the moves and the hand-set evaluation therefore
ask for speed themselves (`SIMON_FOR_SPEED` in `simon_port_esp32.h`); the network's file does not. The bench on the
emulator, one cycle for each instruction, with the hand-set evaluation and before the last
changes of the search in 0.3:

| Arduino core | without | with | program | of it in fast memory |
|---|---|---|---|---|
| 2.0.17 | 83,236 positions a second | 90,188 | +940 bytes | 456 |
| 4.0.0 | 83,515 | 92,016 | +1,528 bytes | 568 |

With the network the same bench gives 121,773 positions a second with
core 2.0.17 and 122,267 with 4.0.0. It counts no waiting for flash.

To repeat the estimate: `XTENSA=xtensa-esp32-elf QEMU=qemu-system-xtensa sim/estimate.sh`,
and with `DEFS=-DSIMON_NET=0` for the hand-set evaluation.

## Where the time goes

Likely case, all six positions, cycles a position; 3,617 with the network, 4,741 with the
hand-set evaluation:

| Function | Network | Hand-set evaluation |
|---|---|---|
| `simon_net_value`, the network | 1,128 | - |
| `simon_evaluate`, the hand-set evaluation | 43 | 1,846 |
| `pawn_terms`, pawn positions not met before | - | 333 |
| `simon_search_run` | 828 | 881 |
| `simon_make` | 337 | 354 |
| `simon_captures` | 269 | 283 |
| `least_attacker`, for exchanges | 211 | 222 |
| `simon_unmake` | 132 | 139 |
| `bring_greatest`, the choice of the next move | 122 | 134 |
| all others | 547 | 549 |

Of the network's cycles 23 % are waiting for flash, 14 % follow taken branches, 7 % are
waiting for loaded values. With the hand-set evaluation it is 13, 18 and 9 %. What remains
of that one with the network is for endgames without pieces or against a bare king, and for
the question whether the position is one.

Three loops are written in assembly, each beside a C twin that gives the same
results; `SIMON_ASM` 0 takes the twins. `tests/xtensa` compares them on random
boards. What each saves, against the C that stood there before, in cycles a position,
counted when it was written:

| Loop | favourable | likely | unfavourable |
|---|---|---|---|
| choice of the next move | 5 | 18 | 13 |
| capture generator | 107 | 194 | 332 |
| search for attackers | 73 | 138 | 189 |

They gain by loading squares ahead of their tests and by branching only for the
rare case.

The output layer of the network is written in assembly as well (`tests/net`). A sum of 16-bit products
costs 6.1 cycles a product in plain C, although the compiler already uses the
chip's accumulator, and 1.2 cycles in the hand-written loop of the bench (256
products, likely costs).

## Size, memory, stack

These are properties of the compiled program and hold on the chip as they stand
(GCC 8.4.0):

- Program and constants: with the network 46,201 bytes with `-Os`, 51,790 with `-O2`, 18,432
  of them weights; with the hand-set evaluation 25,683 and 29,378. The optional parts
  add, when a firmware uses them: chess clocks 2,830 or 3,027, coach 4,117 or 4,820, game
  record 4,747 or 5,976. These are sums of the compiled files; what a whole firmware
  grows by also contains library functions it did not need before.
- Smallest arena: 40,383 bytes with the network, 34,047 without.
- Memory outside the arena: two pointers, 8 bytes.
- Stack: with the network at most 480 bytes for any call with `-O2`, 448 with `-Os`; without it
  448 with both. Computed from the call graph
  (`sim/stack_bound.py`); interrupts and the firmware's clock function come on top.

## Lateness of a slice

`op_engine_step` looks at the clock once in eight positions. On the emulator,
counting one cycle for each instruction, the latest of 482 slices of 2 ms ended
0.28 ms after its time with the network, and the latest of 649 ended 0.18 ms after it
with the hand-set evaluation. On a board this will be longer; the bench reports it.
