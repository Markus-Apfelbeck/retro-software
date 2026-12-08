#!/bin/sh
# Builds the Messiah suite for the MSX2+ from this repository alone and checks that the cartridge is the published
# one, byte for byte.
#   sh msx/messiah/build.sh            (from the repository root or from this folder)
# Needs: Python 3.8 or newer (standard library), Node.js 18 or newer with npm (for the pinned assembler,
# ASM80 1.11.14, which `npm ci` installs into this folder from package-lock.json).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
for tool in python3 node npm; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
[ -f "$HERE/node_modules/asm80/asm80.js" ] || (cd "$HERE" && npm ci --ignore-scripts --no-audit --no-fund)
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
(cd "$HERE" && PYTHONHASHSEED=0 python3 tools/build.py "$TMP/out" > "$TMP/build.log" 2>&1) || { cat "$TMP/build.log" >&2; exit 1; }
cmp "$TMP/out/messiah-msx2p.rom" "$ROOT/msx/images/messiah-msx2p.rom"
(cd "$ROOT/msx/images" && sha256sum -c SHA256SUMS)
echo "Messiah (MSX2+): the build reproduces the published cartridge byte for byte"
