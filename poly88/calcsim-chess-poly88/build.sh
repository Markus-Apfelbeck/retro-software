#!/bin/sh
# Builds CHESS51, MicroChess for the Poly-88 (CHESS8080) and CalcSim Chess Poly-88 (CHESS8080-2026) and their
# tapes from this repository alone, and checks every product byte for byte:
#   original/CHESS51.ASM --tools/mkrestored.py--> chess8080/CHESS8080.ASM --asm88 at 7000H--> chess8080/CHESS8080.BIN
#   chess8080-2026/src/*.asm + tools/mkpst.py --> chess8080-2026/CHESS8080-2026.ASM --asm88 at 2000H--> CHESS8080-2026.BIN
#   the tapes (tools/p88tape): ../images/CHESS8080.cas, CHESS8080-2026.cas, CHESS51.cas;
#   the program files as Polyphase audio (shared/poly88-tape/cas2wav.ts): ../images/CHESS8080.wav, CHESS8080-2026.wav
#   sh poly88/calcsim-chess-poly88/build.sh   (from the repository root or from this folder; Python 3, and Node.js
#   22.18 or newer for the WAVs)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
IMG="$ROOT/poly88/images"
PY="python3 -B"
ASM="$PY $ROOT/tools/asm88/asm88.py"
TAPE="$PY $ROOT/tools/p88tape/mktape.py"
WAV="node $ROOT/shared/poly88-tape/cas2wav.ts"
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT

# MicroChess for the Poly-88 (CHESS8080), the restored edition: the transcription with its gaps filled
$PY "$HERE/tools/mkrestored.py" "$HERE/original/CHESS51.ASM" "$TMP/CHESS8080.ASM" > /dev/null
cmp "$TMP/CHESS8080.ASM" "$HERE/chess8080/CHESS8080.ASM"
$ASM "$TMP/CHESS8080.ASM" 7000 "$TMP/CHESS8080.BIN" > /dev/null
cmp "$TMP/CHESS8080.BIN" "$HERE/chess8080/CHESS8080.BIN"

# CalcSim Chess Poly-88 (CHESS8080-2026), the enhanced edition: three parts and the piece-square tables
$PY "$HERE/tools/mkpst.py" > "$TMP/pst.inc"
$PY - "$HERE/chess8080-2026/src" "$TMP/pst.inc" "$TMP/CHESS8080-2026.ASM" <<'PY'
import sys
src, pst, out = sys.argv[1:]
p1 = open(f"{src}/part1.asm", encoding="utf-8").read().replace(";@PST\n", open(pst).read())
open(out, "w").write(p1 + open(f"{src}/part2.asm").read() + open(f"{src}/part3.asm").read())
PY
cmp "$TMP/CHESS8080-2026.ASM" "$HERE/chess8080-2026/CHESS8080-2026.ASM"
$ASM "$TMP/CHESS8080-2026.ASM" 2000 "$TMP/CHESS8080-2026.BIN" > /dev/null
cmp "$TMP/CHESS8080-2026.BIN" "$HERE/chess8080-2026/CHESS8080-2026.BIN"

# the tapes: the program (auto-executing), then its source for ASM G03
$TAPE bin CH8080 "$TMP/CHESS8080.BIN" 7000 7000 "$TMP/p.cas"
$TAPE text S8080 "$TMP/CHESS8080.ASM" "$TMP/s.cas"
$TAPE cat "$TMP/CHESS8080.cas" "$TMP/p.cas" "$TMP/s.cas"
$TAPE bin CH2026 "$TMP/CHESS8080-2026.BIN" 2000 2000 "$TMP/p.cas"
$TAPE text S2026 "$TMP/CHESS8080-2026.ASM" "$TMP/s.cas"
$TAPE cat "$TMP/CHESS8080-2026.cas" "$TMP/p.cas" "$TMP/s.cas"
$TAPE text CHESS51 "$HERE/original/CHESS51.ASM" "$TMP/CHESS51.cas"
$WAV "$TMP/CHESS8080.cas" "$TMP/CHESS8080.wav" CH8080 > /dev/null
$WAV "$TMP/CHESS8080-2026.cas" "$TMP/CHESS8080-2026.wav" CH2026 > /dev/null
for f in CHESS8080.cas CHESS8080-2026.cas CHESS51.cas CHESS8080.wav CHESS8080-2026.wav; do
  if [ "${UPDATE:-}" = 1 ]; then cp "$TMP/$f" "$IMG/$f"; fi
  cmp "$TMP/$f" "$IMG/$f"
done
echo "CalcSim Chess Poly-88, MicroChess for the Poly-88, CHESS51: the programs and their tapes are reproduced byte for byte"
