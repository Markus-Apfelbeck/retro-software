#!/bin/sh
# Builds SCELBAL for the Micral N from this repository alone and checks that the images are the published ones,
# byte for byte (the transcription, the printed bytes and the overlay are checked on the way: tools/build.py).
#   sh micral-n/scelbal/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
cargo build --release --offline --quiet --manifest-path "$ROOT/tools/asm8008/Cargo.toml"
ASM="${CARGO_TARGET_DIR:-$ROOT/tools/asm8008/target}/release/asm8008"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 -I -B "$HERE/tools/build.py" "$ASM" "$TMP"
for f in scelbal.bin scelbal-as-printed.bin scelbal.lst overlay.txt; do
  cmp "$TMP/$f" "$HERE/build/$f"
done
cmp "$TMP/scelbal.bin" "$ROOT/micral-n/images/scelbal.bin"
(cd "$ROOT/micral-n/images" && sha256sum -c SHA256SUMS)
echo "SCELBAL: the build reproduces the published images byte for byte"
