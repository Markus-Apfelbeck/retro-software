#!/bin/sh
# Checks HP41CV.app on any host, without NeXT's tools:
#   1. tools/gen-icon.py draws HP41CV.tiff again, compared with GENERATED.sha256;
#   2. the core and hp41test build with the host's cc as strict C89 (what OPENSTEP's cc 2.7.2 reads);
#   3. the prebuilt bundle (../images/HP41CV-1.0.1.tar) matches ../images/SHA256SUMS;
#   4. with HP41_ROMS=<folder with the user's own ROM images> (ROMs/README.md): the test vectors pass, and
#      their transcript equals tests/vectors41.expected.txt line for line.
#   sh next/hp41cv/check.sh            (from the repository root or this folder)
#   UPDATE=1 sh next/hp41cv/check.sh   rewrites GENERATED.sha256
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
IMAGES=$(cd "$HERE/../images" && pwd)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
CC=${CC:-cc}

# 1. the icon
python3 -I "$HERE/tools/gen-icon.py" "$TMP/HP41CV.tiff" > /dev/null
(cd "$TMP" && sha256sum HP41CV.tiff) > "$TMP/sums"
if [ "${UPDATE:-0}" = 1 ]; then cp "$TMP/sums" "$HERE/GENERATED.sha256"; echo "GENERATED.sha256 written"; exit 0; fi
cmp "$TMP/sums" "$HERE/GENERATED.sha256" || { echo "check.sh: the icon differs from GENERATED.sha256" >&2; exit 1; }
cmp "$TMP/HP41CV.tiff" "$HERE/HP41CV.tiff" || { echo "check.sh: HP41CV.tiff is not the generator's" >&2; exit 1; }
echo "icon: HP41CV.tiff is the generator's, byte for byte"

# 2. the core, strict C89
C="$HERE/core"
$CC -std=c89 -pedantic -Wall -Wextra -Werror -O2 -o "$TMP/hp41test" "$C/nut.c" "$C/hp41.c" "$C/selftest41.c" "$C/hp41test.c"
echo "core: builds as strict C89"

# 3. the prebuilt bundle
(cd "$IMAGES" && grep ' HP41CV-' SHA256SUMS | sha256sum -c -)

# 4. the test vectors (the user's ROM images)
if [ -n "${HP41_ROMS:-}" ]; then
  "$TMP/hp41test" "$HERE/tests/vectors41.txt" "$HP41_ROMS" > "$TMP/transcript.txt" || {
    cat "$TMP/transcript.txt" >&2; echo "check.sh: the test vectors failed" >&2; exit 1; }
  cmp "$TMP/transcript.txt" "$HERE/tests/vectors41.expected.txt" || {
    diff "$HERE/tests/vectors41.expected.txt" "$TMP/transcript.txt" >&2; echo "check.sh: the transcript differs" >&2; exit 1; }
  echo "vectors: $(tail -1 "$TMP/transcript.txt"), the transcript as recorded"
else
  echo "vectors: skipped (set HP41_ROMS to a folder with the ROM images, ROMs/README.md)"
fi
echo "HP41CV.app: checked"
