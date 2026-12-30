# Xaver, the Z80 chess engine

Xaver is the chess engine of CalcSim Chess MSX and CalcSim Chess ZX Spectrum: one Z80 source (`engine/src`, sjasmplus)
that runs on the MSX2's Z80, the turbo R's R800 and the ZX Spectrum's Z80A. It descends from Peter Jennings'
MicroChess (1976) through CalcSim Chess Poly-88 and the LEO line of CalcSim Chess C64; `engine/src/core.asm` tells its
history, lists its features and their measured effects. The programs around it live with their machines and reach
it only through its jump table: `../msx/calcsim-chess-msx/` and `../zx/calcsim-chess-zx/`.

## One engine, one build option per machine

The machine is an assembler option, `MACH`, as Willi (`../willi/`) keeps one C source with a profile per machine.
It decides where the engine lives and how it reaches memory beyond 64 KB; it changes no byte's meaning in the search
or the evaluation, and a machine's build is checked node for node against the MSX build in the same configuration.

| `MACH` | Machine | Code | RAM | More memory |
|---|---|---|---|---|
| 0 (default) | MSX2, MSX2+, turbo R | 0100h-3FFFh | 4000h-7FFFh | mapper segments in page 2 (8000h-BFFFh): the transposition table, the K+P v K bitbase, the book |
| 1 | ZX Spectrum 48K (and a 128K in its 48K map) | 8100h-BFFFh | C000h-FFFFh, the uncontended RAM | none: no bitbase, no book; with `-DZXTT=1` CalcSim Chess C64's 3.5 KB table at 5B00h-68FFh in the program's RAM |
| 2 | ZX Spectrum 128K, +2, +2A, +3 | 8100h-BFFFh (FEh, FEh, then the jump table at 8102h) | C000h-FFFFh in RAM bank 0; the tick counter and the table routines' copies in bank 5 (7AF0h-7AFFh); the stack in bank 5 up to Xaver III.1 (7B00h-7EFFh), from Xaver IV on in bank 0 (FB00h-FE7Fh) | RAM banks paged in at C000h through port 7FFDh: the table in banks 4 and 6 (the MSX2 128 KB geometry), only inside the table's routines; Xaver IV's table sets in bank 3, read at the root |

`XV` chooses the release's option set (5 Xaver IV, 4 Xaver III.1, 3 Xaver III, 2 Xaver II, 1 Xaver 1); every older engine stays
buildable byte for byte. The ZX Spectrum builds of Xaver III.1 and IV leave out the avoid list (`-DFAVD=0`): the 128K window has
no room for it.

## Build and signatures

`sh xaver/build.sh` assembles every profile and checks each binary against `engine/SIGNATURES` (sha256), then makes
the bitbase (`engine/tools/kpkgen.py`):

| File | Options | Engine | Used by |
|---|---|---|---|
| `msxiv.bin`, `msxiv.img` | `-DXV=5 -DFRTB=1` | Xaver IV, MSX (FSEGB, FNLM and FTTOB on by default there); its table sets and their routine, `TABLES.BIN`, read through ENG_DATA id 4 | CalcSim Chess MSX 2026.8 |
| `msxn.bin`, `msxn.neta`, `.netb`, `.netr` | `-DMACH=0 -DXV=5`, the speed options (`MSXSPEED` in `build.sh`), `-DFPVS=3 -DFNET=2 -DNMARG=50 -DFBKR=1 -DNSCAL=41` | Xaver V NN32, MSX with 128 KB and more: the ZX Spectrum 128K's network (`data/zx128-net32.zn`) in the evaluation's place; its rows and its routine (`src/xnet.asm`), read through ENG_DATA ids 5 to 7 | no release; it played 2026.9's matches at 10 s against 2026.8 |
| `msxr.bin`, `msxr.neta`, `.netb`, `.netr` | as `msxn.bin`, with `-DFRSTP=1` | Xaver V NN32 with the root stop rule: a search stopped inside the second search of a root move plays that move, which has just been proven better. The network files are `msxn`'s | CalcSim Chess MSX 2026.9 |
| `msxw.bin`, `msxw.neta`, `.netb`, `.netr` | as `msxr.bin`, with `-DFSWT=1` | Xaver V NNUE 32: scale and margin of the network's value stand where the program can change them with the level (41 and 50, or 28 and 75); the network is `msxr`'s | CalcSim Chess MSX 2026.10 from 128 KB on |
| `msxwh.bin` | as `msxw.bin`, `-DNSCAL=28 -DNMARG=75` | the other setting; no program loads it, `program/tools/switch.py` reads the difference from the two | the build of CalcSim Chess MSX 2026.10 |
| `msxivs.bin`, `msxivs.img` | `-DXV=5 -DFRTB=1` and `MSXSPEED` | Xaver IV's trees in fewer cycles, MSX; the table sets as in `msxiv.img` | CalcSim Chess MSX 2026.9 where the network does not run |
| `msxivf.bin`, `msxivf.img` | as `msxivs.bin`, with `-DFMFAR=1` | the same, a mate counting for more than any material (calcsim #5457) | CalcSim Chess MSX 2026.10 with 64 KB |
| `core.bin` | `-DXV=4 -DFTTOB=1` | Xaver III.1, MSX, no jump to 0000h on a leftover table move | CalcSim Chess MSX 2026.6 revision 2, 2026.7 and its revision 2 |
| `xaver31.bin` | (default) | Xaver III.1, MSX | CalcSim Chess MSX 2026.6 |
| `xaver3.bin` | `-DXV=3` | Xaver III, MSX | CalcSim Chess MSX 2026.5 |
| `xaver2.bin` | `-DXV=2` | Xaver II, MSX | CalcSim Chess MSX 2026.4 |
| `xaver1.bin` | `-DXV=1` | Xaver 1, MSX | CalcSim Chess MSX 2026.2, 2026.3 |
| `zx48.bin` | `-DMACH=1 -DXV=3` | Xaver III, ZX Spectrum 48K | CalcSim Chess ZX Spectrum 2026.1 |
| `zx48t.bin` | `-DMACH=1 -DZXTT=1 -DXV=3` | Xaver III, ZX Spectrum 48K, with the table | CalcSim Chess ZX Spectrum 2026.2 (the 48K tape; the cartridge in test) |
| `zx128.bin` | `-DMACH=2 -DXV=3` | Xaver III, ZX Spectrum 128K, the table in banks 4 and 6 | CalcSim Chess ZX Spectrum 2026.2's 128K tape (in test, not released) |
| `zx48t31.bin` | `-DMACH=1 -DZXTT=1 -DXV=4 -DFAVD=0` | Xaver III.1, ZX Spectrum 48K, with the table | a 48K tape in test, the bytes of a match under way |
| `zx48t31c.bin` | the same and `-DFTTOB=1` | the same with the cure of calcsim #4593, as Xaver IV has it | the 48K tape and cartridge in test (no release) |
| `zx48iv.bin` | `-DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFRTF=1 -DFTTOB=0` | Xaver IV, ZX Spectrum 48K, with the table and the root's pawn-file tables | the bytes the match of 2026.4 against 2026.3 at AVG30 measured |
| `zx48ivc.bin` | the same and `-DFTTOB=1` | the same with the cure of calcsim #4593, as Xaver IV has it on the 128K | CalcSim Chess ZX Spectrum 2026.4's 48K tape and cartridge |
| `zx48ivs.bin` | the same, the speed options (`SPEED` in `build.sh`) and `-DFUN0=1` | the same tree in less time, with the cure of calcsim #5127 (the undo record of the 40th half-move below the root lies beside no code) | CalcSim Chess ZX Spectrum 2026.5's 48K tape and cartridge |
| `zx48n.bin`, `.net`, `.low`, `.top` | `-DMACH=1 -DZXTT=1 -DXV=5 -DFAVD=0 -DFTTOB=1`, the speed options, `-DFUN0=1` and `NET48` in `build.sh` | Xaver V NNUE 16, ZX Spectrum 48K: 16 mirrored sums a side in the evaluation's place (`data/zx48-net16u.zn`), half the table, search numbers fitted by games (`src/fitted.asm`) | CalcSim Chess ZX Spectrum 48K 2027 RC4 (2027 RC3 with `data/zx48-net16t.zn`: commit 558f643; 2027 RC1 with `data/zx48-net16h.zn`: commit ab01737) |
| (built by `ace/calcsim-chess-ace/build.sh`) | as `zx48n.bin`, and `-DKTRAM=5800h` | the same engine for the Jupiter Ace: the 768 bytes of hash keys, which the Spectrum's engine reads from that machine's ROM, are made by the engine's own generator | CalcSim Chess Jupiter Ace 2027 alpha 3 (and alpha 2) |
| `zx12831.bin` | `-DMACH=2 -DXV=4 -DFAVD=0` | Xaver III.1, ZX Spectrum 128K, the table in banks 4 and 6 | nothing released; the engine Xaver IV was measured against |
| `zx128iv.bin`, `zx128iv.img` | `-DMACH=2 -DXV=5 -DFAVD=0 -DFPMK=1 -DFRTB=1` | Xaver IV, ZX Spectrum 128K, the table in banks 4 and 6; its table sets and their routine for bank 3 | CalcSim Chess ZX Spectrum 128K 2026.3 |
| `zx128ive.bin`, `zx128ive.img` | the same and `-DFTTE=1` | the same with the cure of calcsim #4710 (an empty table slot is never found) | CalcSim Chess ZX Spectrum 128K 2026.4 |
| `zx128ivs.bin`, `zx128ivs.img` | the same, the speed options and `-DFZKP=1` | the same tree in 9.7 % fewer T-states a node | CalcSim Chess ZX Spectrum 128K 2026.5 |
| `zx128n.bin`, `zx128n.net`, `zx128n.b7` | `-DMACH=2 -DXV=5 -DFAVD=0 -DFTTE=1`, the speed options and `NET` in `build.sh` | Xaver V NN32, ZX Spectrum 128K: a network of 32 sums for each side (`data/zx128-net32.zn`) in the evaluation's place; the network for banks 1 and 3; the code of the value store for bank 7 | CalcSim Chess ZX Spectrum 128K 2026.6 |
| `cpcn.bin`, `cpcn.net`, `cpcn.b7` | as `zx128n.bin`, and `-DCPC=1 -DFBCO=1 -DFNGC=1` | the same search and network for the Amstrad and Schneider CPC 6128: code at 0100h-3FFFh, RAM at 4000h-7FFFh, the network in banks 4 and 5, the table in 6, the values kept in 7, each shown at 4000h by the gate array; bishops all on squares of one colour are a draw, and a new game begins as after loading | CalcSim Chess CPC 2026.1 alpha 3; alpha 1 and 2 without the two cures |
| `zx128z.bin`, `.net`, `.b7`, `.b7k` | `-DMACH=2 -DXV=5 -DFAVD=0 -DFTTE=1`, the speed options, `NETZ` and `FAST128` in `build.sh` | Xaver V NNUE 32, ZX Spectrum 128K: 32 mirrored sums a side with two king zones (`data/zx128-net32t.zn`), the network for banks 1, 6 and 3, the values kept by position and the kept sums in bank 4, the table in bank 7 | CalcSim Chess ZX Spectrum 128K 2027 RC1 |
| `t100.bin` | `-DMACH=3 -DXV=4 -DFTTOB=1 -DFTTE=1` | Xaver III.1, Toshiba T100 and Pasopia PA7010, a table of 2,048 entries whose empty slots are never found (calcsim #4710) | CalcSim Chess T100 2026.1 revision 3 |
| `t100p.bin` | as `t100.bin`, with `-DFPVS=3 -DFRSTP=1` | Xaver III.2: the same, and later root moves are first searched with a null window; a search stopped inside the second search of a root move plays that move | CalcSim Chess T100 2026.2 |
| `t100f.bin` | as `t100p.bin`, with `-DFMFAR=1` | Xaver III.2, a mate counting for more than any material (calcsim #5457) | CalcSim Chess T100 2026.3 |
| `t100r2.bin` | `-DMACH=3 -DXV=4 -DFTTOB=1` | Xaver III.1, Toshiba T100 and Pasopia PA7010, a table of 2,048 entries | CalcSim Chess T100 2026.1, 2026.1 revision 2 |

The machines' builds call this script and take their engine from `engine/build/`. Until 19 Dec 2026 the engine
lived in `msx/calcsim-chess-msx/engine/`; it moved here unchanged when the Spectrum became its second machine (every
MSX image byte for byte the same before and after).

It also runs the engine's own tests (`tests/`: the avoid list's table `engine/src/avtab.asm` is generated from
`engine/data/avoid.txt` by `engine/tools/avoidgen.py` and must stay in step with it).

Needs sjasmplus 1.21.0 and Python 3.

## Licence

MIT License with the reference Copyright 1976 Peter Jennings benlo.com: `LICENSE`. The opening book's lines come from
lichess-org/chess-openings (CC0-1.0); `NOTICE` lists the parts.
