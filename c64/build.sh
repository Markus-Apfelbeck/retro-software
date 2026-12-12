#!/bin/sh
# Builds every Commodore 64 program from this repository alone and checks every image byte for byte:
#   messiah (Python 3, ACME 0.97, c1541 from VICE 3.9): the Messiah suite's disk (and its credits screen again
#     when the C64 character ROM is supplied: messiah/roms/)
#   sh c64/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/messiah/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "C64: the disk is reproduced byte for byte"
