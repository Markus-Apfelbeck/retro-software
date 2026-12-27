#!/bin/sh
# Builds every Commodore PET program from this repository alone and checks every image byte for byte:
#   calcsim-chess-pet (Python 3, ACME 0.97, c1541 from VICE 3.7 or newer): CalcSim Chess PET 2026.1, the disk,
#   the tape and the PRG
#   microchess-pet (the same tools): MicroChess for the PET 2026.1, the disk, the tape and the PRG
#   sh pet/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-pet/build.sh" > /dev/null
sh "$HERE/microchess-pet/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "PET: every disk, tape and program image is reproduced byte for byte"
