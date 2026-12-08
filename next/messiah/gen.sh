#!/bin/sh
# Makes the generated sources of Messiah.app on any host (Python 3, standard library) and checks them against
# GENERATED.sha256: the movements' message tables, the DSP's memory layout, the stage map and the finale's rings.
# These are the files the build in the guest (README, "Build it") compiles next to the hand-written sources.
#   sh next/messiah/gen.sh [OUT]       (from the repository root or this folder; OUT keeps the files)
#   UPDATE=1 sh next/messiah/gen.sh    rewrites GENERATED.sha256
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
S="$ROOT/shared/messiah-score"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
OUT=${1:-$TMP/out}
mkdir -p "$OUT" "$TMP/ev" "$TMP/app"
export PYTHONHASHSEED=0
# the score events, as the C64 and MSX2+ demos read them (the shared demo-score), and BWV 244/68
python3 "$S/demo-score/events.py" for_unto_us "$S/src-nsceaux/AMchorus" "$TMP/ev/for_unto_us.events.json" > /dev/null
python3 "$S/demo-score/events.py" pifa "$S/src-nsceaux/ANpifa" "$TMP/ev/pifa.events.json" > /dev/null
python3 "$S/demo-score/events.py" glory "$S/src-nsceaux/ASchorus" "$TMP/ev/glory.events.json" > /dev/null
python3 "$S/demo-score/events.py" rejoice "$S/src-nsceaux/ATairSoprano" "$TMP/ev/rejoice.events.json" > /dev/null
python3 "$S/demo-score/events.py" chorale_bwv245 - "$TMP/ev/chorale.events.json" > /dev/null
python3 "$HERE/score/bwv244_68.py" "$TMP/ev/bwv244_68.json" > /dev/null
# the app's tables: movements.h, movements.c, layout.inc (gen_movements.py writes into its working folder)
cp "$HERE"/app/Messiah/*.py "$TMP/app/"
(cd "$TMP/app" && MESSIAH_SRC="$S/src-nsceaux/AMchorus" MESSIAH_FUU_EVENTS="$TMP/ev/for_unto_us.events.json" \
  MESSIAH_CHORALE_EVENTS="$TMP/ev/chorale.events.json" python3 gen_movements.py "$HERE/data/stage.json" \
  "$TMP/ev/for_unto_us.events.json" "$TMP/ev/pifa.events.json" "$TMP/ev/glory.events.json" \
  "$TMP/ev/rejoice.events.json" "$TMP/ev/chorale.events.json" "$TMP/ev/bwv244_68.json" > "$TMP/gen.log" 2>&1) \
  || { cat "$TMP/gen.log" >&2; exit 1; }
if grep -q 'no vowels' "$TMP/gen.log"; then cat "$TMP/gen.log" >&2; echo "gen.sh: the vowels are missing" >&2; exit 1; fi
cp "$TMP/app/movements.h" "$TMP/app/movements.c" "$TMP/app/layout.inc" "$OUT/"
python3 "$HERE/app/StageMap/gen_stage.py" "$HERE/data/stage.json" "$HERE/data/palette.json" > "$OUT/stage.h"
python3 "$HERE/app/Rings/gen_rings.py" "$HERE/data/stage.json" > "$OUT/rings.h"
(cd "$OUT" && sha256sum layout.inc movements.c movements.h rings.h stage.h) > "$TMP/sums"
if [ "${UPDATE:-0}" = 1 ]; then cp "$TMP/sums" "$HERE/GENERATED.sha256"; echo "GENERATED.sha256 written"; exit 0; fi
cmp "$TMP/sums" "$HERE/GENERATED.sha256" || { echo "gen.sh: the generated sources differ from GENERATED.sha256" >&2; diff "$HERE/GENERATED.sha256" "$TMP/sums" >&2; exit 1; }
cat "$TMP/sums"
echo "Messiah.app: the generated sources are the published ones, byte for byte"
