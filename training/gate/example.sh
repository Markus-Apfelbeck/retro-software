#!/bin/sh
# example.sh [WORK]: the gate run on Karl (../../karl) and its network, with the small position files of example/. Seconds. Needs a C compiler and python-chess.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${1:-$HERE/work}
CC=${CC:-cc}
PYTHON=${PYTHON:-python3}

mkdir -p "$WORK"
cp -R "$HERE/../../karl" "$WORK/karl"
cd "$WORK/karl"
make -s CC="$CC" CFLAGS="-O2 -std=c89 -Wno-long-long -Wno-overlength-strings -D_DEFAULT_SOURCE -D_DARWIN_C_SOURCE" build/karl
"$CC" -O2 -DKARL_NET -Ic -I. -o ../karl_values "$HERE/karl_values.c" build/board.o build/eval.o build/eval_tuned.o build/kpk_data.o build/movegen.o build/see.o build/net.o
"$PYTHON" "$HERE/early_men.py" --positions "$HERE/example" --name "Karl" --uci build/karl -- ../karl_values
