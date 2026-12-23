#!/bin/sh
# build.sh: builds CalcSim Chess CoCo 2026.1 and compares the disk and the two cartridges with ../images. Needs Python 3.
#   sh coco3/calcsim-chess-coco/build.sh            (from anywhere)
#
# The source is ../../franz: the engine Franz and the program share one tree. This script assembles the program and packs it; the
# engine's own tests, and the program's on an emulated machine, are franz/build.sh.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
FRANZ=$(cd "$HERE/../../franz" && pwd)
OUT="$HERE/build"
mkdir -p "$OUT"
assemble() { python3 -I -B "$FRANZ/../tools/asm6309/asm6309.py" "$@"; }
python3 -I -B "$FRANZ/tools/mkdata.py" | cmp - "$FRANZ/asm/data.inc"
python3 -I -B "$FRANZ/tools/mkscreen.py" | cmp - "$FRANZ/asm/screen.inc"
python3 -I -B "$FRANZ/tools/mkscreen.py" pictures | cmp - "$FRANZ/asm/pictures.asm"
for part in boot pictures loader disk; do
  assemble "$FRANZ/asm/$part.asm" -o "$OUT/$part.bin" -s "$OUT/$part.sym"
done
# form 0: for the 68B09E as sold; form 1: for a machine with an HD6309
for form in 0 1; do
  assemble -D H6309=$form -D BANKS=0 -D QUIETT=0 -D EXACT=0 "$FRANZ/asm/coco.asm" -o "$OUT/coco$form.bin" -s "$OUT/coco$form.sym"
done
NAME=calcsim-chess-coco-2026.1
python3 -I -B "$FRANZ/tools/mkcart.py" "$OUT/boot" "$OUT/coco0" "$OUT/pictures" "$OUT/$NAME-68b09e.rom"
python3 -I -B "$FRANZ/tools/mkcart.py" "$OUT/boot" "$OUT/coco1" "$OUT/pictures" "$OUT/$NAME-hd6309.rom"
python3 -I -B "$FRANZ/tools/mkdisk.py" "$OUT" "$OUT/$NAME.dsk"
for file in $NAME.dsk $NAME-68b09e.rom $NAME-hd6309.rom; do
  cmp "$OUT/$file" "$HERE/../images/$file"
done
echo "CalcSim Chess CoCo 2026.1: the disk and both cartridges are reproduced byte for byte"
