#!/bin/sh
# Builds every Commodore VC 20 program from this repository alone and checks every image byte for byte:
#   calcsim-chess-vc20 (Python 3, ACME 0.97, c1541 from VICE 3.7 or newer): CalcSim Chess VC 20 2026.1, the disk,
#   the tape and the PRG
#   sh vc20/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-vc20/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "VC 20: every disk, tape and program image is reproduced byte for byte"
