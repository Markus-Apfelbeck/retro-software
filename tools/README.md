# Tools

The host tools the builds run: assemblers, tape and cartridge writers, and the ROM check. Each is pinned here, so
that every program builds from this repository alone and gives the same bytes years from now. Third-party tools
keep their licences (`asm80`: see its `NOTICE`); the rest are the project's own work, MIT.

| Tool | What it is | Language | Used by |
|---|---|---|---|
| [`asm80/`](asm80/README.md) | ASM80 1.11.14, an 8080 and Z80 cross-assembler, copied unchanged | JavaScript (Node.js) | `altair/`, `poly88/` (the carols, Poly-88 Speaks), `t100/` |
| [`asm6309/`](asm6309/README.md) | the project's assembler and cycle counter for the Motorola MC6809 and the Hitachi HD6309 | Python 3 | `franz/` |
| [`asm8008/`](asm8008/PINNED.md) | the project's Intel 8008 assembler ([syntax](asm8008/SYNTAX.md)) | Rust | `micral-n/`, `datapoint2200/fp-package-analysis` |
| [`asm88/`](asm88/README.md) | an assembler for the dialect of PolyMorphic's own 8080 assembler (ASM G03) | Python 3 | `poly88/calcsim-chess-poly88` |
| [`bas5100/`](bas5100/README.md) | a fast host interpreter for the subset of IBM 5100 BASIC that CalcSim Chess IBM 5100 BASIC uses; for development, not for the build | Python 3 | `ibm5100/calcsim-chess-ibm5100/basic` |
| [`cbmtap/`](cbmtap/README.md) | a Commodore PRG as a TAP tape image (version 1), as the PET's or the VC 20's KERNAL SAVEs it | Python 3 | `pet/`, `vc20/` |
| [`dp2200asm/`](dp2200asm/PINNED.md) | the project's Datapoint 2200 assembler, written from the 1971 Programmers' Manual | Python 3 | `datapoint2200/` |
| [`lbas/`](lbas/README.md) | labelled BASIC to the numbered BASIC the 5100 wants | Python 3 | `ibm5100/calcsim-chess-ibm5100/basic` |
| [`mktape5100/`](mktape5100/README.md) | BASIC files, storage dumps and APL workspaces onto an IBM 5100 data cartridge image | Python 3 | `ibm5100/` |
| [`m68k-run/`](m68k-run/README.md) | runs a 680x0 program on the project's 68000, 68010, 68020, 68030 and 68040 models (a pinned copy of its interpreter) | Rust | `willi/` (the 68k identity runs) |
| [`p88tape/`](p88tape/README.md) | Poly-88 tape images: POLYFORMAT records to and from `.cas` | Python 3 | `poly88/calcsim-chess-poly88`, `shared/poly88-tape` |
| [`palmasm/`](palmasm/PINNED.md) | the project's assembler and disassembler for IBM's PALM processor | Rust | `ibm5100/calcsim-chess-ibm5100/palm` |
| `palmpp/` | a few macros (CALL, RET, PUSH, POP, LI) over the PALM assembler's source; documented in `palmpp.py` itself | Python 3 | `ibm5100/calcsim-chess-ibm5100/palm` |
| [`processors/`](processors/README.md) | the Z80, and a large part of the 6502, instruction by instruction with their clocks; for testing machine code, not for the build | Rust | on its own |
| [`rom-check/`](rom-check/README.md) | the ROM manifests and placeholders: verifies a user's ROM by SHA-256 before a build uses it | Python 3 | every folder with a `roms/` (see the top-level README) |

Three programs carry their own copy of a tool, so that their folder stands alone:
`datapoint2200/calcsim-chess-datapoint2200/tools/` (dp2200asm, extended with macros),
`micral-n/calcsim-chess-micraln/tools/` (the same, with an Intel 8008 target and an export for asm8008) and
`datapoint2200/fp-package-analysis/tools/dp2200asm.py` (identical to `dp2200asm/`).
