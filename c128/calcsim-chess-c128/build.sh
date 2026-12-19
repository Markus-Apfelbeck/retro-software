#!/bin/sh
# build.sh: builds CalcSim Chess C128 2026.1 (engine LEO VII.1) from this folder and checks every product byte for
# byte against the published hashes.
#   sh c128/calcsim-chess-c128/build.sh            (from anywhere)
#
# Steps:
#  (1) the engine file: src/chess128-core.a -> build/chess128-co.prg ("CHESS128.CO"), LEO's C128 core from
#      ../../leo/engine with the transposition table in RAM bank 1, and its symbol list build/chess128-co.sym;
#  (2) the piece set: tools/mkglyphs.py writes build/glyphs128.a from art/pieces-7x3.bin;
#  (3) the shell: src/shell/shell.a -> build/chess128-sh.prg ("CHESS128.SH", $E000), assembled against the engine's
#      symbol list (copied to build/core.sym, which the shell sources);
#  (4) the loader in its two forms from src/shell/boot.a: the boot sector build/boot128.bin and the program
#      build/chess128-ldr.prg ("CHESS128", for LOAD and RUN);
#  (5) the disk build/calcsim-chess-c128-2026.1.d64 (tools/mkd64.py: the boot sector at track 1 sector 0, then the
#      loader, the shell and the engine);
#  (6) the piece set once more from its generator (tools/pieces.py, needs Pillow; skipped without it) and a
#      comparison with art/pieces-7x3.bin;
#  (7) the disk against ../images/SHA256SUMS and every other product against tests/expected/builds.sha256.
#
# Reproducibility: nothing in the build reads the clock or the path; ACME writes no dates and tools/mkd64.py writes
# a 1541-format image with no time stamps (a CBM directory has none).
#
# Needs: ACME 0.97 (the 6502 cross-assembler; the build refuses another release), Python 3.8 or newer; Pillow only
# for the regeneration check of the pieces.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
REL=calcsim-chess-c128-2026.1
for tool in python3 acme; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p build
# the engine, LEO, lives in ../../leo/engine, one source for every machine that runs it (../../leo/README.md); the
# sources name its files "engine/...", which ACME finds through the search path -I ../../leo
LEO=$(cd ../../leo && pwd)

# (1) the engine file
(cd src && acme -I "$LEO" -f cbm -o ../build/chess128-co.prg --symbollist ../build/chess128-co.sym chess128-core.a) ||
  { echo "build.sh: chess128-core.a failed to assemble" >&2; exit 1; }
# (2) the piece set
python3 -I tools/mkglyphs.py art/pieces-7x3.bin build/glyphs128.a > /dev/null
# (3) the shell, against the engine's symbols; ACME runs in this folder, against which the shell names build/
cp build/chess128-co.sym build/core.sym
acme -f cbm -o build/chess128-sh.prg --symbollist build/chess128-sh.sym src/shell/shell.a ||
  { echo "build.sh: shell.a failed to assemble" >&2; exit 1; }
# (4) the loader
acme -DBOOT=1 -DBOOKS=0 -f plain -o build/boot128.bin src/shell/boot.a
acme -DBOOT=0 -DBOOKS=0 -f cbm -o build/chess128-ldr.prg src/shell/boot.a
# (5) the disk
python3 -I tools/mkd64.py "build/$REL.d64" "CALCSIM CHESS" CC build/boot128.bin CHESS128=build/chess128-ldr.prg \
  CHESS128.SH=build/chess128-sh.prg CHESS128.CO=build/chess128-co.prg > /dev/null
# (6) the generated piece set
if python3 -c 'import PIL' 2> /dev/null; then
  python3 -I tools/pieces.py 7 3 build/pieces-7x3.bin build/pieces-7x3.png > /dev/null
  cmp -s build/pieces-7x3.bin art/pieces-7x3.bin ||
    { echo "build.sh: art/pieces-7x3.bin differs from its generator's output (tools/pieces.py)" >&2; exit 1; }
  echo "generated sources: the piece set is made again, the same as in art/"
else
  echo "generated sources: no Pillow, the piece set is not made again"
fi
# (7) the published disk and the products
want=$(grep " $REL.d64\$" ../images/SHA256SUMS | cut -d' ' -f1)
have=$(sha256sum "build/$REL.d64" | cut -d' ' -f1)
[ -n "$want" ] && [ "$want" = "$have" ] || { echo "build.sh: build/$REL.d64 differs from ../images/SHA256SUMS" >&2; exit 1; }
(cd build && sha256sum -c --quiet ../tests/expected/builds.sha256) ||
  { echo "build.sh: a product differs from tests/expected/builds.sha256" >&2; exit 1; }
echo "CalcSim Chess C128 2026.1: the disk, the engine, the shell and the loader are reproduced byte for byte"
