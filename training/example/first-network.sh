#!/bin/sh
# first-network.sh [GAMES [WORK]]: the whole way from nothing to a network that plays, small enough for any PC with a C compiler.
#
# 1. Karl (../../karl), with the hand-made evaluation it had before its first network, plays GAMES short games against itself.
# 2. The quiet positions of these games become training records, each with the search's score and the game's result.
# 3. A network of 16 sums learns to foretell score and result together.
# 4. Karl is built with this network and plays 200 games against its teacher.
#
# With the default of 8,000 games this took three to nine minutes on one core of a modern computer. The network then scored 47.0 % in 200 games against its
# teacher on one computer and 42.8 % on another: the compiler changes the last digits of a training, and 200 games leave 6 to 7 points open. It shows how the parts fit together. It does not make a strong
# network: the one that Karl I NN16 plays with was taught by 350,000 games searched four plies deeper.
set -eu
GAMES=${1:-8000}
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${2:-$HERE/work}
CC=${CC:-cc}
FLAGS="-O2 -std=c89 -Wno-long-long -Wno-overlength-strings -D_DEFAULT_SOURCE -D_DARWIN_C_SOURCE"
DEPTH=4

mkdir -p "$WORK"
cd "$WORK"
cp -R "$HERE/../../karl" teacher
cp -R "$HERE/../../karl" pupil
make -s -C teacher CC="$CC" CFLAGS="$FLAGS" NET= build/karl build/netdata

echo "1. $GAMES games of depth $DEPTH"
# An opening is 8 or 9 random plies, kept when a search of depth 6 calls it level within 100 centipawns.
teacher/build/netdata openings 1 0 "$GAMES" 6 100 > openings.txt
teacher/build/netdata games openings.txt 0 "$GAMES" "$DEPTH" > games.txt

echo "2. positions"
teacher/build/netdata positions records.bin < games.txt

echo "3. training"
"$CC" -O3 -std=gnu99 -o nettrain teacher/tools/nettrain.c -lm
./nettrain records.bin 1 pupil/net/weights.h 60

echo "4. the pupil against its teacher"
make -s -C pupil CC="$CC" CFLAGS="$FLAGS" build/karl build/netdata
teacher/build/netdata openings 2 0 100 6 100 > match-openings.txt
# netdata gives the other program three settings in turn and changes colours every third line. So that every opening is played once with each colour, and
# by the teacher as it is, each stands six times in the file, and the first and the fourth of the six are played.
awk '{ for (i = 0; i < 6; i++) print }' match-openings.txt > match-lines.txt
i=0
: > match.txt
while [ $i -lt 600 ]; do
    pupil/build/netdata games match-lines.txt $i 1 "$DEPTH" teacher/build/karl >> match.txt
    i=$((i + 3))
done
# Field 2 is the result for White in half points; the pupil has White in the lines with an even multiple of three.
awk '{ s = $1 / 3 % 2 ? 2 - $2 : $2; if (s == 2) w++; else if (s == 1) d++; else l++; p += s; n += 2 }
     END { printf "the pupil: %d wins, %d draws, %d losses, %.1f %%. 200 games leave an uncertainty of about 6 points to each side.\n", w, d, l, 100 * p / n }' match.txt
