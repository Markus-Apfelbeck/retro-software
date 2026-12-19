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
    san.a ...         the SAN module (san.a, sanp.a, sanpd.a, sanzp.a): move text and the typed-move parser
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

`LV` chooses the engine's version, as Xaver's `XV` does: 71 is LEO VII.1, the current engine and the default; 70 is
LEO VII. LV 70 leaves out exactly the three corrections of LEO VII.1 (MAKE's e.p. square only when an enemy pawn can
take, PPEV's kept passed-pawn term recorded with its side to move, THINK0's zeroing of the root frame's cells
FR_DEP[0] and QSPL[0]); every other line is the same.

LV 72 is the LEO VII.2 line. Three corrections stand under it, each with a switch of its own that is on from LV 72
and off before it, so that LV 70 and LV 71 keep every byte (an independent review of 19 December 2026 found the
defects in every released form):

| Switch | Correction | Where |
|---|---|---|
| `FPRT` | a ponder search sees the repetitions of the game's positions: its root lies one ply past the last recorded key, and the C64 program says so through the operand `RPOFF` | `engine.a` RPG; `program/input.a` PONDER |
| `F50` | the fifty-move rule in the search: a draw from the hundredth half-move on, unless the side to move is in check | `engine.a` SEARCH |
| `FDEAD` | K v K, K + one minor v K and K + N + N v K are draws in the evaluation | `engine.a` EVDEAD |

`FPRT` adds no byte to the engine and changes no search but a ponder search. `F50` and `FDEAD` change a search only
where they fire: of the 1,036 gate positions at depth 4 the C64 core's result differs on 15, all of them positions
in whose tree one of the two fired. On the same positions taken from a match, searched once as a game position and
once as PONDER reaches it, LEO VII.1's core disagreed with itself on 357 of 863 and the corrected core on none.
`SIGNATURES` gets its LV 72 rows with the rest of LEO VII.2. Assembled with LEO VII.1's layout the three cost 41 bytes
in the C64's program forms; the match form holds them, the exhibit and the bot need LEO VII.2's room. The C128, VC 20 and PET
test cores assemble at LV 72; the NES test core does not yet (its code runs past $BDFF), and its program stays at
LV 70 until room is made there.

The rule for the machines: every machine builds from the one current engine, and a released image stays as
released. A program's top file names the version of its release (`LV = 70` in the VC 20, PET and NES 2026.1 tops),
so its build reproduces the released image byte for byte; its next release moves to the current engine. What the
current engine needs on each machine was measured on 19 Dec 2026:

| Machine | LEO VII.1 in the program (LV 71) |
|---|---|
| C64 | released (2026.3); the bot form loops ATTKD's rays (FAKU 0) to make room |
| C128 | released here (2026.1): 16 KB of common RAM and bank 1 leave room to spare |
| VC 20 | fits: the resident part ends at $51EB, 21 bytes below the data at $5200 |
| PET | 5 bytes too long with all eight rays unrolled (FAKU 2); the rook's rays alone (FAKU 1, the same search) fit |
| NES | the cartridge's engine fits ($BD20 of $BE00); the test core on the NES map needs FAKU 1 (`cores/nes.a`) |

FAKU is a speed lever only: ATTKD's rays unrolled or looped give the same search node for node (measured with
every release since LEO I).

## 5. The front ends

| Program | Front end | Its top files | Engine version |
|---|---|---|---|
| CalcSim Chess C64 2026.3 | `c64/calcsim-chess-c64/` (program/, book/, the boot loader) | `chess64-exhibit.a`, `-bot.a`, `-match.a`, `-core.a` | LV 71 |
| CalcSim Chess C128 2026.1 | `c128/calcsim-chess-c128/` (the 80-column shell, the loader) | `chess128-core.a` | LV 71 |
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

The current engine on every machine (LV 71): the VC 20's and the NES's cores search every position of both sets as
the C64's LEO VII.1 core (91,804 and 2,594,199 nodes); the PET's quarter table gives 96,717 and 2,688,115; the
C128's table 90,843 and 2,576,135 (`SIGNATURES` has every row).

**(b) Byte identity.** Every published image is built from `leo/engine` and compared byte for byte by its machine's
`build.sh`: the C64's eight products of 2026.3 (exhibit `ef2b2e80`, play disk `4718d60c`, bot, match, loader, the
two overlays, the test core `5511780f`); and, from 2026.2's top files at LV 70, 2026.2's exhibit `b9c35c05`, bot,
match and core `cd31ee3f`. The VC 20's PRG, disk, tape and bench; the PET's PRG, disk (`bcbf31fc`, the Library
pack's), tape and bench; the NES cartridge; and the C128's disk at LV 70 is the disk of the c128-tt8 test
(`0c06e0c0`). No byte of any released image changed, so no difference needs explaining.

## 7. Rules for the next change

- Every change to `leo/engine` keeps every row of `SIGNATURES`, or adds a new LV with its own rows and the node
  counts of section 6, measured; an older LV stays buildable byte for byte.
- A change that is meant to leave the search unchanged shows it node for node on both sets, on every machine.
- LEO VII.2 (in development on 19 Dec 2026) lands here, as LV 72, not in a machine's folder.
- The open pull request that adds FQTT to `c64/calcsim-chess-c64/src/engine` (retro-software #70) has to move to
  `leo/engine`.
