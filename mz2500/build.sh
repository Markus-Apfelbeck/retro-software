#!/bin/sh
# Builds every Sharp MZ-2500 program from this repository alone and checks every image byte for byte:
#   calcsim-chess-mz2500 (sjasmplus 1.21.0, Python 3 with Pillow): CalcSim Chess MZ-2500 2026.1, the play disk; the
#     same engine source is also built as Xaver 1 for the MSX and checked byte for byte
#   sh mz2500/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-mz2500/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "MZ-2500: every disk image is reproduced byte for byte"
