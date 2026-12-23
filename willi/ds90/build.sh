# CalcSim Chess DS90 on D-NIX 5.3: the engine's own program (willi: perft, bench) and dchess, the
# game on the VT340, both from one set of objects. Run on the DS90 in the directory that
# ds90/mkfloppy.py's floppy unpacks to (every source beside this file):
#   sh build.sh              with the 68000 routines
#   sh build.sh check        each routine beside its C on every call (slow; stops at a difference)
#   sh build.sh c            in C alone
# The D-NIX console line holds 256 characters: the switches stay in this file, and every line of
# it stays under 200 (tests/run.sh checks it).
A=-DASM68K
S="gencap enprise seeatt makemove genfull evaluate attacked givescheck seege"
S="$S pawnfill qsearch checkinfo legalnic legalfilt sortstable pickcap pickquiet mobscan net"
case "$1" in
check)	A="-DASM68K -DASM68K_CHECK" ;;
c)	A= S= ;;
esac
E="dnixport board movegen perft see eval eval_tuned net kpk_data tt search"
for f in $E uci main regis san game dchess
do
	echo "== $f"
	cc -O -DDNIX -Iinc $A -c $f.c || exit 1
done
for s in $S
do
	echo "== $s"
	cc -c $s.s || exit 1
done
O=
for f in $E $S
do
	O="$O $f.o"
done
cc -o willi uci.o main.o $O || exit 1
cc -o dchess regis.o san.o game.o dchess.o $O || exit 1
echo built
