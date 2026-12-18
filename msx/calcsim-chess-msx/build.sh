#!/bin/sh
# build.sh - builds CalcSim Chess MSX 2026.3 from this folder in its three editions and checks the images.
#
# Steps: (1) the engine, engine/src/core.asm -> engine/build/core.bin (CHESSENG.BIN);
# (2) the K+P v K bitbase by retrograde analysis, engine/tools/kpkgen.py -> engine/build/kpk-a.bin, kpk-d.bin;
# (3) the program's generated includes (font, pieces, layout, palette, language tables, the engine's symbols);
# (4) the program, program/src/main.asm, three times:
#       the disk edition       -> program/build/CHESSMSX.BIN, CHESSSTR.BIN, CHESSSTK.BIN
#       -DCART, the cartridge  -> program/build/cart/ (the same files and BANK0.BIN, the cartridge's code)
#       -DBINARC, CHESS.BIN    -> program/build/bin/
# (5) the media:
#       build/calcsim-chess-msx-2026.3-r5.dsk     the 720 KB disk, its file times fixed by SOURCE_DATE_EPOCH
#       build/calcsim-chess-msx-2026.3-r5.rom     the 128 KB ASCII8 MegaROM (program/tools/mkrom.py)
#       build/calcsim-chess-msx-2026.3-r5/CHESS.BIN  the one-file edition (program/tools/mkbin.py). It carries
#                                                 its own name because the program re-opens itself as CHESS.BIN to
#                                                 read its data; a release folder keeps the versions apart (12 Dec
#                                                 2026, renamed from calcsim-chess-msx-2026.2-CHESS.BIN so a download
#                                                 can be copied to a disk as it is).
#     Revision 5 (18 Dec 2026, calcsim #4412, #4413) is a revision of all three: a mouse drag onto rank 1 drops
#     the piece (White's castling by drag), and the status line keeps inside its box (the depth and the move only
#     where they fit; strings.py stops the build on a status line wider than the box).
#     Revision 4 (17 Dec 2026, calcsim #4361) is the cartridge's alone: after a loader's start it reads its files
#     into VRAM before it takes the memory, so it also runs from SofaROM's "Memory mapper" device.
#     Revision 3 (17 Dec 2026, calcsim #4359) is a revision of all three: the cartridge also starts from a loader
#     (SofaROM), and the program writes VRAM with real-chip spacing and clears the V9958's R#25-R#27. Revision 2
#     (15 Dec 2026) was the cartridge's alone (it starts on a BIOS without BASIC). The earlier media stay in
#     ../images; the tags msx-calcsim-chess-2026.3 and -2026.3-r2 rebuild those two, and revisions 3 and 4 are
#     rebuilt from the commits that made them (the git log of this folder).
# (6) each image's sha256 against ../images/SHA256SUMS when that file names it.
#
# sjasmplus writes its SAVEBIN output even when a later pass reports errors, so every output is deleted unless
# the log ends in "Errors: 0" (a partial binary must never reach an image).
# Needs: sjasmplus 1.21.0 and Python 3 with Pillow.
set -u
here=$(cd "$(dirname "$0")" && pwd)
cd "$here" || exit 2
: "${SOURCE_DATE_EPOCH:=1797552000}"            # 18 December 2026, 00:00 UTC: the date of 2026.3 revision 5
export SOURCE_DATE_EPOCH                        # (r3: 1797465600, 17 December; 2026.3: 1797120000, 13 December;
                                                # 2026.1 and 2026.2: 1797033600)
rel=calcsim-chess-msx-2026.3-r5                 # revision 5 of 2026.3 (18 Dec 2026): the disk and CHESS.BIN
cart=calcsim-chess-msx-2026.3-r5                # and the cartridge (r4 was the cartridge's alone)
mkdir -p engine/build program/build/cart program/build/bin program/src/gen build

asm() { # asm <dir> <source> <symbols> <outputs> [defines...]: assemble in <dir>, keep the outputs only on a clean log
    d=$1; s=$2; sym=$3; outs=$4; shift 4
    log=$(cd "$d" && sjasmplus --nologo --sym="$sym" "$@" "$s" 2>&1)
    echo "$log" | grep -E "error|warning"
    if ! echo "$log" | grep -q "^Errors: 0,"; then
        for f in $outs; do rm -f "$f"; done
        echo "BUILD FAILED: $d/$s $*"; exit 1
    fi
}

asm engine/src core.asm ../build/core.sym engine/build/core.bin --lst=../build/core.lst
python3 engine/tools/kpkgen.py engine/build || exit 1
python3 program/tools/assets.py program engine || exit 1
python3 program/tools/strings.py program/src/gen/strings.inc || exit 1
p=program/build
asm program/src main.asm ../build/ui.sym "$p/CHESSMSX.BIN $p/CHESSSTR.BIN $p/CHESSSTK.BIN"
asm program/src main.asm ../build/cart/ui.sym "$p/cart/CHESSMSX.BIN $p/cart/CHESSSTR.BIN $p/cart/CHESSSTK.BIN $p/cart/BANK0.BIN" -DCART
asm program/src main.asm ../build/bin/ui.sym "$p/bin/CHESSMSX.BIN $p/bin/CHESSSTR.BIN $p/bin/CHESSSTK.BIN" -DBINARC

cp engine/build/core.bin build/CHESSENG.BIN
cp engine/build/kpk-a.bin build/KPKA.BIN
cp engine/build/kpk-d.bin build/KPKD.BIN
cp engine/data/book.bin build/BOOK.BIN
data="build/CHESSENG.BIN build/KPKA.BIN build/KPKD.BIN build/BOOK.BIN"
python3 program/tools/mkdsk.py "build/$rel.dsk" $p/CHESSMSX.BIN $p/CHESSSTR.BIN $p/CHESSSTK.BIN $data || exit 1
python3 program/tools/mkrom.py "build/$cart.rom" $p/cart/ui.sym $p/cart/BANK0.BIN $p/cart/CHESSMSX.BIN \
    $p/cart/CHESSSTR.BIN $p/cart/CHESSSTK.BIN $data || exit 1
mkdir -p "build/$rel"
python3 program/tools/mkbin.py "build/$rel/CHESS.BIN" $p/bin/ui.sym $p/bin/CHESSMSX.BIN \
    $p/bin/CHESSSTR.BIN $p/bin/CHESSSTK.BIN $data || exit 1

sums=../images/SHA256SUMS
rc=0
for img in "$rel.dsk" "$cart.rom" "$rel/CHESS.BIN"; do
    echo "built: build/$img"
    [ -f "$sums" ] && grep -q " $img\$" "$sums" || continue
    want=$(grep " $img\$" "$sums" | cut -d' ' -f1)
    got=$(python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "build/$img")
    if [ "$want" = "$got" ]; then echo "sha256 OK: $img $got"; else echo "sha256 MISMATCH: $img $got (want $want)"; rc=1; fi
done
exit $rc
