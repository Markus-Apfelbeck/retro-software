#!/bin/sh
# Builds the Amiga start command from its source and compares it with the published file.
# Needs python3, gcc and binutils for m68k-linux-gnu.
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -r "$out"' EXIT
python3 -I -B hunk.py "$out/DataCache" datacache/datacache.c
cmp "$out/DataCache" datacache/DataCache
echo "amiga: DataCache is the published file"
