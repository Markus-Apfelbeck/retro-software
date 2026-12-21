# Franz

Franz is the chess engine for the Motorola MC6809 and the Hitachi HD6309, and the engine of **CalcSim Chess CoCo** for
the Tandy Color Computer 3. Its first version is Franz I. It belongs to a family with one engine a processor: LEO
(6502, [`../leo/`](../leo/README.md)), Xaver (Z80, [`../xaver/`](../xaver/README.md)) and Willi (68000,
[`../willi/`](../willi/README.md)).

A Color Computer 3 as sold has a 68B09E. The HD6309 is an upgrade chip that an owner puts in its place. Franz is written
for the upgraded machine and uses the HD6309's own registers and instructions; the same source also builds a form for
the 68B09E.

**Status: in work.** The engine searches; there is no program around it yet (no screen, keys or disk). In machine code it
visits the same nodes as its reference in C, on both processors. `DESIGN.md`, section 6, has the measured speed.

- [`DESIGN.md`](DESIGN.md): the design, the place of every feature of the processor and the machine, the speed
- [`CHANGELOG.md`](CHANGELOG.md): the versions
- `c/`: the reference engine in C, node for node LEO VII.2 and, with three options, LEO VII.4; `tests/` holds the proof
- `asm/`: the machine code, both forms from one source; `harness/`: the bare test machine it runs on
- `match/`: the match runner and its scorer
- `counts/`: the counted pieces of code from before the machine code existed
- `build.sh`: builds and tests all of it
- `../tools/asm6309/`: the assembler and cycle counter

## The name

An earlier chess program had nearly the same name: **Frantz**, by Fritz Königshofer and Gerhard Wolf of the Graz University
of Technology, ran on a UNIVAC 494 and played in the first World Computer Chess Championship in Stockholm in 1974
([Chess Programming Wiki](https://www.chessprogramming.org/Frantz)). There is no relation between the two
programs.

## Licence

MIT, with the reference to MicroChess that LEO carries (`LICENSE`, `../leo/NOTICE`).
