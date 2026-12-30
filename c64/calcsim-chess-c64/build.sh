#!/bin/sh
# build.sh: builds CalcSim Chess C64 - 2026.8 from this folder and checks every product byte for byte against the
# published hashes. 2026.8 is the match form with the engine LEO VIII (LV 80), as one packed file, a play disk and a
# tape. 2026.8.1 adds the bot form with the same engine. The bot form of 2026.7 and the core stay LEO VII.5's; the exhibit, its loader and overlays stay
# 2026.5's (LEO VII.2); all of these byte for byte.
#   sh c64/calcsim-chess-c64/build.sh            (from anywhere)
#
# Steps:
#  (1) the program in its three forms, the boot loader and the engine alone, one ACME run each from src/:
#        chess64-exhibit.a  -> build/chess64-exhibit.prg   the museum's exhibit, "CHESS64.MAIN" on the play disk
#        chess64-bot.a      -> build/chess64-bot.prg       the online bot's form
#        chess64-match.a    -> build/chess64-match.prg     the arbiter's match form (15 min + 10 s)
#        the bot form once more at LV 80 -> build/chess64-bot-viii.prg  2026.8.1's bot form (LEO VIII)
#        and at LV 81 -> build/chess64-bot-viii1.prg                    2026.9.1's bot form (LEO VIII.1)
#        chess64-boot.a     -> build/chess64-boot.prg      the title screen and loader, "CHESS64" on the play disk
#        chess64-core.a     -> build/chess64-core.prg      the engine alone, for the test harness (tests/README.md)
#      the loader once more at LV 80 -> build/chess64-boot-viii.prg  2026.8's title screen and loader
#      and the memory-map check of each program form (tools/memmap.py against tools/memmap.txt);
#  (2) the exhibit once more with SAVIMG = 1, from which tools/overlays.py cuts the two disk overlays
#      build/chess64-sta.prg ("CHESS64.STA") and build/chess64-sav.prg ("CHESS64.SAV");
#  (3) the play disk build/calcsim-chess-c64-2026.5.d64 (c1541: a formatted disk "chess64,c6" and the four files,
#      the loader first) and the PRG build/calcsim-chess-c64-2026.5.prg (the exhibit, which also runs on its own),
#      both unchanged since 2026.5; the bot form of 2026.7 as build/calcsim-chess-c64-2026.7-bot.prg
#      and that of 2026.8.1 as build/calcsim-chess-c64-2026.8.1-bot.prg;
#      2026.8: the match form packed into one file that unpacks itself (tools/pack/), build/calcsim-chess-c64-2026.8.prg,
#      the same file behind its loader on a play disk, -2026.8.d64, and as a tape, -2026.8.tap (tools/cbmtap.py);
#  (4) the generated sources once more from their generators (the opening books, the title screen, the figurines)
#      and a comparison with the files in src/; the figurines need Pillow and are skipped without it;
#  (5) the images against ../images/SHA256SUMS and every other product against tests/expected/builds.sha256;
#      and the previous releases from the same sources, every product the same way (step 5b);
#  (6) tests/run.sh, the tests that need no emulator (an independent perft, the expected results' consistency).
# Besides, every program form passes the memory-map check and the evaluation tables the range check of the tapered
# evaluation (tools/check_ftpe.py).
#
# Reproducibility: nothing in the build reads the clock or the path. ACME writes no dates, and c1541 writes none into
# a D64 (a 1541 directory has no time stamps). SOURCE_DATE_EPOCH is set to the release date all the same, for any
# tool that would look (26 Dec 2026, 00:00 UTC; set together with the date in the docs). The one value from outside
# the sources is the build id that the program carries in four bytes ("BID", src/chess64.a): the development commit
# the release was cut from, given below as DEVCOMMIT. The builds' symbol lists record it as BUILDC. (2026.8) The match
# form of 2026.8 still carries 2026.7's id, 4e4ed91: it was not renewed, and the released bytes are those that passed the
# tests; its sources are at d762178 in the development tree, but for the correction of calcsim #5174 in src/program/start.a.
# (2026.9) The match form with LEO VIII.1 carries 4e4ed91 too, not renewed; its sources are at daf391d in the development
# tree, but for the status line's correction, which was made here.
# (2026.9.1) The bot form with LEO VIII.1 carries an id of its own, 2ac33d1 (BOT9COMMIT). (2026.8.1) The bot form
# with LEO VIII carries b9be621, the commit of its development branch at which it was tested (BOT8COMMIT). (2026.7) The match
# and bot forms and the core are cut from 4e4ed91 (DEVCOMMIT; 2026.6's from 9fae9e3); the exhibit and the loader keep
# 2026.5's id 373ca1c (EXCOMMIT), so that their bytes, and the disk's, stay 2026.5's. (2026.5) 2026.5 kept 2026.4's build id: its one
# change, the disk code of the exhibit's two overlays and of KLOAD (FDSK), was written in this repository, not in the
# development tree, and with the same id every form but the exhibit stayed byte for byte 2026.4's.
#
# The network's sources in ../../leo/engine (nnw.a, nnwt.a) are written again from ../../leo/net/m8-1c.net in step (4).
#
# Needs: a C compiler (the packer), ACME 0.97 (the 6502 cross-assembler; the build refuses another release), c1541 from VICE (3.7 or newer),
# Python 3.8 or newer; Pillow only for the regeneration check of the figurines.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
: "${SOURCE_DATE_EPOCH:=1798243200}"
export SOURCE_DATE_EPOCH
REL=calcsim-chess-c64-2026.5		# the exhibit's images (unchanged in 2026.7)
REL7=calcsim-chess-c64-2026.7		# the bot form's image
REL9=calcsim-chess-c64-2026.9		# the match form with LEO VIII.1 (LV 81): the packed program, its disk and its tape
REL10=calcsim-chess-c64-2026.10	# the match form with LEO VIII.2: the same three files (build16.sh)
REL11=calcsim-chess-c64-2026.11	# the match form with LEO VIII.3 (build16.sh)
REL81=calcsim-chess-c64-2026.8.1		# the bot form with LEO VIII
REL91=calcsim-chess-c64-2026.9.1		# the bot form with LEO VIII.1
REL8=calcsim-chess-c64-2026.8		# the match form: the packed program, its disk and its tape
DEVCOMMIT=4e4ed91			# the match form, the bot form, the core
BOT8COMMIT=b9be621			# the bot form of 2026.8.1
BOT9COMMIT=2ac33d1			# the bot form of 2026.9.1
EXCOMMIT=373ca1c			# the exhibit and the loader
for tool in python3 acme c1541 "${CC:-cc}"; do
  command -v "$tool" > /dev/null || { echo "build.sh: $tool is not installed (README, Build it)" >&2; exit 1; }
done
acme --version 2>&1 | grep -q 'release 0\.97 ' || {
  echo "build.sh: ACME 0.97 is required, found: $(acme --version 2>&1 | head -1)" >&2; exit 1; }
mkdir -p build
B="$HERE/build"
# the engine, LEO, lives in ../../leo/engine, one source for every machine that runs it (../../leo/README.md); the
# sources name its files "engine/...", which ACME finds through the search path -I ../../leo
LEO=$(cd ../../leo && pwd)

# asm SOURCE OUTPUT [ACME options]: src/SOURCE.a -> build/OUTPUT.prg, .sym, .lst, with the build id of its form
# (EXCOMMIT for the exhibit and the loader, else DEVCOMMIT). ACME resolves !source relative
# to src/, then to ../../leo (the engine). Any error stops the build, a branch out of range included: the sources carry every long branch they need.
asm() {
  s=$1; o=$2; shift 2
  case $o in chess64-exhibit*|chess64-boot*) bid=$EXCOMMIT;; chess64-bot-viii) bid=$BOT8COMMIT;; chess64-bot-viii1) bid=$BOT9COMMIT;; *) bid=$DEVCOMMIT;; esac
  (cd src && acme -I "$LEO" -DBUILDC=$((0x$bid)) -DBUILDDIRTY=0 "$@" -f cbm -o "$B/$o.prg" \
    --symbollist "$B/$o.sym" -r "$B/$o.lst" "$s.a") || { echo "build.sh: $s.a failed to assemble" >&2; exit 1; }
}

# (1) the forms, the loader, the engine alone; the memory map of each program form
for t in chess64-exhibit chess64-bot chess64-match chess64-boot chess64-core; do asm "$t" "$t"; done
asm chess64-boot chess64-boot-viii -DLV=80
asm chess64-boot chess64-boot-viii1 -DLV=81
asm chess64-match chess64-match-viii1 -DLV=81
asm chess64-bot chess64-bot-viii -DLV=80
asm chess64-bot chess64-bot-viii1 -DLV=81
for t in chess64-exhibit chess64-bot chess64-bot-viii chess64-bot-viii1 chess64-match chess64-match-viii1; do
  python3 -B tools/memmap.py "build/$t" tools/memmap.txt > build/memmap-$t.txt ||
    { cat build/memmap-$t.txt >&2; echo "build.sh: $t fails the memory-map check" >&2; exit 1; }
done

# the tapered evaluation's difference table must fit signed bytes (tools/check_ftpe.py)
# the exhibit's and 2026.6's pair, and LEO VII.5's
for p in "pst-t11ks.a pst2-t11.a" "pst-t12.a pst2-t12.a"; do
  python3 -B tools/check_ftpe.py "$LEO/engine/${p% *}" "$LEO/engine/${p#* }" || exit 1
done > build/check_ftpe.txt || { cat build/check_ftpe.txt >&2; exit 1; }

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
cp build/chess64-bot.prg "build/$REL7-bot.prg"
cp build/chess64-bot-viii.prg "build/$REL81-bot.prg"
cp build/chess64-bot-viii1.prg "build/$REL91-bot.prg"
# 2026.8: the packed match form, its play disk and its tape
sh tools/pack/pack.sh build/chess64-match.prg "build/$REL8.prg" > build/pack.txt
rm -f "build/$REL8.d64"
c1541 -format "leo viii nn8,c6" d64 "build/$REL8.d64" > /dev/null 2>&1
c1541 "build/$REL8.d64" -write build/chess64-boot-viii.prg chess64 > /dev/null 2>&1
c1541 "build/$REL8.d64" -write "build/$REL8.prg" chess64.main > /dev/null 2>&1
python3 -B tools/cbmtap.py c64 CHESS "build/$REL8.prg" "build/$REL8.tap"

# 2026.9: the same three files with LEO VIII.1
sh tools/pack/pack.sh build/chess64-match-viii1.prg "build/$REL9.prg" >> build/pack.txt
rm -f "build/$REL9.d64"
c1541 -format "leo viii.1 nn8,c6" d64 "build/$REL9.d64" > /dev/null 2>&1
c1541 "build/$REL9.d64" -write build/chess64-boot-viii1.prg chess64 > /dev/null 2>&1
c1541 "build/$REL9.d64" -write "build/$REL9.prg" chess64.main > /dev/null 2>&1
python3 -B tools/cbmtap.py c64 CHESS "build/$REL9.prg" "build/$REL9.tap"

# 2026.10: the same three files with LEO VIII.2 and the board in characters (docs/BUILD-NOTE.md, section 8)
DISK="leo viii.2,6a" sh build16.sh "$LEO/net/c16-1-fitted.turn" build/viii2 4c9d918 -DFNUMS=4 -DFHLD=1 -DSTQW=21 -DFBLOW=2 -DFMVG=1 -DFSTL=1 -DFPHD=1 -DFMT1=2 > build/viii2.txt ||
  { cat build/viii2.txt >&2; exit 1; }
cp build/viii2/chess.prg "build/$REL10.prg"; cp build/viii2/chess.d64 "build/$REL10.d64"; cp build/viii2/chess.tap "build/$REL10.tap"
cp build/viii2/match.prg build/chess64-match-viii2.prg; cp build/viii2/boot.prg build/chess64-boot-viii2.prg

# 2026.11: the same with LEO VIII.3 (docs/BUILD-NOTE.md, section 9)
REL=3 DISK="leo viii.3,6b" sh build16.sh "$LEO/net/c16-1-fitted.turn" build/viii3 17b0335 -DFNUMS=4 -DFHLD=1 -DSTQW=21 -DFBLOW=2 -DFMVG=1 -DFSTL=1 -DFPHD=1 -DFMT1=2 \
  -DFPTB=\$bc00 -DFRES=90 -DFPHC=1 -DFMTV=1 -DFMTA=4 > build/viii3.txt || { cat build/viii3.txt >&2; exit 1; }
cp build/viii3/chess.prg "build/$REL11.prg"; cp build/viii3/chess.d64 "build/$REL11.d64"; cp build/viii3/chess.tap "build/$REL11.tap"
cp build/viii3/match.prg build/chess64-match-viii3.prg; cp build/viii3/boot.prg build/chess64-boot-viii3.prg

# (4) the generated sources from their generators
mkdir -p build/gen
python3 -B tools/book/emit.py src/book/white.lines src/book/black.lines build/gen/book2.a > /dev/null
cmp build/gen/book2.a src/book/book2.a
python3 -B tools/loadscreen.py build/gen/loadscr.a > /dev/null
cmp build/gen/loadscr.a src/program/loadscr.a
python3 -B tools/loadscreen.py build/gen/loadscr-vii1.a "CHESS64 LEO VII.1" > /dev/null
cmp build/gen/loadscr-vii1.a src/program/loadscr-vii1.a
python3 -B tools/loadscreen.py build/gen/loadscr-viii.a "" 2026.8 > /dev/null
cmp build/gen/loadscr-viii.a src/program/loadscr-viii.a
python3 -B tools/loadscreen.py build/gen/loadscr-viii2.a "" 2026.8 "LOADING, ABOUT 90 SECONDS ON A 1541" plain > /dev/null
cmp build/gen/loadscr-viii2.a src/program/loadscr-viii2.a
python3 -B "$LEO/net/netsrc.py" "$LEO/net/m8-1c.net" build/gen
cmp build/gen/nnw.a "$LEO/engine/nnw.a"
cmp build/gen/nnwt.a "$LEO/engine/nnwt.a"
if python3 -c 'import PIL' 2> /dev/null; then
  python3 -B tools/gen_glyphs.py build/gen/glyphs.a > /dev/null
  cmp build/gen/glyphs.a src/program/gfx/glyphs.a
  cmp build/gen/glyph8.a src/program/gfx/glyph8.a
  python3 -B tools/gen_glyphs.py --bold build/gen/glyph24b.a > /dev/null
  cmp build/gen/glyph24b.a src/program/gfx/glyph24b.a
  echo "generated sources: the books, the title screen, the network and the figurines are made again, the same as in src/"
else
  echo "generated sources: the books, the title screen and the network are made again, the same as in src/ (no Pillow: figurines not checked)"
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
names = ['calcsim-chess-c64-2026.11.prg', 'calcsim-chess-c64-2026.11.d64', 'calcsim-chess-c64-2026.11.tap', 'chess64-match-viii3.prg', 'chess64-boot-viii3.prg',
         'calcsim-chess-c64-2026.10.prg', 'calcsim-chess-c64-2026.10.d64', 'calcsim-chess-c64-2026.10.tap', 'chess64-match-viii2.prg', 'chess64-boot-viii2.prg',
         'calcsim-chess-c64-2026.9.1-bot.prg', 'chess64-bot-viii1.prg', 'calcsim-chess-c64-2026.9.prg', 'calcsim-chess-c64-2026.9.d64', 'calcsim-chess-c64-2026.9.tap', 'chess64-match-viii1.prg', 'chess64-boot-viii1.prg',
         'calcsim-chess-c64-2026.5.d64', 'calcsim-chess-c64-2026.5.prg', 'calcsim-chess-c64-2026.7-bot.prg',
         'calcsim-chess-c64-2026.8.1-bot.prg', 'chess64-bot-viii.prg', 'calcsim-chess-c64-2026.8.prg', 'calcsim-chess-c64-2026.8.d64', 'calcsim-chess-c64-2026.8.tap', 'chess64-boot-viii.prg', 'chess64-bot.prg', 'chess64-match.prg',
         'chess64-boot.prg', 'chess64-sta.prg', 'chess64-sav.prg', 'chess64-core.prg']
bad = 0
for n in names:
    got = hashlib.sha256(open(os.path.join(here, 'build', n), 'rb').read()).hexdigest()
    ok = want.get(n) == got
    bad += not ok
    print(f"{'sha256 OK' if ok else 'sha256 MISMATCH'}: {n} {got}" + ('' if ok else f' (want {want.get(n)})'))
sys.exit(1 if bad else 0)
PY
# (5b) the previous releases from the same sources, each with its own switches and build id, into build/<dir>/:
#      every product byte for byte against ../images/SHA256SUMS and tests/expected/builds-<release>.sha256.
#      2026.7 (LEO VII.5): its match form, LV 75 at 4e4ed91, in build/lv75/ (its bot form and core are built above);
#      2026.6 (LEO VII.4): its match and bot forms and its core, LV 74 at 9fae9e3, in build/lv74/ (its other products are 2026.5's);
#      2026.5 (LEO VII.2 in every form): LV 72 at 373ca1c, in build/lv72/;
#      2026.5's first form, held on 21 Dec 2026 and never released: LV 72 and FDSK 1, at 373ca1c, in build/fdsk1/ (its products in
#      tests/expected/builds-2026.5-fdsk1.sha256 only), the disk its measurements used;
#      2026.4 (LEO VII.2): LV 72 and FDSK 0, the disk code before calcsim #4674, at 373ca1c, in build/fdsk0/;
#      2026.3 (LEO VII.1): LV 71 and FDSK 0, at 8f555b0, in build/lv71/.
prev() {
  rel=$1 dir=$2 bid=$3; shift 3
  O="$B/$dir"; mkdir -p "$O"
  pasm() { s=$1; suf=$2; shift 2; (cd src && acme -I "$LEO" -DBUILDC=$((0x$bid)) -DBUILDDIRTY=0 "$@" -f cbm \
    -o "$O/$s$suf.prg" --symbollist "$O/$s$suf.sym" "$s.a") || { echo "build.sh: $s.a ($rel) failed" >&2; exit 1; }; }
  for t in chess64-exhibit chess64-bot chess64-match chess64-boot chess64-core; do pasm "$t" "" "$@"; done
  pasm chess64-exhibit -savimg "$@" -DSAVIMG=1
  python3 -B tools/overlays.py "$O/chess64-exhibit" "$O/chess64-exhibit-savimg" "$O" > "$O/overlays.txt" ||
    { cat "$O/overlays.txt" >&2; exit 1; }
  d="$O/calcsim-chess-c64-$rel.d64"
  rm -f "$d"
  c1541 -format "chess64,c6" d64 "$d" > /dev/null 2>&1
  c1541 "$d" -write "$O/chess64-boot.prg" chess64 > /dev/null 2>&1
  c1541 "$d" -write "$O/chess64-exhibit.prg" chess64.main > /dev/null 2>&1
  c1541 "$d" -write "$O/chess64-sav.prg" chess64.sav > /dev/null 2>&1
  c1541 "$d" -write "$O/chess64-sta.prg" chess64.sta > /dev/null 2>&1
  cp "$O/chess64-exhibit.prg" "$O/calcsim-chess-c64-$rel.prg"
  python3 - "$HERE" "$rel" "$O" << 'PY2'
import hashlib, os, sys
here, rel, out = sys.argv[1:4]; want = {}
for sums in (os.path.join(here, '..', 'images', 'SHA256SUMS'), os.path.join(here, 'tests', 'expected', f'builds-{rel}.sha256')):
    for line in open(sums):
        if line.strip() and not line.startswith('#'):
            h, name = line.split(); want[name] = h
bad = 0
for n in [f'calcsim-chess-c64-{rel}.d64', f'calcsim-chess-c64-{rel}.prg', 'chess64-bot.prg', 'chess64-match.prg',
          'chess64-boot.prg', 'chess64-sta.prg', 'chess64-sav.prg', 'chess64-core.prg']:
    got = hashlib.sha256(open(os.path.join(out, n), 'rb').read()).hexdigest()
    bad += want.get(n) != got
    print(f"{rel} {'sha256 OK' if want.get(n) == got else 'sha256 MISMATCH'}: {n} {got}")
sys.exit(1 if bad else 0)
PY2
}
mkdir -p build/lv75
asm chess64-match lv75/chess64-match -DLV=75
cmp build/lv75/chess64-match.prg ../images/calcsim-chess-c64-2026.7-match.prg
echo "2026.7 OK: chess64-match.prg"
mkdir -p build/lv74
for f in match bot core; do
  (cd src && acme -I "$LEO" -DBUILDC=$((0x9fae9e3)) -DBUILDDIRTY=0 -DLV=74 -f cbm -o "$B/lv74/chess64-$f.prg" \
    --symbollist "$B/lv74/chess64-$f.sym" "chess64-$f.a") || { echo "build.sh: chess64-$f.a (2026.6) failed" >&2; exit 1; }
done
(cd build/lv74 && sha256sum -c "$HERE/tests/expected/builds-2026.6.sha256") > build/lv74/sha256.txt 2>&1 ||
  { cat build/lv74/sha256.txt >&2; echo "build.sh: 2026.6 is not reproduced" >&2; exit 1; }
sed 's/^/2026.6 sha256 /' build/lv74/sha256.txt
cmp build/lv74/chess64-match.prg ../images/calcsim-chess-c64-2026.6-match.prg
cmp build/lv74/chess64-bot.prg ../images/calcsim-chess-c64-2026.6-bot.prg
prev 2026.5 lv72 373ca1c -DLV=72
prev 2026.5-fdsk1 fdsk1 373ca1c -DLV=72 -DFDSK=1
prev 2026.4 fdsk0 373ca1c -DLV=72 -DFDSK=0
prev 2026.3 lv71 8f555b0 -DLV=71 -DFDSK=0
# (6) the tests that need no emulator (tests/run.sh: the Python perft, the expected results' consistency)
sh tests/run.sh > build/tests.txt || { cat build/tests.txt >&2; exit 1; }
echo "tests: tests/run.sh passed (build/tests.txt)"
echo "CalcSim Chess C64 2026.11, 2026.10, 2026.9 and 2026.9.1 (bot form), 2026.8 and 2026.8.1 (bot form): the build reproduces the published images and every form byte for byte, 2026.7, 2026.6, 2026.5, 2026.4 and 2026.3 as well, and the held first form of 2026.5"
