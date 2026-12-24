#!/bin/sh
# The host tests of CalcSim Chess DS90 (dchess); they need a C compiler and Python, not the DS90:
#   1. the unit tests (test_dchess.c) with Willi's C in the DS90's configuration (-DDNIX);
#   2. the ReGIS streams that regis.py also writes, compared byte for byte: the sizes and times
#      on the VT340 were measured with regis.py's bytes;
#   3. the 256-character D-NIX console line: no shell command from the program, and every line of
#      the D-NIX build script and the usage line below it;
#   4. dchess.c builds here (its D-NIX termio branch) and plays on a pseudo-terminal (pty_test.py):
#      line settings, a move, quit, the settings restored.
# usage: sh ds90/tests/run.sh [OUT]      (OUT: the build directory, default willi/build-ds90host)
set -e
HERE=$(cd "$(dirname "$0")/.." && pwd)
WILLI=$(dirname "$HERE")
OUT=${1:-$WILLI/build-ds90host}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
mkdir -p "$OUT/ref" "$OUT/got"
CC=${CC:-cc}
CFLAGS="-O1 -Wall -Wno-unused-function -DDNIX -I$WILLI/c -I$HERE"
ENGINE=
for f in board movegen perft see eval eval_tuned net kpk_data tt search; do ENGINE="$ENGINE $WILLI/c/$f.c"; done
DCHESS="$HERE/regis.c $HERE/san.c $HERE/game.c"
fail=0

echo "== build"
$CC $CFLAGS -o "$OUT/test_dchess" "$HERE/tests/test_dchess.c" $DCHESS $ENGINE 2>"$OUT/build.log" || { cat "$OUT/build.log"; exit 1; }
$CC $CFLAGS -o "$OUT/dchess-host" "$HERE/dchess.c" $DCHESS $ENGINE 2>"$OUT/build-dchess.log" || { cat "$OUT/build-dchess.log"; exit 1; }
grep -i "warning" "$OUT/build.log" "$OUT/build-dchess.log" | grep "/ds90/" && { echo "FAIL warnings in dchess"; fail=1; }

echo "== unit tests"
"$OUT/test_dchess" || fail=1

echo "== ReGIS streams against regis.py"
"$OUT/test_dchess" emit "$OUT/got"
R="python3 -I -B $HERE/tests/regis.py"
$R load > "$OUT/ref/load.rg"
$R full "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" > "$OUT/ref/full.rg"
$R move "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" e2e4 > "$OUT/ref/move-e2e4.rg"
$R move "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1" e7e5 > "$OUT/ref/move-e7e5.rg"
$R move "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1" e1g1 > "$OUT/ref/move-castle-k.rg"
$R move "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1" e8c8 > "$OUT/ref/move-castle-q.rg"
$R move "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1" e5d6 > "$OUT/ref/move-ep.rg"
$R move "4k3/8/8/8/3pP3/8/8/4K3 b - e3 0 1" d4e3 > "$OUT/ref/move-ep-black.rg"
$R move "4k3/P7/8/8/8/8/8/4K3 w - - 0 1" a7a8q > "$OUT/ref/move-promo.rg"
$R move "rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 2" e4d5 > "$OUT/ref/move-capture.rg"
for f in "$OUT"/ref/*.rg; do
	n=$(basename "$f")
	if cmp -s "$f" "$OUT/got/$n"; then echo "ok   $n identical ($(wc -c < "$f") bytes)"; else echo "FAIL $n differs"; fail=1; fi
done

echo "== the 256-character console line"
if grep -n -E '\b(system|popen|execl|execv|execlp|execvp)[[:space:]]*\(' "$HERE"/*.c | grep -v -E '^[^:]*:[0-9]+:[[:space:]]*(/\*|\*)'; then echo "FAIL a shell command in dchess"; fail=1; else echo "ok   no system/popen/exec in dchess"; fi
for f in "$HERE"/build.sh; do
	long=$(awk 'length($0) > 200 { print FILENAME ":" FNR ": " length($0) }' "$f")
	if [ -n "$long" ]; then echo "FAIL lines over 200 characters: $long"; fail=1; else echo "ok   $(basename "$f"): every line under 200 characters"; fi
done
u=$("$OUT/dchess-host" -x 2>&1 | head -1 | wc -c)
if [ "$u" -lt 200 ]; then echo "ok   the usage line is $u characters"; else echo "FAIL usage line $u characters"; fail=1; fi

echo "== on a pseudo-terminal (the termio branch, as on D-NIX)"
timeout -k 5 120 python3 -I "$HERE/tests/pty_test.py" "$OUT/dchess-host" || fail=1

[ $fail = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fail
