#!/bin/sh
# Builds CalcSim Chess Micral N and MicroChess for the Micral N: joins the parts, assembles them (dp2200asm, extended
# dialect, CPU 8008), checks every image against asm8008 (the MCS-8 manual's syntax), writes the
# images loaded at 0000. Byte-reproducible (no dates, no paths).
set -eu
cd "$(dirname "$0")"
mkdir -p build
# asm8008: given, or built from this repository (tools/asm8008)
if [ -z "${ASM8008:-}" ]; then
  ROOT=$(cd ../.. && pwd)
  cargo build --release --offline --quiet --manifest-path "$ROOT/tools/asm8008/Cargo.toml"
  ASM8008="${CARGO_TARGET_DIR:-$ROOT/tools/asm8008/target}/release/asm8008"
fi
for ed in CHESS8008 CHESS8008-2026; do
  case $ed in
    CHESS8008) parts="src/head.inc src/ed1976.inc src/micral.inc src/microchess.asm";;
    CHESS8008-2026) parts="src/head.inc src/ed2026.inc src/micral.inc src/c26-shell.asm src/c26-engine.asm src/c26-io.asm src/c26-data-head.asm src/c26-data-tail.asm";;
  esac
  cat $parts > build/$ed.asm
  python3 -I tools/dp2200asm/dp2200asm.py build/$ed.asm -o build/$ed.img --list build/$ed.lst --sym build/$ed.sym --x8008 build/$ed.x8008.asm
  if [ $ed = CHESS8008-2026 ]; then   # the V-form cell loads: H must be VPG there (straight-line check)
    python3 -I tools/redund.py build/$ed.lst 0000 3FFF --check
  fi
  end=$(python3 -I -c "import sys; print(int(sys.argv[1], 16))" "$(grep '^LOADEND ' build/$ed.sym | cut -d' ' -f2)")
  head -c "$end" build/$ed.img > build/$ed.bin
  rm -f build/$ed.img build/$ed.img.map
  "$ASM8008" build/$ed.x8008.asm -o build/$ed.x8008.bin -l build/$ed.x8008.lst > /dev/null
  cmp -n "$end" build/$ed.bin build/$ed.x8008.bin
  echo "build/$ed.bin: $end bytes, identical under asm8008"
  rm -f build/$ed.x8008.bin build/$ed.x8008.lst
done
(cd build && sha256sum CHESS8008.bin CHESS8008-2026.bin > SHA256SUMS)
# the published images (micral-n/images) are these, byte for byte
cmp build/CHESS8008.bin ../images/microchess-micraln-2026.1.bin
cmp build/CHESS8008-2026.bin ../images/calcsim-chess-micraln-2026.1.bin
(cd ../images && sha256sum -c --quiet SHA256SUMS)
echo "CalcSim Chess Micral N, MicroChess for the Micral N: the build reproduces the published images byte for byte"
