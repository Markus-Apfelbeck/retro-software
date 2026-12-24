#!/bin/sh
# Builds every Color Computer 3 program from this repository alone, checks its images byte for byte, and all images' SHA-256:
#   calcsim-chess-coco (Python 3): the disk and the two cartridges of CalcSim Chess CoCo 2026.2
#   sh coco3/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-coco/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "Color Computer 3: the images of the current version are reproduced byte for byte"
