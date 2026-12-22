#!/bin/sh
# Builds Karl, the chess engine for 32-bit x86, as a console program on Linux, and checks it.
#
# Karl is meant for a Pentium Pro under Windows NT 4.0. This is the same C for the same processor under Linux, where it
# can be tested without that machine: what differs under Windows is the C library, not the search.
#   - Karl has no engine sources of its own yet. It is compiled from ../willi/c and ../willi/uci, with its name set
#     here, as strict C89 for the Pentium Pro: no MMX and no SSE, which that processor lacks. The objects are searched
#     for such instructions, so a changed flag or compiler default shows;
#   - every line of its starting point, Willi III.3, in ../willi/tests/signatures.json, node for node;
#   - the UCI dialogue against Willi itself, built for this host: the same lines but for the name (test_uci.py).
# Needs Python 3, make, binutils and a C compiler with its 32-bit C library (gcc-multilib on Debian and Ubuntu).
# Products go to karl/build/ and karl/build-willi/ (not tracked).
#   sh karl/build.sh         (from anywhere)
set -eu
cd "$(dirname "$0")"
CC=${CC:-cc}
CC32=${CC32:-$CC}       # the compiler for the 32-bit build, if it is another one
NAME="Karl"             # what the program calls itself
START="Willi III.3"     # the version whose search it has
STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long"
X86="-m32 -march=pentiumpro -fno-pie -no-pie"      # code for a fixed address, as in a Windows program: one register more
WILLI="make -s -C ../willi"

$WILLI CC="$CC32" B=../karl/build CFLAGS="$X86 $STRICT -DUCI_NAME='\"$NAME\"'"
cp build/willi build/karl
objdump -d build/*.o > build/code.txt
grep -q 'elf32-i386' build/code.txt || { echo "karl: the objects are not 32-bit x86" >&2; exit 1; }
if grep -E '%[xyz]?mm[0-7]|[[:space:]]emms' build/code.txt | head -5 | grep . >&2; then
  echo "karl: the program uses MMX or SSE, which a Pentium Pro lacks" >&2
  exit 1
fi
python3 -I -B ../willi/tests/check.py build/karl default "$START" > build/check.txt || { cat build/check.txt; exit 1; }
tail -1 build/check.txt

$WILLI CC="$CC" B=../karl/build-willi CFLAGS="$STRICT"
python3 -I -B test_uci.py build/karl "$NAME" build-willi/willi "$START" > build/uci.txt || { cat build/uci.txt; exit 1; }
tail -1 build/uci.txt
echo "karl: $NAME ($(wc -c < build/karl) bytes, 32 bits) searches as $START and uses no MMX or SSE"
