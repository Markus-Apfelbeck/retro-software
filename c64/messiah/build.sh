#!/bin/sh
# Builds "Messiah: a Christmas suite" from this repository alone and checks that the disk is the published one,
# byte for byte.
#   sh c64/messiah/build.sh            (from the repository root or from this folder)
# Needs: Python 3.8 or newer (standard library), ACME 0.97 (the 6502 cross-assembler), c1541 from VICE 3.9.
# Optional: the C64 character ROM 901225-01 in roms/ (or its path in C64_CHARGEN) also makes the credits screen
# again and checks it against demo/data/credits.asm (README, "Build it"); tools/rom-check verifies the ROM first.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
for tool in python3 acme c1541; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
# the build writes into its folders' build/: work on a copy, the tree stays clean
mkdir -p "$TMP/c64" "$TMP/shared"
cp -R "$HERE" "$TMP/c64/messiah"
cp -R "$ROOT/shared/messiah-score" "$TMP/shared/messiah-score"
(cd "$TMP/c64/messiah/demo" && PYTHONHASHSEED=0 python3 tools/build_demo.py > "$TMP/build.log" 2>&1) || { cat "$TMP/build.log" >&2; exit 1; }
cmp "$TMP/c64/messiah/demo/build/messiah.d64" "$ROOT/c64/images/messiah-suite-2026-11-25c.d64"
(cd "$ROOT/c64/images" && sha256sum -c SHA256SUMS)
# the credits screen, if the user supplied the character ROM: rom-check prints its path (status 0), says it is
# absent (3) or wrong (1)
rc=0
CHARGEN=$(python3 -I -B "$ROOT/tools/rom-check/rom_check.py" path "$HERE/roms" c64-character-rom) || rc=$?
case $rc in
  0) (cd "$TMP/c64/messiah/demo" && C64_CHARGEN="$CHARGEN" PYTHONHASHSEED=0 python3 tools/credits.py "$TMP/credits.asm" > /dev/null)
     cmp "$TMP/credits.asm" "$HERE/demo/data/credits.asm"
     echo "the credits screen: made again from the character ROM, the same as demo/data/credits.asm" ;;
  3) ;;
  *) exit 1 ;;
esac
echo "Messiah (C64): the build reproduces the published disk byte for byte"
