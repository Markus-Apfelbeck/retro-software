#!/bin/sh
# xaver/build.sh - assembles the Xaver chess engine (engine/src/core.asm) for every machine profile and checks each
# binary against engine/SIGNATURES (sha256). One source serves every machine; a profile is a set of assembler options
# (core.asm: MACH selects the memory map and the banking, XV the engine's option set). The profiles:
#   msx      core.bin    MACH 0, XV 4, FTTOB 1: Xaver III.1 for the MSX (CalcSim Chess MSX 2026.6 revision 2), 0100h-3FFFh
#   msx-xv4  xaver31.bin MACH 0, XV 4: the same without the cure FTTOB (2026.6), for its signature
#   msx-xv3  xaver3.bin  MACH 0, XV 3: Xaver III (2026.5), for its signature
#   msx-xv2  xaver2.bin  MACH 0, XV 2: Xaver II (2026.4), for its signature
#   msx-xv1  xaver1.bin  MACH 0, XV 1: Xaver 1 (2026.2, 2026.3), for its signature
#   zx48     zx48.bin    MACH 1, XV 3: Xaver III for the ZX Spectrum 48K (CalcSim Chess ZX Spectrum 2026.1), 8100h-BFFFh
#   zx48t    zx48t.bin   MACH 1, XV 3, ZXTT 1: the same with CalcSim Chess C64's 3.5 KB table at 5B00h-68FFh
#                        (CalcSim Chess ZX Spectrum 2026.2, its 48K tape and cartridge)
#   zx128    zx128.bin   MACH 2, XV 3: the ZX Spectrum 128K, the table in RAM banks paged in at C000h by the table's routines
#                        (CalcSim Chess ZX Spectrum 2026.2's 128K tape, in test; TTCLR's fix of 2026.3 changed it, #4514)
#   zx48t31  zx48t31.bin MACH 1, ZXTT 1, XV 4, FAVD 0: Xaver III.1 on the 48K without the avoid list (a 48K tape
#                        in test, the bytes of a match under way)
#   zx48t31c zx48t31c.bin the same and FTTOB 1, the cure of calcsim #4593, as in zx128iv: the 48K tape and the cartridge this
#                        source builds, in test; four bytes differ, trees and T states are zx48t31's
#   zx12831  zx12831.bin MACH 2, XV 4, FAVD 0: the same on the 128K; never released, the engine Xaver IV was measured against
#   zx48iv   zx48iv.bin  MACH 1, ZXTT 1, XV 5, FAVD 0, FRTF 1, FTTOB 0: Xaver IV on the 48K, in test: the corrections, the
#                        speed options that need no bank, the root's pawn-file tables, the clock read every 32 nodes (FPOLL,
#                        with FRTF); the bytes the match of 2026.4 against 2026.3 at AVG30 measured (x448)
#   zx48ivc  zx48ivc.bin the same and FTTOB 1, the cure of calcsim #4593, as in zx128iv: CalcSim Chess ZX Spectrum 2026.4's
#                        48K tape and the cartridge this source builds, in test
#   zx128iv  zx128iv.bin MACH 2, XV 5, FAVD 0, FPMK 1, FRTB 1: Xaver IV on the 128K (CalcSim Chess ZX Spectrum 2026.3, its 128K
#                        tape), and zx128iv.img, its root tables with the routine that fills them, for RAM bank 3
#   zx128ive zx128ive.bin the same and FTTE 1 (calcsim #4710: an empty slot of the table is never found; TTCLR clears only the
#                        depth planes in banks 4 and 6): the 128K tape 2026.4; zx128ive.img, its tables, equals zx128iv.img
#   zx128ivs zx128ivs.bin zx128ive and the speed options (SPEED below, FZKP): the same tree in 9.7 % fewer T-states a node: CalcSim
#                        Chess ZX Spectrum 2026.5's 128K tape; zx128ivs.img, its tables, equals zx128iv.img
#   zx128n   zx128n.bin  MACH 2, XV 5, FNET 2: Xaver V on the 128K, whose values are a network's (32 sums a side): CalcSim Chess ZX
#                        Spectrum 2026.6's 128K tape; zx128n.net, the network for RAM banks 1 and 3; zx128n.b7, the code
#                        of the value cache for bank 7 at C500h
#   cpcn     cpcn.bin    zx128n for the Amstrad and Schneider CPC 6128 (CPC 1), with two cures (FBCO, FNGC): its addresses 8000h lower, the banks 4 to 7 at 4000h;
#                        cpcn.net for banks 4 and 5, cpcn.b7 for bank 7: CalcSim Chess CPC
#   zx128z   zx128z.bin  MACH 2, XV 5, FNET 2, NZONES 2: Xaver V NNUE 32, the 128K tape 2027 RC1: 32 mirrored sums in two king zones; zx128z.net, for RAM banks 1, 3
#                        and 6; zx128z.b7, as zx128n.b7
#   zx48n    zx48n.bin   MACH 1, XV 5, FNET 2: Xaver V on the 48K, whose values are a network's (16 mirrored sums a side); zx48n.net, the block for
#                        C700h-F8FFh: weights, code in place and what runs once; zx48n.low and .top, weights below and behind the program: the 48K tape 2027 RC3
#   zx48ivs  zx48ivs.bin zx48ivc and the speed options, FUN0 1 (calcsim #5127: the 40th undo record off the code beside it):
#                        2026.5's 48K tape and cartridge
#   t100r2   t100r2.bin  MACH 3, XV 4, FTTOB 1: the engine of CalcSim Chess T100 2026.1 and its revision 2, for its signature
#   t100     t100.bin    MACH 3, XV 4, FTTOB 1, FTTE 1: core.bin's engine with the cure of calcsim #4710, for the Toshiba T100
#                        and Pasopia PA7010 (CalcSim Chess T100 2026.1 revision 3), 0100h-3FFFh
#   t100p    t100p.bin   t100 with FPVS 3 and FRSTP 1: later root moves by a null window, a stop inside the second search plays that move
#   t100f    t100f.bin   t100p with the mates beyond any material (FMFAR 1, calcsim #5457): CalcSim Chess T100 2026.3
#   msxiv    msxiv.bin   MACH 0, XV 5, FRTB 1: Xaver IV for the MSX (CalcSim Chess MSX 2026.8); its table sets (msxiv.img,
#                        TABLES.BIN) go through ENG_DATA, from a 128 KB mapper up (FSEGB; with -DFSEGB=0 from 256 KB)
#   msxivs   msxivs.bin  MACH 0, XV 5, FRTB 1 and the speed steps (MSXSPEED below): Xaver IV's moves, scores and nodes in fewer
#                        cycles; the next CalcSim Chess MSX plays it on machines without 128 KB of mapped RAM
#   msxivf   msxivf.bin  msxivs with the mates beyond any material (FMFAR 1, calcsim #5457): CalcSim Chess MSX 2026.10 with 64 KB
#   msxn     msxn.bin    MACH 0, XV 5, the speed steps, FPVS 3 (the zero-window search of the root's moves) and the network of 32
#                        sums a side (FNET 2, data/zx128-net32.zn, the ZX Spectrum 128K's): from 128 KB on. Its files
#                        msxn.neta, .netb (the network) and .netr (the routine, src/xnet.asm) go through ENG_DATA
#   msxw     msxw.bin    msxr with scale and margin in a form that the program can change with the level (FSWT 1): the engine of CalcSim Chess MSX 2026.10
#   msxwh    msxwh.bin   the same at the other setting, scale 28 and margin 75; no program loads it, tools/switch.py compares the two
#   msxr     msxr.bin    msxn with FRSTP 1: a stop inside the second search of a root move plays that move (nine bytes): the engine
#                        of CalcSim Chess MSX 2026.9. Its network files are msxn's
# An engine with FVD8 (XV 5) is refused if a move could change a table value by more than 127 (engine/tools/stepbound.py).
# and the K+P v K bitbase (engine/tools/kpkgen.py -> engine/build/kpk-a.bin, kpk-d.bin), which every machine with the
# room for it loads. Products: engine/build/<file> and its .sym (not tracked). The machines' own build scripts call
# this first and take the engine from there.
# sjasmplus writes its SAVEBIN output even when a later pass reports errors, so every output is deleted unless the log
# ends in "Errors: 0" (a partial binary must never reach an image).
# Needs: sjasmplus 1.21.0 and Python 3.
#   sh xaver/build.sh            (from anywhere)
set -u
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/engine" || exit 2
mkdir -p build

sha() { python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$1"; }

# profile <file> <options...>: assemble core.asm with the options, keep build/<file> and its symbols on a clean log,
# and check the binary against SIGNATURES.
profile() {
    f=$1; shift
    b=${f%.bin}
    rm -f build/core.b7k "build/$b.b7k"                # only some engines write it: none may be taken over from another assembly
    log=$(cd src && sjasmplus --nologo --sym="../build/$b.sym" "$@" core.asm 2>&1)
    echo "$log" | grep -E "error|warning"
    if ! echo "$log" | grep -q "^Errors: 0,"; then
        rm -f build/core.bin "build/$f"
        echo "BUILD FAILED: core.asm $*"; exit 1
    fi
    case "$*" in
    *-DFKEY1=1*)                                    # the 48K's network: its weights into the engine and into a block of its own
        python3 -B tools/net48.py join $ZN48 build/core.bin build/core.n48 "build/$b" || exit 1
        rm -f build/core.bin build/core.n4?
        for x in net low top; do                    # low: the weights below the program, 6200h-67FFh; top: those behind it, 7E00h-80FFh
            want=$(awk -v f="$b.$x" '$2 == f {print $1}' SIGNATURES); got=$(sha "build/$b.$x")
            [ "$want" = "$got" ] || { echo "engine signature MISMATCH: $b.$x $got (want ${want:-none})"; exit 1; }
            echo "engine signature OK: $b.$x $got"
        done;;
    *) [ "$f" = core.bin ] || mv build/core.bin "build/$f";;
    esac
    case "$*" in *-DMACH=1*|*-DMACH=2*) ;; *-DFNET=2*)          # the MSX's network: its routine (xnet.asm), then the three files ENG_DATA takes
        log=$(cd src && sjasmplus --nologo -DMSX=1 -DNBA=10 -DNBB=11 "-DOUTNAME=\"../build/$b.rt\"" xnet.asm 2>&1)
        echo "$log" | grep -q "^Errors: 0," || { echo "$log"; rm -f "build/$b.rt"; echo "BUILD FAILED: xnet.asm"; exit 1; }
        python3 -B tools/netfiles.py data/zx128-net32.zn "build/$b.rt" "build/$b" || exit 1
        for x in neta netb netr; do
            want=$(awk -v f="$b.$x" '$2 == f {print $1}' SIGNATURES); got=$(sha "build/$b.$x")
            [ "$want" = "$got" ] || { echo "engine signature MISMATCH: $b.$x $got (want ${want:-none})"; exit 1; }
            echo "engine signature OK: $b.$x $got"
        done;;
    esac
    case "$*" in *-DNCACH=1*)                       # the network's banks and the value cache's code for bank 7
        mv build/core.b7 "build/$b.b7"
        case "$*" in *-DNZONES=2*) python3 -B tools/netzones.py $ZN --banks "build/$b.net" || exit 1;; *) python3 -B tools/netbanks.py data/zx128-net32.zn "build/$b.net" || exit 1;; esac
        x=; [ ! -f build/core.b7k ] || { x=b7k; mv build/core.b7k "build/$b.b7k"; }   # the kept sums' code (FVKP), behind the cache's in its bank
        for x in b7 net $x; do
            want=$(awk -v f="$b.$x" '$2 == f {print $1}' SIGNATURES); got=$(sha "build/$b.$x")
            [ "$want" = "$got" ] || { echo "engine signature MISMATCH: $b.$x $got (want ${want:-none})"; exit 1; }
            echo "engine signature OK: $b.$x $got"
        done;;
    esac
    want=$(awk -v f="$f" '$2 == f {print $1}' SIGNATURES)
    got=$(sha "build/$f")
    if [ "$want" = "$got" ]; then echo "engine signature OK: $f $got"
    else echo "engine signature MISMATCH: $f $got (want ${want:-none})"; exit 1; fi
    case "$*" in *-DFNET=2*) ;;                     # (no value tables: nothing for stepbound.py to bound)
    *-DXV=5*)
        case "$*" in
        *-DFRTB=1*)                                 # the tables and the routine that fills them, for the machine's bank 3
            python3 -B tools/rtimage.py src "build/$b.sym" data/rtlean2.txt "build/$b.img" || exit 1
            want=$(awk -v f="$b.img" '$2 == f {print $1}' SIGNATURES); got=$(sha "build/$b.img")
            [ "$want" = "$got" ] || { echo "engine signature MISMATCH: $b.img $got (want ${want:-none})"; exit 1; }
            echo "engine signature OK: $b.img $got"
            set -- --image "build/$b.img" data/rtlean2.txt;;
        *-DFRTF=1*) set -- --frtf src/rtab.asm;;
        *) set --;;
        esac
        python3 -B tools/stepbound.py "build/$f" "build/$b.sym" "$@" > "build/$b.bound" || { cat "build/$b.bound"; exit 1; }
        tail -n 1 "build/$b.bound";;
    esac
}

# the speed steps of 24 Dec 2026 (core.asm describes each); without FZKP, which only the ZX Spectrum 128K has room for
MSXSPEED="-DFEVK=1 -DFZKP=0 -DFFLG=1 -DFZMV=1 -DFKPM=1 -DFEVL=1 -DFEV1=1 -DFMKV=1 -DFNDI=1 -DFPKA=1 -DFRI1=1"
MSXSPEED="$MSXSPEED -DFDP1=1 -DFABR=1 -DFCKR=1 -DFPK2=1 -DFSOD=1 -DFNXF=1 -DFRI2=1 -DFGNQ=1 -DFRIN=1 -DFSGJ=1 -DFTHM=1 -DFUN0=1"
# the speed options of 2026.5, each a shorter way to the same tree (core.asm)
SPEED="-DFEVK=1 -DFFLG=1 -DFZMV=1 -DFKPM=1 -DFEVL=1 -DFEV1=1 -DFMKV=1 -DFNDI=1 -DFPKA=1 -DFRI1=1 -DFDP1=1 -DFABR=1 -DFCKR=1 -DFPK2=1 -DFSOD=1 -DFNXF=1 -DFRI2=1 -DFGNQ=1 -DFRIN=1 -DFSGJ=1"

# the network's engine on the ZX Spectrum 128K (netev.asm, xnetzx.asm, ncache.asm; data/zx128-net32.zn, 32 sums a side)
NET="-DFNET=2 -DNSUM=32 -DNSCAL=41 -DFBKR=1 -DFASTC=1 -DNCACH=1"

# the engine of the 128K tape 2027 RC1 on the ZX Spectrum 128K (netev.asm, xnetzz.asm, ncache.asm; 32 sums a side, mirrored views with two king zones, the men's worth
# apart; ZN: the network, its scale, the worth of pawn, knight, bishop, rook and queen); later root moves are first only asked whether they beat the
# best one (FPVS, FRSTP); a quiet move whose child ends at once is not made (FASK); the search's margins and reductions fitted in two sets, one for the
# full middle game (FTUN, FPHAS); the mates beyond any material (FMFAR)
# the 128K's clocks of 29 Dec 2026, the same tree on 17,161 clocks a node for 17,689: the small stack in fast memory, the kept values in bank 4, their keys by
# the men's slots, cells and jumps as on the 48K, the sums of every view kept, the busier rows in fast banks
# then 16,887: a futile quiet move ends the list, loops of the network twice a round, a promotion's key by its terms, the last ply's rows without IX; the start
# code lies in gaps of the file (FONCE)
FAST128="-DFFSTK=1 -DNVBANK=4 -DFNCPL=1 -DFCEL=1 -DFJMP=1 -DFCEL2=1 -DFVKP=1 -DFBNK=1 -DFONCE=1 -DFFSK=1 -DFUNR=1 -DFNCPR=1 -DFROW=1 -DFPLY1=1"
ZN="data/zx128-net32t.zn 30 107,363,403,601,1042"
mkdir -p build/net128
python3 -B tools/netzones.py $ZN --inc build/net128/znpar.inc || exit 1
NETZ="-DFNET=2 -DNSUM=32 -DNZONES=2 -I../build/net128 -DFBKR=1 -DFASTC=1 -DNCACH=1 -DFPVS=3 -DFRSTP=1 -DFASK=1 -DFNOD=1 -DFKBN=1 -DFSTL=1 -DFKPR=1 -DFLATE=1 -DFTUN=1 -DASPW=69 -DTEMPO=11 -DFPHAS=1 -DFMFAR=1"

# the network's engine on the ZX Spectrum 48K (netev.asm, xnet48.asm; data/zx48-net16t.zn, 16 mirrored sums a side (core.asm N48Z), its scale and the men's worth), with one key table
# and a ring of keys for the repetitions, which make the room (core.asm FKEY1, FRING), and half the table of positions (FTTS); the root as on the 128K; the end games of
# FKBN, FSTL and FKPR (netev.asm)
NET48="-DFNET=2 -DFBKR=1 -DFKEY1=1 -DFRING=1 -DFPVS=3 -DFRSTP=1 -DFTTS=1 -DN48X=1 -DFASK=1 -DFNOD=1 -DN48M=1 -DN48Z=1 -DFKBN=1 -DFSTL=1 -DFKPR=1 -DFTUN=1 -DASPW=64 -DTEMPO=8 -DFMFAR=1 -DFCEL=1 -DFJMP=1 -DFFUT=1 -DFABT=1 -DFPKM=4 -DFCEL2=1 -DFNSA=1 -DFNQM=1 -DFINI=1 -DFNWH=1 -DFJPF=1 -DSPLIM=30 -DFPLY1=1 -DFQCK=2 ${NUM48:-}"
ZN48="data/zx48-net16t.zn:32:85,279,300,447,889:4"
mkdir -p build/net48
python3 -B tools/net48.py inc $ZN48 build/net48 || exit 1

profile xaver1.bin -DXV=1
profile xaver2.bin -DXV=2
profile xaver3.bin -DXV=3
profile zx48.bin -DMACH=1 -DXV=3 --lst=../build/zx48.lst
profile zx48t.bin -DMACH=1 -DZXTT=1 -DXV=3 --lst=../build/zx48t.lst
profile zx128.bin -DMACH=2 -DXV=3 --lst=../build/zx128.lst
profile zx48t31.bin -DMACH=1 -DZXTT=1 -DXV=4 -DFAVD=0 --lst=../build/zx48t31.lst
profile zx48t31c.bin -DMACH=1 -DZXTT=1 -DXV=4 -DFAVD=0 -DFTTOB=1 --lst=../build/zx48t31c.lst
profile zx12831.bin -DMACH=2 -DXV=4 -DFAVD=0 --lst=../build/zx12831.lst
profile zx48iv.bin -DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFRTF=1 -DFTTOB=0 --lst=../build/zx48iv.lst
profile zx48ivc.bin -DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFRTF=1 -DFTTOB=1 --lst=../build/zx48ivc.lst
profile zx128iv.bin -DMACH=2 -DXV=5 -DFAVD=0 -DFPMK=1 -DFRTB=1 --lst=../build/zx128iv.lst
profile zx128ive.bin -DMACH=2 -DXV=5 -DFAVD=0 -DFPMK=1 -DFRTB=1 -DFTTE=1 --lst=../build/zx128ive.lst
profile zx48ivs.bin -DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFRTF=1 -DFTTOB=1 $SPEED -DFUN0=1 --lst=../build/zx48ivs.lst
profile zx128ivs.bin -DMACH=2 -DXV=5 -DFAVD=0 -DFPMK=1 -DFRTB=1 -DFTTE=1 $SPEED -DFZKP=1 --lst=../build/zx128ivs.lst
profile zx128n.bin -DMACH=2 -DXV=5 -DFAVD=0 -DFTTE=1 $SPEED -DFTHM=1 -DFZKP=0 -DFUN0=1 $NET --lst=../build/zx128n.lst
profile cpcn.bin -DMACH=2 -DCPC=1 -DFBCO=1 -DFNGC=1 -DXV=5 -DFAVD=0 -DFTTE=1 $SPEED -DFTHM=1 -DFZKP=0 -DFUN0=1 $NET --lst=../build/cpcn.lst
profile zx128z.bin -DMACH=2 -DXV=5 -DFAVD=0 -DFTTE=1 $SPEED -DFTHM=1 -DFZKP=0 -DFUN0=1 $NETZ $FAST128 -DFQCK=0 -DANPAD=6 --lst=../build/zx128z.lst
profile zx48n.bin -DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFTTOB=1 $SPEED -DFUN0=1 $NET48 -I../build/net48 --lst=../build/zx48n.lst
profile xaver31.bin -DXV=4
profile t100r2.bin -DMACH=3 -DXV=4 -DFTTOB=1
profile t100.bin -DMACH=3 -DXV=4 -DFTTOB=1 -DFTTE=1 --lst=../build/t100.lst
profile t100p.bin -DMACH=3 -DXV=4 -DFTTOB=1 -DFTTE=1 -DFPVS=3 -DFRSTP=1 --lst=../build/t100p.lst
profile t100f.bin -DMACH=3 -DXV=4 -DFTTOB=1 -DFTTE=1 -DFPVS=3 -DFRSTP=1 -DFMFAR=1 -DFMVG=1 --lst=../build/t100f.lst
profile msxiv.bin -DXV=5 -DFRTB=1 --lst=../build/msxiv.lst
profile msxivs.bin -DXV=5 -DFRTB=1 $MSXSPEED --lst=../build/msxivs.lst
profile msxivf.bin -DXV=5 -DFRTB=1 $MSXSPEED -DFMFAR=1 --lst=../build/msxivf.lst
profile msxn.bin -DMACH=0 -DXV=5 $MSXSPEED -DFPVS=3 -DFNET=2 -DNMARG=50 -DFBKR=1 -DNSCAL=41 --lst=../build/msxn.lst
profile msxr.bin -DMACH=0 -DXV=5 $MSXSPEED -DFPVS=3 -DFNET=2 -DNMARG=50 -DFBKR=1 -DNSCAL=41 -DFRSTP=1 --lst=../build/msxr.lst
profile msxw.bin -DMACH=0 -DXV=5 $MSXSPEED -DFPVS=3 -DFNET=2 -DFBKR=1 -DFRSTP=1 -DFSWT=1 -DNSCAL=41 -DNMARG=50 --lst=../build/msxw.lst
profile msxwh.bin -DMACH=0 -DXV=5 $MSXSPEED -DFPVS=3 -DFNET=2 -DFBKR=1 -DFRSTP=1 -DFSWT=1 -DNSCAL=28 -DNMARG=75 --lst=../build/msxwh.lst
# core.bin last: every profile assembles to build/core.bin and is renamed
profile core.bin -DXV=4 -DFTTOB=1 --lst=../build/core.lst
python3 tools/kpkgen.py build > /dev/null || exit 1
python3 -B -m unittest discover -q -s "$here/tests" || exit 1
