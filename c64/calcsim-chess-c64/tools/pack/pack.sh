#!/bin/sh
# pack.sh IN.prg OUT.prg [FROM TO]: writes a program file that unpacks itself (c64pack.c packs, unpack.a unpacks).
# IN: a file with a BASIC line and its entry at $080D; FROM TO (hex): it lies in two pieces (c64pack.c). Needs a C compiler and ACME.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
I=$(realpath "$1"); O=$(realpath "$2"); shift 2
T=$(mktemp -d)
trap 'rm -f "$T"/c64pack "$T"/STREAM.bin "$T"/PARAMS.a "$T"/unpack.a; rmdir "$T"' EXIT
${CC:-cc} -O2 -Wall -o "$T/c64pack" "$H/c64pack.c"
cp "$H/unpack.a" "$T/"
cd "$T"
./c64pack "$I" STREAM.bin PARAMS.a "$@"
acme -f cbm -o "$O" unpack.a
echo "$(basename "$O"): $(wc -c < "$O") bytes, unpacked $(wc -c < "$I")"
cd "$H"
