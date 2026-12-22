#!/bin/sh
# leo/build.sh: assembles LEO, the 6502 chess engine (engine/), as the test harness's core for every machine and
# version that a released program runs, and checks each binary against engine/SIGNATURES (sha256). One source serves
# every machine; a profile is a machine map (engine/cores/<machine>.a sources engine/mach/<machine>.a) and a version
# (LV). The profiles:
#   c64-vii5   core-c64-vii5.prg   MACH 0, LV 75: LEO VII.5, CalcSim Chess C64 2026.7's chess64-core.prg byte for byte
#   c64-vii4   core-c64-vii4.prg   MACH 0, LV 74: LEO VII.4, CalcSim Chess C64 2026.6's chess64-core.prg byte for byte
#   c64-vii2   core-c64-vii2.prg   MACH 0, LV 72: LEO VII.2, CalcSim Chess C64 2026.4's and 2026.5's chess64-core.prg byte for byte
#   c64        core-c64.prg        MACH 0, LV 71: LEO VII.1, CalcSim Chess C64 2026.3's chess64-core.prg byte for byte
#   c64-vii    core-c64-vii.prg    MACH 0, LV 70: LEO VII, CalcSim Chess C64 2026.2's chess64-core.prg byte for byte
#   c128-vii2  core-c128-vii2.prg  MACH 1, LV 72, TT128: CalcSim Chess C128 2026.2's engine file CHESS128.CO
#   c128       core-c128.prg       MACH 1, LV 71, TT128: CalcSim Chess C128 2026.1's engine file CHESS128.CO
#   c128-vii   core-c128-vii.prg   MACH 1, LV 70, TT128: the core of the c128-tt8 test (18 Dec 2026)
#   vc20-vii   core-vc20-vii.prg   MACH 2, LV 70: LEO VII on CalcSim Chess VC 20 2026.1's data map
#   pet-vii    core-pet-vii.prg    MACH 3, LV 70: LEO VII on CalcSim Chess PET 2026.1's data map (a quarter table)
#   nes-vii    core-nes-vii.prg    MACH 4, LV 70: LEO VII on CalcSim Chess NES 2026.1's data map
#   vc20, pet, nes                 the same maps with LEO VII.1 (LV 71): the engine their next releases take
# Products: engine/build/<file> and its .sym (not tracked). The programs themselves are built by their machines'
# build scripts (../c64, ../c128, ../vc20, ../pet, ../nes), which assemble the engine from engine/ in the same run as
# their own code and compare their images byte for byte; DESIGN.md says how the profiles were checked node for node.
# Needs: ACME 0.97 and Python 3.
#   sh leo/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
command -v acme > /dev/null || { echo "build.sh: acme is not installed" >&2; exit 1; }
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p engine/build
B="$HERE/engine/build"
sha() { python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$1"; }

# profile FILE MACHINE LV: assemble engine/cores/MACHINE.a at version LV into engine/build/FILE (and .sym), then
# check it against SIGNATURES. ACME runs in this folder, so the sources' "engine/..." names resolve here.
bad=0
profile() {
  f=$1; m=$2; lv=$3
  acme -I "$HERE" -DLV="$lv" -f cbm -o "$B/$f" --symbollist "$B/${f%.prg}.sym" "engine/cores/$m.a" ||
    { echo "build.sh: engine/cores/$m.a (LV $lv) failed to assemble" >&2; exit 1; }
  want=$(awk -v f="$f" '$2 == f {print $1}' engine/SIGNATURES)
  got=$(sha "$B/$f")
  if [ "$want" = "$got" ]; then echo "engine signature OK: $f $got"
  else echo "engine signature MISMATCH: $f $got (want ${want:-none})"; bad=1; fi
}
profile core-c64-vii5.prg c64 75
profile core-c64-vii4.prg c64 74
profile core-c64-vii2.prg c64 72
profile core-c64.prg c64 71
profile core-c64-vii.prg c64 70
profile core-c128-vii2.prg c128 72
profile core-c128.prg c128 71
profile core-c128-vii.prg c128 70
profile core-vc20.prg vc20 71
profile core-vc20-vii.prg vc20 70
profile core-pet.prg pet 71
profile core-pet-vii.prg pet 70
profile core-nes.prg nes 71
profile core-nes-vii.prg nes 70
[ $bad = 0 ] || exit 1
echo "LEO: every profile assembles to its signature"
