# chess6309 (working title)

A chess engine for the Tandy Color Computer 3 whose processor has been replaced by a Hitachi HD6309. A Color Computer 3
as sold has a 68B09E; the HD6309 is an upgrade chip. The source also builds a version for the 68B09E.

Status: the engine searches; there is no program around it yet (no screen, keys, clock or disk). In machine code it visits
the same nodes as its C reference, in a form for the 68B09E and one for the HD6309. Measured on the project's
processor models without video: 476 and 555 nodes a second at the Color Computer 3's double speed. It has played no game.

- [`DESIGN.md`](DESIGN.md): the design, with the use of every feature of the processor and the machine, and the
  calculated speed
- `c/`: the reference engine in C, node for node LEO VII.2 and, with three options, LEO VII.4, the project's 6502 engine; `tests/` holds the proof
- `asm/`: the machine code, both forms from one source; `harness/`: the bare test machine it runs on
- `counts/`: the counted pieces of code behind the figures
- `build.sh`: builds and tests all of it
- `../tools/asm6309/`: the assembler and cycle counter

MIT licence with the reference to MicroChess that LEO carries (`LICENSE`, `../leo/NOTICE`).
