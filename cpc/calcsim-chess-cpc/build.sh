#!/bin/sh
# build.sh - builds CalcSim Chess CPC from this folder and checks the disk image:
#   (1) the engine: ../../xaver/build.sh assembles Xaver for every machine and checks engine/SIGNATURES; this program takes the CPC's
#       build of Xaver V, cpcn.bin, its network cpcn.net and the code cpcn.b7 for the kept values;
#   (2) the generated includes: src/gen/engine.inc (the engine's entries, from cpcn.sym) and src/gen/pieces.inc (tools/pieces.py);
#   (3) the program, src/main.asm -> build/CHESS.BIN (8100h);
#   (4) the two texts as BASIC programs (tools/textbas.py) and the disk, build/calcsim-chess-cpc-<release>.dsk (tools/mkdsk.py);
#   (5) the disk's sha256 against ../images/SHA256SUMS when that file names it.
# Needs: sjasmplus 1.21.0 and Python 3. ENGINE_READY=1 leaves out step (1), for work on the program alone.
set -eu
here=$(cd "$(dirname "$0")" && pwd); cd "$here"; mkdir -p build src/gen
rel=2026.1-alpha.1; E=../../xaver/engine/build; out=calcsim-chess-cpc-$rel.dsk
[ "${ENGINE_READY:-}" ] || sh ../../xaver/build.sh > build/engine.log 2>&1 || { cat build/engine.log; exit 1; }
awk '$1=="API_TAB:"||$1=="TIMER:"||$1=="MAXNP:"{sub(":","",$1);print $1" "$2" "$3}' $E/cpcn.sym > src/gen/engine.inc
python3 -B tools/pieces.py src/gen/pieces.inc
rm -f build/CHESS.BIN                           # sjasmplus writes its output even when a later pass reports errors
log=$(cd src && sjasmplus --nologo --sym=../build/chess.sym main.asm 2>&1) || true
echo "$log" | grep -E "rror|arning|program"; echo "$log" | grep -q "^Errors: 0," || exit 1
python3 - $E build <<'P'
import sys
e, b = sys.argv[1:]; net = open(e + "/cpcn.net", "rb").read(); assert len(net) == 0x8000
open(b + "/NET1.BIN", "wb").write(net[:0x4000]); open(b + "/NET2.BIN", "wb").write(net[0x4000:])
c = bytearray(0x3800); k = open(e + "/cpcn.b7", "rb").read(); c[0x500:0x500 + len(k)] = k; open(b + "/CACHE.BIN", "wb").write(c)   # the kept values start as zeros
P
cp $E/cpcn.bin build/ENGINE.BIN
python3 -I tools/textbas.py texts/README-EN.txt build/README.BAS; python3 -I tools/textbas.py texts/LIES-DE.txt build/LIES.BAS
python3 -I tools/mkdsk.py build/$out CHESS.BIN:build/CHESS.BIN:8100:8100 ENGINE.BIN:build/ENGINE.BIN:100:100 NET1.BIN:build/NET1.BIN:4000:4000 NET2.BIN:build/NET2.BIN:4000:4000 CACHE.BIN:build/CACHE.BIN:4000:4000 README.BAS:build/README.BAS LIES.BAS:build/LIES.BAS
if grep -qs "  $out\$" ../images/SHA256SUMS; then
    (cd build && grep "  $out\$" ../../images/SHA256SUMS | sha256sum -c --quiet -) && echo "$out: as published"
fi
