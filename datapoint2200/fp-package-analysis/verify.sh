#!/bin/sh
# Reassembles both listings and checks the bytes (the round trip of README.md):
#   fp-package.asm with tools/dp2200asm.py gives the original 5164 bytes (SHA-256 94cddf25...);
#   fp-package-8008.asm with the pinned asm8008 gives the same with exactly the two parity bytes changed.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
cargo build --release --offline --quiet --manifest-path "$ROOT/tools/asm8008/Cargo.toml"
ASM8008="${CARGO_TARGET_DIR:-$ROOT/tools/asm8008/target}/release/asm8008" python3 "$HERE/tests/test_roundtrip.py"
