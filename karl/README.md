# Karl, the chess engine for Windows NT 4.0

Karl is the CalcSim project's chess engine for 32-bit x86: a console program that speaks UCI, meant for a Pentium Pro
under Windows NT 4.0. It is native x86 code, compiled from C for that processor. It contains no 68000 code and emulates
no 68000.

Karl starts as Willi III.3's C engine, compiled for the Pentium Pro, and is developed on its own from there. So far the
two search the same tree, so there is no second copy of the sources: Karl is built from `../willi/c` and `../willi/uci`,
and `build.sh` sets its name. Its own sources follow with its first own change.

Its evaluation is therefore Willi's too. It was fitted to the results of games that Willi's versions played against
themselves and each other; the opening positions of those games had been chosen as balanced with the help of the engine
Stockfish 19. No score of that engine entered the fit.

**In development: nothing has been released.** The versions are in `CHANGELOG.md`.

| Target | Status |
|---|---|
| Linux, 32 bits: `karl` | builds and is tested by `build.sh`, also in CI |
| Windows NT 4.0, console: `karl.exe` | builds; CI tests it on Windows Server 2022. Not yet run on Windows NT 4.0 |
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
- **Search.** Every line of Willi III.3 in `../willi/tests/signatures.json`: 33 benches with different options, the
  perft suite, the tree self-test and the search's A/B test. A node that differs is a failure.
- **Dialogue.** `test_uci.py` gives Karl and Willi, built for the host, the same UCI lines. The answers must be the same
  except for the name: castling, en passant, promotion, mate, stalemate, a game of 240 half-moves, options, both kinds
  of line end, a time limit, the signal to move now, and the end of the input.
- **Windows NT 4.0.** `karl.exe` uses the C library that comes with NT, and `win32/system.c` supplies the clocks. It may
  import only the functions in `win32/imports.txt`, each of which was found in the DLLs of NT 4.0 with Service Pack 1.
  The names are checked, not yet the behaviour on that system.

These checks prove the starting point. If a later Willi searches another tree, they fail, and Karl gets its own sources.

## C and assembly

The C is the specification. The parts that take most of the time are to get twins in assembly, written for the Pentium
Pro, one switch per routine. Each twin has to give the C's result on every call, so that the nodes stay the same. None
exists yet:

| Part | Runs as | Share of the instructions | Share of the clocks, calculated |
|---|---|---|---|
| search, with the choice of the next move | C | 17 % | 18 % |
| move generation | C | 15 % | 15 % |
| exchange evaluation | C | 14 % | 14 % |
| attacked pieces: can one be won | C | 16 % | 13 % |
| evaluation, with pawns and king-and-pawn endings | C | 12 % | 12 % |
| attack and legality tests | C | 10 % | 11 % |
| make and unmake a move | C | 9 % | 9 % |
| quiescence | C | 4 % | 5 % |
| hash table | C | 1 % | 1 % |
| sorting the moves | C | 1 % | 1 % |

Measured on 22 Dec 2026 in the 32-bit Linux build: 9.2 million instructions, followed one by one in 92 samples from a
bench of 12 plies, 3,285 instructions a node. The clocks are calculated, not measured: 1.3 micro-operations an
instruction and two of them a clock (assumed), 12 clocks for each branch a model of the Pentium Pro's predictor gets
wrong, 5 for each miss in a model of its 8 KB instruction cache. Data caches and dependencies are left out.

## What it does not do yet

The search does not read its input while it thinks: `stop` has no effect, `go infinite` ends at a fixed depth, and every
other `go` needs a limit. The signal SIGUSR1 ends a search on Linux, Ctrl+Break under Windows.

No playing strength and no speed on a Pentium Pro is claimed here; neither has been measured.

## Licence

MIT, the project's own code (`LICENSE`, `NOTICE`, `PROVENANCE`).
