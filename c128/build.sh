#!/bin/sh
# Builds every Commodore 128 program from this repository alone and checks every image byte for byte:
#   calcsim-chess-c128 (Python 3, ACME 0.97): CalcSim Chess C128 2026.2, the disk, and 2026.1's from the same sources
#   sh c128/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-c128/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "C128: every disk image is reproduced byte for byte"
