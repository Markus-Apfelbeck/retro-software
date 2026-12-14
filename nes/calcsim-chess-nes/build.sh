#!/bin/sh
# build.sh: builds the published parts of CalcSim Chess NES from this folder and checks each byte for byte against
# ../images/SHA256SUMS. So far that is one program, the cartridge self-test:
#   sh nes/calcsim-chess-nes/build.sh            (from anywhere)
#
# Steps:
#  (1) tools/mmc5-selftest/mkchr.py writes the self-test's CHR-ROM, build/selftest.chr (its own 5x7 font, the
#      block of the large letters and the corner mark);
#  (2) ACME assembles tools/mmc5-selftest/selftest.asm in build/, where the source's !binary finds the CHR-ROM and
#      its !to writes selftest.nes; the image is published as mmc5-selftest-1.nes;
#  (3) the image against ../images/SHA256SUMS.
#
# Reproducibility: the image is a plain cartridge file (a 16-byte NES 2.0 header, the PRG-ROM, the CHR-ROM). Nothing
# in the build reads the clock or the path, and ACME writes no dates.
#
# Needs: ACME 0.97 (the 6502 cross-assembler; the build refuses another release, since another release need not
# assemble the same bytes) and Python 3.8 or newer.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
for tool in python3 acme; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p build

# (1), (2) the self-test
python3 -B tools/mmc5-selftest/mkchr.py build/selftest.chr
(cd build && acme ../tools/mmc5-selftest/selftest.asm) || { echo "build.sh: selftest.asm failed to assemble" >&2; exit 1; }
mv build/selftest.nes build/mmc5-selftest-1.nes

# (3) the published image
(cd build && grep ' mmc5-selftest-1\.nes$' ../../images/SHA256SUMS | sha256sum -c --quiet -) || {
  echo "build.sh: build/mmc5-selftest-1.nes differs from ../images/mmc5-selftest-1.nes" >&2; exit 1; }
echo "CalcSim Chess NES: mmc5-selftest-1.nes reproduced byte for byte"
