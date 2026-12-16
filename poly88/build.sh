#!/bin/sh
# Builds every Poly-88 program from this repository alone and checks every image byte for byte:
#   poly-88-sings-christmas-carols and poly-88-speaks (ASM80 1.11.14, tools/asm80, run by Node): .cas, .wav, .dsk
#   calcsim-chess-poly88: CalcSim Chess Poly-88 and MicroChess for the Poly-88 (tools/asm88) and their tapes
#     (tools/p88tape, shared/poly88-tape)
#   fpbench: BASIC listings, checked against their SHA256SUMS
#   sh poly88/build.sh            (from anywhere; Node.js 22.18 or newer, which runs TypeScript as it is; no npm install needed)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
VN=node
node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22||(a===22&&b>=18)?0:1)' || { echo "Node.js 22.18 or newer is needed (it runs the TypeScript build directly)" >&2; exit 1; }
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
(cd "$HERE/poly-88-sings-christmas-carols" && "$VN" build.ts "$TMP/carols" 1.1.1 > /dev/null)
(cd "$HERE/poly-88-speaks" && "$VN" build.ts "$TMP/speaks" 1.2.0 > /dev/null)
for e in cas wav dsk; do
  cmp "$TMP/carols/christmas-player-1.1.1.$e" "$HERE/images/christmas-player-1.1.1.$e"
  cmp "$TMP/speaks/poly-speaks-1.2.0.$e" "$HERE/images/poly-speaks-1.2.0.$e"
done
sh "$HERE/calcsim-chess-poly88/build.sh" > /dev/null
(cd "$HERE/fpbench" && sha256sum -c --quiet SHA256SUMS)
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "Poly-88: the programs and their tapes and disks are reproduced byte for byte"
