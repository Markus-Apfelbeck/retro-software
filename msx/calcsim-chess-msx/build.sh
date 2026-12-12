#!/bin/sh
# build.sh - builds CalcSim Chess MSX 2026.1 from this folder and checks the disk image.
#
# Steps: (1) the engine, engine/src/core.asm -> engine/build/core.bin (CHESSENG.BIN on the disk);
# (2) the K+P v K bitbase by retrograde analysis, engine/tools/kpkgen.py -> engine/build/kpk-a.bin, kpk-d.bin;
# (3) the program's generated includes (font, pieces, layout, palette, language tables, the engine's symbols)
# and the program, program/src/main.asm -> program/build/CHESSMSX.BIN, CHESSSTR.BIN, CHESSSTK.BIN;
# (4) the 720 KB disk image, build/calcsim-chess-msx-2026.1.dsk, its file times fixed by SOURCE_DATE_EPOCH;
# (5) the image's sha256 against ../images/SHA256SUMS when that file names it.
#
# sjasmplus writes its SAVEBIN output even when a later pass reports errors, so every output is deleted unless
# the log ends in "Errors: 0" (a partial binary must never reach a disk).
# Needs: sjasmplus 1.21.0 and Python 3 with Pillow.
set -u
here=$(cd "$(dirname "$0")" && pwd)
cd "$here" || exit 2
: "${SOURCE_DATE_EPOCH:=1797033600}"            # 12 December 2026, 00:00 UTC: the release date of 2026.1
export SOURCE_DATE_EPOCH
mkdir -p engine/build program/build program/src/gen build

asm() { # asm <dir> <source> <outputs...>: assemble in <dir>, keep the outputs only on a clean log
    d=$1; s=$2; shift 2
    log=$(cd "$d" && sjasmplus --nologo --sym=../build/"${s%.asm}".sym --lst=../build/"${s%.asm}".lst "$s" 2>&1)
    echo "$log" | grep -E "error|warning"
    if ! echo "$log" | grep -q "^Errors: 0,"; then
        for f in "$@"; do rm -f "$f"; done
        echo "BUILD FAILED: $d/$s"; exit 1
    fi
}

asm engine/src core.asm engine/build/core.bin
python3 engine/tools/kpkgen.py engine/build || exit 1
python3 program/tools/assets.py program engine || exit 1
python3 program/tools/strings.py program/src/gen/strings.inc || exit 1
asm program/src main.asm program/build/CHESSMSX.BIN program/build/CHESSSTR.BIN program/build/CHESSSTK.BIN

img=build/calcsim-chess-msx-2026.1.dsk
cp engine/build/core.bin build/CHESSENG.BIN
cp engine/build/kpk-a.bin build/KPKA.BIN
cp engine/build/kpk-d.bin build/KPKD.BIN
cp engine/data/book.bin build/BOOK.BIN
python3 program/tools/mkdsk.py "$img" program/build/CHESSMSX.BIN program/build/CHESSSTR.BIN \
    program/build/CHESSSTK.BIN build/CHESSENG.BIN build/KPKA.BIN build/KPKD.BIN build/BOOK.BIN || exit 1
echo "built: $img"
sums=../images/SHA256SUMS
if [ -f "$sums" ] && grep -q "calcsim-chess-msx-2026.1.dsk" "$sums"; then
    want=$(grep "calcsim-chess-msx-2026.1.dsk" "$sums" | cut -d' ' -f1)
    got=$(python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$img")
    if [ "$want" = "$got" ]; then echo "sha256 OK: $got"; else echo "sha256 MISMATCH: $got (want $want)"; exit 1; fi
fi
