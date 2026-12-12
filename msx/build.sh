#!/bin/sh
# Builds every MSX program from this repository alone and checks every image byte for byte:
#   messiah (Python 3, the pinned ASM80 through npm ci): the MSX2+ cartridge
#   csterm (Rust): the turbo R terminal's two cartridges without the PETSCII mode (the full ones too when the C64
#     character ROM is supplied: csterm/roms/)
#   calcsim-chess-msx (sjasmplus 1.21.0, Python 3 with Pillow): the chess disk
# Not here: turbor-english-translation, which needs the user's own turbo R firmware (its roms/) and has no patch yet.
#   sh msx/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/messiah/build.sh" > /dev/null
sh "$HERE/csterm/build.sh" > /dev/null
sh "$HERE/calcsim-chess-msx/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "MSX: the programs and their cartridges and disk are reproduced byte for byte"
