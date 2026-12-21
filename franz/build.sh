#!/bin/sh
# franz/build.sh: builds the reference engine as strict C89 and runs its tests (perft, make and unmake, the search
# against LEO VII.2 node for node, the signatures); tests the assembler; assembles the counted code of DESIGN.md.
# Needs a C compiler and Python 3.   sh franz/build.sh   (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
TOOL="$HERE/../tools/asm6309"
mkdir -p "$HERE/build"
${CC:-cc} -std=c89 -pedantic -Wall -Wextra -Werror -O2 -o "$HERE/build/franz" "$HERE"/c/*.c
python3 -I -B "$HERE/tests/check.py" "$HERE/build/franz"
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
# The machine code: both forms assemble and run on the project's processor models, if they are there.
python3 -I -B "$HERE/tools/mkdata.py" | cmp - "$HERE/asm/data.inc"
for form in 0 1; do
  python3 -I -B "$TOOL/asm6309.py" -D H6309=$form -D BANKS=0 -D QUIETT=0 -D EXACT=0 "$HERE/asm/main.asm" -o "$HERE/build/m$form.bin" \
    -s "$HERE/build/m$form.sym" -l "$HERE/build/m$form.lst"
done
if [ -e "$HERE/core" ]; then
  cargo build --quiet --release --offline --manifest-path "$HERE/harness/Cargo.toml"
  RUN="${CARGO_TARGET_DIR:-$HERE/harness/target}/release/run6809"
  # shellcheck disable=SC2086
  "$HERE/build/franz" $(cat "$HERE/tests/machine-options.txt") record 0 "$HERE/tests/leo-vii2.txt" > "$HERE/build/machine.txt"
  # shellcheck disable=SC2086
  "$HERE/build/franz" $(cat "$HERE/tests/machine-options.txt") record 0 "$HERE/tests/hidden-retaker.txt" > "$HERE/build/hidden.txt"
  # every instruction alone: the assembler's clocks against the models', the HD6309 in native mode
  form=0
  for cpu in 6809 6309; do
    python3 -I -B "$HERE/tools/allops.py" $cpu > "$HERE/build/ops$cpu.asm"
    python3 -I -B "$TOOL/asm6309.py" "$HERE/build/ops$cpu.asm" -l "$HERE/build/ops$cpu.lst"
    "$RUN" "$HERE/build/m$form" clocks "$HERE/build/ops$cpu.lst"
    form=1
  done
  for form in 0 1; do
    "$RUN" "$HERE/build/m$form" perft "$HERE/../willi/tests/perftsuite.epd" 100000
    "$RUN" "$HERE/build/m$form" perft "$HERE/../willi/tests/perftsuite.epd" 100000 staged
    "$RUN" "$HERE/build/m$form" gate "$HERE/build/machine.txt" 10
    # a retaker of equal value hidden behind the capturer: three positions of the full gate the tenth part misses
    "$RUN" "$HERE/build/m$form" gate "$HERE/build/hidden.txt"
  done
else
  echo "franz: no processor model at franz/core: the machine code is assembled, not run"
fi
echo "franz: reference, assembler and counts are in order"
