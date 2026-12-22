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
# the referee of match/: a mate, a repetition, a move after the end
printf '%s\n' 'f2f3 e7e5 g2g4 d8h4' 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8' | "$HERE/build/franz" referee | cut -f 1 > "$HERE/build/referee.cut"
printf '0-1 mate\n1/2-1/2 repetition\n' | cmp - "$HERE/build/referee.cut"
if echo 'f2f3 e7e5 g2g4 d8h4 a2a3' | "$HERE/build/franz" referee > /dev/null; then echo "franz: the referee lets a game go on after mate"; exit 1; fi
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
# The program: both forms as a cartridge for the Color Computer 3. CARTRIDGE_UPPER_FIRST=1 writes the half for $C000 first (mkcart.py).
python3 -I -B "$HERE/tools/mkscreen.py" | cmp - "$HERE/asm/screen.inc"
python3 -I -B "$HERE/tools/mkscreen.py" pictures | cmp - "$HERE/asm/pictures.asm"
python3 -I -B "$TOOL/asm6309.py" "$HERE/asm/pictures.asm" -o "$HERE/build/pictures.bin" -s "$HERE/build/pictures.sym"
python3 -I -B "$TOOL/asm6309.py" "$HERE/asm/boot.asm" -o "$HERE/build/boot.bin" -s "$HERE/build/boot.sym"
python3 -I -B "$TOOL/asm6309.py" "$HERE/asm/standin.asm" -o "$HERE/build/standin.rom"
for part in loader disk; do
  python3 -I -B "$TOOL/asm6309.py" "$HERE/asm/$part.asm" -o "$HERE/build/$part.bin" -s "$HERE/build/$part.sym"
done
for form in 0 1; do
  python3 -I -B "$TOOL/asm6309.py" -D H6309=$form -D BANKS=0 -D QUIETT=0 -D EXACT=0 "$HERE/asm/coco.asm" -o "$HERE/build/coco$form.bin" \
    -s "$HERE/build/coco$form.sym" -l "$HERE/build/coco$form.lst"
  python3 -I -B "$HERE/tools/mkcart.py" ${CARTRIDGE_UPPER_FIRST:+--upper-first} "$HERE/build/boot" "$HERE/build/coco$form" "$HERE/build/pictures" "$HERE/build/coco$form.rom"
done
python3 -I -B "$HERE/tools/mkdisk.py" "$HERE/build" "$HERE/build/chess.dsk"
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
  # the open options, each form against the reference with the same options: H6309, BANKS, QUIETT, EXACT
  for v in "1 32 1 0 banks=32 quiet-table" "0 4 1 0 banks=4 quiet-table" "1 32 0 1 banks=32 exact-blend"; do
    # shellcheck disable=SC2086
    set -- $v
    python3 -I -B "$TOOL/asm6309.py" -D H6309="$1" -D BANKS="$2" -D QUIETT="$3" -D EXACT="$4" "$HERE/asm/main.asm" -o "$HERE/build/option.bin" \
      -s "$HERE/build/option.sym"
    # shellcheck disable=SC2046
    "$HERE/build/franz" $(sed 's/two-banks//' "$HERE/tests/machine-options.txt") "$5" "$6" record 0 "$HERE/tests/leo-vii2.txt" > "$HERE/build/option.txt"
    "$RUN" "$HERE/build/option" gate "$HERE/build/option.txt" 40
  done
else
  echo "franz: no processor model at franz/core: the machine code is assembled, not run"
fi
# The program on the project's Color Computer 3, if it is there: whole games and set positions, refereed by the reference engine.
# COCO3_ROM names the machine's own 32 KB ROM, if there is one: the cartridge is then started by it as well.
# COCO3_DISK_ROM, that of the disk interface, adds the disk version.
if [ -e "$HERE/core3" ]; then
  cargo build --quiet --release --offline --manifest-path "$HERE/screen/Cargo.toml"
  python3 -I -B "$HERE/tests/screen.py" "${CARGO_TARGET_DIR:-$HERE/screen/target}/release/cocoscreen" "$HERE/build" ${COCO3_ROM:+"$COCO3_ROM"}
  if [ -n "${COCO3_ROM:-}" ] && [ -n "${COCO3_DISK_ROM:-}" ]; then
    python3 -I -B "$HERE/tests/disk.py" "${CARGO_TARGET_DIR:-$HERE/screen/target}/release/cocoscreen" "$HERE/build" "$COCO3_ROM" "$COCO3_DISK_ROM"
  else
    echo "franz: no ROMs of the machine and its disk interface named: the disk version is built, not run"
  fi
else
  echo "franz: no Color Computer 3 at franz/core3: the program is assembled, not run"
fi
echo "franz: reference, assembler and counts are in order"
