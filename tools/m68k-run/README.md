# m68k-run

Runs a 680x0 program on the CalcSim project's processor models, from the command line: the 68000
(with its prefetch queue and its clocks, cycle for cycle), the 68010, and the 68020, 68030 and
68040 integer cores with their FPUs, each of the three with its cost model. It is how this repository
checks that Willi's assembly routines search the same tree as its C on every 68k processor
(`willi/tests/m68k/`), without the real machines.

```
cargo build --release --offline --manifest-path tools/m68k-run/Cargo.toml
tools/m68k-run/target/release/m68k-run [--cpu 68000|68010|68020|68030|68040] [--ram MB|KBk] [--limit N] [--stats]
                                       [--profile FILE] [--icache on|off] [--wait N] [--burst] PROGRAM [ARG...]
```

The program is a static, big-endian ELF executable for the 68k, linked to run from address
0x1000 with no operating system (`willi/tests/m68k/link.ld`, `crt0.s`). m68k-run loads it into a
flat RAM (16 MB by default; at most 16 MB on the 68000 and 68010, whose address bus has 24
bits), starts it in supervisor mode with `argc` and `argv` on the stack, and answers its system
calls (TRAP #0, the number in d0, the arguments in d1-d3):

| d0 | Call | What it does |
|---|---|---|
| 1 | exit(status) | ends the run; m68k-run exits with the status |
| 2 | write(fd, buf, len) | to standard output (1) or standard error (2) |
| 3 | open(path, 0) | a file for reading, relative to the current directory |
| 4 | read(fd, buf, len) | from standard input (0) or an open file |
| 5 | close(fd) | |
| 6 | clock(ptr) | two 64-bit words at ptr: instructions retired, clocks |
| 7 | ramtop() | the first address above the RAM |

An exception the program does not handle (an address error on the 68000, an unimplemented
instruction on the 68040, a bus error outside the RAM) ends the run with its vector number and
exit status 128 + vector, with the last instructions' addresses and the registers; `--limit` ends
it after N instructions (status 124). `--stats` prints the instructions retired and the clocks.
`--profile FILE` writes, for every instruction address the run executed, how often it ran and the
clocks spent there: an exact profile on the models that count their clocks
(`willi/tools/m68kprof.py` sums it by function).

**The clocks.** The 68000 and 68010 count their bus cycles as the processors do (MC68000UM
section 8). The 68040 counts by its cost model (Motorola's instruction timings), here without
the model of its caches. The 68020 and 68030 count by theirs: the instruction timing tables of
the MC68020 User's Manual (1984, section 9) and the MC68030 User's Manual (third edition, 1990,
section 11), each instruction's cache-case time less its overlap with the one before (the
68030 manual's head and tail times), plus the bus cycles of the instruction fetches that miss
the instruction cache (256 bytes on both: 64 long words on the 68020, 16 lines of four long
words on the 68030). The cache is on unless `--icache off`, as an operating system turns it on;
`--wait N` adds wait states to every bus cycle; `--burst` lets the 68030 fill a whole line. The
68030's data cache and its MMU's table searches are not modelled (the manual's tables assume the
data cache off). Like the 68040's, these models are documented and plausible, not cycle-exact:
the manuals themselves give the times as estimates for a stream of instructions
(`src/timing020.rs` says how each figure is taken).

**Where it comes from.** The interpreter is a pinned copy of the one the project's emulators
run, with its translator and its state snapshots left out (`NOTICE` says what was copied and
changed). `src/main.rs`, the program around it, is written for this repository.

MIT (`LICENSE`, `NOTICE`).
