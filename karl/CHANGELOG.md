# Karl: changes

A version of Karl names a search, as Willi's do (`../willi/README.md`, "Versions and signatures").

## In development, not released

The starting point: the search of Willi III.3, node for node, as a 32-bit x86 console program for the Pentium Pro
without MMX and SSE, for Linux and, as `karl.exe`, for Windows NT 4.0 (tested on a Windows of today, not yet on Windows
NT itself). The UCI name is "Karl", without a version number until the first release.

- **Own sources.** The C, the UCI program and the tests are in this folder; Willi's 68000 routines and the settings for
  other machines are left out. The same nodes.
- **Assembly for the Pentium Pro** (`p6/`): the exchange evaluation, the test for attacked pieces, the attack test, the
  captures and the move generator, make and unmake, the tests for checks and legality, the evaluation's common
  way. The same nodes. Each routine has
  its C twin beside it in a check build, and faults planted in it are found.
- **C arranged for the Pentium Pro.** The pawn table keeps the king shield and the kings' distances to passed pawns for
  the kings that asked last; pawns are gathered as sets of ranks; the rook and bishop-pair terms are computed without
  branches; one table tells which piece reaches the king. The same values and nodes.
- **A clock model** (`tools/p6sim.c`), after Intel's optimisation manual and published measurements. It shows where time
  goes and compares versions of a routine; it has not been compared with a real Pentium Pro.
