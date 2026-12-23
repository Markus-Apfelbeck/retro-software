# Speed on the ESP32

**Everything on this page is an estimate.** No real board has run the engine yet.
The bench in `port/examples/board_bench` measures it; its report will replace the
numbers here.

## The estimate

Positions searched in a second, ESP32 at 240 MHz, one core, 108 KB arena, full
strength, compiled with `-O2`:

| | unfavourable | likely | favourable |
|---|---|---|---|
| middle game (four positions) | 32,000 | 43,000 | 58,000 |
| endgame (two positions) | 57,000 | 76,000 | 103,000 |
| all six together | 37,000 | 51,000 | 68,000 |

Version 0.2.1, counted with the same assumptions on the same six positions:

| | unfavourable | likely | favourable |
|---|---|---|---|
| cycles a position, 0.3 | 6,416 | 4,739 | 3,548 |
| cycles a position, 0.2.1 | 6,819 | 5,033 | 3,719 |
| positions a second, 0.3 | 37,000 | 51,000 | 68,000 |
| positions a second, 0.2.1 | 35,000 | 48,000 | 65,000 |

A position therefore costs 5 to 6 % less than in 0.2.1. The two versions search
different trees, so this compares averages, not the same work done twice.

`-Os` instead of `-O2` makes the program about 3.7 KB smaller and, in the likely
case, about 9 % slower. With 20,000 positions a search instead of 3,000 the likely
figure is 52,000 (0.2.1: 49,000).

The setting of the flash chip costs less than the price of a line suggests, as the
code is in the cache most of the time. The same program with likely costs; the
cache is lost every 2 ms, or as often as the slower flash allows:

| Flash | Cycles for a line of 32 bytes | Positions a second |
|---|---|---|
| QIO, 80 MHz | 258 + 40 | 50,600 |
| DIO, 80 MHz | 462 + 40 | 46,300 |
| QIO, 40 MHz | 510 + 40 | 46,200 |
| DIO, 40 MHz (what ESP-IDF 4.4 presets) | 918 + 40 | 45,500 |

## How it is made

There are two parts, and they are not equally certain.

**The instructions are counted.** The engine is compiled for the chip, and
Espressif's emulator executes the chip's own code: six searches of 3,000
positions each. The emulator lists every block of instructions it executes, and
`sim/lx6cost.c` follows this list. One position takes 2,823 instructions on
average. An earlier state of the engine was counted a second time by the
emulator's own counter; the two counts differed by 0.02 %. The searches give the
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
and constant tables read from flash.

Arduino compiles everything for size (`-Os`), the component under ESP-IDF for speed
(`-O2`). With Arduino the three files in which the engine spends its time therefore ask
for speed themselves (`SIMON_FOR_SPEED` in `simon_port_esp32.h`). The bench on the
emulator, one cycle for each instruction, before the last changes of the search in 0.3:

| Arduino core | without | with | program | of it in fast memory |
|---|---|---|---|---|
| 2.0.17 | 83,236 positions a second | 90,188 | +940 bytes | 456 |
| 4.0.0 | 83,515 | 92,016 | +1,528 bytes | 568 |

To repeat it: `XTENSA=xtensa-esp32-elf QEMU=qemu-system-xtensa sim/estimate.sh`.

## Where the time goes

Likely case, all six positions, 4,739 cycles a position:

| Function | Share | Cycles a position |
|---|---|---|
| `simon_evaluate` | 39 % | 1,843 |
| `simon_search_run` | 19 % | 880 |
| `simon_make` | 7 % | 350 |
| `pawn_terms`, pawn positions not met before | 7 % | 331 |
| `simon_captures` | 6 % | 283 |
| `least_attacker`, for exchanges | 5 % | 225 |
| `simon_unmake` | 3 % | 139 |
| `bring_greatest`, the choice of the next move | 3 % | 131 |
| all others | 12 % | 559 |

Waiting makes up two fifths of all cycles: 18 % after taken branches, 9 % for
loaded values, 13 % for flash. Code without branches therefore gains more here than
on a desktop.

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

One detail for whoever thinks of a small neural network: a sum of 16-bit products
costs 6.1 cycles a product in plain C, although the compiler already uses the
chip's accumulator, and 1.2 cycles in the hand-written loop of the bench (256
products, likely costs).

## Size, memory, stack

These are properties of the compiled program and hold on the chip as they stand
(GCC 8.4.0):

- Program and constants: 25,663 bytes with `-Os`, 29,354 with `-O2`. The optional parts
  add, when a firmware uses them: chess clocks 2,830 or 3,027, coach 4,157 or 4,800, game
  record 4,747 or 5,976. These are sums of the compiled files; what a whole firmware
  grows by also contains library functions it did not need before.
- Memory outside the arena: two pointers, 8 bytes.
- Stack: at most 448 bytes for any call with `-O2` or `-Os`, computed from the call graph
  (`sim/stack_bound.py`); interrupts and the firmware's clock function come on top.

## Lateness of a slice

`op_engine_step` looks at the clock once in eight positions. On the emulator,
counting one cycle for each instruction, the latest of 649 slices of 2 ms ended
0.18 ms after its time. On a board this will be longer; the bench reports it.
