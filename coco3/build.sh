#!/bin/sh
# Builds every Color Computer 3 program from this repository alone and checks every image byte for byte:
#   calcsim-chess-coco (Python 3): the disk and the two cartridges of CalcSim Chess CoCo 2026.1
#   sh coco3/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-coco/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "Color Computer 3: every image is reproduced byte for byte"
