#!/bin/sh
# Builds Karl, the chess engine for 32-bit x86, as a console program for Linux and for Windows NT 4.0, and checks both.
#
# Karl is meant for a Pentium Pro under Windows NT 4.0. The Linux build is the same C for the same processor, where it
# can be tested without that machine: what differs under Windows is the C library, not the search.
#   - the C in c/ and uci/ is strict C89, compiled for the Pentium Pro: no MMX and no SSE, which that processor lacks.
#     The objects are searched for such instructions, so a changed flag or compiler default shows;
#   - every line of tests/signatures.json, node for node, in four builds: the C alone in 64 and in 32 bits, the program
#     with the assembly routines of p6/ and net/, and a check build that runs each routine beside its C on every call;
#   - the same four builds with the evaluation that the network replaced (make NET=, directories build-own*). They search
#     the tree Karl started from, so their lines are those of Willi III.3, and the two files are compared;
#   - the routines against their C with all arguments in random games (tests/twins.c), and faults planted in the
#     routines, each of which that comparison must find (tests/faults.py, and tests/netfaults.py for the network);
#   - the choice of the next move against its specification, every list to its end (tests/picks.c), and the C and the
#     assembly with every option turned over (tests/options.py);
#   - the quiescence search, which cannot run beside its C, by what each node writes down in two programs, and faults
#     planted in it (tests/qtrace.py, tests/qnodes.c, tests/qfaults.py);
#   - the clock model against loops whose clocks the manual gives (tools/p6sim_test.py); no figure depends on it here;
#   - the UCI dialogue (test_uci.py): the program against its own C alone, and the one with the earlier evaluation
#     against Willi, the engine Karl started from: the same lines but for the name;
#   - the tables of king and pawn against king by their values, with planted faults (tests/kpk_data.py);
#   - won endings against a bare king, played to the mate (tests/endings.py);
#   - the window's game (window/test_game.c), its rules and its notation;
#   - if the cross compiler is installed (gcc-mingw-w64-i686), karl.exe: the system's calls come from win32/, and the
#     program may import only the functions named in win32/imports.txt, all of which NT 4.0 has. CI runs karl.exe on a
#     Windows of today against the same signatures and the recorded dialogue.
# Needs Python 3, make, binutils and a C compiler with its 32-bit C library (gcc-multilib on Debian and Ubuntu).
# KARL_REQUIRE_MINGW=1 (as in CI) makes a missing cross compiler an error instead of a note.
# Products go to karl/build/ and karl/build-*/ (not tracked).
#   sh karl/build.sh         (from anywhere)
set -eu
cd "$(dirname "$0")"
CC=${CC:-cc}
CC32=${CC32:-$CC}       # the compiler for the 32-bit build, if it is another one
NAME=$(python3 -I -B version.py ENGINE)     # what the program calls itself,
OLD=$(python3 -I -B version.py SEARCH)      # and with the evaluation before the network
NOW="Karl"              # its search in tests/signatures.json
START="Willi III.3"     # the version whose search it started from
BEFORE="Karl before the network"    # that search in Karl's sources, in tests/signatures.json
# _DEFAULT_SOURCE: in strict C89 glibc's signal() is System V's, whose handler serves once; the second SIGUSR1 would
# end the program
STRICT="-O2 -std=c89 -pedantic -Wall -Wextra -Werror -Wno-long-long -D_DEFAULT_SOURCE"
X86="-m32 -march=pentiumpro -fno-pie -no-pie"      # code for a fixed address, as in the Windows program: one register more

no_mmx() {      # no_mmx BUILD_DIR FORMAT [OBJDUMP]: the objects are 32-bit x86 without MMX and SSE
  "${3:-objdump}" -d "$1"/*.o > "$1/code.txt"
  grep -q "$2" "$1/code.txt" || { echo "karl: the objects of $1 are not $2" >&2; exit 1; }
  if grep -E '%[xyz]?mm[0-7]|[[:space:]]emms' "$1/code.txt" | head -5 | grep . >&2; then
    echo "karl: $1 uses MMX or SSE, which a Pentium Pro lacks" >&2
    exit 1
  fi
}

check() {       # check BUILD_DIR VERSION: its program gives every line of that version's signatures
  python3 -I -B tests/check.py "$1/karl" "$2" > "$1/check.txt" || { cat "$1/check.txt"; exit 1; }
  echo "$1: $(tail -1 "$1/check.txt")"
}

python3 -I -B - "$START" "$BEFORE" <<'EOF'
import json, sys
willi, karl = (json.load(open(f))["versions"] for f in ("../willi/tests/signatures.json", "tests/signatures.json"))
start = willi[sys.argv[1]]
for line in start["bench"] + [start["perft_suite"], start["verify"], start["abtest"]]:
    assert "default" in line.pop("config")
if start != karl[sys.argv[2]]:
    sys.exit("karl: the lines of %s in tests/signatures.json are not %s's" % (sys.argv[2], sys.argv[1]))
EOF

# the line that the Windows program's self-test compares itself with (win32/selftest.h)
python3 -I -B - "$NAME" "$NOW" <<'EOF'
import json, re, sys
want = dict(re.findall(r'#define SELFTEST_(\w+) "?([^"\n]+)"?', open("win32/selftest.h").read()))
rows = json.load(open("tests/signatures.json"))["versions"][sys.argv[2]]["bench"]
if want["ENGINE"] != sys.argv[1] or not any(str(r["depth"]) == want["DEPTH"] and "0x" + r["signature"] == want["SIGNATURE"] and r["options"] == ["Hash=8"] for r in rows):
    sys.exit("karl: win32/selftest.h is not %s's line of tests/signatures.json" % sys.argv[1])
EOF

# generated by Willi's tools, and compared with the generators' output there
# (Willi's file goes on with a table for its own networks, which Karl does not have)
head -n "$(wc -l < c/lmr.h)" ../willi/c/lmr.h | cmp c/lmr.h -

# The tables of king and pawn against king: Willi's file may store them in another form, so the values are compared, not the files.
# One wrong bit in either table and one wrong digit in Willi's head must be found.
python3 -I -B tests/kpk_data.py c/kpk_data.c ../willi/c/kpk_data.c
mkdir -p build/kpk
awk '/^const/ { t++ } t == 1 && !d && sub(/0xfc/, "0xfd") { d = 1 } { print }' c/kpk_data.c > build/kpk/attacker.c
awk '/^const/ { t++ } t == 2 && !d && sub(/0xc0/, "0xc1") { d = 1 } { print }' c/kpk_data.c > build/kpk/defender.c
sed '/kpk-d.bin/s/sha256 e/sha256 f/' ../willi/c/kpk_data.c > build/kpk/head.c
for f in "build/kpk/attacker.c ../willi/c/kpk_data.c" "build/kpk/defender.c ../willi/c/kpk_data.c" "c/kpk_data.c build/kpk/head.c"; do
  # shellcheck disable=SC2086
  if python3 -I -B tests/kpk_data.py $f 2> build/kpk/said.txt; then echo "karl: a planted fault in the tables of king and pawn was not found ($f)"; exit 1; fi
  cat build/kpk/said.txt
done

# four DIRECTORY VERSION NET: the C alone in 64 and 32 bits, the program, the check build with the comparison in random games
four() {
  make -s CC="$CC" B="$1-64" CFLAGS="$STRICT" NET="$3"
  check "$1-64" "$2"
  make -s CC="$CC32" B="$1-c" CFLAGS="$X86 $STRICT" NET="$3"
  check "$1-c" "$2"
  make -s CC="$CC32" B="$1" CFLAGS="$X86 $STRICT" ASM=-DKARL_ASM NET="$3"
  no_mmx "$1" elf32-i386
  check "$1" "$2"
  make -s CC="$CC32" B="$1-check" CFLAGS="$X86 $STRICT" ASM="-DKARL_ASM -DKARL_ASM_CHECK" NET="$3" "$1-check/karl" "$1-check/twins"
  check "$1-check" "$2"
  "$1-check/twins" tests/perftsuite.epd 300
  for b in "$1-c" "$1" "$1-check"; do
    asm=; [ "$b" = "$1" ] && asm=-DKARL_ASM; [ "$b" = "$1-check" ] && asm="-DKARL_ASM -DKARL_ASM_CHECK"
    make -s CC="$CC32" B="$b" CFLAGS="$X86 $STRICT" ASM="$asm" NET="$3" "$b/picks"
    "$b/picks" tests/perftsuite.epd 300
  done
  python3 -I -B tests/options.py "$1-c/karl" "$1/karl" > "$1/options.txt" || { cat "$1/options.txt"; exit 1; }
  tail -1 "$1/options.txt"
}

faults() {      # faults PROGRAM BUILD_DIR: every planted fault is found
  CC32=$CC32 python3 -I -B "tests/$1.py" "$2" > "$2/$1.txt" || { cat "$2/$1.txt"; exit 1; }
  tail -1 "$2/$1.txt"
}

four build "$NOW" -DKARL_NET
four build-own "$BEFORE" ""
faults faults build-own-check
faults netfaults build-check

# trace NAME NET: the quiescence search of the C and of p6/qsearch.S, node by node (tests/qtrace.py)
trace() {
  for how in "c -DKARL_QTRACE" "asm -DKARL_ASM -DKARL_QTRACE"; do
    make -s CC="$CC32" B="build-trace-$1-${how%% *}" CFLAGS="$X86 $STRICT" ASM="${how#* }" NET="$2" \
      "build-trace-$1-${how%% *}/karl" "build-trace-$1-${how%% *}/qnodes"
  done
  python3 -I -B tests/qtrace.py "build-trace-$1-c" "build-trace-$1-asm" > "build-trace-$1-asm/qtrace.txt" ||
    { cat "build-trace-$1-asm/qtrace.txt"; exit 1; }
  tail -1 "build-trace-$1-asm/qtrace.txt"
}
trace net -DKARL_NET
trace own ""
CC32=$CC32 python3 -B tests/qfaults.py build-trace-net-c build-trace-net-asm > build-trace-net-asm/qfaults.txt ||
  { cat build-trace-net-asm/qfaults.txt; exit 1; }
tail -1 build-trace-net-asm/qfaults.txt
"$CC" -O2 -Wall -Wextra -o build-check/p6sim tools/p6sim.c
python3 -I -B tools/p6sim_test.py build-check/p6sim > build-check/p6sim.txt || { cat build-check/p6sim.txt; exit 1; }
echo "p6sim: $(grep -c '^ok' build-check/p6sim.txt) loops within the manual's rules"

make -s -C ../willi CC="$CC" B=../karl/build-willi CFLAGS="$STRICT"
dialogue() {    # dialogue BUILD_DIR NAME REFERENCE ITS_NAME
  python3 -I -B test_uci.py "$1/karl" "$2" "$3" "$4" "$1/dialogue.txt" > "$1/uci.txt" || { cat "$1/uci.txt"; exit 1; }
  tail -1 "$1/uci.txt"
}
dialogue build "$NAME" build-64/karl "$NAME"
dialogue build-own "$OLD" build-willi/willi "$START"
python3 -I -B tests/endings.py build/karl > build/endings.txt || { cat build/endings.txt; exit 1; }
tail -1 build/endings.txt
echo "karl: $NAME ($(wc -c < build/karl) bytes, 32 bits) uses no MMX or SSE; with its earlier evaluation it searches as $START"

# the window's game: notation, the ends of a game, taking back; without a window, on this host
mkdir -p build-game
"$CC" $STRICT -Wno-overlength-strings -Ic -I. -Iwindow window/test_game.c window/game.c window/pgn.c c/board.c c/movegen.c -o build-game/test_game
build-game/test_game > build-game/game.txt || { cat build-game/game.txt; exit 1; }
tail -1 build-game/game.txt

MINGW=i686-w64-mingw32
if command -v $MINGW-gcc > /dev/null 2>&1; then
  W=build-win
  mkdir -p $W
  FLAGS="-march=pentiumpro -O2 -std=gnu89 -Wall -Wextra -Werror -Wno-long-long"
  # these run before it is known whether the processor is new enough (win32/report.c), so they are for a 486
  OLD486="-march=i486 -O2 -std=gnu89 -Wall -Wextra -Werror -Wno-long-long -Wno-cast-function-type -Wno-format-truncation -Iwin32 -Ic -I."
  $MINGW-gcc $FLAGS -Iwin32 -I. -c win32/system.c -o $W/system.o
  for f in report selftest; do
    $MINGW-gcc $OLD486 -c win32/$f.c -o $W/$f.o
  done
  make -s CC=$MINGW-gcc B=$W CFLAGS="$FLAGS -Iwin32" ASM=-DKARL_ASM EXTRAOBJS="$W/system.o $W/report.o $W/selftest.o"
  # 8 MB of stack instead of 1: a frame of the search is large, and it may go more than 100 plies deep
  $MINGW-gcc -s -Wl,--stack,8388608 -Wl,--major-os-version=4,--minor-os-version=0 \
    -Wl,--major-subsystem-version=4,--minor-subsystem-version=0 -Wl,--no-insert-timestamp -o $W/karl.exe $W/*.o
  no_mmx $W pe-i386 $MINGW-objdump
  python3 -I -B win32/imports.py $MINGW-objdump $W/karl.exe win32/imports.txt

  # the window: a program of its own, with the engine's board and rules (window/)
  W=build-window
  mkdir -p $W
  python3 -I -B window/icon.py $W/chess.ico
  cmp $W/chess.ico window/chess.ico
  FLAGS="$FLAGS -DWINVER=0x0400 -D_WIN32_WINNT=0x0400 -Ic -I. -Iwindow -Iwin32"
  for f in window/main window/engine window/files window/settings window/boardwin window/pieces window/game window/pgn c/board c/movegen; do
    $MINGW-gcc $FLAGS -c $f.c -o $W/${f#*/}.o
  done
  for f in win32/report window/selftest; do
    $MINGW-gcc $OLD486 -DWINVER=0x0400 -D_WIN32_WINNT=0x0400 -Iwindow -c $f.c -o $W/${f#*/}.o
  done
  $MINGW-windres -DWINVER=0x0400 -Iwindow -I. window/window.rc $W/window.o
  $MINGW-gcc -s -mwindows -Wl,--major-os-version=4,--minor-os-version=0 -Wl,--major-subsystem-version=4,--minor-subsystem-version=0 \
    -Wl,--no-insert-timestamp -o $W/cschess.exe $W/*.o -lgdi32 -luser32 -lcomdlg32 -ladvapi32
  no_mmx $W pe-i386 $MINGW-objdump
  python3 -I -B win32/imports.py $MINGW-objdump $W/cschess.exe win32/imports-window.txt
  python3 -I -B window/floppy.py $W/cschess.exe build-win/karl.exe $W/calcsim-chess-nt.img
  sha256sum $W/cschess.exe build-win/karl.exe $W/calcsim-chess-nt.img
elif [ "${KARL_REQUIRE_MINGW:-0}" = 1 ]; then
  echo "karl: the Windows program needs $MINGW-gcc" >&2
  exit 1
else
  echo "karl: no $MINGW-gcc; the Windows program was not built"
fi
