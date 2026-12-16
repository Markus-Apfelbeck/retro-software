#!/bin/sh
# Builds and checks CalcSim Chess IBM 5100 APL from this repository alone:
#   src/CHESS.APL -> build/CHESS.typed (the lines typed into 5100 APL, then the commands that save the workspace)
#   build/CHESSAPL.rec: the workspace file as the 5100 wrote it with )SAVE 4 CHESSAPL, record for record; its
#   structure and every CRC are checked, and its SHA-256 against the published one
#   (the cartridge with all programs: ../../build.sh)
#   sh ibm5100/calcsim-chess-ibm5100/apl/build.sh            (from the repository root or from this folder)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
python3 "$HERE/src/typed.py" "$HERE/src/CHESS.APL" "$TMP/CHESS.typed"
cmp "$TMP/CHESS.typed" "$HERE/build/CHESS.typed"
python3 "$HERE/src/checkrec.py" "$HERE/build/CHESSAPL.rec" 4 CHESSAPL > /dev/null
(cd "$HERE/build" && sha256sum -c --quiet SHA256SUMS)
echo "CalcSim Chess IBM 5100 APL: the typed listing is reproduced byte for byte; the workspace file checks"
