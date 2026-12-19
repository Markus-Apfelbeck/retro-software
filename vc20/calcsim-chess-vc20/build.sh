#!/bin/sh
# build.sh: builds CalcSim Chess VC 20 2026.1 (engine LEO VII) from this folder and checks every product byte for byte
# against the published hashes.
#   sh vc20/calcsim-chess-vc20/build.sh            (from anywhere)
#
# Steps:
#  (1) ACME assembles the program and its bench form from src/, one run each:
#        chess-vc20.a -> build/chess-vc20.prg   the program, "CALCSIM CHESS" on the disk and the tape
#        bench-vc20.a -> build/bench-vc20.prg   the bench: eight positions at depth 4, nodes and clock ticks
#  (2) the disk build/calcsim-chess-vc20-2026.1.d64 (c1541: a formatted disk "calcsim chess,cv" and the program as
#      "calcsim chess"), the tape build/calcsim-chess-vc20-2026.1.tap (../../tools/cbmtap/cbmtap.py: the program as
#      the VC 20's KERNAL SAVEs it, TAP version 1) and the PRG build/calcsim-chess-vc20-2026.1.prg;
#  (3) the piece characters, src/vc20/glyphs.a, once more from their generator (tools/vcglyph.py) and a comparison
#      with the file in src/;
#  (4) the three images against ../images/SHA256SUMS and the bench against tests/expected/builds.sha256.
#
# Reproducibility: nothing in the build reads the clock or the path. ACME writes no dates, c1541 writes none into a
# D64 (a CBM directory has no time stamps), and the tape writer takes only the program's bytes and its name.
#
# Needs: ACME 0.97 (the 6502 cross-assembler; the build refuses another release, since another release need not
# assemble the same bytes), c1541 from VICE (3.7 or newer), Python 3.8 or newer.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
REL=calcsim-chess-vc20-2026.1
for tool in python3 acme c1541; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p build
B="$HERE/build"

# the engine, LEO, lives in ../../leo/engine, one source for every machine that runs it (../../leo/README.md); the
# sources name its files "engine/...", which ACME finds through the search path -I ../../leo
LEO=$(cd ../../leo && pwd)

# (1) ACME resolves !source relative to src/, then to ../../leo; any error stops the build
for t in chess-vc20 bench-vc20; do
  (cd src && acme -I "$LEO" -f cbm -o "$B/$t.prg" --symbollist "$B/$t.sym" -r "$B/$t.lst" "$t.a") ||
    { echo "build.sh: $t.a failed to assemble" >&2; exit 1; }
done

# (2) the disk, the tape and the PRG; c1541 refuses to write over an image, so the old one goes first
cp build/chess-vc20.prg "build/$REL.prg"
rm -f "build/$REL.d64"
c1541 -format "calcsim chess,cv" d64 "build/$REL.d64" > /dev/null 2>&1
c1541 "build/$REL.d64" -write "build/$REL.prg" "calcsim chess" > /dev/null 2>&1
python3 -B ../../tools/cbmtap/cbmtap.py vc20 "calcsim chess" "build/$REL.prg" "build/$REL.tap"

# (3) the generated piece characters
python3 -B tools/vcglyph.py > build/glyphs.a
cmp -s build/glyphs.a src/vc20/glyphs.a ||
  { echo "build.sh: src/vc20/glyphs.a differs from its generator's output (tools/vcglyph.py)" >&2; exit 1; }

# (4) the published images and the bench
for f in "$REL.prg" "$REL.d64" "$REL.tap"; do
  want=$(grep " $f\$" ../images/SHA256SUMS | cut -d' ' -f1)
  have=$(sha256sum "build/$f" | cut -d' ' -f1)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "build.sh: build/$f differs from ../images/SHA256SUMS" >&2; exit 1; }
done
(cd build && sha256sum -c --quiet ../tests/expected/builds.sha256) ||
  { echo "build.sh: a product differs from tests/expected/builds.sha256" >&2; exit 1; }
echo "CalcSim Chess VC 20 2026.1: the PRG, the disk, the tape and the bench are reproduced byte for byte"
