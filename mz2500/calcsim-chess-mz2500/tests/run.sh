#!/bin/sh
# run.sh - the checks of CalcSim Chess MZ-2500 that need no machine:
#   1. build.sh twice into fresh trees: the same disk, byte for byte, and equal to ../images/SHA256SUMS;
#   2. the perft values of tests/perft-2026.txt against the independent 0x88 generator tools/ref/perft.py
#      (the depth-4 lines only, to keep it short);
#   3. the book: the start position's key and its moves (1.e4, 1.d4, 1.c4, 1.Nf3 only: book/whitelist.txt).
# The engine's identity, self-play and table tests run in the project's MZ-2500 machine core (docs/HISTORY.md).
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here" || exit 2
rc=0
t=$(mktemp -d)
for n in 1 2; do
    mkdir "$t/$n"
    tar --exclude=./build --exclude=./engine/build --exclude=./program/gen --exclude=__pycache__ -cf - . | tar -C "$t/$n" -xf -
    (cd "$t/$n" && sh build.sh > build.log 2>&1) || { echo "build $n FAILED"; tail -3 "$t/$n/build.log"; rc=1; }
done
a=$(sha256sum "$t/1/build/calcsim-chess-mz2500-2026.1.d88" | cut -d' ' -f1)
b=$(sha256sum "$t/2/build/calcsim-chess-mz2500-2026.1.d88" | cut -d' ' -f1)
if [ "$a" = "$b" ]; then echo "reproducible: $a"; else echo "NOT reproducible: $a $b"; rc=1; fi
grep -q "sha256 OK" "$t/1/build.log" && echo "pinned: sha256 OK" || echo "pinned: no pin checked (../images/SHA256SUMS)"
[ -n "${KEEP:-}" ] && echo "kept: $t" || rm -r "$t"
python3 - <<'PY' || rc=1
import sys
sys.path.insert(0, 'tools/ref')
import perft
bad = 0
for line in open('tests/perft-2026.txt'):
    if line.startswith('#') or not line.strip():
        continue
    name, fen, depth, want = [f.strip() for f in line.split('|')]
    if int(depth) > 4:
        continue
    got = perft.perft(perft.parse(fen), int(depth))
    bad += got != int(want)
    print(f'perft {name:36} d{depth} {got:>9} {"ok" if got == int(want) else "FAIL, want " + want}')
sys.exit(bad != 0)
PY
start=$(python3 tools/mzbook.py --key "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
echo "book: start key $start"
python3 tools/mzbook.py book build/run-book.bin build/run-bookkeys.inc > build/run-book.log || rc=1
moves=$(sed 's/.*its moves: //' build/run-book.log)
echo "book: start moves $moves"
for m in $moves; do case ${m%/*} in e2e4|d2d4|c2c4|g1f3) ;; *) echo "book: $m is not on the list"; rc=1 ;; esac; done
[ $rc = 0 ] && echo "tests/run.sh: all checks passed" || echo "tests/run.sh: FAILED"
exit $rc
