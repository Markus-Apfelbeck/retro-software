#!/bin/sh
# build.sh: builds "MicroChess for the PET 2026.1" from this folder and checks every product byte for byte against
# ../images/SHA256SUMS.
#   sh pet/microchess-pet/build.sh                  (from anywhere)
#
# Steps:
#  (1) the two KIM-1 blocks in kim1/ against kim1/SHA256SUMS (MicroChess as published for the KIM-1 in 1976, every
#      byte reconstructed from the manual's listing, its hex dump and a re-assembly; NOTICE);
#  (2) the program: one ACME run of src/microchess-pet.a, which carries both blocks unchanged (!binary);
#  (3) the disk build/microchess-pet-2026.1.d64 (c1541: a formatted disk "microchess,mc" and the program as
#      "microchess"), the tape build/microchess-pet-2026.1.tap (../../tools/cbmtap/cbmtap.py: the program as the
#      PET's KERNAL SAVEs it, TAP version 1) and the PRG build/microchess-pet-2026.1.prg;
#  (4) the three images against ../images/SHA256SUMS.
#
# Reproducibility: nothing in the build reads the clock or the path. ACME writes no dates, c1541 writes none into a
# D64, and the tape writer takes only the program's bytes and its name.
#
# Needs: ACME 0.97 (the build refuses another release), c1541 from VICE (3.7 or newer), Python 3.8 or newer.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
REL=microchess-pet-2026.1
for tool in python3 acme c1541; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }

# (1) the 1976 program
(cd kim1 && sha256sum -c --quiet SHA256SUMS) ||
  { echo "build.sh: the KIM-1 blocks differ from kim1/SHA256SUMS" >&2; exit 1; }
mkdir -p build

# (2) the program; ACME resolves !source and !binary relative to src/
(cd src && acme -f cbm -o "../build/$REL.prg" --symbollist "../build/$REL.sym" -r "../build/$REL.lst" microchess-pet.a) ||
  { echo "build.sh: src/microchess-pet.a failed to assemble" >&2; exit 1; }

# (3) the disk and the tape; c1541 refuses to write over an image, so the old one goes first
rm -f "build/$REL.d64"
c1541 -format "microchess,mc" d64 "build/$REL.d64" > /dev/null 2>&1
c1541 "build/$REL.d64" -write "build/$REL.prg" "microchess" > /dev/null 2>&1
python3 -B ../../tools/cbmtap/cbmtap.py pet "microchess" "build/$REL.prg" "build/$REL.tap"

# (4) the published images
for f in "$REL.prg" "$REL.d64" "$REL.tap"; do
  want=$(grep " $f\$" ../images/SHA256SUMS | cut -d' ' -f1)
  have=$(sha256sum "build/$f" | cut -d' ' -f1)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "build.sh: build/$f differs from ../images/SHA256SUMS" >&2; exit 1; }
done
echo "MicroChess for the PET 2026.1: the PRG, the disk and the tape are reproduced byte for byte"
