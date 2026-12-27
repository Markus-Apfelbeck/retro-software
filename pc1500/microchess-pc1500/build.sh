#!/bin/sh
# build.sh: builds "MicroChess for the PC-1500" from this folder and checks the image byte for byte against
# ../images/SHA256SUMS.
#   sh pc1500/microchess-pc1500/build.sh            (from anywhere)
#
# Steps:
#  (1) the two KIM-1 blocks in ../../pet/microchess-pet/kim1/ against their SHA256SUMS: MicroChess as published for the KIM-1 in 1976, every
#      byte reconstructed from the manual's listing, its hex dump and a re-assembly (NOTICE). They are the reference
#      the port is tested against (tests/); the port itself is src/microchess.lh, the program translated by hand;
#  (2) the source's two index macros expanded (tools/lhpp.py), then assembled with the project's LH5801
#      assembler (../calcsim-chess-pc1500/tools/asm.ts): build/microchess-pc1500-2026.1.bin is the block 40C5-47FC, and a
#      SUPER BLITZ build (the manual's two level bytes) for the fast tests;
#  (3) the block against ../images/SHA256SUMS;
#  (4) the opening moves on the 1976 program and on the port, the data pages compared (tests/cmp.sh).
#
# Reproducibility: nothing in the build reads the clock or the path.
# Needs: Python 3.8 or newer, Node.js 22.6 or newer (it runs the assembler's TypeScript with --experimental-strip-types).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
REL=microchess-pc1500-2026.1
T=../calcsim-chess-pc1500/tools
KIM=../../pet/microchess-pet/kim1
for tool in python3 node; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
(cd "$KIM" && sha256sum -c --quiet SHA256SUMS) || { echo "build.sh: the KIM-1 blocks differ from their SHA256SUMS" >&2; exit 1; }
mkdir -p build
# the full 64 KB view (the tests run it) and its symbols, then the block itself
python3 -B tools/lhpp.py src/microchess.lh "build/$REL.lh"
node --no-warnings --experimental-strip-types "$T/lhasm.mts" "build/$REL.lh" "build/$REL-full.bin" > /dev/null
python3 -B - "build/$REL-full.bin" "build/$REL.bin" <<'PY'
import sys
b = open(sys.argv[1], 'rb').read()
open(sys.argv[2], 'wb').write(b[0x40C5:])  # the block from 40C5: what load-bin puts in
PY
# the SUPER BLITZ build: the manual's two level bytes (02F2 = 00, 018B = FF), for the fast tests
sed -e 's/^LVLCHK  = 08h/LVLCHK  = 00h/' -e 's/^LVLDEP  = 0FBh/LVLDEP  = 0FFh/' "build/$REL.lh" > "build/$REL-sb.lh"
node --no-warnings --experimental-strip-types "$T/lhasm.mts" "build/$REL-sb.lh" "build/$REL-sb-full.bin" > /dev/null
(cd build && grep " $REL.bin\$" ../../images/SHA256SUMS | sha256sum -c --quiet -) ||
  { echo "build.sh: the image differs from ../images/SHA256SUMS" >&2; exit 1; }
(cd tests && sh cmp.sh "0C 14 06 03 04 03 0F 14") ||
  { echo "build.sh: the port and the 1976 program differ" >&2; exit 1; }
echo "MicroChess for the PC-1500: the block 40C5-47FC reproduced byte for byte; the opening as in 1976"
