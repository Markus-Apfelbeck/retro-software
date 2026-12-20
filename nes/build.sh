#!/bin/sh
# Builds every NES program from this repository alone and checks every image byte for byte:
#   calcsim-chess-nes (Python 3, ACME 0.97): the chess cartridge images/calcsim-chess-nes-2026.1.nes and its MMC5
#   cartridge self-test images/mmc5-selftest-1.nes
#   sh nes/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-nes/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "NES: every cartridge image is reproduced byte for byte"
