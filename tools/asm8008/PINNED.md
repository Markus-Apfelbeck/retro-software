# asm8008: pinned copy

This is a copy of the calcsim project's 8008 assembler, as of calcsim-native commit `ba45be79` (tools/asm8008). It is
here so that the repository builds from itself. Only its `Cargo.toml` differs: a standalone package rather than a
workspace member. The syntax it accepts is in [SYNTAX.md](SYNTAX.md). Its test assembles the sample program of
Intel's MCS-8 manual (pp. 82–83) and checks it against the printed object code, byte for byte.

```
cargo build --release --offline --manifest-path tools/asm8008/Cargo.toml
cargo test --offline --manifest-path tools/asm8008/Cargo.toml
```
