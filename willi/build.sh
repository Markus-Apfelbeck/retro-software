#!/bin/sh
# Builds Willi, the 68k chess engine, on the host and checks it against its version's signatures:
#   - the public-text rules (tools/lint_public.py, with its self-test);
#   - the generated files are the generators' output, byte for byte: both 68k routine sets and
#     m68k/layout.h (m68k/gen/gen_asm68k.py), the late-move-reduction table (tools/gen_lmr.py)
#     and the KPK bitbase (tools/kpkgen.py, tools/kpk_c.py);
#   - the C as strict C89, in the default configuration and in the DIAB DS90's (-DDNIX);
#   - each build against tests/signatures.json: bench positions to fixed depths, the perft suite,
#     the tree self-test and the search's A/B test, node for node;
#   - if GNU as for m68k is installed (binutils-m68k-linux-gnu), both routine sets assemble.
# Needs Python 3, make and a C compiler. Products go to willi/build*/ (not tracked).
#   sh willi/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
CC=${CC:-cc}

python3 -I -B tools/lint_public.py --self-test > /dev/null
mkdir -p build
python3 -I -B tools/lint_public.py > build/lint.txt || { cat build/lint.txt; exit 1; }

G=build/gen
mkdir -p "$G/kpk"
python3 -I -B m68k/gen/gen_asm68k.py --out "$G"
for set in 68020-040 68000; do
  for f in m68k/$set/*.s; do cmp "$f" "$G/$set/$(basename "$f")"; done
  [ "$(ls m68k/$set | wc -l)" = "$(ls "$G/$set" | wc -l)" ] || { echo "willi: $set: file sets differ" >&2; exit 1; }
done
cmp m68k/layout.h "$G/layout.h"
python3 -I -B tools/gen_lmr.py > "$G/lmr.h" && cmp c/lmr.h "$G/lmr.h"
python3 -I -B tools/kpkgen.py "$G/kpk" > /dev/null && python3 -I -B tools/kpk_c.py "$G/kpk" "$G/kpk_data.c"
cmp c/kpk_data.c "$G/kpk_data.c"

STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror"
make -s CC="$CC" B=build CFLAGS="$STRICT -Wno-long-long"
make -s CC="$CC" B=build-dnix CFLAGS="$STRICT -DDNIX"
python3 -I -B tests/check.py build/willi default > build/check-default.txt || { cat build/check-default.txt; exit 1; }
python3 -I -B tests/check.py build-dnix/willi dnix > build-dnix/check-dnix.txt || { cat build-dnix/check-dnix.txt; exit 1; }
tail -1 build/check-default.txt
tail -1 build-dnix/check-dnix.txt

if command -v m68k-linux-gnu-as > /dev/null 2>&1; then
  mkdir -p build/gas
  for f in m68k/68020-040/*.s; do
    m68k-linux-gnu-as --register-prefix-optional -m68040 -o "build/gas/$(basename "$f" .s)-040.o" "$f"
  done
  for f in m68k/68000/*.s; do
    b=$(basename "$f" .s)
    python3 -I -B m68k/gen/dnix2gas.py "$f" > "build/gas/$b-000.s"
    m68k-linux-gnu-as --register-prefix-optional -m68000 -o "build/gas/$b-000.o" "build/gas/$b-000.s"
  done
  echo "willi: both 68k routine sets assemble with $(m68k-linux-gnu-as --version | head -1)"
else
  echo "willi: GNU as for m68k not installed; the routine sets were not assembled"
fi
echo "Willi: the generated files are current, and both configurations reproduce their signatures"
