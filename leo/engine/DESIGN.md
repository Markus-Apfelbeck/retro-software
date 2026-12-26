# LEO, one engine for the 6502 machines: the design

LEO is the chess engine of CalcSim Chess C64. Since 19 December 2026 it is also, from this one source tree, the
engine of every other 6502 program of the project: CalcSim Chess C128, VC 20, PET and NES. The rule is the one Xaver
(`../../xaver/`) and Willi (`../../willi/`) follow: one engine source, one build option per machine, and only the
front ends (screen, keys, clock, disk or cartridge) differ.

## 1. Where each machine stood on 19 December 2026

Read from the repository and the released images on 19 December 2026, 20:22 UTC.

| Machine | Program | Released | Engine | Its engine source before this change |
|---|---|---|---|---|
| Commodore 64 | CalcSim Chess C64 2026.3 | 19 Dec 2026 | LEO VII.1 | `c64/calcsim-chess-c64/src/engine` (the release cut) |
| Commodore 64 | CalcSim Chess C64 2026.2 | 15 Dec 2026 | LEO VII | replaced by 2026.3's source; the images stay in `c64/images` |
| Commodore VC 20 | CalcSim Chess VC 20 2026.1 | 16 Dec 2026 | LEO VII | `vc20/calcsim-chess-vc20/src/b0`, a copy of the development tree with the PET/VC 20 port rewrite |
| Commodore PET | CalcSim Chess PET 2026.1 | 18 Dec 2026 (Library) | LEO VII, a quarter of the table | a copy like the VC 20's, never published here (the import was held) |
| NES (MMC5) | CalcSim Chess NES 2026.1 | 15 Dec 2026 | LEO VII's core, then called "the core of LEO VI.3" | `nes/calcsim-chess-nes/src/b0` and a chain of 19 flag files, a copy with the NES port rewrite |
| Commodore 128 | CalcSim Chess C128 2026.1 | not yet | LEO VII.1 with a 4,096-entry table in RAM bank 1 | a development branch of LEO VII |

The NES copy (development commit ce0a418, 14 Dec) and the VC 20 copy (94f5f1a, 15 Dec) differ only in their port
blocks: "the core of LEO VI.3" and LEO VII are the same engine under two names. So two versions are in released
images: LEO VII and LEO VII.1. The PC-1500's "LEO pocket" is the same search on another processor (LH5801) and is
not part of this tree.

## 2. The tree

```
leo/
  build.sh            assembles every profile of the engine and checks it against engine/SIGNATURES
  engine/
    vars.a            the memory layout: MACH, the page relocations, every cell and table
    engine.a          the search, the evaluation, the table, the test console; LV, TTPS, TTAX, TTNB, TT128
    tables.a ...      the tables (tables.a, tabpst.a, tabgtr.a, pst-t11ks.a, pst2-t11.a, lmrth-0.a, psqv.a,
                      vtinit.a, zinit.a)
    avoid.a ...       LV 72: the root's avoid list of the C64's online bot (FAV) and its data avoid-c64.a; kdt.a the
                      king distance table (FKDT)
    san.a ...         the SAN module (san.a: sanmv.a the move text, sanpr.a the typed-move parser; sanp.a, sanpd.a,
                      sanzp.a)
    mach/<machine>.a  the engine's memory map on each machine but the C64 (c128, vc20, pet, nes)
    core.a            the engine alone, for the test harness; cores/<machine>.a puts it on a machine's map
    SIGNATURES        the sha256 of every profile and its node counts on the gate sets
    DESIGN.md         this document
```

A program sources `engine/mach/<machine>.a` (through its own map file), `engine/vars.a`, `engine/engine.a` and
`engine/tables.a`, and ACME finds them through its search path: every machine's `build.sh` runs
`acme -I ../../leo`. The programs keep their own top files, which choose the version (LV) and the switches.

## 3. The machine: MACH and the memory maps

`MACH` names the machine (`vars.a`). It decides where the engine's data lie and, in three places, how the engine
reaches them; it never decides what the search does with them.

| MACH | Machine | Map file | What differs from the C64 |
|---|---|---|---|
| 0 | Commodore 64 (default) | none | nothing: every address as written in `vars.a` |
| 1 | Commodore 128, C128 mode | `mach/c128.a` | the table in RAM bank 1 (TT128: 8 banks of 14 pages, 4,096 entries, on the TTP path) |
| 2 | VC 20 with 32 KB | `mach/vc20.a` | pages moved into blocks 1-3 and 5; a game record of 255 plies |
| 3 | PET 2001/4032/8032, 32 KB | `mach/pet.a` | pages moved below $8000; a quarter of the table (TTPS $40); a move stack of 448 entries; 255 plies |
| 4 | NES, MMC5, 64 KB work RAM | `mach/nes.a` | pages moved into the MMC5's RAM banks, its ExRAM and the console RAM; the books read from a ROM bank |

The relocations. Every definition of a data address in a page that some machine moves reads `$xxxx + RP_pp`, pp
being the C64 page; a map moves whole pages, so every low byte, page alignment and index formed by ORA stays the
C64's. With every relocation 0 the files are the C64's byte for byte. The LEO light port (15-16 Dec 2026) made this
rewrite mechanically on copies of the source for the PET and the VC 20, the NES port (14 Dec) its first form with
one symbol for the 16-page block at $A000; since 19 Dec the rewrite is the source itself, page by page.

The machine-conditional code, all of it:

| Where | Machines | What | Why |
|---|---|---|---|
| `engine.a` TTPRB, TS0 | PET (any with TTPS < $100) | the bucket is ZK & TTBM | the PET holds 64 buckets, not 256 |
| `engine.a` GT3 | VC 20, PET (CBMLIGHT) | GEN's patched JSR adds GTR's own low byte | no page-aligned 96 bytes are free for GTR's run copy |
| `engine.a` KMSK | every machine but the C64 | KMSK moves to the next page start where it would cross one | its place follows the code before it, which differs by machine |
| `engine.a` BKRDIO | NES | the books' ROM bank is switched into slot $C000 for each read | the books lie in PRG-ROM, not under the C64's I/O |
| `engine.a` TT128, INITT | C128 | a window into bank 1 around every access to the table | the table lies in RAM bank 1 |
| `vars.a` MVNL, MAXNP | PET, VC 20 | fewer move-stack entries (PET), 255 plies | 32 KB |

## 4. The version: LV

`LV` chooses the engine's version, as Xaver's `XV` does: 81 is LEO VIII.1 NN8, for the C64's match and bot forms; 80 is LEO VIII NN8 (8 sums for each side), for the C64's match form only; 75 is LEO VII.5 and 74 LEO VII.4, for the C64 only; 72 is LEO VII.2, for the
C64 and the C128; 71 is LEO VII.1, the
default and the newest version on every machine; 70 is LEO VII. LV 70 leaves out exactly the three corrections of LEO VII.1 (MAKE's e.p. square only when an enemy pawn can
take, PPEV's kept passed-pawn term recorded with its side to move, THINK0's zeroing of the root frame's cells
FR_DEP[0] and QSPL[0]); every other line is the same.

LV 72 (CalcSim Chess C64 2026.4, C128 2026.2) adds three things to LV 71: a faster node with the same search, the bot form's avoid
list, and three corrections. The speed and the avoid list:

| Part | Switch | What |
|---|---|---|
| SLMAKE | LV | SATK's byte is read before the board; the slots' end is a patched immediate (also THRT's) |
| PPNEW, PPM3 | LV, FPPS, FPPC | the scan visits the root's pawn slots only and keeps each pawn's file and rank; the white pawns are tested in the scan; the last full test's passers are listed for the kept-pawns path |
| SEE, PKONE, PPNEW | LV | their hottest cells in zero page $E0-$EF |
| GEN | FGU | the captures-only slot loop: 2 or 4 copies of its body, or 16 without count and end test |
| PKONE | FKDT, KDTX | the king distances from a 256-byte table (`kdt.a`) |
| THINK | KILLT | only the killers it reads are cleared; the table's tail is free for the program |
| THINK | FAV, AVRUN | listed moves are taken out of the root list in listed positions (`avoid.a`; the C64 bot form only) |

Every switch is 0 at LV 70 and 71, and the assembler refuses anything else. What another machine needs before it takes
LV 72: sixteen free zero-page cells, and places on its map for the pawn slot lists (SNAP's tail), the passer lists
(GKEYS' tail) and the pawn file and rank lists (the frames' tails), which are written here for the C64's addresses.
The C128 has all of them as they are: its engine keeps the C64's addresses in bank 0, $E0-$EF belong to the KERNAL's
screen editor, which is off while the program runs, and the 80-column shell's cells are $90-$A2 and $C0-$C7.

The three corrections have a switch each, on from LV 72 and off before it, so that LV 70 and LV 71 keep every byte
(an independent review of 19 December 2026 found the defects in every released form):

| Switch | Correction | Where |
|---|---|---|
| `FPRT` | a ponder search sees the repetitions of the game's positions: its root lies one ply past the last recorded key, and the C64 program says so through the operand `RPOFF` | `engine.a` RPG; `program/input.a` PONDER |
| `F50` | the fifty-move rule in the search: a draw from the hundredth half-move on, unless the side to move is in check | `engine.a` SEARCH |
| `FDEAD` | K v K, K + one minor v K and K + N + N v K are draws in the evaluation | `engine.a` EVDEAD |

`FPRT` adds no byte to the engine and changes no search but a ponder search. `F50` and `FDEAD` change a search only
where they fire: of the 1,036 gate positions at depth 4 the C64 core's result differs on 16, all of them positions
in whose tree one of the two fired. On the same positions taken from a match, searched once as a game position and
once as PONDER reaches it, LEO VII.1's core disagreed with itself on 357 of 863 and the corrected core on none.
The three cost 41 bytes in each of the C64's program forms, which have 111 (match), 12 (bot) and 1 (exhibit) left.
Other machines take them with the rest of LV 72, or alone onto LV 71 (`-DFPRT=1 -DF50=1 -DFDEAD=1`).

LV 74 (CalcSim Chess C64 2026.6, the match and bot forms) adds three steps to LV 72, each with its own switch, on from
LV 74 and refused before it; LEO VII.3, which had the first two, was never released:

| Step | Switches | What | Where |
|---|---|---|---|
| S1 | `FSEEO`, `FROOM` | a capture by a piece worth more than its victim, onto a defended square, whose exchange loses, is searched after the quiet moves; code no path of these builds reaches is left out (`FROOM` 2, 45 bytes, the same trees) | `engine.a` SRFUT, SRDEF |
| S2 | `TTNB` 2 on `TTAX`, `ZROOM`, `TTG0`, `FTTSQ` | a second bank of 512 entries with its own copy of the probe and the store (TPB1, TSB1), its last two pages apart from the other twelve (TTK1C, TTK1D); the key tables without the holes of the four piece codes that do not exist, which frees ZOB's first page of each plane; the table's age set at the start; the table move's from-square tested before the board is read there (calcsim #4594) | `engine.a`, `zinit.a` ZPUT |
| T | `FRCT` 2, `RCSET` 2, `ZGKR` | the knight's, bishop's, rook's and queen's tables made at the root for both colours (Black's at `VTABB`) from the root's pawns and kings; the game's keys as a ring of 256 | `rcbld.a`, `rcinit.a`, `rcws.a`; `engine.a` KEYREC, REPS, GCAP |

LV 74 is written for the C64's map: RCBLD and Black's tables lie in RAM that only the C64 forms leave free
($A400-$A7FF behind the ring, ZOB's first pages, the tails of the statistics' cells and of the GKEYS block), and the
second bank in the pages of the C64 program's move texts. The assembler refuses it for another `MACH`. The C64
program's match and bot forms take all three; the exhibit has no room for them (1 byte free) and stays at LV 72
(calcsim #4757).

LV 75 (CalcSim Chess C64 2026.7, the match and bot forms) is LV 74 with other data, in the same places: the piece-square
tables and piece values `pst-t12.a` and `pst2-t12.a` for `pst-t11ks.a` and `pst2-t11.a`, and T's weights `RCSET` 5 for 2. They
were refitted together on positions of LEO VII.4's own games. RCBLD adds a square's terms in one byte; `rcws.a` checks at
assembly time that no piece's terms can leave it.

LV 80 (CalcSim Chess C64 2026.8, the match form) is LEO VIII. Two things are new.

- **The evaluation.** `nnet.a` computes a small network (its form and training: `../net/README.md`). `SCORE` holds the
  count of material alone, changed by captures and promotions. MAKE only lowers `NNTZ`, the highest undo record whose sums
  stand; EVAL adds the network's last value on the way here to the material, and only if the result lies within 100
  centipawns of the window are the sums made, from the last record that has them, by the men that moved since. PPEV and
  the mop-up are added when the root is an end game (`FMPP`). The piece-square tables, `VTAB` and `RCBLD` are gone from
  the form; its tables stand at $8000-$8BFF and $9C00-$A7FF (weights), $9100 (rows), $9200 (ramp), $BE00 (last
  values) and $CD00 (sums). They take the second table bank's room (`TTNB` 1).
- **Speed, the same trees.** Each step has its switch, on from LV 80, described at its definition in `engine.a`; `FZP3` is
  in `vars.a`. `FKL` is the largest change of the inner loop: below depth 2 no position key is made, and the repetition
  test puts the missing moves' keys together where it needs them.

LV 81 (CalcSim Chess C64 2026.9, the match form) is LEO VIII.1: LV 80's trees with twenty steps of speed more: the sixteen of the C128's 2026.3 (`core.a`) and `FSQM`, `FAN6`, `FGPG`, `FNXL`; about 3.6 %
less time, and `FTSL`, which spends the time saved on the average level.

The network's tables are placed for the C64's match form (`nnform.a`), so there is no test core of LV 80 here, and the
assembler refuses LV 80 without that form. The core of the self-play matches lies in the development tree.

The rule for the machines: every machine builds from the one current engine, and a released image stays as
released. A program's top file names the version of its release (`LV = 70` in the VC 20, PET and NES 2026.1 tops),
so its build reproduces the released image byte for byte; its next release moves to the current engine. What the
current engine needs on each machine was measured on 19 Dec 2026:

| Machine | LEO VII.1 in the program (LV 71) |
|---|---|
| C64 | released (2026.3); the bot form loops ATTKD's rays (FAKU 0) to make room. 2026.4 takes LEO VII.2 (LV 72) |
| C128 | released here (2026.1): 16 KB of common RAM and bank 1 leave room to spare. 2026.2 takes LEO VII.2 (LV 72): its code ends at $4E00, 512 bytes below the evaluation's difference table at $5000 |
| VC 20 | fits: the resident part ends at $51EB, 21 bytes below the data at $5200 |
| PET | 5 bytes too long with all eight rays unrolled (FAKU 2); the rook's rays alone (FAKU 1, the same search) fit |
| NES | the cartridge's engine fits ($BD20 of $BE00); the test core on the NES map needs FAKU 1 (`cores/nes.a`) |

FAKU is a speed lever only: ATTKD's rays unrolled or looped give the same search node for node (measured with
every release since LEO I).

## 5. The front ends

| Program | Front end | Its top files | Engine version |
|---|---|---|---|
| CalcSim Chess C64 2026.8 | `c64/calcsim-chess-c64/` (program/, book/, the boot loader) | `chess64-exhibit.a`, `-bot.a`, `-match.a`, `-core.a` | LV 80 in `-match.a`, LV 75 in `-bot.a` and `-core.a`, LV 72 in `-exhibit.a` (at `-DLV=75` the match file is 2026.7's, at `-DLV=74` the three are 2026.6's, at `-DLV=72` the bot and match files are 2026.5's, at `-DLV=71` all are 2026.3's) |
| CalcSim Chess C128 2026.2 | `c128/calcsim-chess-c128/` (the 80-column shell, the loader) | `chess128-core.a` | LV 72 (at `-DLV=71` the same files are 2026.1) |
| CalcSim Chess VC 20 2026.1 | `vc20/calcsim-chess-vc20/` (cbm/ shell, vc20/ screen and keys) | `chess-vc20.a`, `bench-vc20.a` | LV 70 |
| CalcSim Chess PET 2026.1 | `pet/calcsim-chess-pet/` (cbm/ shell, pet/ screen and keys) | `chess-pet.a`, `bench-pet.a` | LV 70 |
| CalcSim Chess NES 2026.1 | `nes/calcsim-chess-nes/` (the shell, the cartridge, the books) | `nes/core-engine.a` | LV 70 |

The PET and the VC 20 share their shell (`cbm/`); the two copies are identical.

## 6. The gates

The byte gates ran at every step of the move into this tree, each before the machine's copy was deleted; the node
gates ran on 19 Dec 2026 on the cores this tree builds (`../build.sh`). The harness is the project's 6502 test
harness (flat 64 KB of RAM at 985,248 Hz, or the C128's two banks through its model of the MMU), the search a
fixed-depth-4 THINK from a fresh INITT and FEN on each position, the result per position its best move, score and
node count, and per set the total and a fingerprint over all of them. The sets are the 36 go positions and the
1,000 game positions of the Xaver and Willi gates.

**(a) Node identity at the released version.** For each machine, the core built from `leo/engine` at the version
of its release against the released engine:

| Machine | Released engine | From `leo/engine` | 36 positions, depth 4 | 1,000 positions, depth 4 |
|---|---|---|---|---|
| C64 (2026.3) | the test core of 2026.3, `5511780f` | `core-c64.prg`, the same bytes | 91,804 nodes, `20024aa1a6d74556` | 2,594,199 nodes, `400fe053a1361ac0` |
| C64 (2026.2) | the test core of 2026.2, `cd31ee3f` | `core-c64-vii.prg`, the same bytes | 91,888, `a3c868d61182c9aa` | 2,589,831, `529229e081345e2f` |
| VC 20 | LEO VII on the VC 20's map (its release gate: node for node the C64 2026.2 core) | `core-vc20-vii.prg`; the program's image the same bytes | 91,888, `a3c868d61182c9aa`: every position as the C64's | 2,589,831, `529229e081345e2f`: every position as the C64's |
| PET | the PET map's test core of the release, `aaa9d1da` (the core of its 400-game match against the C64) | `core-pet-vii.prg`, the same bytes | 96,513, `f7397b94022f8429` | 2,682,449, `53ee38729d8ef49a` |
| NES | LEO VII on the NES map (the cartridge's engine) | `core-nes-vii.prg`; the cartridge the same bytes | 91,888, `a3c868d61182c9aa`: every position as the C64's | 2,589,831, `529229e081345e2f`: every position as the C64's |
| C128 | the core of the c128-tt8 test, `dd61b1b8` | `core-c128-vii.prg`, the same bytes | 90,998, `7e4752b5ac4c50eb` | 2,577,548, `953ffa8b3eeda70f` |

Every core the tree builds at a release's version is that release's engine byte for byte, so its search is the
released search on any position; the table records it on the gate sets, and where a machine claims the C64's
search (the VC 20, the NES) every one of the 1,036 positions gives the C64 core's move, score and node count. The
C128 core of the c128-tt8 test also searches the 36 positions at depth 5 in 239,922 nodes, fingerprint
`7f4013ae6f151c4a`, the figure that test recorded in the harness's model of the MMU and in the museum's C128.

**LEO VII.5 (LV 75) on the C64.** `core-c64-vii5.prg` (`3cf1ce55`) is the test core of CalcSim Chess C64 2026.7. It searches the
trees of the development tree's core that played VII.5's self-play confirmation: every move, score and node count equal
on 918 positions (the bench's 36 at depth 5, 150 middle-game at depth 5, 600 from games at depth 4, 83 end-game at depth
6, 49 from lost games at depth 5). At depth 4 its totals on the two sets here are 80,092 nodes,
`2da9829bd298b912`, and 2,380,406 nodes, `5692100fa4cf2d6e`. The match and bot forms are the
development tree's builds at 4e4ed91 byte for byte. Every other row and every released image stayed the same.

**LEO VII.4 (LV 74) on the C64.** `core-c64-vii4.prg` (`ac407b85`) is the test core of CalcSim Chess C64 2026.6. It searches
the trees of the development tree's core in the match form's layout, the core that played VII.4's self-play measurement:
every line equal on the bench at depth 5 and on 918 further positions (150 middle-game at depth 5, 600 from games at
depth 4, 83 end-game at depth 6, 49 from lost games at depth 5). On the two sets here at depth 4 its totals are 84,137
nodes, `a17594053f1a9d12`, and 2,438,569 nodes, `a3f9a9cbc98ef13f`: a new search, so the rows are new. The match and bot
forms are the development tree's builds at 9fae9e3 byte for byte. The change that brought LV 74 left every other row and
every released image unchanged, byte for byte.

**LEO VII.2 (LV 72) on the C64.** `core-c64-vii2.prg` is the test core of CalcSim Chess C64 2026.4, `3f339765`, the same
bytes as the development tree's cut. With the three corrections off (`-DFPRT=0 -DF50=0 -DFDEAD=0`, `f1bd04f2`) it searches
both sets as `core-c64.prg` does: the same move, score and node count on each of the 1,036 positions, in 3.7 % and 5.5 %
less machine time. With them on, 1,020 positions keep all three; the other 16 (1 of 36 and 15 of 1,000) each hold a
draw by one of the two rules in their tree: 15 return to the earlier result with `-DFDEAD=0` alone, one with `-DF50=0`
alone. Both rules are also tested on 19 positions made for them. The totals are 91,833 nodes, `e600fc55dd60b2af`, and
2,591,921 nodes, `e177e23741feceb4`.

**LEO VII.2 on the C128.** `core-c128-vii2.prg` (`013a27cc`) is the engine file of CalcSim Chess C128 2026.2. With the three
corrections off it searches both sets as `core-c128.prg` does (90,843 and 2,576,135 nodes, the same fingerprints) in 3.8 %
and 5.7 % less machine time. With them on the totals are 90,872 nodes, `c0a3e15ab3dd2f28`, and 2,573,857 nodes,
`76e81b96181e376b`: 1 of the 36 and 15 of the 1,000 positions change, as on the C64.

The change that brought LV 72 left every row of LV 70 and 71 and every program image of the five machines unchanged, byte
for byte.

LEO VII.1 on every machine (LV 71): the VC 20's and the NES's cores search every position of both sets as
the C64's LEO VII.1 core (91,804 and 2,594,199 nodes); the PET's quarter table gives 96,717 and 2,688,115; the
C128's table 90,843 and 2,576,135 (`SIGNATURES` has every row).

**(b) Byte identity.** Every published image is built from `leo/engine` and compared byte for byte by its machine's
`build.sh`: the C64's eight products of 2026.3 (exhibit `ef2b2e80`, play disk `4718d60c`, bot, match, loader, the
two overlays, the test core `5511780f`); and, from 2026.2's top files at LV 70, 2026.2's exhibit `b9c35c05`, bot,
match and core `cd31ee3f`. The VC 20's PRG, disk, tape and bench; the PET's PRG, disk (`bcbf31fc`, the Library
pack's), tape and bench; the NES cartridge; and the C128's disk at LV 70 is the disk of the c128-tt8 test
(`0c06e0c0`). No byte of any released image changed, so no difference needs explaining.

**(c) Power-on RAM** (since 2026.4). A real machine does not start with zeroed RAM, and a byte that is read before
anything has set it can change legal moves, a move or a node count on one power-on and not on the next. Every form runs
on RAM filled with zeros, $FF, the machine's own power-on patterns and random bytes, sixteen fills or more for the
engine alone and for the program from its file, from its disk and in the bot's form.
- Engine alone: on 133 positions (captures, en passant, castling, promotion, check) the legal moves before any search
  equal python-chess's, and moves, scores and node counts equal the zeroed run's; so do 23 games of 30 half-moves.
- Whole machine: a game typed by both sides with refused illegal moves, moves taken back and replayed, the first
  search, a new game after a finished one and the book's reply give the same record, pictures, node counts and cycles.
- Direct test: every operand read from a byte that nothing has set is logged, with the address that reads it.
- The verdict is hard. A list names the bytes and the read sites that were read in the source and explained; any other
  byte the program wrote that differs, and any other such read, fails the gate. Equal moves alone are not enough: with
  the fault of calcsim #4224 put back, only the $FF fill changed a node count, while the random fills differed in
  memory only.
- Controls that must fail: LEO VII (2026.2), which has that fault; 2026.4 with the frame reset in THINK removed; 2026.4
  with one unset byte in the last pixel row of the footer.

**(d) Pictures** (since 2026.4). After every kind of move the screen equals a full redraw of the same position: captures,
en passant, promotions, castling on both wings and by both sides, moves taken back and replayed, the hint; typed, with the
cursor, with the joystick and played by the program; on every video standard the machine has. The clocks and the status
row change with time and are left out. Where the picture depends on the beam (on the C64 the mode switch behind the
footer, calcsim #4511), the test accepts that one effect by its exact pixels and colours and leaves out no line. The
exhibit of 2026.3 must fail at every castling (calcsim #4569).

## 7. Rules for the next change

- Every change to `leo/engine` keeps every row of `SIGNATURES`, or adds a new LV with its own rows and the node
  counts of section 6, measured; an older LV stays buildable byte for byte.
- A change that is meant to leave the search unchanged shows it node for node on both sets, on every machine.
- LEO VII.2 landed here as LV 72 with CalcSim Chess C64 2026.4, LEO VII.4 as LV 74 with 2026.6, LEO VII.5 as LV 75 with 2026.7, LEO VIII as LV 80 with 2026.8, LEO VIII.1 as LV 81 with 2026.9; the next version
  takes the next LV, here and not in a machine's folder.
- The open pull request that adds FQTT to `c64/calcsim-chess-c64/src/engine` (retro-software #70) has to move to
  `leo/engine`.
