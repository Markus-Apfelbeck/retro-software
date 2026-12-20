#!/bin/sh
# Builds CalcSim Chess IBM 5100 PALM from this repository alone and checks every product byte for byte:
#   the IBM 5100 build: src/CHESS.PASM + the tables of src/mkpst.py -> tools/palmpp (macros) -> tools/palmasm ->
#     build/CHESS5100P.IMG, X'1000'-X'31FF' (8,704 bytes: the program, its tables, zeros), as C CMD 8 loads it;
#   the IBM 5110 build: src/gen5110.py turns src/CHESS.PASM into the 5110's source (only the screen and keyboard
#     adapter differ, DESIGN-5110.md), the same chain makes build/CHESS5110P.IMG, and src/mkchessp5110.py writes it
#     onto the empty diskette src/empty5114.imd: ../../images/CHESSP5110.imd.
#   sh ibm5100/calcsim-chess-ibm5100/palm/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
cargo build --release --offline --quiet --manifest-path "$ROOT/tools/palmasm/Cargo.toml"
ASM="${CARGO_TARGET_DIR:-$ROOT/tools/palmasm/target}/release/palmasm"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 "$HERE/src/mkpst.py" > "$TMP/pst.inc"

# build SOURCE NAME: the tables in, the macros expanded, assembled, padded to X'2200' bytes; compared with build/
build() {
  python3 - "$1" "$TMP/pst.inc" "$TMP/full.pasm" <<'PY2'
import sys
s = open(sys.argv[1]).read().replace("        INCLUDE_PST", open(sys.argv[2]).read())
open(sys.argv[3], "w").write(s)
PY2
  python3 "$ROOT/tools/palmpp/palmpp.py" "$TMP/full.pasm" "$TMP/$2.ASM"
  "$ASM" "$TMP/$2.ASM" "$TMP/$2.bin" "$TMP/$2.LST" > /dev/null
  python3 - "$TMP/$2.bin" "$TMP/$2P.IMG" <<'PY2'
import sys
b = open(sys.argv[1], "rb").read()
assert len(b) <= 0x2200, len(b)
open(sys.argv[2], "wb").write(b + bytes(0x2200 - len(b)))
PY2
  cmp "$TMP/$2.ASM" "$HERE/build/$3.ASM"
  cmp "$TMP/$2.LST" "$HERE/build/$3.LST"
  cmp "$TMP/$2P.IMG" "$HERE/build/$2P.IMG"
}
build "$HERE/src/CHESS.PASM" CHESS5100 CHESS
python3 "$HERE/src/gen5110.py" "$HERE/src/CHESS.PASM" "$TMP/CHESS5110.PASM"
build "$TMP/CHESS5110.PASM" CHESS5110 CHESS5110
python3 "$HERE/src/mkchessp5110.py" "$HERE/src/empty5114.imd" "$TMP/CHESS5110P.IMG" "$TMP/CHESSP5110.imd" > /dev/null
cmp "$TMP/CHESSP5110.imd" "$HERE/../../images/CHESSP5110.imd"
echo "CalcSim Chess IBM 5100 PALM: the builds for the 5100 and the 5110 and the 5110 diskette are reproduced byte for byte"
