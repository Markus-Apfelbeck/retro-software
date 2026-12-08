#!/bin/sh
# Builds CSTERM from this repository alone and checks that the images are the published ones, byte for byte.
#   sh msx/csterm/build.sh             (from the repository root or from this folder)
# Needs: Rust (cargo; checked with 1.100, stable; no crates from outside). It builds the project's assembler (asm/) and the
# image builder (build/), runs their tests and the assembler's cross-check corpus, then:
#   - the images without the PETSCII mode (no font from any ROM): CSTERMNP.ROM, CSTMGNP.ROM, compared with
#     ../images/ and ../images/SHA256SUMS;
#   - with C64_CHARGEN=<the C64 character ROM 901225-01> also the full images, with PETSCII in the C64's own font
#     (CSTERM.ROM, CSTERMMG.ROM), compared with FULL-IMAGES.sha256. That ROM is never part of this repository.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
command -v cargo > /dev/null || { echo "build.sh: cargo (Rust) is not installed (README, Build it)" >&2; exit 1; }
cargo build --release --offline --locked --quiet --manifest-path "$HERE/Cargo.toml"
cargo test --release --offline --locked --quiet --manifest-path "$HERE/Cargo.toml" > /dev/null
BIN="${CARGO_TARGET_DIR:-$HERE/target}/release"
Z80ASM_RS="$BIN/z80asm" sh "$HERE/asm/xcheck/xcheck.sh" > /dev/null
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
"$BIN/csterm-build" --no-petscii "$TMP/np" > /dev/null
cmp "$TMP/np/CSTERMNP.ROM" "$ROOT/msx/images/CSTERMNP.ROM"
cmp "$TMP/np/CSTMGNP.ROM" "$ROOT/msx/images/CSTMGNP.ROM"
(cd "$ROOT/msx/images" && sha256sum -c SHA256SUMS)
if [ -n "${C64_CHARGEN:-}" ]; then
  "$BIN/csterm-build" "$TMP/full" "$C64_CHARGEN" > /dev/null
  (cd "$TMP/full" && sha256sum -c "$HERE/FULL-IMAGES.sha256")
fi
echo "CSTERM: the build reproduces the published images byte for byte"
