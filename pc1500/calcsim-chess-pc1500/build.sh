#!/bin/sh
# Builds CalcSim Chess PC-1500 from this folder alone (Python 3, Node.js 22 or later) and writes into ../images:
#   calcsim-chess-pc1500-2026.1.bin   the program for 0200-57EF (load it there; it runs from 4BB5, see the README)
#   calcsim-chess-pc1500-2026.1.bas   the six BASIC lines that start it and print the board on the CE-150
#   sh pc1500/calcsim-chess-pc1500/build.sh      (from anywhere)
# The sources are concatenated in their order, the layout pass places the small routines in the data pages' gaps
# (tools/layout.py), the macro pass expands the macros (tools/lhmac.py: EBP, the engine's first page, and STKLEN,
# its stack), and the museum's LH5801 assembler assembles (tools/asm.ts). src/tables.lh holds the engine's constant
# tables (the README says where they come from).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(mktemp -d "${TMPDIR:-/tmp}/calcsim-chess-pc1500.XXXXXX")
trap 'rm -r "$OUT"' EXIT
cd "$HERE"
cat src/pk9.lh src/pk0.lh src/pk1.lh src/pk2.lh src/pk3.lh src/pk4.lh src/pk5.lh src/pk6.lh src/pk7.lh src/pk8.lh \
    src/pkz.lh src/tables.lh > "$OUT/all.lh"
python3 tools/layout.py "$OUT/all.lh" "$OUT/laid.lh"
python3 tools/lhmac.py "$OUT/laid.lh" "$OUT/pp.lh" EBP=2 STKLEN=192
node tools/lhasm.mts "$OUT/pp.lh" "$OUT/image.bin" > /dev/null
python3 - "$OUT" "$HERE/../images" <<'PY'
import sys
out, img = sys.argv[1:3]
sym = {l.split('=')[0].strip(): int(l.split('=')[1], 16) for l in open(out + '/image.sym')}
b = open(out + '/image.bin', 'rb').read()
lo, hi = sym['brd'], sym['bookend']
assert lo == 0x200 and hi <= 0x5800, (hex(lo), hex(hi))
assert not any(b[:0xc5]), 'the cells must start as zeros'
open(img + '/calcsim-chess-pc1500-2026.1.bin', 'wb').write(b[lo:hi])
t = open('shell/shell.bas.in').read().replace('@EBASE@', '%04X' % sym['ebase']).replace('@BRD@', '%04X' % sym['brd'])
open(img + '/calcsim-chess-pc1500-2026.1.bas', 'w').write(t)
print(f"calcsim-chess-pc1500-2026.1.bin: {hi - lo} bytes for {lo:04X}-{hi - 1:04X}, start CALL &{sym['ebase']:04X}")
PY
