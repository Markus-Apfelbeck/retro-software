# Karl, the chess engine for Windows NT 4.0

Karl is the CalcSim project's chess engine for 32-bit x86: a console program that speaks UCI, meant for a Pentium Pro
under Windows NT 4.0. It is native x86 code, compiled from C for that processor. It contains no 68000 code and emulates
no 68000.

Karl started as Willi III.3's C engine, compiled for the Pentium Pro, and is developed on its own from there. It has its
own sources since the first assembly routine: the switches between C and assembly are in the C files, and the data will
be laid out for this processor. So far the two engines search the same tree, node for node.

| Folder | What |
|---|---|
| `c/`, `uci/` | the engine and its UCI program, strict C89, for 32 and 64 bits |
| `p6/` | the hot paths in assembly for the Pentium Pro (below) |
| `win32/` | what the Windows program asks of its system |
| `bare/` | the few functions the engine needs in place of a C library and a system, for the clock model and a bare PC |
| `tests/` | the signatures, the comparison of assembly and C, and the planted faults |
| `tools/` | the clock model of the Pentium Pro (`p6sim.c`), its test and the tables made from its counts |

**In development: nothing has been released.** The versions are in `CHANGELOG.md`.

| Target | Status |
|---|---|
| Linux, 32 bits: `karl` | builds and is tested by `build.sh`, also in CI |
| Windows NT 4.0, console: `karl.exe` | builds. Ran on Windows NT 4.0 (Service Pack 6) on the project's emulated Pentium Pro PC: `bench 4` and `bench 5` with the expected nodes and signatures, a short UCI dialogue. On Windows 11 the C and the assembly program give the signatures of `bench 8`, `11` and `12` and Linux's answers in a dialogue |
| Windows NT 4.0, window | planned: a program of its own that talks to the console program |

## Build it

```
sh karl/build.sh        builds karl/build/karl and karl/build-win/karl.exe and checks them
```

It needs Python 3, make, binutils and a C compiler with its 32-bit C library (`gcc-multilib` on Debian and Ubuntu, a
package that cannot be installed beside the m68k cross compiler, so Willi and Karl have a CI job each). `CC32` names the
compiler for the 32-bit build if it is not `CC`. The Windows program needs `gcc-mingw-w64-i686` and is left out without
it.

## What is checked

- **Processor.** The program is compiled for the Pentium Pro (`-march=pentiumpro`), which has neither MMX nor SSE. The
  build disassembles its objects and fails if one of those instructions is in them.
- **Search.** Every line of `tests/signatures.json`: 33 benches with different options, the perft suite, the tree
  self-test and the search's A/B test, in four builds: the C alone in 64 and in 32 bits, the program with its assembly,
  and the check build below. A node that differs is a failure. The lines are those of Willi III.3
  (`../willi/tests/signatures.json`), and the build compares the two files.
- **Assembly.** A check build runs every assembly routine beside its C on each call and stops at the first difference.
  `tests/twins.c` gives both all their arguments on the positions of random games. `tests/faults.py` plants 102 faults in
  the assembly, one at a time, and each must be found.
- **Dialogue.** `test_uci.py` gives Karl and Willi, built for the host, the same UCI lines. The answers must be the same
  except for the name: castling, en passant, promotion, mate, stalemate, a game of 240 half-moves, options, both kinds
  of line end, a time limit, the signal to move now, and the end of the input.
- **Windows NT 4.0.** `karl.exe` uses the C library that comes with NT, and `win32/system.c` supplies the clocks. It may
  import only the functions in `win32/imports.txt`, each of which was found in the DLLs of NT 4.0 with Service Pack 1.
  The build checks the names; the behaviour was seen in one run on NT 4.0 with Service Pack 6, on an emulated PC.

When Karl first searches a tree of its own, it gets a version and signatures of its own, and the comparison with Willi
ends.

## C and assembly

The C is the specification. The parts that take most of the time have twins in assembly, written for the Pentium Pro,
one switch per routine (`c/asm.h`). Each twin gives the C's result on every call, so the nodes stay the same.

| Part | Runs as |
|---|---|
| exchange evaluation, attacked pieces, attack test | assembly (`p6/exchange.S`) |
| captures and move generation | assembly (`p6/moves.S`); castling in C |
| make and unmake a move | assembly (`p6/make.S`); castling, en passant, promotions and double steps in C |
| checks, pins, the legal moves out of check | assembly (`p6/checks.S`); evasions and more than one pin in C |
| evaluation, for pawns and kings that the pawn table knows | assembly (`p6/evaluate.S`); otherwise C |
| search, quiescence, choice of the next move, hash table | C |

Counted and calculated on 23 Dec 2026 with `tools/p6sim.c` for the 41,341 nodes of `bench 5`. The instructions are
exact. The clocks and wrong guesses are the model's: they follow Intel's optimisation manual (242816-003, 1997) and
published measurements, and no real Pentium Pro has confirmed them. The clocks are the mean of four orders of linking,
because the place of the code alone moves them by up to 2 %.

| Step | Instructions a node | Wrong guesses a node | Clocks a node on the model `p6sim` | Clocks a node on the second model |
|---|---|---|---|---|
| the C it started from | 3,038 | 64 | 2,820 | 3,080 |
| + exchanges in assembly | 2,527 | 50 | 2,370 | 2,580 |
| + move generation, attack test, make and unmake; king terms kept with the pawns | 2,100 | 40 | 2,010 | 2,150 |
| + checks and legality; evaluation without branches | 1,956 | 38 | 1,850 | 1,980 |
| + the evaluation's common way | 1,908 | 38 | 1,810 | 1,910 |
| + captures kind by kind | 1,902 | 33 | 1,740 | 1,830 |
| + the quiescence search's next capture without jumps | 1,892 | 32 | 1,720 | 1,790 |

The second model is the clock of the project's own emulated Pentium Pro, written from the same manual by someone else.
Both columns are means of four orders of linking. The two were compared on small loops, which corrected two rules of
`p6sim`. Both are calculations. Neither column has paging: with pages of 4 KB, as a program under Windows NT has them,
the last line's program takes about 13 clocks a node more on the second model with the 8 MB hash table.

On a processor of today (Core i9-13900T, shared with other work) ten runs of `bench 12` took 3.5 s in the middle at the
start and 2.6 s after the fourth line of the table. The single runs of one program differed by almost a factor of two,
so this shows the direction and no more.

## The hash table's size

The UCI option `Hash` sets it, 1 to 256 MB, 8 MB unless told otherwise; `HashKB` does the same in kilobytes. A larger
table saves nodes only in long searches: `bench 13` takes 6.95 million nodes with 8 MB, 6.56 with 16, 6.44 with 32 and
6.65 with 64; `bench 11` saves 0.2 % with 32 MB. A larger table costs little time a node: on the second
model with pages of 4 KB, the search of `bench 9` takes 1,954 clocks a node with 8 MB, 1,955 with 16 and 1,959 with 32
(one order of linking; without pages 1,941 with each). Clearing it for a new game takes about 0.15 s with 8 MB and 0.54 s
with 32 on that model. The default stays 8 MB, because no match has shown a gain yet.

## What it does not do yet

The search does not read its input while it thinks: `stop` has no effect, `go infinite` ends at a fixed depth, and every
other `go` needs a limit. The signal SIGUSR1 ends a search on Linux, Ctrl+Break under Windows.

No playing strength and no speed on a Pentium Pro is claimed here; neither has been measured.

## Licence

MIT, the project's own code (`LICENSE`, `NOTICE`, `PROVENANCE`).
