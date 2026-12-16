#!/bin/sh
# Builds every program of this folder and the cartridge from this repository alone, and checks all byte for byte.
#   sh ibm5100/build.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
sh "$HERE/calcsim-chess-ibm5100/basic/build.sh"
sh "$HERE/calcsim-chess-ibm5100/palm/build.sh"
sh "$HERE/calcsim-chess-ibm5100/apl/build.sh"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 "$ROOT/tools/mktape5100/mktape5100.py" "$TMP/CHESS5100.tape" --records "$TMP/CHESS5100.records" \
  "$HERE/calcsim-chess-ibm5100/basic/build/CHESS.BAS:CHESS 5100" "$HERE/calcsim-chess-ibm5100/basic/build/CHESST.BAS:CHESS 5100 TEST" \
  "$HERE/calcsim-chess-ibm5100/palm/build/CHESS5100P.IMG:DUMP" "$HERE/calcsim-chess-ibm5100/apl/build/CHESSAPL.rec:RECORDS" > /dev/null
cmp "$TMP/CHESS5100.records" "$HERE/images/CHESS5100.records"
cmp "$TMP/CHESS5100.tape" "$HERE/images/CHESS5100.tape"
(cd "$HERE/images" && sha256sum -c SHA256SUMS)
echo "IBM 5100: the programs and the cartridge are reproduced byte for byte"
