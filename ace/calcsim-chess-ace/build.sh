#!/bin/sh
# build.sh - builds the tape of CalcSim Chess for the Jupiter Ace from this repository alone and checks it:
#   (1) the engine: ../../xaver/build.sh assembles Xaver for every machine and checks engine/SIGNATURES; then Xaver V of the ZX Spectrum 48K tape
#       2027 RC3 is assembled once more with its same options (read from that script) and KTRAM: the hash keys, which the Spectrum's engine reads
#       from the machine's ROM, are made by the engine's own generator at 5800h-5AFFh;
#   (2) the generated includes: src/gen/engine.inc, version.inc, tiles.inc, letters.inc (tools/tiles.py);
#   (3) the program, src/main.asm, and the block 4000h-F8FFh without its gaps (tools/lay.py);
#   (4) the tape: the Forth word CHESS (src/word.tap, its text is src/word.fs) and the block, "ace" (tools/acetap.py);
#   (5) its sha256 against ../images/SHA256SUMS.
# Needs sjasmplus 1.21.0 and Python 3.10 or newer (python3). No ROM. ENGINE_READY=1 leaves out ../../xaver/build.sh, for work on the program alone.
#   sh ace/calcsim-chess-ace/build.sh            (from anywhere)
set -u
here=$(cd "$(dirname "$0")" && pwd); cd "$here" || exit 2
X=$here/../../xaver; tape=calcsim-chess-ace-2027-alpha.3.tap
command -v sjasmplus > /dev/null || { echo "sjasmplus 1.21.0 is not in the path"; exit 1; }
python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' || { echo "Python 3.10 or newer is needed"; exit 1; }
mkdir -p build src/gen; rm -f "build/$tape"
[ "${ENGINE_READY:-}" ] || sh "$X/build.sh" > build/engine.log 2>&1 || { cat build/engine.log; exit 1; }
var() { sed -n "s/^$1=\"\(.*\)\"\$/\1/p" "$X/build.sh" | head -1; }     # the engine's options as xaver/build.sh has them
SPEED=$(var SPEED); NET48=$(var NET48 | sed 's/ \${NUM48:-}//')
ZN48="data/zx48-net16t.zn:32:85,279,300,447,889:4"        # its network is that of the Spectrum's 2027 RC3; xaver/build.sh has gone on to 2027 RC4's
[ -n "$SPEED" ] && [ -n "$NET48" ] && [ -n "$ZN48" ] || { echo "no options in xaver/build.sh"; exit 1; }
mkdir -p build/net48; (cd "$X/engine" && python3 -B tools/net48.py inc $ZN48 "$here/build/net48") || exit 1
clean() { echo "$1" | grep -E "rror:|spare"; echo "$1" | grep -q "^Errors: 0,"; }      # sjasmplus writes its output even after an error
log=$(cd "$X/engine/src" && sjasmplus --nologo --sym="$here/build/engine.sym" -DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFTTOB=1 $SPEED -DFUN0=1 $NET48 -DKTRAM=5800h -I"$here/build/net48" core.asm 2>&1)
clean "$log" || { echo "$log" | tail -5; echo "BUILD FAILED: the engine"; exit 1; }
(cd "$X/engine" && python3 -B tools/net48.py join $ZN48 build/core.bin build/core.n48 "$here/build/engine") || exit 1
rm -f "$X/engine/build/core.bin" "$X"/engine/build/core.n4?
python3 - build/engine.sym src/gen/engine.inc <<'PY' || exit 1
import re, sys
s = {k: int(v, 16) for k, v in re.findall(r'^(\w+): EQU 0x([0-9A-F]+)', open(sys.argv[1]).read(), re.M)}
assert s['KT'] == 0x5800 and s['GAME'] == 0x5020
open(sys.argv[2], 'w').write('; made by build.sh from the engine\'s symbols (do not edit)\n' + ''.join(f'{n:8} EQU 0{s[n]:04X}h\n' for n in ('API_TAB', 'EPCN', 'TIMER', 'HIDA', 'HIDB')))
PY
printf '; made by build.sh (do not edit)\n        DEFINE VERSION "%s"\n' "2027 ALPHA 3" > src/gen/version.inc
python3 -B tools/tiles.py src/gen/tiles.inc src/gen/letters.inc || exit 1
log=$(cd src && sjasmplus --nologo --sym=../build/ace.sym --lst=../build/ace.lst main.asm 2>&1)
clean "$log" || { echo "$log" | tail -5; echo "BUILD FAILED: src/main.asm"; exit 1; }
python3 -B tools/lay.py build/engine build || exit 1
python3 -B tools/acetap.py build/block.tap ace build/chess.bin 0x4000 > /dev/null || exit 1
cat src/word.tap build/block.tap > "build/$tape" && cp "build/$tape" build/chess.tap
python3 - "build/$tape" ../images/SHA256SUMS <<'PY' || exit 1
import hashlib, os, sys
tape, sums = sys.argv[1:]; name = os.path.basename(tape); have = hashlib.sha256(open(tape, 'rb').read()).hexdigest()
want = {n: s for s, n in (l.split() for l in open(sums) if l.strip())}.get(name) if os.path.exists(sums) else None
print(f'{name}: {os.path.getsize(tape)} bytes, sha256 {have}')
if want is None: print('no published sum to compare with')
elif want == have: print('as published')
else: sys.exit(f'NOT AS PUBLISHED: {want}')
PY
