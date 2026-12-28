#!/bin/sh
# Checks CalcSim Chess NeXT as far as a host can without NeXT's Developer tools:
#   1. the pictures and the icon are those of GENERATED.sha256; with DRAW=1 they are also drawn again, compared byte for
#      byte (Python 3 with numpy and Pillow, a few minutes);
#   2. the move notation, the PGN reader and the positions, with the host's C compiler;
#   3. when getwilli.sh has fetched the engine: the program's Makefile names all of the engine's files, and the engine,
#      built for the host, searches the tree that tests/signatures.json records.
#   sh next/calcsim-chess-next/check.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
CC=${CC:-cc}

# 1. the pictures
(cd "$HERE/app" && sha256sum -c --quiet "$HERE/GENERATED.sha256")
echo "pictures: $(wc -l < "$HERE/GENERATED.sha256") files as recorded"
if [ "${DRAW:-0}" = 1 ]; then
  export PYTHONDONTWRITEBYTECODE=1
  python3 "$HERE/tools/render_flat.py" "$TMP/art" > /dev/null
  python3 "$HERE/tools/render_sprites.py" "$TMP/art" > /dev/null
  diff -r "$TMP/art" "$HERE/app/art"
  python3 "$HERE/tools/gen-icon.py" "$TMP/icon.tiff"
  cmp "$TMP/icon.tiff" "$HERE/app/Chess040.tiff"
  echo "pictures: drawn again, equal byte for byte"
fi

# 2. the notation, on the board and the move generator of the engine: the fetched one, or the repository's own
WILLI=$HERE/willi; [ -d "$WILLI" ] || WILLI=$HERE/../../willi
sources=
for f in board movegen eval eval_tuned kpk_data net; do
  [ ! -f "$WILLI/c/$f.c" ] || sources="$sources $WILLI/c/$f.c"
done
# shellcheck disable=SC2086  # the list of files is meant to be split
$CC -std=gnu89 -O2 -Wall -I"$WILLI/c" -I"$WILLI" -o "$TMP/notation_test" "$HERE/app/notation_test.c" "$HERE/app/notation.c" $sources
(cd "$HERE/app" && "$TMP/notation_test" "$WILLI/tests/perftsuite.epd") > "$TMP/notation.txt" || { cat "$TMP/notation.txt" >&2; exit 1; }
echo "notation: $(grep '^san round trip' "$TMP/notation.txt")"

# 3. the engine
[ -d "$HERE/willi" ] || { echo "engine: not fetched (getwilli.sh), not checked"; exit 0; }
words() { tr '\n' '~' < "$1" | sed 's/\\~/ /g' | tr '~' '\n' | sed -n "s/^$2 = *//p" | tr -s ' \t' '  ' | sed 's/ *$//'; }
for list in CORE PROG ROUTINES; do
  [ "$(words "$HERE/app/Makefile" "WILLI_$list")" = "$(words "$HERE/willi/Makefile" "$list")" ] || {
    echo "check.sh: app/Makefile and willi/Makefile differ in $list" >&2; exit 1; }
done
make -s -C "$HERE/willi" B="$TMP/willi" > /dev/null
"$TMP/willi/willi" suite "$HERE/willi/tests/perftsuite.epd" 3 | grep '^suite: 18 checks, 0 failures, combined sum dc6c9155,' > /dev/null
"$TMP/willi/willi" bench 6 | grep '^bench total d6 nodes 73549 signature e9983e4d ' > /dev/null
echo "engine: the program's Makefile names all of its files; the perft suite and bench 6 are as recorded"
