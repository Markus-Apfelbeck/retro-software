#!/bin/sh
# build.sh - builds CalcSim Chess MZ-2500 2026.1 from this folder and checks the disk image.
#
# Steps:
# (1) the engine, engine/src, twice from the same source:
#       -DMACHINE=1, the MSX edition: must be Xaver 1 as released in CalcSim Chess MSX 2026.2 and 2026.3, byte for
#        byte (sha256 171b6130...): the proof that the MZ-2500's changes are confined to its own edition;
#       -DMACHINE=2, the MZ-2500 edition -> engine/build/core.bin, which the program carries at 0100h;
# (2) the K+P v K bitbase by retrograde analysis, engine/tools/kpkgen.py -> engine/build/kpk-a.bin, kpk-d.bin;
# (3) the program's generated includes: the piece masks (tools/mzpieces.py) and the opening book with its
#     position keys (tools/mzbook.py, from book/: build/mzbook.bin and program/gen/bookkeys.inc);
# (4) the program, program/main.asm -> build/img-0000.bin, img-8000.bin, img-c000.bin, img-e000.bin;
#     the EMM table's backend once more on its own (program/emmonly.asm -> build/emm.bin, for test harnesses), checked
#     equal to the program's copy at DC00h;
# (5) the disk, tools/mkimage.py -> build/calcsim-chess-mz2500-2026.1.d88: the IPL record, the program, the bitbase
#     and the book, as the MZ-2500's IPL loads them (the image is a pure function of its inputs: no date, no name of
#     the machine it was built on);
# (6) its sha256 against ../images/SHA256SUMS when that file names it.
#
# sjasmplus writes its SAVEBIN output even when a later pass reports errors, so every output is deleted unless
# the log ends in "Errors: 0" (a partial binary must never reach an image).
# Needs: sjasmplus 1.21.0 and Python 3 with Pillow (tools/pieces.py draws the pieces).
set -u
here=$(cd "$(dirname "$0")" && pwd)
cd "$here" || exit 2
rel=calcsim-chess-mz2500-2026.1
XAVER1=171b6130491c002bb8e1874f7803f009d833d3b3af60ef7e038883c8097bfc84
mkdir -p engine/build program/gen build

asm() { # asm <dir> <source> <symbols> <outputs> [defines...]: assemble in <dir>, keep the outputs only on a clean log
    d=$1; s=$2; sym=$3; outs=$4; shift 4
    log=$(cd "$d" && sjasmplus --nologo --sym="$sym" "$@" "$s" 2>&1)
    echo "$log" | grep -E "error|warning"
    if ! echo "$log" | grep -q "^Errors: 0,"; then
        for f in $outs; do rm -f "$f"; done
        echo "BUILD FAILED: $d/$s $*"; exit 1
    fi
}
sha() { python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$1"; }

asm engine/src core.asm ../build/core-msx.sym engine/build/core.bin -DMACHINE=1
mv engine/build/core.bin engine/build/core-msx.bin
got=$(sha engine/build/core-msx.bin)
if [ "$got" = "$XAVER1" ]; then echo "engine, MSX edition: Xaver 1 (sha256 $got)"
else echo "engine, MSX edition: $got, not Xaver 1 ($XAVER1)"; exit 1; fi
asm engine/src core.asm ../build/core.sym engine/build/core.bin -DMACHINE=2 --lst=../build/core.lst
python3 engine/tools/kpkgen.py engine/build >/dev/null || exit 1
python3 tools/mzpieces.py program/gen/pieces.inc || exit 1
python3 tools/mzbook.py book build/mzbook.bin program/gen/bookkeys.inc || exit 1
asm program main.asm ../build/ui.sym "build/img-0000.bin build/img-8000.bin build/img-c000.bin build/img-e000.bin" \
    --lst=../build/ui.lst
asm program emmonly.asm ../build/emm.sym build/emm.bin
python3 -c 'import sys; e = open("build/emm.bin", "rb").read(); c = open("build/img-c000.bin", "rb").read()
sys.exit(0 if c[0x1c00:0x1c00 + len(e)] == e else "build/emm.bin differs from the program'"'"'s copy at DC00h")' || exit 1
python3 tools/mkimage.py build engine/build "build/$rel.d88" || exit 1

sums=../images/SHA256SUMS
img=$rel.d88
echo "built: build/$img"
[ -f "$sums" ] && grep -q " $img\$" "$sums" || exit 0
want=$(grep " $img\$" "$sums" | cut -d' ' -f1)
got=$(sha "build/$img")
if [ "$want" = "$got" ]; then echo "sha256 OK: $img $got"; exit 0; fi
echo "sha256 MISMATCH: $img $got (want $want)"; exit 1
