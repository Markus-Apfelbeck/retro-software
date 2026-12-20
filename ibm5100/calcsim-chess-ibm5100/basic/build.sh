#!/bin/sh
# Builds CalcSim Chess IBM 5100 BASIC (the play and the test build) from this repository alone and checks every
# product byte for byte:
#   src/CHESS.LBAS -> build/CHESS.BAS (play build) and build/CHESST.BAS (test build)   (tools/lbas)
#   (the cartridge with all programs: ../../build.sh)
#   sh ibm5100/calcsim-chess-ibm5100/basic/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 "$ROOT/tools/lbas/lbas.py" "$HERE/src/CHESS.LBAS" "$TMP/CHESS.BAS" > /dev/null
python3 "$ROOT/tools/lbas/lbas.py" --build test "$HERE/src/CHESS.LBAS" "$TMP/CHESST.BAS" > /dev/null
cmp "$TMP/CHESS.BAS" "$HERE/build/CHESS.BAS"
cmp "$TMP/CHESST.BAS" "$HERE/build/CHESST.BAS"
echo "CalcSim Chess IBM 5100 BASIC: the build reproduces the published programs byte for byte"
