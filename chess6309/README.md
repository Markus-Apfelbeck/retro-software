# chess6309 (working title)

A chess engine for the Tandy Color Computer 3 whose processor has been replaced by a Hitachi HD6309. A Color Computer 3
as sold has a 68B09E; the HD6309 is an upgrade chip. The source also builds a version for the 68B09E.

Status: design and host reference. There is no program for the machine yet, and no speed has been measured.

- [`DESIGN.md`](DESIGN.md): the design, with the use of every feature of the processor and the machine, and the
  calculated speed
- `c/`: the reference engine in C, node for node LEO VII.2 and, with three options, LEO VII.4, the project's 6502 engine; `tests/` holds the proof
- `counts/`: the counted pieces of code behind the figures
- `build.sh`: builds and tests all of it
- `../tools/asm6309/`: the assembler and cycle counter

MIT licence with the reference to MicroChess that LEO carries (`LICENSE`, `../leo/NOTICE`).
