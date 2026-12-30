#!/bin/sh
# Builds every program in this repository from its sources and checks every published image byte for byte, one
# machine after another (each machine's build.sh says what it builds and what it needs). Then the repository's
# own rules: the ROM folders' placeholders match their manifests, and no ROM image is tracked by git.
#   sh build.sh                      every machine
#   sh build.sh msx poly88           only these
# Tools, by machine (README, "Building"): Node.js 22.18 or newer and Python 3 everywhere; Rust (cargo) for
# ibm5100, micral-n, datapoint2200 and msx; sjasmplus 1.21.0 and Pillow for msx and mz2500; sjasmplus 1.21.0 for xaver (the
# Z80 chess engine), zx, ace, cpc and t100; ACME 0.97 for leo (the 6502 chess engine), c128 and nes; ACME 0.97 and VICE's c1541 for
# c64, vc20 and pet; Node.js and Python only for pc1500; Python only for coco3; a C compiler for next, franz (the reference of the CoCo 3's engine) and willi (willi/: the 68k chess engine, checked like a
# machine: sh build.sh willi); a C compiler with its 32-bit C library for karl (karl/: the x86 chess engine) and simon
# (simon/: the chess engine for embedded devices); gcc and binutils for m68k and a C compiler with libquadmath for amiga; gcc and binutils for m68k for falcon;
# mingw-w64 for i686 for reactos.
set -eu
ROOT=$(cd "$(dirname "$0")" && pwd)
MACHINES=${*:-willi karl simon xaver leo franz altair poly88 t100 ibm5100 micral-n datapoint2200 msx zx ace cpc c64 c128 vc20 pet nes pc1500 mz2500 coco3 amiga falcon next reactos}
for m in $MACHINES; do
  [ -f "$ROOT/$m/build.sh" ] || { echo "build.sh: no machine folder $m with a build.sh" >&2; exit 2; }
  sh "$ROOT/$m/build.sh"
done
python3 -I -B "$ROOT/tools/rom-check/rom_check.py" lint "$ROOT"
