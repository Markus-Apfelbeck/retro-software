#!/bin/sh
# Builds Willi, the 68k chess engine, on the host and checks it against its version's signatures:
#   - the public-text rules (tools/lint_public.py, with its self-test), here and in tools/m68k-run;
#   - the generated files are the generators' output, byte for byte: the three 68k routine sets and
#     m68k/layout.h (m68k/gen/gen_asm68k.py), the late-move-reduction table (tools/gen_lmr.py)
#     and the KPK bitbase (tools/kpkgen.py, tools/kpk_c.py); and a tuned constant is the same in all its places (tests/constants.py);
#   - the C as strict C89, in the default configuration and in the DIAB DS90's (-DDNIX), and in
#     each profile (c/config.h: Willi III.3 full, Willi II.1 light, Willi I; Willi V and Willi II.4 light, the A500 program's,
#     and Willi II.3 and II.2 light, from the light builds by their options);
#   - each build against its version in tests/signatures.json: bench positions to fixed depths,
#     the perft suite, the tree self-test and the search's A/B test, node for node;
#   - if GNU as for m68k is installed (binutils-m68k-linux-gnu), the routine sets assemble;
#   - if the m68k cross compiler (gcc-m68k-linux-gnu) and cargo are installed, the engine runs on
#     the 68000, 68010, 68020, 68030 and 68040 models of tools/m68k-run, in C, with each routine beside its
#     C on every call, and with the routines alone, node for node the host's (tests/m68k/run.py): the
#     light profile on the 68000 and 68010 (also in a 512 KB machine), the full one on the 68020 to
#     68040, and Willi I with every routine beside its C on the 68000, 68030 and 68040; then the
#     A500 program (amiga/build.py: its AmigaDOS executable and bootable disk) and the same program
#     on the 68000 model with 1 MB, its game (amiga/test.py) and its bench signature, and, under
#     the toolchain the released image was built with, the disk built is that image, byte for byte;
#   - the released A500 disks in amiga/images match amiga/images/SHA256SUMS;
#   - the A500 program's front end on the host, its game (amiga/test.py);
#   - the game with a drawn board of 640 x 480 (board68k/) on the host, its game (board68k/test.py), and as the
#     X68000's and the Falcon's program and floppy (x68000/build.py, falcon/build.py) the same checks as the A500's,
#     but no comparison of the floppies: the released ones are the builds of the trees of their releases;
#   - CalcSim Chess DS90 (ds90/) on the host, its tests (ds90/tests/run.sh);
#     WILLI_REQUIRE_M68K=1 (as in CI) makes missing tools an error instead of a note.
#     WILLI_JOBS=N runs at most N of the 68k model's programs at a time (default: one for each processor).
# Needs Python 3, make and a C compiler. Products go to willi/build*/ (not tracked).
#   sh willi/build.sh            (from anywhere)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
CC=${CC:-cc}

python3 -I -B tools/lint_public.py --self-test > /dev/null
mkdir -p build
python3 -I -B tools/lint_public.py > build/lint.txt || { cat build/lint.txt; exit 1; }
python3 -I -B tools/lint_public.py ../tools/m68k-run > build/lint-m68k-run.txt || { cat build/lint-m68k-run.txt; exit 1; }

G=build/gen
mkdir -p "$G/kpk"
python3 -I -B m68k/gen/gen_asm68k.py --out "$G"
for set in 68020-040 68020-030 68000 68020-040-late 68020-030-late 68000-late; do
  for f in m68k/$set/*.s; do cmp "$f" "$G/$set/$(basename "$f")"; done
  [ "$(ls m68k/$set | wc -l)" = "$(ls "$G/$set" | wc -l)" ] || { echo "willi: $set: file sets differ" >&2; exit 1; }
done
cmp m68k/layout.h "$G/layout.h"
python3 -I -B tools/gen_lmr.py > "$G/lmr.h" && cmp c/lmr.h "$G/lmr.h"
python3 -I -B tests/constants.py      # every tuned constant has one value in all its places
python3 -I -B tools/kpkgen.py "$G/kpk" > /dev/null && python3 -I -B tools/kpk_c.py "$G/kpk" "$G/kpk_data.c"
cmp c/kpk_data.c "$G/kpk_data.c"

STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror"
# Five builds, each against its version (c/config.h, "the profile"): the host's default (Willi III.3,
# the full profile; Willi III.2, Willi III.1, Willi III and Willi II from it by their options), the light profile on the host and the DS90's
# configuration (the light profile and its smaller tables), both Willi II.1 light (Willi II light
# from them by its option), and Willi I from the same tree in both configurations (WILLI_PROFILE=0).
check() {   # check BUILD_DIR CONFIG VERSION CFLAGS...
  b=$1; cfg=$2; ver=$3; shift 3
  make -s CC="$CC" B="$b" CFLAGS="$*"
  python3 -I -B tests/check.py "$b/willi" "$cfg" "$ver" > "$b/check-$cfg.txt" || { cat "$b/check-$cfg.txt"; exit 1; }
  tail -1 "$b/check-$cfg.txt"
}
check build default "Willi III.3" $STRICT -Wno-long-long
# the same program with the NeXT's stack floor (uci/main.c): the same nodes, and an answer on stacks of 512 KB and less,
# where the program without the floor gives none
make -s CC="$CC" B=build-stack CFLAGS="$STRICT -Wno-long-long -D_DEFAULT_SOURCE -DWILLI_STACK_FLOOR"
python3 -I -B tests/check.py build-stack/willi default "Willi III.3" > build-stack/check.txt || { cat build-stack/check.txt; exit 1; }
python3 -I -B tests/stack.py "$PWD/build/willi" "$PWD/build-stack/willi" > build-stack/stack.txt || { cat build-stack/stack.txt; exit 1; }
tail -1 build-stack/stack.txt
# Willi III.2 (the full profile before Willi III.3) from the same build, by its options
OFF33="TTEval=false GradedThreats=false Razoring=false SecondFit=false"
python3 -I -B tests/check.py build/willi default "Willi III.2" $OFF33 > build/check-willi32.txt \
  || { cat build/check-willi32.txt; exit 1; }
tail -1 build/check-willi32.txt
# Willi III.1 (the full profile before Willi III.2) from the same build, by its options
python3 -I -B tests/check.py build/willi default "Willi III.1" $OFF33 GatedVerify=false > build/check-willi31.txt \
  || { cat build/check-willi31.txt; exit 1; }
tail -1 build/check-willi31.txt
# Willi III (the full profile before Willi III.1) from the same build, by its options
python3 -I -B tests/check.py build/willi default "Willi III" $OFF33 GatedVerify=false PartialRoot=false > build/check-willi3.txt \
  || { cat build/check-willi3.txt; exit 1; }
tail -1 build/check-willi3.txt
# Willi II (the full profile before Willi III) from the same build, by its options
python3 -I -B tests/check.py build/willi default "Willi II" $OFF33 Mobility=true KingAttack=true LazyEval=false LazyMargin=150 PartialRoot=false GatedVerify=false \
  > build/check-willi2.txt || { cat build/check-willi2.txt; exit 1; }
tail -1 build/check-willi2.txt
check build-light default "Willi II.1 light" $STRICT -Wno-long-long -DWILLI_PROFILE=1
check build-dnix dnix "Willi II.1 light" $STRICT -DDNIX
# Willi II light (the light profile before Willi II.1 light) from the same builds, by its option
for cfg in default dnix; do
  b=build-light; [ $cfg = dnix ] && b=build-dnix
  python3 -I -B tests/check.py "$b/willi" $cfg "Willi II light" PartialRoot=false > "$b/check-willi2light.txt" \
    || { cat "$b/check-willi2light.txt"; exit 1; }
  tail -1 "$b/check-willi2light.txt"
done
# Willi V, CalcSim Chess Amiga 500's engine (Willi II.4 light with the network, options Net and NetMargins); the program adds
# BarePawns, which these lines do not see
for cfg in default dnix; do
  b=build-light; [ $cfg = dnix ] && b=build-dnix
  python3 -I -B tests/check.py "$b/willi" $cfg "Willi V" QSearchTT=true TTEval=true GradedThreats=true \
    Razoring=true SecondFit=true Net=true NetMargins=true > "$b/check-willi5.txt" || { cat "$b/check-willi5.txt"; exit 1; }
  tail -1 "$b/check-willi5.txt"
done
# BarePawns, that program's default (pawns against a king alone): the bench positions do not see it, these endings do. The
# node limit is seen at every node (WILLI_POLL=1), as in the games in which they were found; without BarePawns six of the twelve are drawn
make -s CC="$CC" B=build-light1 CFLAGS="$STRICT -Wno-long-long -DWILLI_PROFILE=1 -DWILLI_POLL=1"
python3 -I -B tests/endings.py build-light1/willi Profile=light HashKB=256 QSearchTT=true TTEval=true GradedThreats=true \
  Razoring=true SecondFit=true Net=true NetMargins=true BarePawns=true > build-light1/endings.txt || { cat build-light1/endings.txt; exit 1; }
tail -1 build-light1/endings.txt
# Willi II.4 light (that program's engine up to 2026.9: the light profile with QSearchTT, TTEval, GradedThreats, Razoring
# and SecondFit on, defaults of that program only), Willi II.3 light (the first three) and Willi II.2 light (QSearchTT
# alone) from the same builds, by their options; the DS90's program stays Willi II.1 light
for cfg in default dnix; do
  b=build-light; [ $cfg = dnix ] && b=build-dnix
  python3 -I -B tests/check.py "$b/willi" $cfg "Willi II.4 light" QSearchTT=true TTEval=true GradedThreats=true \
    Razoring=true SecondFit=true > "$b/check-willi24light.txt" || { cat "$b/check-willi24light.txt"; exit 1; }
  tail -1 "$b/check-willi24light.txt"
done
for cfg in default dnix; do
  b=build-light; [ $cfg = dnix ] && b=build-dnix
  python3 -I -B tests/check.py "$b/willi" $cfg "Willi II.3 light" QSearchTT=true TTEval=true GradedThreats=true \
    > "$b/check-willi23light.txt" || { cat "$b/check-willi23light.txt"; exit 1; }
  tail -1 "$b/check-willi23light.txt"
done
for cfg in default dnix; do
  b=build-light; [ $cfg = dnix ] && b=build-dnix
  python3 -I -B tests/check.py "$b/willi" $cfg "Willi II.2 light" QSearchTT=true > "$b/check-willi22light.txt" \
    || { cat "$b/check-willi22light.txt"; exit 1; }
  tail -1 "$b/check-willi22light.txt"
done
check build-willi1 default "Willi I" $STRICT -Wno-long-long -DWILLI_PROFILE=0
check build-willi1-dnix dnix "Willi I" $STRICT -DDNIX -DWILLI_PROFILE=0
# CalcSim Chess DS90 (dchess) on the host: its unit tests, its ReGIS streams, a game on a pseudo-terminal
sh ds90/tests/run.sh build-ds90host > build/ds90.txt || { cat build/ds90.txt; exit 1; }
echo "willi: CalcSim Chess DS90's host tests pass"
# The A500 program's front end on the host (the light profile, its 192 KB table): every kind of
# move for both colours and every end of a game, as amiga/test.py types them at "willi play"
mkdir -p build-a500
$CC $STRICT -Wno-long-long -DWILLI_PROFILE=1 -DWILLI_TT_KB=192 -DWILLI_TT12=1 -Ic -I. -o build-a500/willi \
  amiga/a500.c amiga/book.c amiga/view.c amiga/gfx.c amiga/menu.c amiga/screen_script.c front/front.c c/board.c c/movegen.c c/perft.c c/see.c c/eval.c c/eval_tuned.c c/net.c c/kpk_data.c c/tt.c c/search.c
# the names, gambits and notations of willi/front against the engine's own board; and what is written by scripts is up to date
$CC $STRICT -Wno-long-long -Ic -I. -o build-a500/test_front front/test_front.c front/front.c \
  c/board.c c/movegen.c c/perft.c c/see.c c/eval.c c/eval_tuned.c c/net.c c/kpk_data.c c/tt.c c/search.c
build-a500/test_front
for made in "front/makefront.py front/front_data.h" "amiga/art.py amiga/art.h" "amiga/sound_data.py amiga/sound_data.h amiga/sounds.raw" \
  "amiga/intro_data.py amiga/intro_data.h amiga/intro.raw"; do
  set -- $made
  script=$1; shift
  # makefront.py needs python-chess, which a build must not: its table is checked against the engine's board by test_front.c
  if [ "$script" = front/makefront.py ] && ! python3 -c "import chess" 2> /dev/null; then
    echo "willi: python-chess is not installed; $* not made again"
    continue
  fi
  mkdir -p build-a500/was
  cp "$@" build-a500/was/
  python3 -B "$script" > /dev/null
  for f in "$@"; do cmp "$f" "build-a500/was/${f##*/}" || { echo "willi: $f is older than $script" >&2; exit 1; }; done
done
# the opening book on the disk is the list tools/book/book.lines, packed by the engine's own keys
$CC $STRICT -D_DEFAULT_SOURCE -Wno-long-long -Ic -I. -o build-a500/booktool tools/book/booktool.c amiga/book.c \
  c/board.c c/movegen.c c/perft.c c/see.c c/eval.c c/eval_tuned.c c/net.c c/kpk_data.c c/tt.c c/search.c
build-a500/booktool pack build-a500/willi.book < tools/book/book.lines
cmp build-a500/willi.book amiga/willi.book || { echo "willi: amiga/willi.book is not tools/book/book.lines" >&2; exit 1; }
python3 -I -B amiga/test.py build-a500/willi > build-a500/test.txt || { cat build-a500/test.txt; exit 1; }
tail -1 build-a500/test.txt
# a search that damages the board, every third one here, must not be seen in the game: the position comes back and the search is made again
$CC $STRICT -Wno-long-long -DWILLI_TEST_FAULT=3 -DWILLI_PROFILE=1 -DWILLI_TT_KB=192 -DWILLI_TT12=1 -Ic -I. -o build-a500/fault \
  amiga/a500.c amiga/book.c amiga/view.c amiga/gfx.c amiga/menu.c amiga/screen_script.c front/front.c c/board.c c/movegen.c c/perft.c c/see.c c/eval.c c/eval_tuned.c c/net.c c/kpk_data.c c/tt.c c/search.c
printf 'book off\ndepth 3\na2a3\nh2h3\nb2b3\ng2g3\nengine none\nposition\nquit\n' | build-a500/fault play > build-a500/fault.txt || true
# the four moves are legal after any sensible answers (no check, no piece in the way). The answers depend on the network, so the position is compared with that of the program without the fault after the same moves, all typed in
set -- $(sed -n 's/^Willi plays \([a-h][1-8][a-h][1-8][nbrq]*\) .*/\1/p' build-a500/fault.txt)
if [ $# = 4 ]; then
  printf 'book off\nengine none\na2a3\n%s\nh2h3\n%s\nb2b3\n%s\ng2g3\n%s\nposition\nquit\n' "$@" | build-a500/willi play > build-a500/fault-twin.txt || true
fi
position() { sed -n 's/.*\(position [1-8a-zA-Z]*\/.*\)$/\1/p' "$1" | tail -1; }
[ "$(grep -c 'went wrong' build-a500/fault.txt)" -ge 1 ] && [ $# = 4 ] && [ -n "$(position build-a500/fault.txt)" ] && [ "$(position build-a500/fault.txt)" = "$(position build-a500/fault-twin.txt)" ] \
  || { echo "willi: the program does not get over a search that damages the board" >&2; cat build-a500/fault.txt; exit 1; }
# The game with a drawn board of 640 x 480 (board68k/), on the host in the same way
mkdir -p build-board68k
$CC $STRICT -Wno-long-long -DWILLI_PROFILE=1 -DWILLI_TT_KB=256 -Ic -I. -Iboard68k -Iboard68k/host -o build-board68k/chess \
  board68k/game.c board68k/view.c board68k/screen_script.c c/board.c c/movegen.c c/perft.c c/see.c c/eval.c c/eval_tuned.c c/net.c c/kpk_data.c c/tt.c c/search.c
python3 -I -B board68k/test.py build-board68k/chess > build-board68k/test.txt || { cat build-board68k/test.txt; exit 1; }
tail -1 build-board68k/test.txt
# the Falcon's keys and clicks in their order (falcon/screen.c with a keyboard buffer in the place of TOS's)
$CC -w -Ifalcon -Iboard68k -Ic -I. -o build-board68k/test_input falcon/test_input.c
build-board68k/test_input > build-board68k/input.txt || { cat build-board68k/input.txt; exit 1; }
tail -1 build-board68k/input.txt

# The released A500 disks: every image in amiga/images is what its checksum list says, and the list
# names nothing else. A500_DISK is the one this tree builds (checked below with the m68k tools).
A500_DISK=calcsim-chess-a500-2027-rc1.adf
A500_GCC='m68k-linux-gnu-gcc (Debian 14.2.0-19) 14.2.0'
A500_AS='GNU assembler (GNU Binutils for Debian) 2.44'
(cd amiga/images && sha256sum --quiet -c SHA256SUMS) || { echo "willi: amiga/images differs from its SHA256SUMS" >&2; exit 1; }
[ "$(ls amiga/images | grep -v '^SHA256SUMS$' | sort)" = "$(awk '{print $2}' amiga/images/SHA256SUMS | sort)" ] \
  || { echo "willi: amiga/images and its SHA256SUMS name different files" >&2; exit 1; }
X68_DISK=calcsim-chess-x68000-2026.1.xdf   # the X68000's, in x68000/images: released, its bytes stay
(cd x68000/images && sha256sum --quiet -c SHA256SUMS) || { echo "willi: x68000/images differs from its SHA256SUMS" >&2; exit 1; }
[ "$(ls x68000/images | grep -v '^SHA256SUMS$' | sort)" = "$(awk '{print $2}' x68000/images/SHA256SUMS | sort)" ] \
  || { echo "willi: x68000/images and its SHA256SUMS name different files" >&2; exit 1; }
FALCON_DISK=calcsim-chess-falcon-2026.1.st # the Falcon's, in falcon/images: released, its bytes stay
(cd falcon/images && sha256sum --quiet -c SHA256SUMS) || { echo "willi: falcon/images differs from its SHA256SUMS" >&2; exit 1; }
[ "$(ls falcon/images | grep -v '^SHA256SUMS$' | sort)" = "$(awk '{print $2}' falcon/images/SHA256SUMS | sort)" ] \
  || { echo "willi: falcon/images and its SHA256SUMS name different files" >&2; exit 1; }
grep -q "  $A500_DISK\$" amiga/images/SHA256SUMS || { echo "willi: $A500_DISK is not in amiga/images/SHA256SUMS" >&2; exit 1; }

if command -v m68k-linux-gnu-as > /dev/null 2>&1; then
  mkdir -p build/gas
  for f in m68k/68020-040/*.s; do
    m68k-linux-gnu-as --register-prefix-optional -m68040 -o "build/gas/$(basename "$f" .s)-040.o" "$f"
  done
  for f in m68k/68020-030/*.s; do
    m68k-linux-gnu-as --register-prefix-optional -m68030 -o "build/gas/$(basename "$f" .s)-030.o" "$f"
  done
  for f in m68k/68000/*.s; do
    b=$(basename "$f" .s)
    python3 -I -B m68k/gen/dnix2gas.py "$f" > "build/gas/$b-000.s"
    m68k-linux-gnu-as --register-prefix-optional -m68000 -o "build/gas/$b-000.o" "build/gas/$b-000.s"
  done
  echo "willi: the three 68k routine sets assemble with $(m68k-linux-gnu-as --version | head -1)"
else
  echo "willi: GNU as for m68k not installed; the routine sets were not assembled"
fi
# the pieces en prise and the squares round the king, each in one pass, beside the plain question (tests/en_prise.c)
gcc -O2 -std=gnu89 -DEN_PRISE_CHECK -DNEAR_KING_CHECK -Ic -I. tests/en_prise.c c/board.c c/movegen.c c/see.c c/eval.c c/eval_tuned.c \
  c/net.c c/kpk_data.c c/tt.c c/search.c c/perft.c -o build/en_prise -lm
build/en_prise 2000 200000
# the network's table, which c/net.c fills by differences, beside the formula of its curves
gcc -O2 -std=gnu89 -DWILLI_PROFILE=1 -Ic -I. tests/net_table.c c/board.c c/movegen.c c/see.c c/eval.c c/eval_tuned.c \
  c/kpk_data.c c/tt.c c/search.c c/perft.c -o build/net_table -lm
build/net_table 20000
# the time a move as an average, its limit for one move and for a game (tests/time_bank.c)
gcc -O2 -std=gnu89 -DWILLI_PROFILE=1 -Ic -I. tests/time_bank.c c/board.c c/movegen.c c/see.c c/eval.c c/eval_tuned.c \
  c/net.c c/kpk_data.c c/tt.c c/search.c c/perft.c -o build/time_bank -lm
build/time_bank 9
build/time_bank 20 627    # the same with the A500 program's network and constants, at 1 to 15 seconds of its nodes, long and short games
if command -v m68k-linux-gnu-gcc > /dev/null 2>&1 && command -v cargo > /dev/null 2>&1; then
  cargo build --release --offline --quiet --manifest-path ../tools/m68k-run/Cargo.toml
  python3 -I -B tests/m68k/run.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run \
    --jobs "${WILLI_JOBS:-$(nproc)}" --host build/willi > build/m68k.txt || { cat build/m68k.txt; exit 1; }
  tail -9 build/m68k.txt   # the clocks of the five models, the memory of the 512 KB run, the verdict
  # a whole game with the routines alone, the A500 program's engine: the board and the move after every search
  python3 -I -B tests/m68k/gametest.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build > build/gametest.txt \
    || { cat build/gametest.txt; exit 1; }
  tail -1 build/gametest.txt
  # searches from positions that no game brings (a side far ahead, a king alone, ...), in C and with the routines alone
  python3 -I -B tests/m68k/rare.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build --depth 3 > build/rare.txt \
    || { cat build/rare.txt; exit 1; }
  tail -1 build/rare.txt
  # a whole game and histories at their bounds, each search stopped and the next one on what it left: every node, move, score and table as the C
  python3 -I -B tests/m68k/replay.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build \
    tests/m68k/replay_game.txt tests/m68k/replay_history.txt > build/replay.txt || { cat build/replay.txt; exit 1; }
  tail -1 build/replay.txt
  # T_NVU, whether a null move's cut-off is verified: round the border of 5 and 6 units, both sides, every branch in the routine, as the C
  python3 -I -B tests/m68k/units.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build > build/units.txt \
    || { cat build/units.txt; exit 1; }
  tail -1 build/units.txt
  # every test takes the options of the A500 program from amiga/a500.c; and pawns against a king alone, which games seldom reach: as the C
  python3 -I -B tests/m68k/options.py
  python3 -I -B tests/m68k/bare.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build > build/bare.txt \
    || { cat build/bare.txt; exit 1; }
  tail -1 build/bare.txt
  # the quiescence's floor on a small stack: whole searches that meet it, as the C; and a painted stack below it
  python3 -I -B tests/m68k/qfloor.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build > build/qfloor.txt \
    || { cat build/qfloor.txt; exit 1; }
  tail -1 build/qfloor.txt
  # what a search leaves of the board, judged by a program of its own that is linked with the A500 program's objects; and the same
  # tree with rubbish in every register that a routine may not rely on
  rm -f build/integrity-results.txt
  python3 -I -B tests/m68k/integrity.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build/integrity \
    --results build/integrity-results.txt --name short tests/m68k/integrity_short.txt > build/integrity.txt || { cat build/integrity.txt; exit 1; }
  head -1 build/integrity.txt
  python3 -I -B tests/m68k/garbage.py --cc m68k-linux-gnu-gcc --runner ../tools/m68k-run/target/release/m68k-run --out build/garbage \
    --tree . --main tests/m68k/identity.c --args "bench 4" > build/garbage.txt || { cat build/garbage.txt; exit 1; }
  tail -1 build/garbage.txt
  # CalcSim Chess Amiga 500: the AmigaDOS program, its disk, and the same program on the 68000
  # model with 1 MB (amiga/build.py); its game there as on the host, and its bench signature
  python3 -I -B amiga/build.py --cc m68k-linux-gnu-gcc --out build-amiga > build/amiga.txt || { cat build/amiga.txt; exit 1; }
  python3 -I -B amiga/test.py build-amiga/willi-m68k.elf ../tools/m68k-run/target/release/m68k-run \
    > build-amiga/test.txt || { cat build-amiga/test.txt; exit 1; }
  tail -1 build-amiga/test.txt
  # the program searches in its 68000 routines: the C behind them gives the same tree, only slower, and no other test sees which of the two ran
  python3 -I -B tests/m68k/inroutines.py --runner ../tools/m68k-run/target/release/m68k-run build-amiga/willi-m68k.elf > build-amiga/inroutines.txt \
    || { cat build-amiga/inroutines.txt; exit 1; }
  head -1 build-amiga/inroutines.txt
  # the boot block and the intro's loader with exec's calls answered by a test: the caches, and memory asked for by address
  python3 -I -B tests/m68k/loadtest.py build-amiga/calcsim-chess-a500.adf --runner ../tools/m68k-run/target/release/m68k-run --out build
  ../tools/m68k-run/target/release/m68k-run --cpu 68000 --ram 1 build-amiga/willi-m68k.elf bench 4 > build-amiga/bench.txt
  grep -q "nodes 8699 signature 11afcdd6" build-amiga/bench.txt || { echo "willi: the A500 program's bench 4 is not Willi V with 192 KB" >&2; cat build-amiga/bench.txt; exit 1; }
  # The two lines are those of Willi V with the program's 192 KB table (tests/signatures.json), the search of the
  # disk A500_DISK: a later tree may change the program's bytes (a new image in amiga/images) but not its search
  # without a new version, and these lines prove it. (Bench 4 and benchnodes 5000 of the earlier released disks, each
  # of which rebuilds from its tag: 2026.11, Willi IV.1 NN64, f4e2ffbb and 920b0aeb; 2026.10, Willi IV NN64, 88469d2e and 9610764d; 2026.7 to 2026.9, Willi II.4 light, ef66c9a5 and fc019942; 2026.4, Willi II.2 light, 89c58a1c and 6527025f; 2026.2, Willi II.1 light, 40a5932c
  # and 3b734fee.) A node limit is seen where the clock is
  # read, every WILLI_POLL nodes: 32 here as in the DS90's configuration, so the A500 program gives the dnix line
  ../tools/m68k-run/target/release/m68k-run --cpu 68000 --ram 1 build-amiga/willi-m68k.elf benchnodes 5000 > build-amiga/benchnodes.txt
  grep -q "nodes 45241 signature cc18b93a" build-amiga/benchnodes.txt || { echo "willi: the A500 program's benchnodes 5000 is not Willi V with 192 KB" >&2; cat build-amiga/benchnodes.txt; exit 1; }
  echo "willi: CalcSim Chess Amiga 500 builds, plays and searches Willi V with 192 KB on the 68000 model (bench 4 11afcdd6, benchnodes 5000 cc18b93a)"
  # The disk this tree builds is the released one in amiga/images, byte for byte, under the
  # toolchain the image was built with (A500_GCC, A500_AS): another GCC lays out other code (CI's
  # Ubuntu GCC 13.3.0 does), so under any other toolchain the sum of the disk built
  # is printed and not compared. A change to the program's bytes is a new image and a new row in
  # amiga/images/SHA256SUMS, and A500_DISK moves with it.
  built=$(sha256sum < build-amiga/calcsim-chess-a500.adf | cut -d' ' -f1)
  release=$(sed -n 's/^#define RELEASE "\(.*\)"$/\1/p' amiga/version.h)
  if [ "$A500_DISK" != "calcsim-chess-a500-$(printf %s "$release" | tr 'A-Z ' 'a-z-').adf" ]; then
    echo "willi: the disk built is $built, release $release, which has no image in amiga/images yet"
  elif [ "$(m68k-linux-gnu-gcc --version | head -1)" = "$A500_GCC" ] && [ "$(m68k-linux-gnu-as --version | head -1)" = "$A500_AS" ]; then
    cmp build-amiga/calcsim-chess-a500.adf "amiga/images/$A500_DISK" || { echo "willi: the disk built ($built) is not amiga/images/$A500_DISK" >&2; exit 1; }
    echo "willi: the disk built is amiga/images/$A500_DISK, byte for byte"
  else
    echo "willi: the disk built is $built; not compared with amiga/images/$A500_DISK (its toolchain: $A500_GCC; $A500_AS)"
  fi
  # the same engine without a screen, a UCI program for AmigaOS (headless/): a conversation on the host, moves, values and nodes as the C's and as
  # the disk's program; and the published files byte for byte, under the toolchain of the disk's image
  (cd headless/images && sha256sum --quiet -c SHA256SUMS) || { echo "willi: headless/images differs from its SHA256SUMS" >&2; exit 1; }
  python3 -I -B headless/build.py --cc m68k-linux-gnu-gcc --out build-headless > build/headless.txt || { cat build/headless.txt; exit 1; }
  python3 -B headless/talk.py --out build-headless
  python3 -B headless/test.py --runner ../tools/m68k-run/target/release/m68k-run --dir build-headless --depth 3
  python3 -B headless/same.py --runner ../tools/m68k-run/target/release/m68k-run --disk build-amiga/willi-m68k.elf --dir build-headless --depth 3
  if [ "$(m68k-linux-gnu-gcc --version | head -1)" = "$A500_GCC" ] && [ "$(m68k-linux-gnu-as --version | head -1)" = "$A500_AS" ]; then
    cmp build-headless/SHA256SUMS headless/images/SHA256SUMS || { echo "willi: the programs built are not those of headless/images" >&2; exit 1; }
    echo "willi: the UCI programs for AmigaOS built are those of headless/images, byte for byte"
  fi
  # CalcSim Chess X68000: the Human68k program, its floppy, and the same program on the 68000 model; the
  # engine of the Amiga 500's 2026.7 and 2026.9, so their two lines
  python3 -I -B x68000/build.py --cc m68k-linux-gnu-gcc --out build-x68000 > build/x68000.txt || { cat build/x68000.txt; exit 1; }
  python3 -I -B board68k/test.py build-x68000/chess-m68k.elf ../tools/m68k-run/target/release/m68k-run 68000 \
    > build-x68000/test.txt || { cat build-x68000/test.txt; exit 1; }
  tail -1 build-x68000/test.txt
  for what in "bench 4:nodes 19612 signature ef66c9a5" "benchnodes 5000:nodes 45246 signature fc019942"; do
    # shellcheck disable=SC2086  (the command's two words)
    ../tools/m68k-run/target/release/m68k-run --cpu 68000 --ram 1 build-x68000/chess-m68k.elf ${what%%:*} > build-x68000/bench.txt
    grep -q "${what#*:}" build-x68000/bench.txt || { echo "willi: the X68000 program's ${what%%:*} is not Willi II.4 light with 256 KB" >&2; cat build-x68000/bench.txt; exit 1; }
  done
  echo "willi: CalcSim Chess X68000 builds, plays and searches Willi II.4 light with 256 KB on the 68000 model (bench 4 ef66c9a5, benchnodes 5000 fc019942)"
  echo "willi: the floppy built is $(sha256sum < build-x68000/calcsim-chess-x68000.xdf | cut -d' ' -f1), the released x68000/images/$X68_DISK that of its release's tree"
  # CalcSim Chess Falcon: the TOS program, its floppy, and the same program on the 68030 model: the
  # engine of the Amiga 500's 2026.7 and 2026.9, so their two lines
  python3 -I -B falcon/build.py --cc m68k-linux-gnu-gcc --out build-falcon > build/falcon.txt || { cat build/falcon.txt; exit 1; }
  python3 -I -B board68k/test.py build-falcon/chess-m68k.elf ../tools/m68k-run/target/release/m68k-run 68030 \
    > build-falcon/test.txt || { cat build-falcon/test.txt; exit 1; }
  tail -1 build-falcon/test.txt
  for what in "bench 4:nodes 19612 signature ef66c9a5" "benchnodes 5000:nodes 45246 signature fc019942"; do
    # shellcheck disable=SC2086  (the command's two words)
    ../tools/m68k-run/target/release/m68k-run --cpu 68030 build-falcon/chess-m68k.elf ${what%%:*} > build-falcon/bench.txt
    grep -q "${what#*:}" build-falcon/bench.txt || { echo "willi: the Falcon program's ${what%%:*} is not Willi II.4 light with 256 KB" >&2; cat build-falcon/bench.txt; exit 1; }
  done
  echo "willi: CalcSim Chess Falcon builds, plays and searches Willi II.4 light with 256 KB on the 68030 model (bench 4 ef66c9a5, benchnodes 5000 fc019942)"
  # The released floppies are not compared: each is the build of the tree of its release, before the engine's routines changed
  # for Willi IV NN64. A new release is a new image here, compared byte for byte as the A500's is above.
  echo "willi: the floppy built is $(sha256sum < build-falcon/calcsim-chess-falcon.st | cut -d' ' -f1), the released falcon/images/$FALCON_DISK that of its release's tree"
elif [ "${WILLI_REQUIRE_M68K:-0}" = 1 ]; then
  echo "willi: the 68k identity runs need m68k-linux-gnu-gcc and cargo" >&2
  exit 1
else
  echo "willi: no m68k cross compiler or no cargo; the 68k identity runs were skipped"
fi
echo "Willi: the generated files are current, and every configuration and profile reproduces its signatures"
