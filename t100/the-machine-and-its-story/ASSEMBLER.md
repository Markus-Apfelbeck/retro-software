# The assembler of this build

Project decision of 14 Nov 2026: the Z80 sources are assembled with a published assembler,
pinned exactly; not with one the project wrote.

| | |
| --- | --- |
| Tool | **ASM80** ("The Assembler for the 8bit CPUs") by Martin Malý |
| Version | **1.11.14**, pinned exactly: an unchanged copy in `tools/asm80` at the repository's root (its `NOTICE` and `SHA256SUMS`; the npm package's integrity sha512-wKYee2fh…SW4ung==) |
| Source | npm package `asm80`, https://www.npmjs.com/package/asm80 ; repository https://github.com/maly/asm80-node |
| Licence | MIT (the package's `LICENSE` and `package.json`) |
| Its dependencies | `atob` 2.1.2 and `btoa` 1.2.1 (MIT or Apache-2.0), `commander` 2.20.3 (MIT) |
| How it is run | as a command-line tool, as its README describes: `node asm80.js -m Z80 -t bin -o out.bin file.z80` (`src/build.ts`), from `tools/asm80` |
| What is taken from it | the 64 KB binary (cut from the source's `ORG` to its `theend` label) and the labels from its listing |

Its source was not read; what the build relies on was found by using it and is proved by tests:

- the emulator's assembler test: one program per instruction group of the Z80 CPU User Manual
  (8-bit load, 16-bit load, exchange/block transfer/search, 8-bit arithmetic, general-purpose
  arithmetic and CPU control, 16-bit arithmetic, rotate and shift, bit, jump, call and return,
  input and output) and an interrupt-mode-2 program, assembled by ASM80 and **executed on the
  project's Z80 core**, checked by memory, registers and the I/O bus.
- `src/assembler-forms.test.ts`: all 696 documented instruction forms, enumerated from the
  opcode bit fields by a generator written in the test, assembled by ASM80 as one program and
  compared byte for byte.

The dialect as these sources use it (found by trial): labels end with a colon and are not
case-sensitive; no local labels (ours are written `routine_name`); `ORG`, `EQU`, `DB`, `DW`, `DS`,
`.include file`, `.align n`; numbers `123`, `0F8h`, `10001000b`, `' '`; `$` is the address of the
statement; `x/256` and `x&255` for the bytes of a word.

A cross-check that happened by the way: before the decision the same sources had been assembled
with an assembler written for this branch (removed again; it is in the branch's history only).
Both gave the same disk image, sha256 99d0bc6e5ffb8cf2ddc814bcf9e10a82e0da71b7b168adc50b45ff15e305df41.
