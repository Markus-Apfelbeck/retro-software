#!/bin/sh
# Builds every Jupiter Ace program from this repository alone and checks every image byte for byte:
#   calcsim-chess-ace (sjasmplus 1.21.0, Python 3.10 or newer): the chess tape, with the engine from ../xaver
#   sh ace/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-ace/build.sh"
echo "Jupiter Ace: the program and its tape are reproduced byte for byte"
