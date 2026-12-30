#!/bin/sh
# Builds every Amstrad and Schneider CPC program from this repository alone and checks every image byte for byte:
#   calcsim-chess-cpc (sjasmplus 1.21.0, Python 3): the chess disk, with the engine from ../xaver, and its tests
#     (the texts fit the screen, the disk's directory and files are sound; with cargo, the engine searches as the ZX Spectrum's does)
#   sh cpc/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-cpc/build.sh" > /dev/null
python3 -B -m unittest discover -q -s "$HERE/calcsim-chess-cpc/tests"
if command -v cargo > /dev/null; then
    (cd "$HERE/calcsim-chess-cpc/tests/searches" && cargo run --quiet --release --offline -- "$HERE/../xaver/engine/build" 1500 fens.txt)
else echo "no cargo: the comparison of the searches is left out"; fi
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "Amstrad and Schneider CPC: the program and its disk are reproduced byte for byte"
