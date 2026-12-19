#!/bin/sh
# build.sh: builds the published parts of CalcSim Chess NES from this folder and checks each byte for byte against
# ../images/SHA256SUMS: the chess cartridge, CalcSim Chess NES 2026.1, and the MMC5 cartridge self-test.
#   sh nes/calcsim-chess-nes/build.sh            (from anywhere)
#
# Steps, the chess cartridge (README, "How it is built"):
#  (1) ACME assembles the engine alone for the NES memory map, src/nes/core-engine.a, to build/core-nes.prg with its
#      symbol list build/core-nes.sym; the game sources both (its !binary and !source name them);
#  (2) tools/chess/cart.py writes ZOB, the engine's Zobrist keys, to build/zob.bin;
#  (3) ACME assembles the game, src/nes/game.a, flat to build/game.bin, the 64 KB PRG-ROM image;
#  (4) tools/chess/cart.py checks that the image starts with the engine's bytes and holds ZOB at $E000, and puts the
#      NES 2.0 header in front of it: build/calcsim-chess-nes-2026.1.nes;
#  (5) the generated pattern tables, src/nes/chr-pat.a and chr-sqt.a, once more from their generator
#      (tools/chess/neschr.py, from the figurines in src/gfx/glyph24b.a) and a comparison with the files in src/;
# the self-test:
#  (6) tools/mmc5-selftest/mkchr.py writes the self-test's CHR-ROM, build/selftest.chr (its own 5x7 font, the
#      block of the large letters and the corner mark);
#  (7) ACME assembles tools/mmc5-selftest/selftest.asm in build/, where the source's !binary finds the CHR-ROM and
#      its !to writes selftest.nes; the image is published as mmc5-selftest-1.nes;
# and
#  (8) both images against ../images/SHA256SUMS.
#
# Reproducibility: the images are plain cartridge files (a 16-byte NES 2.0 header, the PRG-ROM, any CHR-ROM).
# Nothing in the build reads the clock or the path, and ACME writes no dates.
#
# Needs: ACME 0.97 (the 6502 cross-assembler; the build refuses another release, since another release need not
# assemble the same bytes) and Python 3.8 or newer.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
REL=calcsim-chess-nes-2026.1
for tool in python3 acme; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p build

# the engine, LEO, lives in ../../leo/engine, one source for every machine that runs it (../../leo/README.md); the
# sources name its files "engine/...", which ACME finds through the search path -I ../../leo
LEO=$(cd ../../leo && pwd)

# (1) to (4) the chess cartridge; ACME runs in src/, against which the sources name their !source files (the
# engine's through -I ../../leo)
(cd src && acme -I "$LEO" -f cbm -o ../build/core-nes.prg --symbollist ../build/core-nes.sym nes/core-engine.a) || {
  echo "build.sh: core-engine.a failed to assemble" >&2; exit 1; }
python3 -B tools/chess/cart.py zob build/zob.bin
(cd src && acme -f plain -o ../build/game.bin nes/game.a) || {
  echo "build.sh: game.a failed to assemble" >&2; exit 1; }
python3 -B tools/chess/cart.py ines build/core-nes.prg build/zob.bin build/game.bin "build/$REL.nes"

# (5) the generated pattern tables
mkdir -p build/regen
python3 -B tools/chess/neschr.py src/gfx/glyph24b.a build/regen > /dev/null
for f in chr-pat.a chr-sqt.a; do
  cmp -s "build/regen/$f" "src/nes/$f" || {
    echo "build.sh: src/nes/$f differs from what tools/chess/neschr.py generates" >&2; exit 1; }
done

# (6), (7) the self-test
python3 -B tools/mmc5-selftest/mkchr.py build/selftest.chr
(cd build && acme ../tools/mmc5-selftest/selftest.asm) || { echo "build.sh: selftest.asm failed to assemble" >&2; exit 1; }
mv build/selftest.nes build/mmc5-selftest-1.nes

# (8) the published images
for img in "$REL.nes" mmc5-selftest-1.nes; do
  (cd build && grep " $img\$" ../../images/SHA256SUMS | sha256sum -c --quiet -) || {
    echo "build.sh: build/$img differs from ../images/$img" >&2; exit 1; }
done
echo "CalcSim Chess NES: $REL.nes and mmc5-selftest-1.nes reproduced byte for byte"
