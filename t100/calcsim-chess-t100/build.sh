#!/bin/sh
# t100/calcsim-chess-t100/build.sh - builds CalcSim Chess T100: the engine (../../xaver), the texts and pieces, the boot
# sector, the stage, the program, and the disk images in build/.
# Needs: sjasmplus 1.21.0 and Python 3.     sh build.sh [fast]     (fast: the engine as it was built last)
set -eu
cd "$(dirname "$0")"
V=$(cat VERSION)
E=../../xaver/engine/build
mkdir -p build src/gen
rm -f build/calcsim-chess-t100-*        # no image of an earlier build beside the symbols of a later one
[ "${1:-}" = fast ] && [ -f "$E/t100.bin" ] || sh ../../xaver/build.sh
cp "$E/t100.bin" build/engine.bin
python3 tools/pieces.py src/gen/pieces.inc > /dev/null
python3 tools/strings.py src/gen
printf 'VERSION EQU "%s"\n' "$V" | sed 's/^VERSION EQU/        DEFINE  VERSION/' > src/gen/version.inc
awk '/^(API_TAB|QSTG|TSTART): EQU/ { sub(/:/, "", $1); printf "%-9s EQU %s\n", $1, $3 }' "$E/t100.sym" > src/gen/engine.inc
# sjasmplus writes its output even when a later pass reports errors: nothing is kept unless the log ends in "Errors: 0"
asm() {
    rm -f "build/$2"
    log=$(cd src && sjasmplus --nologo --sym="../build/$1.sym" --lst="../build/$1.lst" "$1.asm" 2>&1) || true
    echo "$log" | grep -v '^Pass\|^Errors' || true
    echo "$log" | grep -q '^Errors: 0, warnings: 0' || { rm -f "build/$2"; echo "BUILD FAILED: $1.asm" >&2; exit 1; }
}
asm boot boot.bin
asm stage stage.bin
asm main program.bin
# revision 2 (20 Dec 2026), revision 3 (the engine's empty slots, calcsim #4710); the program still names itself 2026.1
python3 tools/mkdisk.py build src/gen "$V" "build/calcsim-chess-t100-$V-r3"
