#!/bin/sh
# teach-on.sh [WORK]: a finished network is taught on, from its own search's positions to a match, in minutes on any PC with a C compiler.
#
# first-network.sh has to have run before it: its pupil is the finished network here, its rows are the rows the network was made from, its teacher is the
# teacher. Then
# 1. the pupil plays against itself, and positions at which its search asked the network are kept;
# 2. the teacher scores them, one ply deeper than it had played; those with a quiet best move stay;
# 3. the pupil is taught on, half old rows and half new ones; and beside it, with the old rows alone, the TWIN;
# 4. finished networks at two lengths each;
# 5. every one of them plays the pupil on the same openings.
# It shows how the parts fit together, and it plays everything, also what the programs warn of: with so few old rows the twin learns by heart, and twin-16
# is stretched beyond what was learnt. In earnest neither would be played. The matches are at equal depth, not at equal time. With 2,000 games a network only a gain of some 20 Elo and more is found.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${1:-$HERE/work}
GAMES=${GAMES:-1500}
ONE_IN=${ONE_IN:-800}
PAIRS=${PAIRS:-1000}
STEPS=${STEPS:-600}
CC=${CC:-cc}
PYTHON=${PYTHON:-python3}
FLAGS="-O2 -std=c89 -Wno-long-long -Wno-overlength-strings -D_DEFAULT_SOURCE -D_DARWIN_C_SOURCE"
DEPTH=4
cd "$WORK"
[ -f records.bin ] && [ -f pupil/net/weights.h ] || { echo "run first-network.sh first"; exit 1; }

echo "1. positions the pupil's own search asks about"
mkdir -p asker && cp -R pupil/. asker/
awk '/return net_out\(b\);/ { print "    { extern void asked(const Board *); asked(b); }" } { print }' pupil/net/net.c > asker/net/net.c
echo "void asked(const void *b) { (void)b; }" > asker/none.c; mkdir -p asker/hooked; "$CC" -c -o asker/hooked/none.o asker/none.c      # for the programs that ask nobody
make -s -C asker B=hooked CC="$CC" CFLAGS="$FLAGS" hooked/netdata EXTRAOBJS=hooked/none.o
"$CC" $FLAGS -std=gnu99 -DKARL_NET -Iasker/c -Iasker -o ask "$HERE/../rows/asked.c" $(ls asker/hooked/*.o | grep -v -e uci -e main -e input -e none)
teacher/build/netdata openings 3 0 "$GAMES" 6 100 > ask-openings.txt
./ask ask-openings.txt 0 "$GAMES" "$DEPTH" "$ONE_IN" asked.bin

echo "2. their scores"
"$CC" -O2 -std=gnu99 -o score-rows "$HERE/../rows/score-rows.c"
./score-rows teacher/build/karl "depth $((DEPTH + 1))" asked.bin new.bin

echo "3. teaching on, and the twin"
T="$HERE/../trainers"
N="-DNET=\"$PWD/pupil/net/weights.h\""
"$CC" -O3 -march=native -ffast-math -std=gnu99 -w "$N" -o teach-on "$T/teach-on.c" -lm
"$CC" -O3 -march=native -ffast-math -std=gnu99 -w "$N" -o finish-net "$T/finish-net.c" -lm
"$CC" -O2 -std=gnu99 -w "$N" -o net-check "$T/net-check.c" -lm
pupil/build/netdata evals 8 < records.bin > values.bin
./net-check records.bin 8 values.bin
./net-check records.bin 8 values.bin plant
for s in 1 2; do
    ./teach-on records.bin new.bin $s both-$s.raw "$STEPS"
    ./teach-on records.bin - $s twin-$s.raw "$STEPS"
done

echo "4. finished networks"
./finish-net records.bin both 8,16 both-1.raw both-2.raw
./finish-net records.bin twin 8,16 twin-1.raw twin-2.raw

echo "5. the matches"
teacher/build/netdata openings 4 0 "$PAIRS" 6 100 > arms-openings.txt
awk '{ for (i = 0; i < 6; i++) print }' arms-openings.txt > arms-lines.txt     # as in first-network.sh: of six lines the first and the fourth are played
for a in both-8 both-16 twin-8 twin-16; do
    mkdir -p "arm-$a" && cp -R pupil/. "arm-$a/" && cp "$a.h" "arm-$a/net/weights.h"
    make -s -C "arm-$a" B=new CC="$CC" CFLAGS="$FLAGS" new/karl new/netdata
    "$CC" -O2 -std=gnu99 -w "-DNET=\"$PWD/$a.h\"" -o "check-$a" "$T/net-check.c" -lm
    "arm-$a/new/netdata" evals 8 < records.bin > values.bin
    "./check-$a" records.bin 8 values.bin
    : > "games-$a.txt"
    i=0
    while [ $i -lt $((PAIRS * 6)) ]; do
        "arm-$a/new/netdata" games arms-lines.txt $i 1 "$DEPTH" pupil/build/karl >> "games-$a.txt"
        i=$((i + 3))
    done
    awk '{ black = $1 / 3 % 2; print int($1 / 6), black ? 2 - $2 : $2, black ? "b" : "w" }' "games-$a.txt" > "pairs-$a.txt"      # opening, half points and colour of the new network
done
"$PYTHON" "$HERE/../gate/arms.py" both-8=pairs-both-8.txt both-16=pairs-both-16.txt twin-8=pairs-twin-8.txt twin-16=pairs-twin-16.txt --less both-16,twin-16
