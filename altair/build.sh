#!/bin/sh
# Builds every Altair program from this repository alone and checks every image byte for byte:
#   altair-programs (ASM80 1.11.14, tools/asm80, run by Node): five Teletype programs and the tape bootstrap
#   altair-speaks: Poly-88 Speaks' engine with the Altair's side, on paper tape
#   sh altair/build.sh            (from anywhere; Node.js 22.18 or newer, which runs TypeScript as it is; no npm install needed)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
VN=node
node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22||(a===22&&b>=18)?0:1)' || { echo "Node.js 22.18 or newer is needed (it runs the TypeScript build directly)" >&2; exit 1; }
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
(cd "$HERE/altair-programs" && "$VN" build.ts "$TMP/programs" > /dev/null)
(cd "$HERE/altair-speaks" && "$VN" build.ts "$TMP/speaks" 1.0.1 > /dev/null)
for p in altair-play christmas-card teletype-compositions altair-at-ten-cps tape-banner; do
  cmp "$TMP/programs/$p.tap" "$HERE/images/$p.tap"
done
cmp "$TMP/programs/boot.bin" "$HERE/images/teletype-tape-bootstrap.bin"
cmp "$TMP/speaks/altair-speaks-1.0.1.tap" "$HERE/images/altair-speaks.tap"
(cd "$HERE/images" && sha256sum -c --quiet SHA256SUMS)
echo "Altair: the programs and their tapes are reproduced byte for byte"
