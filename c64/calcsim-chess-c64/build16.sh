#!/bin/sh
# build16.sh NET OUTDIR COMMIT [SWITCH...]: the match form with a network of 16 sums a view and the board in characters: the program, packed, as a play
# disk and as a tape. build.sh makes 2026.10 and 2026.11 with it.
#   NET      a network file of ../../leo/net (netsrc12.py describes it); its sources go to OUTDIR/net
#   COMMIT   seven hexadecimal digits, the build id the program carries (src/chess64.a, "BID")
#   SWITCH   more switches for the program, as -DSTQW=21 -DFHLD=1 -DFBLOW=2; -DFNUMS=4 takes the search's numbers from src/nums-m29.a
#   DISK     in the environment: the disk's name and ID, as "leo viii.2,6a"; a release needs its own (../../tools/diskid)
#   REL      in the environment: 1 (the default) the names of 2026.10, 3 those of 2026.11 (src/program/release.a)
# Products: match.prg (.sym, .lst), chess.prg, chess.d64, chess.tap. Needs what build.sh needs.
set -eu
NET=$(realpath "$1"); mkdir -p "$2/net"; OUT=$(cd "$2" && pwd); ID=$((0x$3)); shift 3
cd "$(dirname "$0")"
LEO=$(cd ../../leo && pwd)
python3 -B "$LEO/net/netsrc12.py" "$NET" "$OUT/net"
ENGINE="-DLV=81 -DNNH=16 -DFN12=1 -DFNBK=1 -DFNBC=1 -DFTUNE=1 -DMATEX=52 -DFSTC=1 -DSTPWN=1"
(cd src && acme -I "$LEO" -I "$OUT/net" -DBUILDC=$ID -DBUILDDIRTY=0 -DFREL="${REL:-1}" -DFFAST=1 -DFCHB=1 $ENGINE "$@" \
  -f cbm -o "$OUT/match.prg" --symbollist "$OUT/match.sym" -r "$OUT/match.lst" chess64-match.a)
python3 -B tools/memmap.py "$OUT/match" tools/memmap.txt | tail -1
sh tools/pack/pack.sh "$OUT/match.prg" "$OUT/chess.prg" be00 e000
(cd src && acme -I "$LEO" -DBUILDC=$ID -DBUILDDIRTY=0 -DLV=81 -DFREL="${REL:-1}" -f cbm -o "$OUT/boot.prg" --symbollist "$OUT/boot.sym" chess64-boot.a)
rm -f "$OUT/chess.d64"
c1541 -format "${DISK:-leo viii.2,c6}" d64 "$OUT/chess.d64" > /dev/null 2>&1
c1541 "$OUT/chess.d64" -write "$OUT/boot.prg" chess64 > /dev/null 2>&1
c1541 "$OUT/chess.d64" -write "$OUT/chess.prg" chess64.main > /dev/null 2>&1
python3 -B tools/cbmtap.py c64 CHESS "$OUT/chess.prg" "$OUT/chess.tap" > /dev/null
(cd "$OUT" && sha256sum match.prg chess.prg chess.d64 chess.tap)
