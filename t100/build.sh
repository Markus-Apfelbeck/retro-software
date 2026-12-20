#!/bin/sh
# Builds the three T100 disks from this repository alone and checks every image byte for byte:
#   the-machine-and-its-story (ASM80 1.11.14, tools/asm80, run by Node): the T100 Tour, D88 and ImageDisk
#   t100-sings-christmas-carols: the carol player, with the Tour's boot sector and the Poly-88 player's scores
#   calcsim-chess-t100: the chess program (sjasmplus 1.21.0, Python 3), with the engine from ../xaver
#   sh t100/build.sh            (from anywhere; Node.js 22.18 or newer, which runs TypeScript as it is; no npm install needed)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22||(a===22&&b>=18)?0:1)' || { echo "Node.js 22.18 or newer is needed (it runs the TypeScript build directly)" >&2; exit 1; }
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
(cd "$HERE/the-machine-and-its-story" && node build.ts > /dev/null)   # writes its dist/ (git-ignored)
(cd "$HERE/t100-sings-christmas-carols" && node build.ts "$TMP/carols" 1.0.0 > /dev/null)
sh "$HERE/calcsim-chess-t100/build.sh" > /dev/null
for f in d88.bin imd; do
    cmp "$HERE/calcsim-chess-t100/build/calcsim-chess-t100-2026.1-r2.$f" "$HERE/images/calcsim-chess-t100-2026.1-r2.$f"
done
cmp "$HERE/the-machine-and-its-story/dist/t100-demo.d88" "$HERE/images/the-machine-and-its-story-1.5.0.d88.bin"
cmp "$HERE/the-machine-and-its-story/dist/t100-demo.imd" "$HERE/images/the-machine-and-its-story-1.5.0.imd"
cmp "$TMP/carols/christmas-player-1.0.0.d88.bin" "$HERE/images/christmas-player-1.0.0.d88.bin"
cmp "$TMP/carols/christmas-player-1.0.0.imd" "$HERE/images/christmas-player-1.0.0.imd"
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "T100: the three disks are reproduced byte for byte"
