#!/bin/sh
# Builds Karl, the chess engine for 32-bit x86, as a console program for Linux and for Windows NT 4.0, and checks both.
#
# Karl is meant for a Pentium Pro under Windows NT 4.0. The Linux build is the same C for the same processor, where it
# can be tested without that machine: what differs under Windows is the C library, not the search.
#   - Karl has no engine sources of its own yet. It is compiled from ../willi/c and ../willi/uci, with its name set
#     here, as strict C89 for the Pentium Pro: no MMX and no SSE, which that processor lacks. The objects are searched
#     for such instructions, so a changed flag or compiler default shows;
#   - every line of its starting point, Willi III.3, in ../willi/tests/signatures.json, node for node;
#   - the UCI dialogue against Willi itself, built for this host: the same lines but for the name (test_uci.py);
#   - if the cross compiler is installed (gcc-mingw-w64-i686), karl.exe: the system's calls come from win32/, and the
#     program may import only the functions named in win32/imports.txt, all of which NT 4.0 has. CI runs karl.exe on a
#     Windows of today against the same signatures and Willi's recorded dialogue.
# Needs Python 3, make, binutils and a C compiler with its 32-bit C library (gcc-multilib on Debian and Ubuntu).
# KARL_REQUIRE_MINGW=1 (as in CI) makes a missing cross compiler an error instead of a note.
# Products go to karl/build/, karl/build-willi/ and karl/build-win/ (not tracked).
#   sh karl/build.sh         (from anywhere)
set -eu
cd "$(dirname "$0")"
CC=${CC:-cc}
CC32=${CC32:-$CC}       # the compiler for the 32-bit build, if it is another one
NAME="Karl"             # what the program calls itself
START="Willi III.3"     # the version whose search it has
# _DEFAULT_SOURCE: in strict C89 glibc's signal() is System V's, whose handler serves once; the second SIGUSR1 would
# end the program
STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long -D_DEFAULT_SOURCE"
X86="-m32 -march=pentiumpro -fno-pie -no-pie"      # code for a fixed address, as in the Windows program: one register more
SETNAME="-DUCI_NAME='\"$NAME\"'"
WILLI="make -s -C ../willi"

no_mmx() {      # no_mmx BUILD_DIR FORMAT [OBJDUMP]: the objects are 32-bit x86 without MMX and SSE
  "${3:-objdump}" -d "$1"/*.o > "$1/code.txt"
  grep -q "$2" "$1/code.txt" || { echo "karl: the objects of $1 are not $2" >&2; exit 1; }
  if grep -E '%[xyz]?mm[0-7]|[[:space:]]emms' "$1/code.txt" | head -5 | grep . >&2; then
    echo "karl: $1 uses MMX or SSE, which a Pentium Pro lacks" >&2
    exit 1
  fi
}

$WILLI CC="$CC32" B=../karl/build CFLAGS="$X86 $STRICT $SETNAME"
cp build/willi build/karl
no_mmx build elf32-i386
python3 -I -B ../willi/tests/check.py build/karl default "$START" > build/check.txt || { cat build/check.txt; exit 1; }
tail -1 build/check.txt

$WILLI CC="$CC" B=../karl/build-willi CFLAGS="$STRICT"
python3 -I -B test_uci.py build/karl "$NAME" build-willi/willi "$START" build/dialogue.txt > build/uci.txt || { cat build/uci.txt; exit 1; }
tail -1 build/uci.txt
echo "karl: $NAME ($(wc -c < build/karl) bytes, 32 bits) searches as $START and uses no MMX or SSE"

MINGW=i686-w64-mingw32
if command -v $MINGW-gcc > /dev/null 2>&1; then
  W=build-win
  mkdir -p $W
  FLAGS="-march=pentiumpro -O2 -std=gnu89 -Wall -Wextra -Werror -Wno-long-long"
  $MINGW-gcc $FLAGS -Iwin32 -c win32/system.c -o $W/system.o
  $WILLI CC=$MINGW-gcc B=../karl/$W CFLAGS="$FLAGS -I../karl/win32 $SETNAME" ASMOBJS=../karl/$W/system.o
  # 8 MB of stack instead of 1: a frame of the search is large, and it may go more than 100 plies deep
  $MINGW-gcc -s -Wl,--stack,8388608 -Wl,--major-os-version=4,--minor-os-version=0 \
    -Wl,--major-subsystem-version=4,--minor-subsystem-version=0 -Wl,--no-insert-timestamp -o $W/karl.exe $W/*.o
  no_mmx $W pe-i386 $MINGW-objdump
  python3 -I -B win32/imports.py $MINGW-objdump $W/karl.exe win32/imports.txt
elif [ "${KARL_REQUIRE_MINGW:-0}" = 1 ]; then
  echo "karl: the Windows program needs $MINGW-gcc" >&2
  exit 1
else
  echo "karl: no $MINGW-gcc; the Windows program was not built"
fi
