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
| Windows NT 4.0, console: `karl.exe` | planned: the same program with a Windows C library |
| Windows NT 4.0, window | planned: a program of its own that talks to the console program |

## Build it

```
sh karl/build.sh        builds karl/build/karl and checks it
```

It needs Python 3, make, binutils and a C compiler with its 32-bit C library (`gcc-multilib` on Debian and Ubuntu, a
package that cannot be installed beside the m68k cross compiler, so Willi and Karl have a CI job each). `CC32` names the
compiler for the 32-bit build if it is not `CC`.

## What is checked

- **Processor.** The program is compiled for the Pentium Pro (`-march=pentiumpro`), which has neither MMX nor SSE. The
  build disassembles its objects and fails if one of those instructions is in them.
- **Search.** Every line of Willi III.3 in `../willi/tests/signatures.json`: 33 benches with different options, the
  perft suite, the tree self-test and the search's A/B test. A node that differs is a failure.
- **Dialogue.** `test_uci.py` gives Karl and Willi, built for the host, the same UCI lines. The answers must be the same
  except for the name: castling, en passant, promotion, mate, stalemate, a game of 240 half-moves, options, both kinds
  of line end, a time limit, and the end of the input.

These checks prove the starting point. If a later Willi searches another tree, they fail, and Karl gets its own sources.

## What it does not do yet

The search does not read its input while it thinks: `stop` has no effect, `go infinite` ends at a fixed depth, and every
other `go` needs a limit. On Linux the signal SIGUSR1 ends a search; Windows NT has no such signal, so the Windows
program needs another way.

No playing strength and no speed on a Pentium Pro is claimed here; neither has been measured.

## Licence

MIT, the project's own code (`LICENSE`, `NOTICE`, `PROVENANCE`).
