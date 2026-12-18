#!/bin/sh
# Builds every MSX program from this repository alone and checks every image byte for byte:
#   messiah (Python 3, the pinned ASM80 through npm ci): the MSX2+ cartridge
#   csterm (Rust): the turbo R terminal's two cartridges without the PETSCII mode (the full ones too when the C64
#     character ROM is supplied: csterm/roms/)
#   calcsim-chess-msx (sjasmplus 1.21.0, Python 3 with Pillow): the chess disk, cartridge and CHESS.BIN, and its
#     tests (the status lines measured against their box; the openMSX black box in its tests/openmsx is not run
#     here, as it needs the machine's ROMs)
#   turbor-english-translation: only its patch tool's tests, on stand-in images (the build itself needs the user's own
#     turbo R firmware and HX-10 ROM, its roms/)
#   sh msx/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/messiah/build.sh" > /dev/null
sh "$HERE/csterm/build.sh" > /dev/null
sh "$HERE/calcsim-chess-msx/build.sh" > /dev/null
python3 -B -m unittest discover -q -s "$HERE/calcsim-chess-msx/tests"
python3 -B -m unittest discover -q -s "$HERE/turbor-english-translation"
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "MSX: the programs and their cartridges and disk are reproduced byte for byte"
