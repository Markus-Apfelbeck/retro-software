#!/bin/sh
# Builds and checks everything for the Datapoint 2200 from this repository alone:
#   chess2200 (Python 3): both MicroChess editions and their cassettes, against chess2200/build/SHA256SUMS
#   fp-package-analysis (Rust for tools/asm8008, Python 3): both listings reassembled, the round trip of its README
#   sh datapoint2200/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/calcsim-chess-datapoint2200/build.sh" > /dev/null
sh "$HERE/fp-package-analysis/verify.sh" > /dev/null
echo "Datapoint 2200: the chess tapes and the floating-point package are reproduced byte for byte"
