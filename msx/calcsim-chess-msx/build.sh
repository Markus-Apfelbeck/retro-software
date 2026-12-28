#!/bin/sh
# build.sh - builds CalcSim Chess MSX from this folder in its three editions and checks the images.
# RELEASE is the one place for its name, its engine line and its day (three lines): title, help page, saved games, file names and the disk's
# file times come from there. Another text of the same length changes those bytes and no other (program/tools/reltest.py).
#
# Steps: (1) the engine, ../../xaver/build.sh (the engine's home since 19 Dec 2026, shared with the ZX Spectrum):
#     ../../xaver/engine/src/core.asm -> ../../xaver/engine/build/msxiv.bin (CHESSENG.BIN) and msxiv.img
#     (TABLES.BIN): Xaver IV, the option set XV 5 with FRTB, FSEGB, FNLM and the cure FTTOB, the engine of 2026.8;
#     with XAVERIV=0 ../../xaver/engine/build/core.bin (CHESSENG.BIN, no TABLES.BIN): Xaver III.1, the
#     option set XV 4 with the cure FTTOB (16,128 bytes, 0100h-3FFFh), the engine of 2026.6 revision 2; without
#     FTTOB it is 2026.6's; -DXV=3 still assembles Xaver III, the engine of 2026.5, -DXV=2 Xaver II, the engine
#     of 2026.4, and -DXV=1 Xaver 1, the engine of 2026.2 and 2026.3, byte for byte.
#     Every engine is checked against ../../xaver/engine/SIGNATURES (sha256);
# (2) the K+P v K bitbase by retrograde analysis, xaver/engine/tools/kpkgen.py -> its build/kpk-a.bin, kpk-d.bin;
# (3) the program's generated includes (font, pieces, layout, palette, language tables, the engine's symbols);
# (4) the program, program/src/main.asm, three times:
#       the disk edition       -> program/build/CHESSMSX.BIN, CHESSSTR.BIN, CHESSSTK.BIN
#       -DCART, the cartridge  -> program/build/cart/ (the same files and BANK0.BIN, the cartridge's code)
#       -DBINARC, CHESS.BIN    -> program/build/bin/
# (5) the media:
#       build/calcsim-chess-msx-<name>.dsk        the 720 KB disk, its file times fixed by SOURCE_DATE_EPOCH
#       build/calcsim-chess-msx-<name>.rom        the 256 KB ASCII8 MegaROM (program/tools/mkrom.py)
#       build/calcsim-chess-msx-<name>/CHESS.BIN  the one-file edition (program/tools/mkbin.py). It carries
#                                                 its own name because the program re-opens itself as CHESS.BIN to
#                                                 read its data; a release folder keeps the versions apart (12 Dec
#                                                 2026, renamed from calcsim-chess-msx-2026.2-CHESS.BIN so a download
#                                                 can be copied to a disk as it is).
#     2027 RC1 has 2026.9's network with a scale and margin by the level (program/src/decide.asm) and another clock. The program's source has moved on: the
#     media of 2026.9 and of every release before it are rebuilt from the commits that made them, not by these switches.
#     2026.9 brings the engine Xaver V NN32 (xaver/build.sh profile msxr: 2026.8's search in fewer cycles, a zero-window search
#     of the root's moves with the root stop rule, and a neural network in the evaluation's place) for machines with 128 KB of mapped RAM and more, in
#     four more files: NETENG.BIN, NETA.BIN, NETB.BIN and NETR.BIN. Other machines play Xaver IV in fewer cycles
#     (profile msxivs, CHESSENG.BIN). The program changes in its data loader, its name strings and the help page's last
#     line; the cartridge has 256 KB.
#     2026.8 (21 Dec 2026) changed the engine to Xaver IV (xaver/build.sh profile msxiv: the corrected and faster
#     search, and the root's table sets, filled once a move from TABLES.BIN, a sixth data file read by ENG_DATA id 4
#     on a mapper of 128 KB and more), and the program in its name strings, its data loader (which runs from the
#     text line buffer to make room) and one line on the help page that says whether the tables are in use. The
#     program is 2026.7 revision 2's otherwise; XAVERIV=0 leaves Xaver IV out.
#     2026.7 revision 2 (20 Dec 2026, calcsim #4657) sets the disk ROM's abort exit rightly and changes nothing
#     else; DKABCL=0 builds 2026.7 instead.
#     2026.7 (20 Dec 2026) makes the levels' seconds an average and cures three key faults; the engine and its data
#     files are 2026.6 revision 2's byte for byte. AVGLV=0 leaves them out.
#     2026.6 (19 Dec 2026) changed the engine to Xaver III.1 (Xaver III with FSPD2, FSEEO, the root's avoid list
#     FAVD and FKPS; the same file extent) and the program only in its name strings (the title, the help page and the
#     PGN tag); the commit that made 2026.5 rebuilds the 2026.5 media, which stay in ../images.
#     2026.5 (19 Dec 2026) changed the engine to Xaver III (Xaver II's search and evaluation, node for node, with
#     the speed options and the overlay layout: the engine file grew from 0100h-3CFFh to 0100h-3FFFh) and the
#     program only in its name strings (the title, the help page and the PGN tag); the tag msx-calcsim-chess-2026.4
#     rebuilds the 2026.4 media and the commit that made 2026.4 revision 2 rebuilds its media; all stay in ../images.
#     2026.4 revision 2 (18 Dec 2026, calcsim #4440) changes only the help page's heading ("Help", "Hilfe", "ヘルプ"
#     for "Keys and mouse" etc., which the longer name line overdrew in German); the engine is 2026.4's byte for
#     byte, and the tag msx-calcsim-chess-2026.4 rebuilds the 2026.4 media. 2026.4 (18 Dec 2026) changed the engine
#     to Xaver II and the program only in its name strings (the title, the help page and the PGN tag). The media of
#     2026.3 and its revisions 2-5 stay in ../images: the tags
#     msx-calcsim-chess-2026.3 and -2026.3-r2 rebuild those two, and revisions 3 to 5 are rebuilt from the commits
#     that made them (the git log of this folder). Revision 5 (calcsim #4412, #4413) fixed the castling by mouse
#     drag and kept the status line inside its box; revision 4 (calcsim #4361) was the cartridge's alone (a
#     loader's start reads the files into VRAM first); revision 3 (calcsim #4359) let the cartridge start from a
#     loader and spaced VRAM writes as real chips need; revision 2 was the cartridge's alone (a BIOS without BASIC).
# (6) each image's sha256 against ../images/SHA256SUMS when that file names it.
#
# sjasmplus writes its SAVEBIN output even when a later pass reports errors, so every output is deleted unless
# the log ends in "Errors: 0" (a partial binary must never reach an image).
# Needs: sjasmplus 1.21.0 and Python 3 with Pillow.
set -u
here=$(cd "$(dirname "$0")" && pwd)
cd "$here" || exit 2
export XAVERIV="${XAVERIV:-1}"                  # 1: the engine is Xaver IV, with TABLES.BIN (program/src/datload.asm): 2026.8.
                                                # XIVENG names another build's three files, .bin, .sym and .img, without the ending
export XNET="${XNET:-$XAVERIV}"                  # 1: Xaver V NN32 from 128 KB on (program/src/datload.asm): 2026.9
                                                # XNETENG names another build's files, .bin .sym .neta .netb .netr, without the ending
export AVGLV="${AVGLV:-1}"                      # 1: the levels are averages (program/src/avg.asm): from 2026.7
export DKABCL="${DKABCL:-$AVGLV}"                # 1: the disk ROM's abort exit set rightly (program/src/disk.asm): from 2026.7 r2
if [ "$XAVERIV" != 0 ]; then                    # Xaver IV only with both: 2026.8
    [ "$AVGLV" = 1 ] && [ "$DKABCL" = 1 ] || { echo "XAVERIV=1 is built with AVGLV=1 and DKABCL=1 only"; exit 2; }
    rel=calcsim-chess-msx-2026.8; day=1797811200        # 21 December 2026, 00:00 UTC
    if [ "$XNET" != 0 ]; then
        rel=calcsim-chess-msx-$(sed -n 1p RELEASE | tr 'A-Z ' 'a-z-'); day=$(date -u -d "$(sed -n 3p RELEASE)" +%s) || exit 2
        mkdir -p program/src/gen
        sed -n 1,2p RELEASE | { read -r a; read -r b; printf '; generated by build.sh from RELEASE (do not edit)\n        DEFINE  RELNAME "%s"\n        DEFINE  ENGNAME "%s"\n' "$a" "$b"; } > program/src/gen/release.inc
        export XNETENG="${XNETENG:-$here/../../xaver/engine/build/msxw}"
    fi
else                                            # XAVERIV=0: as 2026.7 revision 2, for comparison
    rel=calcsim-chess-msx-2026.7-r2; day=1797724800     # 20 December 2026, 00:00 UTC
    [ "$DKABCL" = 1 ] || rel=calcsim-chess-msx-2026.7   # and DKABCL=0: as 2026.7
    if [ "$AVGLV" = 0 ]; then                   # AVGLV=0: as 2026.6 revision 2
        rel=calcsim-chess-msx-2026.6-r2; day=1797638400 # 19 December 2026, 00:00 UTC
    fi
fi
: "${SOURCE_DATE_EPOCH:=$day}"                  # (1797638400: 2026.5, 2026.6 and its r2 as well;
export SOURCE_DATE_EPOCH                        # 2026.4, its r2 and 2026.3 r5: 1797552000, 18 December; r3: 1797465600,
                                                # 17 December; 2026.3: 1797120000, 13 December; 2026.1 and 2026.2:
                                                # 1797033600)
[ "$XNET" != 0 ] || unset XNETENG                # (the tools ask for XNETENG)
xnet=0; [ -z "${XNETENG:-}" ] || xnet=1
mkdir -p program/build/cart program/build/bin program/src/gen build

asm() { # asm <dir> <source> <symbols> <outputs> [defines...]: assemble in <dir>, keep the outputs only on a clean log
    d=$1; s=$2; sym=$3; outs=$4; shift 4
    log=$(cd "$d" && sjasmplus --nologo --sym="$sym" -DAVGLV="$AVGLV" -DXAVERIV="$XAVERIV" -DDKABCL="$DKABCL" -DXNET=$xnet ${DKPAD:+-DDKPAD=$DKPAD} "$@" "$s" 2>&1)
    echo "$log" | grep -E "error|warning"
    if ! echo "$log" | grep -q "^Errors: 0,"; then
        for f in $outs; do rm -f "$f"; done
        echo "BUILD FAILED: $d/$s $*"; exit 1
    fi
}

sh ../../xaver/build.sh || exit 1               # the engine's profiles and their signatures, the bitbase
E=../../xaver/engine
X=$E/build/core; [ "$XAVERIV" = 0 ] || X=${XIVENG:-$E/build/msxiv$([ $xnet = 0 ] || echo f)}      # (the speed steps, and mates beyond any material)
python3 program/tools/assets.py program "$E" "$X" || exit 1
[ $xnet = 0 ] || python3 program/tools/switch.py "$XNETENG" "${XNETENG}h" program/src/gen/switch.inc || exit 1
python3 program/tools/strings.py program/src/gen/strings.inc || exit 1
p=program/build
asm program/src main.asm ../build/ui.sym "$p/CHESSMSX.BIN $p/CHESSSTR.BIN $p/CHESSSTK.BIN"
asm program/src main.asm ../build/cart/ui.sym "$p/cart/CHESSMSX.BIN $p/cart/CHESSSTR.BIN $p/cart/CHESSSTK.BIN $p/cart/BANK0.BIN" -DCART
asm program/src main.asm ../build/bin/ui.sym "$p/bin/CHESSMSX.BIN $p/bin/CHESSSTR.BIN $p/bin/CHESSSTK.BIN" -DBINARC

cp "$X.bin" build/CHESSENG.BIN
cp "$E/build/kpk-a.bin" build/KPKA.BIN
cp "$E/build/kpk-d.bin" build/KPKD.BIN
cp "$E/data/book-sound.bin" build/BOOK.BIN
data="build/CHESSENG.BIN build/KPKA.BIN build/KPKD.BIN build/BOOK.BIN"
[ "$XAVERIV" = 0 ] || { cp "$X.img" build/TABLES.BIN; data="$data build/TABLES.BIN"; }
[ -z "${XNETENG:-}" ] || for f in ENG.bin A.neta B.netb R.netr; do
    cp "$XNETENG.${f#*.}" "build/NET${f%.*}.BIN"; data="$data build/NET${f%.*}.BIN"
done
python3 program/tools/mkdsk.py "build/$rel.dsk" $p/CHESSMSX.BIN $p/CHESSSTR.BIN $p/CHESSSTK.BIN $data || exit 1
python3 program/tools/mkrom.py "build/$rel.rom" $p/cart/ui.sym $p/cart/BANK0.BIN $p/cart/CHESSMSX.BIN \
    $p/cart/CHESSSTR.BIN $p/cart/CHESSSTK.BIN $data || exit 1
mkdir -p "build/$rel"
python3 program/tools/mkbin.py "build/$rel/CHESS.BIN" $p/bin/ui.sym $p/bin/CHESSMSX.BIN \
    $p/bin/CHESSSTR.BIN $p/bin/CHESSSTK.BIN $data || exit 1

sums=../images/SHA256SUMS
rc=0
for img in "$rel.dsk" "$rel.rom" "$rel/CHESS.BIN"; do
    echo "built: build/$img"
    [ -f "$sums" ] && grep -q " $img\$" "$sums" || continue
    want=$(grep " $img\$" "$sums" | cut -d' ' -f1)
    got=$(python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "build/$img")
    if [ "$want" = "$got" ]; then echo "sha256 OK: $img $got"; else echo "sha256 MISMATCH: $img $got (want $want)"; rc=1; fi
done
exit $rc
