#!/bin/sh
# Builds CHESS 5100 from this repository alone and checks every product byte for byte:
#   src/CHESS.LBAS -> build/CHESS.BAS (play build) and build/CHESST.BAS (test build)   (tools/lbas)
#   the two programs -> the cartridge ../images/CHESS5100.tape and its record listing   (tools/mktape5100)
#   sh ibm5100/chess-basic/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 "$ROOT/tools/lbas/lbas.py" "$HERE/src/CHESS.LBAS" "$TMP/CHESS.BAS" > /dev/null
python3 "$ROOT/tools/lbas/lbas.py" --build test "$HERE/src/CHESS.LBAS" "$TMP/CHESST.BAS" > /dev/null
cmp "$TMP/CHESS.BAS" "$HERE/build/CHESS.BAS"
cmp "$TMP/CHESST.BAS" "$HERE/build/CHESST.BAS"
python3 "$ROOT/tools/mktape5100/mktape5100.py" "$TMP/CHESS5100.tape" --records "$TMP/CHESS5100.records" \
  "$TMP/CHESS.BAS:CHESS 5100" "$TMP/CHESST.BAS:CHESS 5100 TEST" > /dev/null
cmp "$TMP/CHESS5100.records" "$HERE/build/CHESS5100.records"
cmp "$TMP/CHESS5100.tape" "$ROOT/ibm5100/images/CHESS5100.tape"
(cd "$ROOT/ibm5100/images" && sha256sum -c SHA256SUMS)
echo "CHESS 5100: the build reproduces the published programs and cartridge byte for byte"
