#!/bin/sh
# Builds the Amiga start files from their sources and compares them with the published ones, then tests the library's
# arithmetic on the host. Needs Python 3, gcc with libquadmath, and gcc and binutils for m68k-linux-gnu.
# The published files are Debian 13's GCC 14.2.0-19 and binutils 2.44. Another compiler writes other code: the build then says
# so and compares nothing. AMIGA_REQUIRE_SAME=1 (as in CI) makes that an error.
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -r "$out"' EXIT
python3 -I -B hunk.py "$out/DataCache" datacache/datacache.c
python3 -I -B hunk.py "$out/EnvInRam" envinram/envinram.c
python3 -I -B hunk.py "$out/CopyDrawer" copydrawer/copydrawer.c
python3 -I -B mathtrans/constants.py > "$out/constants.h"
cmp "$out/constants.h" mathtrans/constants.h
python3 -I -B hunk.py --cpu=-m68020 "$out/mathtrans.library" mathtrans/start.s mathtrans/mathtrans.c
sha256sum -c SHA256SUMS
gcc=$(m68k-linux-gnu-gcc --version | head -1)
as=$(m68k-linux-gnu-as --version | head -1)
if [ "$gcc" = 'm68k-linux-gnu-gcc (Debian 14.2.0-19) 14.2.0' ] && [ "$as" = 'GNU assembler (GNU Binutils for Debian) 2.44' ]; then
  cmp "$out/DataCache" datacache/DataCache
  cmp "$out/EnvInRam" envinram/EnvInRam
  cmp "$out/CopyDrawer" copydrawer/CopyDrawer
  cmp "$out/mathtrans.library" mathtrans/mathtrans.library
  echo "amiga: the four files are the published ones, byte for byte"
else
  echo "amiga: built with $gcc, $as; the published files are GCC 14.2.0-19 and binutils 2.44 of Debian 13: not compared" >&2
  [ -z "${AMIGA_REQUIRE_SAME:-}" ] || exit 1
fi
cc -O2 -w -o "$out/accuracy" mathtrans/tests/accuracy.c -lquadmath
"$out/accuracy" 200000
