# Willi on the PC

Willi's console program for 32-bit x86, a step towards CalcSim Chess on a Pentium Pro under Windows NT 4.0. Engine and
UCI dialogue are the sources of `../c` and `../uci`; this folder adds a build and its tests.

| Target | Status |
|---|---|
| Linux, 32 bits | builds and is tested by `build.sh`, also in CI |
| Windows NT 4.0, console | planned: the same program with a Windows C library |
| Windows NT 4.0, window | planned: a program of its own that talks to the console program |

```
sh willi/pc/build.sh        builds willi/build-pc/willi and checks it
```

It needs Python 3, make, binutils and a C compiler with its 32-bit C library (`gcc-multilib` on Debian and Ubuntu, a
package that cannot be installed beside the m68k cross compiler, so CI has a job of its own for it). `CC32` names the
compiler for the 32-bit build if it is not `CC`.

## What is checked

- **Processor.** The program is compiled for the Pentium Pro (`-march=pentiumpro`), which has neither MMX nor SSE. The
  build disassembles its objects and fails if one of those instructions is in them.
- **Search.** Every line of the version in `../tests/signatures.json`: 33 benches with different options, the perft
  suite, the tree self-test and the search's A/B test. A node that differs from the 64-bit program's is a failure.
- **Dialogue.** `test_uci.py` gives this program and the 64-bit build the same UCI lines and compares the answers:
  castling, en passant, promotion, mate, stalemate, a game of 240 half-moves, options, both kinds of line end, a time
  limit, and the end of the input.

## What it does not do yet

As on the other machines the search does not read its input while it thinks: `stop` has no effect, `go infinite` ends at
a fixed depth, and every other `go` needs a limit. On Linux the signal SIGUSR1 ends a search; Windows NT has no such
signal, so the Windows program needs another way.

No playing strength and no speed on a Pentium Pro is claimed here; neither has been measured.

MIT, the project's own code (`../LICENSE`, `../NOTICE`).
