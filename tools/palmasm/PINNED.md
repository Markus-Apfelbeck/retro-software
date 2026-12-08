# palmasm: pinned copy

A copy of the calcsim project's PALM assembler and disassembler as of 8 Dec 2026, kept here so that the repository
builds from itself. Only the packaging differs: a standalone package without dependencies, and the disassembler
module moved into `src/lib.rs`. The mnemonics and operand forms are IBM's (5100 Maintenance Information Manual
SY31-0405-3, Appendix C).

The test assembles all 65,536 halfwords back from their disassembly, checks the labels, directives and `JMP` and `JR`
with a small program, and checks the error messages.

```
cargo build --release --offline --manifest-path tools/palmasm/Cargo.toml
cargo test --offline --manifest-path tools/palmasm/Cargo.toml
```

Source form: one statement a line, `LABEL MNEMONIC OPERANDS ; comment`; numbers `X'1F'`, `$1F` or decimal;
directives `ORG`, `EQU`, `DW`, `DB`, `DS`, `EVEN`, `TEXT` (5100 display codes); pseudo-instructions `JMP target`
(`LDHI R0,R0` + `DW target`) and `JR target` (`ADDI R0,n` / `SUBI R0,n`).
