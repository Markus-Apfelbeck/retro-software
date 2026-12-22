#!/bin/sh
# Builds Willi as a 32-bit console program for the PC, for Linux and for Windows NT 4.0, and checks both.
#
# The program is meant for a Pentium Pro under Windows NT 4.0. The Linux build is the same C for the same processor,
# where it can be tested without that machine: what differs under Windows is the C library, not the search.
#   - the engine and its command-line program, as strict C89, for the Pentium Pro: no MMX and no SSE, which that
#     processor lacks. The objects are searched for such instructions, so a changed flag or compiler default shows;
#   - every line of the version in tests/signatures.json, node for node (tests/check.py);
#   - the UCI dialogue against the 64-bit build of the same sources, line for line (pc/test_uci.py).
#   - if the cross compiler is installed (gcc-mingw-w64-i686), willi.exe: the system's calls come from pc/win32/, and
#     the program may import only the functions named in pc/win32/imports.txt, all of which NT 4.0 has. CI runs
#     willi.exe on a Windows of today against the same signatures and the recorded dialogue.
# Needs Python 3, make, binutils and a C compiler with its 32-bit C library (gcc-multilib on Debian and Ubuntu).
# WILLI_REQUIRE_MINGW=1 (as in CI) makes a missing cross compiler an error instead of a note.
# Products go to willi/build-pc/, willi/build-pc-host/ and willi/build-pc-win/ (not tracked).
#   sh willi/pc/build.sh         (from anywhere)
set -eu
cd "$(dirname "$0")/.."
CC=${CC:-cc}
CC32=${CC32:-$CC}       # the compiler for the 32-bit build, if it is another one
VERSION="Willi III.3"   # the full profile's version; moves with the engine
# _DEFAULT_SOURCE: in strict C89 glibc's signal() is System V's, whose handler serves once; the second SIGUSR1 would
# end the program
STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long -D_DEFAULT_SOURCE"

no_mmx() {      # no_mmx BUILD_DIR FORMAT: the objects are 32-bit x86 without MMX and SSE
  "${3:-objdump}" -d "$1"/*.o > "$1/code.txt"
  grep -q "$2" "$1/code.txt" || { echo "willi/pc: the objects of $1 are not $2" >&2; exit 1; }
  if grep -E '%[xyz]?mm[0-7]|[[:space:]]emms' "$1/code.txt" | head -5 | grep . >&2; then
    echo "willi/pc: $1 uses MMX or SSE, which a Pentium Pro lacks" >&2
    exit 1
  fi
}

make -s CC="$CC32" B=build-pc CFLAGS="-m32 -march=pentiumpro $STRICT"
no_mmx build-pc elf32-i386
python3 -I -B tests/check.py build-pc/willi default "$VERSION" > build-pc/check.txt || { cat build-pc/check.txt; exit 1; }
tail -1 build-pc/check.txt

make -s CC="$CC" B=build-pc-host CFLAGS="$STRICT"
python3 -I -B pc/test_uci.py build-pc/willi build-pc-host/willi "$VERSION" build-pc/dialogue.txt > build-pc/uci.txt || { cat build-pc/uci.txt; exit 1; }
tail -1 build-pc/uci.txt
echo "willi/pc: the 32-bit console program ($(wc -c < build-pc/willi) bytes) searches as $VERSION and uses no MMX or SSE"

MINGW=i686-w64-mingw32
if command -v $MINGW-gcc > /dev/null 2>&1; then
  W=build-pc-win
  mkdir -p $W
  FLAGS="-march=pentiumpro -O2 -std=gnu89 -Wall -Wextra -Werror -Wno-long-long -Ipc/win32"
  $MINGW-gcc $FLAGS -c pc/win32/system.c -o $W/system.o
  # 8 MB of stack instead of 1: a frame of the search is large, and it may go more than 100 plies deep
  make -s CC=$MINGW-gcc B=$W CFLAGS="$FLAGS" ASMOBJS=$W/system.o CODEMODEL=
  $MINGW-gcc -s -Wl,--stack,8388608 -Wl,--major-os-version=4,--minor-os-version=0 \
    -Wl,--major-subsystem-version=4,--minor-subsystem-version=0 -Wl,--no-insert-timestamp -o $W/willi.exe $W/*.o
  no_mmx $W pe-i386 $MINGW-objdump
  python3 -I -B pc/win32/imports.py $MINGW-objdump $W/willi.exe pc/win32/imports.txt
elif [ "${WILLI_REQUIRE_MINGW:-0}" = 1 ]; then
  echo "willi/pc: the Windows program needs $MINGW-gcc" >&2
  exit 1
else
  echo "willi/pc: no $MINGW-gcc; the Windows program was not built"
fi
