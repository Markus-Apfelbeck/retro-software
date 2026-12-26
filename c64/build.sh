#!/bin/sh
# Builds every Commodore 64 program from this repository alone and checks every image byte for byte:
#   messiah (Python 3, ACME 0.97, c1541 from VICE 3.9): the Messiah suite's disk (and its credits screen again
#     when the C64 character ROM is supplied: messiah/roms/)
#   calcsim-chess-c64 (Python 3, ACME 0.97, c1541 from VICE 3.7 or newer; Pillow optional): CalcSim Chess C64
#     2026.8: the match form with LEO VIII, packed, as a file, a play disk and a tape
#     2026.9: the match form with LEO VIII.1, packed, as a file, a play disk and a tape
#     2026.7: 2026.5's play disk and PRG, and the program's bot and match forms with LEO VII.5
#   sh c64/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/messiah/build.sh" > /dev/null
sh "$HERE/calcsim-chess-c64/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "C64: every disk and program image is reproduced byte for byte"
