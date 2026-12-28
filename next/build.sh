#!/bin/sh
# Checks every NeXT program as far as a host can without NeXT's own Developer tools (README):
#   messiah: the generated sources again, against messiah/GENERATED.sha256 (Python 3)
#   calcsim-chess-next: the pictures' checksums and the move notation (cc)
#   hp41cv: the icon, the core as strict C89 (cc), the prebuilt bundle, its ROM images and the test vectors
#   sh next/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
sh "$HERE/messiah/gen.sh" > /dev/null
sh "$HERE/calcsim-chess-next/check.sh" > /dev/null
sh "$HERE/hp41cv/check.sh" > /dev/null
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "NeXT: the generated sources, the pictures, the bundle and the test vectors are as recorded"
