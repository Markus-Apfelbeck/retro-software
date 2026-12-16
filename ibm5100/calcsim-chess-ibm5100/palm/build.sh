#!/bin/sh
# Builds CalcSim Chess IBM 5100 PALM from this repository alone and checks the image byte for byte:
#   src/CHESS.PASM + the tables of src/mkpst.py -> tools/palmpp (macros) -> tools/palmasm -> the image
#   X'1000'-X'31FF' (8,704 bytes: the program, its tables, zeros), as C CMD 8 loads it.
#   sh ibm5100/calcsim-chess-ibm5100/palm/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
cargo build --release --offline --quiet --manifest-path "$ROOT/tools/palmasm/Cargo.toml"
ASM="${CARGO_TARGET_DIR:-$ROOT/tools/palmasm/target}/release/palmasm"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 "$HERE/src/mkpst.py" > "$TMP/pst.inc"
python3 - "$HERE/src/CHESS.PASM" "$TMP/pst.inc" "$TMP/full.pasm" <<'PY'
import sys
s = open(sys.argv[1]).read().replace("        INCLUDE_PST", open(sys.argv[2]).read())
open(sys.argv[3], "w").write(s)
PY
python3 "$ROOT/tools/palmpp/palmpp.py" "$TMP/full.pasm" "$TMP/CHESS.ASM"
"$ASM" "$TMP/CHESS.ASM" "$TMP/chess.bin" "$TMP/CHESS.LST" > /dev/null
python3 - "$TMP/chess.bin" "$TMP/CHESS5100P.IMG" <<'PY'
import sys
b = open(sys.argv[1], "rb").read()
assert len(b) <= 0x2200, len(b)
open(sys.argv[2], "wb").write(b + bytes(0x2200 - len(b)))
PY
cmp "$TMP/CHESS.ASM" "$HERE/build/CHESS.ASM"
cmp "$TMP/CHESS.LST" "$HERE/build/CHESS.LST"
cmp "$TMP/CHESS5100P.IMG" "$HERE/build/CHESS5100P.IMG"
echo "CalcSim Chess IBM 5100 PALM: the build reproduces the published image byte for byte"
