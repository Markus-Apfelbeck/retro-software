# Karl, the chess engine for Windows NT 4.0

Karl is the CalcSim project's chess engine for 32-bit x86: a console program that speaks UCI, meant for a Pentium Pro
under Windows NT 4.0. It is native x86 code, compiled from C for that processor. It contains no 68000 code and emulates
no 68000.

Karl starts as Willi III.3's C engine, compiled for the Pentium Pro, and is developed on its own from there. So far the
two search the same tree, so there is no second copy of the sources: Karl is built from `../willi/c` and `../willi/uci`,
and `build.sh` sets its name. Its own sources follow with the first change of its search.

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

## What it does not do yet

The search does not read its input while it thinks: `stop` has no effect, `go infinite` ends at a fixed depth, and every
other `go` needs a limit. The signal SIGUSR1 ends a search on Linux, Ctrl+Break under Windows.

No playing strength and no speed on a Pentium Pro is claimed here; neither has been measured.

## Licence

MIT, the project's own code (`LICENSE`, `NOTICE`, `PROVENANCE`).
