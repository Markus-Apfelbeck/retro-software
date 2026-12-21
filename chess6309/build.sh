#!/bin/sh
# chess6309/build.sh: builds the reference engine as strict C89 and runs its tests (perft, make and unmake, the search
# against LEO VII.2 node for node, the signatures); tests the assembler; assembles the counted code of DESIGN.md.
# Needs a C compiler and Python 3.   sh chess6309/build.sh   (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
TOOL="$HERE/../tools/asm6309"
mkdir -p "$HERE/build"
${CC:-cc} -std=c89 -pedantic -Wall -Wextra -Werror -O2 -o "$HERE/build/chess6309" "$HERE"/c/*.c
python3 -I -B "$HERE/tests/check.py" "$HERE/build/chess6309"
python3 -I -B -m unittest discover -s "$TOOL"
for f in engine machine; do
  python3 -I -B "$TOOL/asm6309.py" "$HERE/counts/$f.asm" --cycles > "$HERE/build/$f.cycles"
done
python3 -I -B "$HERE/counts/estimate.py" > "$HERE/build/estimate.md"
# DESIGN.md carries the estimate; it must be the one the counts give.
python3 -I -B -c '
import sys
table, design = (open(p, encoding="utf-8").read().strip() for p in sys.argv[1:])
sys.exit(0 if table in design else "DESIGN.md: section 6 is not what counts/estimate.py prints")
' "$HERE/build/estimate.md" "$HERE/DESIGN.md"
echo "chess6309: reference, assembler and counts are in order"
