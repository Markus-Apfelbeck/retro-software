#!/bin/sh
# Checks HP41CV.app on any host, without NeXT's tools:
#   1. tools/gen-icon.py draws HP41CV.tiff again, compared with GENERATED.sha256;
#   2. the core and hp41test build with the host's cc as strict C89 (what OPENSTEP's cc 2.7.2 reads);
#   3. the prebuilt bundle (../images/HP41CV-1.0.2.tar) matches ../images/SHA256SUMS, and every file in it
#      matches GENERATED.sha256;
#   4. the test vectors pass on the bundle's ROM images (or, with HP41_ROMS=<folder>, on the user's own;
#      ROMs/README.md), and their transcript equals tests/vectors41.expected.txt line for line.
#   sh next/hp41cv/check.sh            (from the repository root or this folder)
#   UPDATE=1 sh next/hp41cv/check.sh   rewrites the icon's line in GENERATED.sha256
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
IMAGES=$(cd "$HERE/../images" && pwd)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
CC=${CC:-cc}

# 1. the icon
python3 -I "$HERE/tools/gen-icon.py" "$TMP/HP41CV.tiff" > /dev/null
(cd "$TMP" && sha256sum HP41CV.tiff) > "$TMP/sums"
if [ "${UPDATE:-0}" = 1 ]; then
  { cat "$TMP/sums"; grep -v '  HP41CV.tiff$' "$HERE/GENERATED.sha256"; } > "$TMP/new"
  cp "$TMP/new" "$HERE/GENERATED.sha256"; echo "GENERATED.sha256 written"; exit 0
fi
grep '  HP41CV.tiff$' "$HERE/GENERATED.sha256" | cmp "$TMP/sums" - || {
  echo "check.sh: the icon differs from GENERATED.sha256" >&2; exit 1; }
cmp "$TMP/HP41CV.tiff" "$HERE/HP41CV.tiff" || { echo "check.sh: HP41CV.tiff is not the generator's" >&2; exit 1; }
echo "icon: HP41CV.tiff is the generator's, byte for byte"

# 2. the core, strict C89
C="$HERE/core"
$CC -std=c89 -pedantic -Wall -Wextra -Werror -O2 -o "$TMP/hp41test" "$C/nut.c" "$C/hp41.c" "$C/selftest41.c" "$C/hp41test.c"
echo "core: builds as strict C89"

# 3. the prebuilt bundle, and every file in it
(cd "$IMAGES" && grep ' HP41CV-' SHA256SUMS | sha256sum -c -)
BUNDLE=$(cd "$IMAGES" && grep ' HP41CV-' SHA256SUMS | sed 's/.*  //')
mkdir "$TMP/bundle"
tar xf "$IMAGES/$BUNDLE" -C "$TMP/bundle"
(cd "$TMP/bundle" && find HP41CV.app -type f | sort) > "$TMP/members"
grep ' HP41CV.app/' "$HERE/GENERATED.sha256" | sed 's/.*  //' | sort | cmp "$TMP/members" - || {
  echo "check.sh: the bundle's files differ from those in GENERATED.sha256" >&2; exit 1; }
(cd "$TMP/bundle" && grep ' HP41CV.app/' "$HERE/GENERATED.sha256" | sha256sum -c --quiet -) || {
  echo "check.sh: a file in the bundle differs from GENERATED.sha256" >&2; exit 1; }
echo "bundle: $BUNDLE, every file as in GENERATED.sha256"

# 4. the test vectors (the bundle's ROM images, or the user's own in HP41_ROMS), on ROM images checked first against
#    ROMs/manifest.json: the bundle's must be exactly the manifest's; a user's other copy is used with a warning
ROMS=${HP41_ROMS:-$TMP/bundle/HP41CV.app/Resources/ROMs}
romcheck() { python3 -I -B "$HERE/../../tools/rom-check/rom_check.py" "$@"; }
if [ -z "${HP41_ROMS:-}" ]; then
  romcheck check "$HERE/ROMs" --in "$ROMS" --exact
elif [ -f "$ROMS/NUT-CV.MOD" ] || [ ! -f "$ROMS/page0.rom" ]; then
  romcheck check "$HERE/ROMs" --in "$ROMS"
else
  echo "roms: $ROMS holds single ROM pages, which the manifest does not list; not checked"
fi
"$TMP/hp41test" "$HERE/tests/vectors41.txt" "$ROMS" > "$TMP/transcript.txt" || {
  cat "$TMP/transcript.txt" >&2; echo "check.sh: the test vectors failed" >&2; exit 1; }
cmp "$TMP/transcript.txt" "$HERE/tests/vectors41.expected.txt" || {
  diff "$HERE/tests/vectors41.expected.txt" "$TMP/transcript.txt" >&2; echo "check.sh: the transcript differs" >&2; exit 1; }
echo "vectors: $(tail -1 "$TMP/transcript.txt"), the transcript as recorded"
echo "HP41CV.app: checked"
