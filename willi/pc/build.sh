#!/bin/sh
# Builds Willi as a 32-bit console program for the PC, on Linux, and checks it against its version's signatures.
#
# The program is meant for a Pentium Pro under Windows NT 4.0. This is the same C for the same processor under Linux,
# where it can be tested without that machine: what differs under Windows is the C library, not the search.
#   - the engine and its command-line program, as strict C89, for the Pentium Pro: no MMX and no SSE, which that
#     processor lacks. The objects are searched for such instructions, so a changed flag or compiler default shows;
#   - every line of the version in tests/signatures.json, node for node (tests/check.py);
#   - the UCI dialogue against the 64-bit build of the same sources, line for line (pc/test_uci.py).
# Needs Python 3, make, binutils and a C compiler with its 32-bit C library (gcc-multilib on Debian and Ubuntu).
# Products go to willi/build-pc/ and willi/build-pc-host/ (not tracked).
#   sh willi/pc/build.sh         (from anywhere)
set -eu
cd "$(dirname "$0")/.."
CC=${CC:-cc}
CC32=${CC32:-$CC}       # the compiler for the 32-bit build, if it is another one
VERSION="Willi III.3"   # the full profile's version; moves with the engine
STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long"

make -s CC="$CC32" B=build-pc CFLAGS="-m32 -march=pentiumpro $STRICT"
objdump -d build-pc/*.o > build-pc/code.txt
grep -q 'elf32-i386' build-pc/code.txt || { echo "willi/pc: the objects are not 32-bit x86" >&2; exit 1; }
if grep -E '%[xyz]?mm[0-7]|[[:space:]]emms' build-pc/code.txt | head -5 | grep . >&2; then
  echo "willi/pc: the program uses MMX or SSE, which a Pentium Pro lacks" >&2
  exit 1
fi
python3 -I -B tests/check.py build-pc/willi default "$VERSION" > build-pc/check.txt || { cat build-pc/check.txt; exit 1; }
tail -1 build-pc/check.txt

make -s CC="$CC" B=build-pc-host CFLAGS="$STRICT"
python3 -I -B pc/test_uci.py build-pc/willi build-pc-host/willi "$VERSION" > build-pc/uci.txt || { cat build-pc/uci.txt; exit 1; }
tail -1 build-pc/uci.txt
echo "willi/pc: the 32-bit console program ($(wc -c < build-pc/willi) bytes) searches as $VERSION and uses no MMX or SSE"
