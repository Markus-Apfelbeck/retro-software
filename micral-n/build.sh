#!/bin/sh
# Builds every Micral N program from this repository alone and checks every image byte for byte:
#   8008-basic and scelbal (Rust: the pinned assembler tools/asm8008; Python 3 for SCELBAL's transcription checks)
#   sh micral-n/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/8008-basic/build.sh" > /dev/null
sh "$HERE/scelbal/build.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "Micral N: the programs are reproduced byte for byte"
