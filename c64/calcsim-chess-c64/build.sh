#!/bin/sh
# build.sh: builds CalcSim Chess C64 - 2026.4 (engine LEO VII.2) from this folder and checks every product byte for
# byte against the published hashes.
#   sh c64/calcsim-chess-c64/build.sh            (from anywhere)
#
# Steps:
#  (1) the program in its three forms, the boot loader and the engine alone, one ACME run each from src/:
#        chess64-exhibit.a  -> build/chess64-exhibit.prg   the museum's exhibit, "CHESS64.MAIN" on the play disk
#        chess64-bot.a      -> build/chess64-bot.prg       the online bot's form
#        chess64-match.a    -> build/chess64-match.prg     the arbiter's match form (15 min + 10 s)
#        chess64-boot.a     -> build/chess64-boot.prg      the title screen and loader, "CHESS64" on the play disk
#        chess64-core.a     -> build/chess64-core.prg      the engine alone, for the test harness (tests/README.md)
#      and the memory-map check of each program form (tools/memmap.py against tools/memmap.txt);
#  (2) the exhibit once more with SAVIMG = 1, from which tools/overlays.py cuts the two disk overlays
#      build/chess64-sta.prg ("CHESS64.STA") and build/chess64-sav.prg ("CHESS64.SAV");
#  (3) the play disk build/calcsim-chess-c64-2026.4.d64 (c1541: a formatted disk "chess64,c6" and the four files,
#      the loader first) and the PRG build/calcsim-chess-c64-2026.4.prg (the exhibit, which also runs on its own);
#  (4) the generated sources once more from their generators (the opening books, the title screen, the figurines)
#      and a comparison with the files in src/; the figurines need Pillow and are skipped without it;
#  (5) the two images against ../images/SHA256SUMS and every other product against tests/expected/builds.sha256;
#      and the previous release, 2026.3 (LEO VII.1), from the same sources at LV 71, every product the same way
#      (tests/expected/builds-2026.3.sha256);
#  (6) tests/run.sh, the tests that need no emulator (an independent perft, the expected results' consistency).
# Besides, every program form passes the memory-map check and the evaluation tables the range check of the tapered
# evaluation (tools/check_ftpe.py).
#
# Reproducibility: nothing in the build reads the clock or the path. ACME writes no dates, and c1541 writes none into
# a D64 (a 1541 directory has no time stamps). SOURCE_DATE_EPOCH is set to the release date all the same, for any
# tool that would look (@RELEASE-DATE@, 00:00 UTC; set together with the date in the docs). The one value from outside the sources is the build id that
# the program carries in four bytes ("BID", src/chess64.a): the development commit the release was cut from,
# 373ca1c, given below as DEVCOMMIT. The builds' symbol lists record it as BUILDC.
#
# Needs: ACME 0.97 (the 6502 cross-assembler; the build refuses another release), c1541 from VICE (3.7 or newer),
# Python 3.8 or newer; Pillow only for the regeneration check of the figurines.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
: "${SOURCE_DATE_EPOCH:=1797724800}"
export SOURCE_DATE_EPOCH
REL=calcsim-chess-c64-2026.4
DEVCOMMIT=373ca1c
for tool in python3 acme c1541; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p build
B="$HERE/build"
# the engine, LEO, lives in ../../leo/engine, one source for every machine that runs it (../../leo/README.md); the
# sources name its files "engine/...", which ACME finds through the search path -I ../../leo
LEO=$(cd ../../leo && pwd)

# asm SOURCE OUTPUT [ACME options]: src/SOURCE.a -> build/OUTPUT.prg, .sym, .lst. ACME resolves !source relative
# to src/, then to ../../leo (the engine). Any error stops the build, a branch out of range included: the sources carry every long branch they need.
asm() {
  s=$1; o=$2; shift 2
  (cd src && acme -I "$LEO" -DBUILDC=$((0x$DEVCOMMIT)) -DBUILDDIRTY=0 "$@" -f cbm -o "$B/$o.prg" \
    --symbollist "$B/$o.sym" -r "$B/$o.lst" "$s.a") || { echo "build.sh: $s.a failed to assemble" >&2; exit 1; }
}

# (1) the forms, the loader, the engine alone; the memory map of each program form
for t in chess64-exhibit chess64-bot chess64-match chess64-boot chess64-core; do asm "$t" "$t"; done
for t in chess64-exhibit chess64-bot chess64-match; do
  python3 -B tools/memmap.py "build/$t" tools/memmap.txt > build/memmap-$t.txt ||
    { cat build/memmap-$t.txt >&2; echo "build.sh: $t fails the memory-map check" >&2; exit 1; }
done

# the tapered evaluation's difference table must fit signed bytes (tools/check_ftpe.py)
python3 -B tools/check_ftpe.py "$LEO/engine/pst-t11ks.a" "$LEO/engine/pst2-t11.a" > build/check_ftpe.txt ||
  { cat build/check_ftpe.txt >&2; exit 1; }

# (2) the overlays, cut from the SAVIMG build of the exhibit
asm chess64-exhibit chess64-exhibit-savimg -DSAVIMG=1
python3 -B tools/overlays.py build/chess64-exhibit build/chess64-exhibit-savimg build > build/overlays.txt ||
  { cat build/overlays.txt >&2; exit 1; }

# (3) the play disk and the PRG
rm -f "build/$REL.d64"
c1541 -format "chess64,c6" d64 "build/$REL.d64" > /dev/null 2>&1
c1541 "build/$REL.d64" -write build/chess64-boot.prg chess64 > /dev/null 2>&1        # first entry: LOAD"*",8 finds it
c1541 "build/$REL.d64" -write build/chess64-exhibit.prg chess64.main > /dev/null 2>&1
c1541 "build/$REL.d64" -write build/chess64-sav.prg chess64.sav > /dev/null 2>&1
c1541 "build/$REL.d64" -write build/chess64-sta.prg chess64.sta > /dev/null 2>&1
cp build/chess64-exhibit.prg "build/$REL.prg"

# (4) the generated sources from their generators
mkdir -p build/gen
python3 -B tools/book/emit.py src/book/white.lines src/book/black.lines build/gen/book2.a > /dev/null
cmp build/gen/book2.a src/book/book2.a
python3 -B tools/loadscreen.py build/gen/loadscr.a > /dev/null
cmp build/gen/loadscr.a src/program/loadscr.a
python3 -B tools/loadscreen.py build/gen/loadscr-vii1.a "CHESS64 LEO VII.1" > /dev/null
cmp build/gen/loadscr-vii1.a src/program/loadscr-vii1.a
if python3 -c 'import PIL' 2> /dev/null; then
  python3 -B tools/gen_glyphs.py build/gen/glyphs.a > /dev/null
  cmp build/gen/glyphs.a src/program/gfx/glyphs.a
  cmp build/gen/glyph8.a src/program/gfx/glyph8.a
  python3 -B tools/gen_glyphs.py --bold build/gen/glyph24b.a > /dev/null
  cmp build/gen/glyph24b.a src/program/gfx/glyph24b.a
  echo "generated sources: the books, the title screen and the figurines are made again, the same as in src/"
else
  echo "generated sources: the books and the title screen are made again, the same as in src/ (no Pillow: figurines not checked)"
fi

# (5) every product against its published hash
python3 - "$HERE" << 'PY'
import hashlib, os, sys
here = sys.argv[1]
want = {}
for sums, prefix in ((os.path.join(here, '..', 'images', 'SHA256SUMS'), ''), (os.path.join(here, 'tests', 'expected', 'builds.sha256'), '')):
    for line in open(sums):
        if line.strip() and not line.startswith('#'):
            h, name = line.split()
            want[name] = h
names = ['calcsim-chess-c64-2026.4.d64', 'calcsim-chess-c64-2026.4.prg', 'chess64-bot.prg', 'chess64-match.prg',
         'chess64-boot.prg', 'chess64-sta.prg', 'chess64-sav.prg', 'chess64-core.prg']
bad = 0
for n in names:
    got = hashlib.sha256(open(os.path.join(here, 'build', n), 'rb').read()).hexdigest()
    ok = want.get(n) == got
    bad += not ok
    print(f"{'sha256 OK' if ok else 'sha256 MISMATCH'}: {n} {got}" + ('' if ok else f' (want {want.get(n)})'))
sys.exit(1 if bad else 0)
PY
# (5b) the previous release, 2026.3 (LEO VII.1), from the same sources at LV 71 with its own build id (8f555b0): every
#      product byte for byte against ../images/SHA256SUMS and tests/expected/builds-2026.3.sha256
O71=build/lv71; mkdir -p "$O71"
asm71() { s=$1; shift; (cd src && acme -I "$LEO" -DLV=71 -DBUILDC=$((0x8f555b0)) -DBUILDDIRTY=0 "$@" -f cbm \
  -o "$B/lv71/$s$SUF.prg" --symbollist "$B/lv71/$s$SUF.sym" "$s.a") || { echo "build.sh: $s.a (LV 71) failed" >&2; exit 1; }; }
SUF=; for t in chess64-exhibit chess64-bot chess64-match chess64-boot chess64-core; do asm71 "$t"; done
SUF=-savimg; asm71 chess64-exhibit -DSAVIMG=1; SUF=
python3 -B tools/overlays.py "$O71/chess64-exhibit" "$O71/chess64-exhibit-savimg" "$O71" > "$O71/overlays.txt" ||
  { cat "$O71/overlays.txt" >&2; exit 1; }
rm -f "$O71/calcsim-chess-c64-2026.3.d64"
c1541 -format "chess64,c6" d64 "$O71/calcsim-chess-c64-2026.3.d64" > /dev/null 2>&1
c1541 "$O71/calcsim-chess-c64-2026.3.d64" -write "$O71/chess64-boot.prg" chess64 > /dev/null 2>&1
c1541 "$O71/calcsim-chess-c64-2026.3.d64" -write "$O71/chess64-exhibit.prg" chess64.main > /dev/null 2>&1
c1541 "$O71/calcsim-chess-c64-2026.3.d64" -write "$O71/chess64-sav.prg" chess64.sav > /dev/null 2>&1
c1541 "$O71/calcsim-chess-c64-2026.3.d64" -write "$O71/chess64-sta.prg" chess64.sta > /dev/null 2>&1
cp "$O71/chess64-exhibit.prg" "$O71/calcsim-chess-c64-2026.3.prg"
python3 - "$HERE" << 'PY2'
import hashlib, os, sys
here = sys.argv[1]; want = {}
for sums in (os.path.join(here, '..', 'images', 'SHA256SUMS'), os.path.join(here, 'tests', 'expected', 'builds-2026.3.sha256')):
    for line in open(sums):
        if line.strip() and not line.startswith('#'):
            h, name = line.split(); want[name] = h
bad = 0
for n in ['calcsim-chess-c64-2026.3.d64', 'calcsim-chess-c64-2026.3.prg', 'chess64-bot.prg', 'chess64-match.prg',
          'chess64-boot.prg', 'chess64-sta.prg', 'chess64-sav.prg', 'chess64-core.prg']:
    got = hashlib.sha256(open(os.path.join(here, 'build', 'lv71', n), 'rb').read()).hexdigest()
    bad += want.get(n) != got
    print(f"{'2026.3 at LV 71 sha256 OK' if want.get(n) == got else '2026.3 at LV 71 sha256 MISMATCH'}: {n} {got}")
sys.exit(1 if bad else 0)
PY2
# (6) the tests that need no emulator (tests/run.sh: the Python perft, the expected results' consistency)
sh tests/run.sh > build/tests.txt || { cat build/tests.txt >&2; exit 1; }
echo "tests: tests/run.sh passed (build/tests.txt)"
echo "CalcSim Chess C64 2026.4: the build reproduces the published images and every form byte for byte"
