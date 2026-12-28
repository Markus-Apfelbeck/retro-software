#!/bin/sh
# Puts the engine that CalcSim Chess NeXT 2026.3 was built with into willi/ beside this script: Willi III.3, as this
# repository's tag next-calcsim-chess-2026.3 has it. The engine in the repository's own willi/ has gone on since for the
# Amiga 500; that state has not been built with NeXT's compiler.
#   sh next/calcsim-chess-next/getwilli.sh        (needs git and a clone of the repository)
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tag=next-calcsim-chess-2026.3
commit=7d6a331db762d2176b64e746144e7187e756b234
[ ! -e "$here/willi" ] || { echo "getwilli.sh: willi/ is already there" >&2; exit 1; }
found=$(git -C "$here" rev-parse --verify --quiet "$tag^{commit}") || {
  echo "getwilli.sh: this clone has no tag $tag; fetch it: git fetch origin tag $tag" >&2; exit 1; }
[ "$found" = "$commit" ] || { echo "getwilli.sh: the tag $tag is not the commit it was" >&2; exit 1; }
top=$(git -C "$here" rev-parse --show-toplevel)
# what the program needs of willi/: the C, the 68040's routines, the files of the self-test, the licence and the texts
(cd "$top" && git archive --format=tar "$tag" willi/c willi/uci willi/m68k/68020-040 willi/m68k/layout.h \
  willi/Makefile willi/LICENSE willi/NOTICE willi/PROVENANCE willi/README.md \
  willi/tests/signatures.json willi/tests/perftsuite.epd) | (cd "$here" && tar xf -)
echo "willi/: the engine of $tag"
