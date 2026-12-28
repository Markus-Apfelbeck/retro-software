#!/bin/sh
# Run from tests/ after ../build.sh (BIN=microchess-pc1500-2026.1-sb-full LEVEL=superblitz for the fast level).
# cmp.sh "KEYS": the 6502 original and the LH5801 port after the same keys; the data page compared (B2 SP2, B3 SP1,
# F3 OLDKY and the port's own cells B7-BA and F4-F6 excepted). Ends with an error if any other byte differs.
set -e
python3 -B kimrun.py "$1" "${LEVEL:-normal}" > ../build/k.txt; node --no-warnings --experimental-strip-types lhrun.mts ../build/${BIN:-microchess-pc1500-2026.1-full}.bin ../build/microchess-pc1500-2026.1-full.sym "$1" 2>/dev/null > ../build/l.txt
python3 - <<'PY'
k=open("../build/k.txt").read().split('page ')[1].split(); l=open("../build/l.txt").read().split('page ')[1].split()
ki=open("../build/k.txt").read().split('\n')[0]; li=open("../build/l.txt").read().split('\n')[0]
skip={0xB2,0xB3,0xB7,0xB8,0xB9,0xBA,0xF3,0xF4,0xF5,0xF6}
d=[(hex(0x50+i),k[i],l[i]) for i in range(len(k)) if k[i]!=l[i] and 0x50+i not in skip]
print(ki,'|',li,'| display', ' '.join(k[0xFB-0x50:0xF8-0x50:-1]), '/', ' '.join(l[0xFB-0x50:0xF8-0x50:-1]), '| diffs',len(d),d[:12])
raise SystemExit(bool(d))
PY
