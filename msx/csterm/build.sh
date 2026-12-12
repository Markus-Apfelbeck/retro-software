#!/bin/sh
# Builds CSTERM from this repository alone and checks that the images are the published ones, byte for byte.
#   sh msx/csterm/build.sh             (from the repository root or from this folder)
# Needs: Rust (cargo; checked with 1.100, stable; no crates from outside); Python 3 for the tables' check. It builds the project's assembler (asm/) and the
# image builder (build/), runs their tests and the assembler's cross-check corpus, then:
#   - the images without the PETSCII mode (no font from any ROM): CSTERMNP.ROM, CSTMGNP.ROM, compared with
#     ../images/ and ../images/SHA256SUMS;
#   - with the C64 character ROM 901225-01 in roms/ (or its path in C64_CHARGEN) also the full images, with PETSCII
#     in the C64's own font (CSTERM.ROM, CSTERMMG.ROM), compared with FULL-IMAGES.sha256. That ROM is never part of
#     this repository: roms/901225-01.bin.REQUIRED.md says what it is, and tools/rom-check verifies it first.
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
# the character ROM, if the user supplied one: rom-check prints its path (status 0), says it is absent (3) or wrong (1)
CHARGEN=${C64_CHARGEN:-}
if command -v python3 > /dev/null; then
  rc=0
  CHARGEN=$(python3 -I -B "$ROOT/tools/rom-check/rom_check.py" path "$HERE/roms" c64-character-rom) || rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 3 ] || exit 1
fi
if [ -n "$CHARGEN" ]; then
  "$BIN/csterm-build" "$TMP/full" "$CHARGEN" > /dev/null
  (cd "$TMP/full" && sha256sum -c "$HERE/FULL-IMAGES.sha256")
fi
# the generated tables (src/*.inc) from their generators in msg/ (Python 3, standard library)
if command -v python3 > /dev/null; then
  mkdir "$TMP/gen" && cp -R "$HERE/msg" "$HERE/src" "$TMP/gen/"
  for g in gen gen_cp437 gen_crc16 gen_crc32 gen_kanji gen_n8; do
    (cd "$TMP/gen" && PYTHONHASHSEED=0 python3 "msg/$g.py" > /dev/null)
  done
  for f in msg.inc cp437.inc crc16.inc crc32.inc kanji_extra.inc n8tab.inc; do cmp "$TMP/gen/src/$f" "$HERE/src/$f"; done
  echo "the generated tables: the same"
fi
echo "CSTERM: the build reproduces the published images byte for byte"
