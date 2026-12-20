#!/bin/bash
# xaver/gates.sh - one engine build of this source held against another, on every machine: the same searches node for
# node, and the cycles they take. For switches that must not change a search (core.asm), and for a machine's build
# against the MSX's.
#
#   HARNESS=<chessmsxh> KPK=<dir with KPKA.BIN, KPKD.BIN> bash xaver/gates.sh same <machine> OLD NEW POSITIONS...
#   HARNESS=...         T=<dir with the gate sets>        bash xaver/gates.sh pair MSX ZX
#
#   same   OLD and NEW are builds (<name>.bin and <name>.sym) for one machine: msx2 (Z80, 128 KB), turbor (R800, 256 KB),
#          zx48, zx128. Every position at 2,048 nodes; move, score, depth, nodes and the fingerprint of every node's
#          window and move must agree.
#   pair   a 128K build against an MSX build with the same options and the same geometry of the table: mates, searches
#          by depth, perft, keys and scores from scratch, the undo record, repetitions, key collisions.
#
# Each machine gets its own settings. The MSXTT* variables describe the MSX harness's table; on the ZX Spectrum side the
# same cells hold the list of RAM banks, so they must not reach it (20 Dec 2026: they did, the engine then wrote to ROM,
# and six gates failed that the same build passes). A gate passes on its verdict line, not on the exit code alone.
# At most JOBS (3) processes. Cycles are emulated: the host's load does not change them.
set -u
H=${HARNESS:?the harness binary}; JOBS=${JOBS:-3}; O=$(mktemp -d); export H O
norm() { sed -E 's/[0-9.,]+ (T|T\/n|T\/leaf|c\/n|cycles|cycles\/leaf|n\/s|leaves\/s|states\/n)\b/# \1/g; s/[0-9.]+x\b/#x/g; s/\([^)]*MHz[^)]*\)/(#)/g; s/ +#/ #/g' "$1" | grep -v "MSXTTWIDE store check"; }
same1() {
    local f=$1 n; n=$(basename "$f"); export XAVERKPK=$KPK
    nice -n 19 "$H" fpbench "$OLD.bin" "$OLD.sym" "$f" 2048 > "$O/old-$n" 2>&1 || { echo "FAIL $n: the old build did not finish"; return; }
    nice -n 19 "$H" fpbench "$NEW.bin" "$NEW.sym" "$f" 2048 > "$O/new-$n" 2>&1 || { echo "FAIL $n: the new build did not finish"; return; }
    if cmp -s <(sed -E 's/ [0-9]+ cycles [^ ]+ c\/n//' "$O/old-$n") <(sed -E 's/ [0-9]+ cycles [^ ]+ c\/n//' "$O/new-$n"); then
        echo "ok   $n: $(tail -n 1 "$O/old-$n" | grep -oE '[0-9.]+ c/n') -> $(tail -n 1 "$O/new-$n" | grep -oE '[0-9.]+ c/n')"
    else echo "FAIL $n: $(tail -n 1 "$O/old-$n") | $(tail -n 1 "$O/new-$n")"; fi
}
pair1() {   # NAME "MSX settings" harness arguments
    local n=$1 m=$2 z=X=1 a b; shift 2
    case $m in *MSXSELF=1*) z=MSXSELF=1;; esac                  # the one setting both sides take
    env $m MSXBIN="$MSX.bin" MSXSYM="$MSX.sym" nice -n 19 "$H" "$@" > "$O/$n.msx" 2>&1; a=$?
    env $z MSXBIN="$ZX.bin" MSXSYM="$ZX.sym" nice -n 19 "$H" "$@" > "$O/$n.zx" 2>&1; b=$?
    if [ $a$b = 00 ] && tail -n 1 "$O/$n.zx" | grep -qE 'ALL (OK|EQUAL)' && cmp -s <(norm "$O/$n.msx") <(norm "$O/$n.zx")
    then echo "ok   $n: $(tail -n 1 "$O/$n.zx" | cut -c1-70)"; else echo "FAIL $n rc $a/$b: $(tail -n 1 "$O/$n.zx" | cut -c1-100)"; fi
}
export -f norm same1 pair1
pool() { xargs -P "$JOBS" -d '\n' -I{} bash -c '{}' | tee "$O/log"; }
case ${1:-} in
same)
    m=$2; OLD=$(readlink -f "$3.bin"); NEW=$(readlink -f "$4.bin"); export OLD=${OLD%.bin} NEW=${NEW%.bin} KPK=${KPK:?}; shift 4
    case $m in
        msx2) export XAVERMACH=msx XAVERCPU=z80 XAVERSEGS=8;;
        turbor) export XAVERMACH=msx XAVERCPU=r800 XAVERSEGS=16;;
        zx48|zx128) export XAVERMACH=$m;;
        *) echo "machine $m: msx2 turbor zx48 zx128"; exit 2;;
    esac
    for f in "$@"; do echo "same1 '$(readlink -f "$f")'"; done | pool;;
pair)
    MSX=$(readlink -f "$2.bin"); ZX=$(readlink -f "$3.bin"); export MSX=${MSX%.bin} ZX=${ZX%.bin} T=${T:?}
    W=MSXTTWIDE=2; N=MSXTTOFF=1
    { echo "pair1 mates5 '$W MSXSELF=1' mates $T/mates-w3.txt 5"; echo "pair1 mates4 '$W MSXSELF=1' mates $T/mates-w3.txt 4"
      for d in 4 3 2; do echo "pair1 go$d '$W MSXSELF=1' go $T/go-positions.txt $d"; done
      echo "pair1 perft $N perft $T/perft-2026.txt"; echo "pair1 zcheck1 $N zcheck $T/perft-2026.txt 120"
      echo "pair1 zcheck2 $N zcheck $T/go-positions.txt 120"; echo "pair1 undom $W undo $T/mates-w3.txt 4"
      echo "pair1 undo3 $W undo $T/go-positions.txt 3"; echo "pair1 undo2 $W undo $T/go-positions.txt 2"
      echo "pair1 rep $N repstate $T/rep-g004.txt"; echo "pair1 keycoll $N keycoll 200 1"; } | pool;;
*) sed -n '2,24p' "$0"; exit 2;;
esac
n=$(grep -c '^ok ' "$O/log"); x=$(grep -vc '^ok ' "$O/log")
echo "gates: $n passed, $x failed; logs in $O"
[ "$n" -gt 0 ] && [ "$x" = 0 ]
