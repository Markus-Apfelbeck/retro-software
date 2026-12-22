# Willi on the PC

Willi's console program for 32-bit x86, a step towards CalcSim Chess on a Pentium Pro under Windows NT 4.0. Engine and
UCI dialogue are the sources of `../c` and `../uci`; this folder adds a build and its tests.

| Target | Status |
|---|---|
| Linux, 32 bits | builds and is tested by `build.sh`, also in CI |
| Windows NT 4.0, console: `willi.exe` | builds; CI tests it on Windows Server 2022. Not yet run on Windows NT 4.0 |
| Windows NT 4.0, window | planned: a program of its own that talks to the console program |

```
sh willi/pc/build.sh        builds willi/build-pc/willi and willi/build-pc-win/willi.exe and checks them
```

It needs Python 3, make, binutils and a C compiler with its 32-bit C library (`gcc-multilib` on Debian and Ubuntu, a
package that cannot be installed beside the m68k cross compiler, so CI has a job of its own for it). `CC32` names the
compiler for the 32-bit build if it is not `CC`. The Windows program needs `gcc-mingw-w64-i686` and is left out without
it.

## What is checked

- **Processor.** The program is compiled for the Pentium Pro (`-march=pentiumpro`), which has neither MMX nor SSE. The
  build disassembles its objects and fails if one of those instructions is in them.
- **Search.** Every line of the version in `../tests/signatures.json`: 33 benches with different options, the perft
  suite, the tree self-test and the search's A/B test. A node that differs from the 64-bit program's is a failure.
- **Dialogue.** `test_uci.py` gives this program and the 64-bit build the same UCI lines and compares the answers:
  castling, en passant, promotion, mate, stalemate, a game of 240 half-moves, options, both kinds of line end, a time
  limit, the signal to move now, and the end of the input.
- **Windows NT 4.0.** `willi.exe` uses the C library that comes with NT, and `win32/system.c` supplies the clocks. It may
  import only the functions in `win32/imports.txt`, each of which was found in the DLLs of NT 4.0 with Service Pack 1.
  The names are checked, not yet the behaviour on that system.

## What it does not do yet

As on the other machines the search does not read its input while it thinks: `stop` has no effect, `go infinite` ends at
a fixed depth, and every other `go` needs a limit. The signal SIGUSR1 ends a search on Linux, Ctrl+Break under Windows.

No playing strength and no speed on a Pentium Pro is claimed here; neither has been measured.

MIT, the project's own code (`../LICENSE`, `../NOTICE`).
