#!/bin/sh
# Builds CalcSim Chess Datapoint 2200 and MicroChess for the Datapoint 2200: joins the parts, assembles (dp2200asm,
# extended dialect), writes the self-booting cassette image (.tap). Byte-reproducible (no dates, no paths).
set -eu
cd "$(dirname "$0")"
mkdir -p build
for ed in CHESS2200 CHESS2200-2026; do
  case $ed in
    CHESS2200) parts="src/head.inc src/ed1976.inc src/boot.inc src/io.inc src/microchess.asm";;
    CHESS2200-2026) parts="src/head.inc src/ed2026.inc src/boot.inc src/io.inc src/c26-shell.asm src/c26-engine.asm src/c26-io.asm src/c26-data-head.asm src/c26-data-tail.asm";;
  esac
  cat $parts > build/$ed.asm
  python3 -I tools/dp2200asm/dp2200asm.py build/$ed.asm -o build/$ed.bin --list build/$ed.lst --sym build/$ed.sym
  if [ $ed = CHESS2200-2026 ]; then   # the V-form cell loads: H must be VPG there (straight-line check)
    python3 -I tools/opt/redund.py build/$ed.lst 0000 3FFF --check
  fi
  python3 -I tools/mktap.py build/$ed.bin build/$ed.sym build/$ed.tap
done
# the published images and tapes, byte for byte (the build writes over them, so a difference is also a git diff)
(cd build && sha256sum -c --quiet SHA256SUMS)
echo "CalcSim Chess Datapoint 2200, MicroChess for the Datapoint 2200: the build reproduces the published images and tapes byte for byte"
