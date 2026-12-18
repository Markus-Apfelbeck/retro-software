#!/bin/sh
# Builds every PC-1500 program from this repository alone and checks every image byte for byte:
#   calcsim-chess-pc1500 (Python 3, Node.js 22): images/calcsim-chess-pc1500-2026.1.bin and .bas
#   sh pc1500/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-pc1500/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "PC-1500: every image is reproduced byte for byte"
