#!/bin/sh
# Builds 8008 Basic from this repository alone and checks that the image is the published one, byte for byte.
#   sh micral-n/8008-basic/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
cargo build --release --offline --quiet --manifest-path "$ROOT/tools/asm8008/Cargo.toml"
ASM="${CARGO_TARGET_DIR:-$ROOT/tools/asm8008/target}/release/asm8008"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
cat "$HERE"/src/*.asm > "$TMP/8008basic.asm"
"$ASM" "$TMP/8008basic.asm" -o "$TMP/8008basic.bin" -l "$TMP/8008basic.lst"
cmp "$TMP/8008basic.bin" "$HERE/build/8008basic.bin"
cmp "$TMP/8008basic.bin" "$ROOT/micral-n/images/8008basic.bin"
(cd "$ROOT/micral-n/images" && sha256sum -c SHA256SUMS)
echo "8008 Basic: the build reproduces the published image byte for byte"
