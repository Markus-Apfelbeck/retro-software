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
# The machine code: both forms assemble; the form for the 68B09E runs on the project's processor model, if it is there.
python3 -I -B "$HERE/tools/mkdata.py" | cmp - "$HERE/asm/data.inc"
for form in 0 1; do
  python3 -I -B "$TOOL/asm6309.py" -D H6309=$form "$HERE/asm/main.asm" -o "$HERE/build/m$form.bin" \
    -s "$HERE/build/m$form.sym" -l "$HERE/build/m$form.lst"
done
if [ -e "$HERE/core" ]; then
  cargo build --quiet --release --offline --manifest-path "$HERE/harness/Cargo.toml"
  RUN="${CARGO_TARGET_DIR:-$HERE/harness/target}/release/run6809"
  # shellcheck disable=SC2086
  "$HERE/build/chess6309" $(cat "$HERE/tests/machine-options.txt") record 0 "$HERE/tests/leo-vii2.txt" > "$HERE/build/machine.txt"
  "$RUN" "$HERE/build/m0" perft "$HERE/../willi/tests/perftsuite.epd" 100000
  "$RUN" "$HERE/build/m0" perft "$HERE/../willi/tests/perftsuite.epd" 100000 staged
  "$RUN" "$HERE/build/m0" gate "$HERE/build/machine.txt" 10
else
  echo "chess6309: no processor model at chess6309/core: the machine code is assembled, not run"
fi
echo "chess6309: reference, assembler and counts are in order"
