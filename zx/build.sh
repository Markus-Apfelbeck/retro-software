#!/bin/sh
# Builds every ZX Spectrum program from this repository alone and checks every image byte for byte:
#   calcsim-chess-zx (sjasmplus 1.21.0, Python 3): the chess tape, with the engine from ../xaver, and its tests
#     (every line the program shows fits the screen)
#   sh zx/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-zx/build.sh" > /dev/null
python3 -B -m unittest discover -q -s "$HERE/calcsim-chess-zx/tests"
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "ZX Spectrum: the programs and their tapes are reproduced byte for byte"
