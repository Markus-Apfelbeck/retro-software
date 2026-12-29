# CalcSim Chess C64 – 2026.9, 2026.10 and 2026.11: build note

Sections 1 to 7 describe 2026.9 and the releases before it, section 8 release 2026.10, section 9 release 2026.11.

The build note of release 2026.9 (engine LEO VIII.1 NN8 in the match form; the bot form is 2026.9.1's with the same engine; those of 2026.8.1 with LEO VIII NN8 and 2026.7 with LEO VII.5 are still built, as is the test core; the exhibit, its
play disk and its PRG are 2026.5's: engine LEO VII.2, with the disk code of calcsim #4674). It is kept current with the code: a change to the build, a
switch, a memory range or a published hash changes this note in the same commit.

## 1. Tools

| Tool | Version | Used for |
|---|---|---|
| ACME | 0.97 ("Zem"); `build.sh` refuses any other release | assembling every program and overlay (`-f cbm`) |
| a C compiler | any (`cc`, or `CC`) | the packer `tools/pack/c64pack.c` |
| c1541 | from VICE 3.7 or newer (3.9 here) | formatting the play disk and writing its four files |
| Python | 3.8 or newer, standard library only | the overlay cutter, the memory-map check, the range check, the generators, the tests |
| Pillow | 11 (optional) | regenerating the figurines for the comparison in step 4 |

Nothing is downloaded during the build, and nothing outside this folder is read except `../images/SHA256SUMS` and
the engine's sources in `../../leo/engine` and its network in `../../leo/net` (LEO, one source for every 6502 machine since 19 Dec 2026).

## 2. The steps of `build.sh`

1. **Assemble** five sources from `src/`, each in one ACME run with the working directory `src/` (every `!source`
   path is relative to it, and the engine's, `engine/...`, to `../../leo` through ACME's search path `-I`): `chess64-exhibit.a`, `chess64-bot.a`, `chess64-match.a`, `chess64-boot.a`,
   `chess64-core.a`, into `build/<name>.prg` with its symbol list `.sym` and listing `.lst`. Two symbols come from the
   command line: `BUILDC`, the development commit as a number (`4e4ed91` for the bot, the match form and the core,
   `373ca1c` for the exhibit and the loader), and `BUILDDIRTY` = 0 (section 5).
2. **Check the memory map** of the three program forms: `tools/memmap.py build/<form> tools/memmap.txt` evaluates
   every declared range over the build's symbols and fails on two ranges live at the same time that overlap (unless
   the pair is declared shared, with its reason), on overlapping load segments, and on a non-zero byte of the PRG
   outside every declared segment.
3. **Check the evaluation tables:** `tools/check_ftpe.py` proves that every end-game-minus-middle-game difference of
   each pair of piece-square sets (the exhibit's and LEO VII.5's) fits a signed byte, which the incremental tapered score needs (section 6).
4. **Cut the overlays:** the exhibit is assembled once more with `-DSAVIMG=1`, which appends the statistics' display
   and the score file's disk code to the load image, each assembled for its run address. `tools/overlays.py` checks
   that every byte before them equals the exhibit, runs the memory-map check on that build, and writes
   `build/chess64-sta.prg` (load address $7C00) and `build/chess64-sav.prg` ($7900).
5. **Write the media:** `c1541 -format "chess64,c6" d64`, then the files in this order: `chess64` (the loader, first,
   so that `LOAD"*",8` finds it), `chess64.main` (the exhibit), `chess64.sav`, `chess64.sta`. The PRG
   `calcsim-chess-c64-2026.5.prg` is a copy of the exhibit; `calcsim-chess-c64-2026.7-bot.prg` a copy of the bot
   form, `calcsim-chess-c64-2026.8.1-bot.prg` of the bot form assembled at `-DLV=80`. (2026.8) `tools/pack/pack.sh` packs the match form into `calcsim-chess-c64-2026.8.prg`, a file that unpacks itself
   to the same 45,055 bytes; the disk `-2026.8.d64` holds `chess64` (the loader at `-DLV=80`) and `chess64.main` (the packed
   file); `tools/cbmtap.py` writes the packed file as the tape `-2026.8.tap`, in the KERNAL's own format. (2026.9) The same steps at
   `-DLV=81` make `calcsim-chess-c64-2026.9.prg`, `.d64` and `.tap`; without `LV` the match file is still 2026.8's.
6. **Regenerate the generated sources** into `build/gen/` and compare them with `src/` byte for byte:
   `tools/book/emit.py src/book/white.lines src/book/black.lines` → `src/book/book2.a`;
   `tools/loadscreen.py` → `src/program/loadscr.a`, with 2026.3's name `loadscr-vii1.a`, and with 2026.8's sentence `loadscr-viii.a`; `../../leo/net/netsrc.py` →
   `../../leo/engine/nnw.a` and `nnwt.a`; `tools/gen_glyphs.py` and `--bold` → `src/program/gfx/glyphs.a`,
   `glyph8.a`, `glyph24b.a` (only when Pillow is installed).
7. **Compare the hashes:** the four images against `../images/SHA256SUMS`, the bot and match forms, the loader, the two
   overlays and the test core against `tests/expected/builds.sha256`. Any difference fails the build.
8. **Rebuild 2026.7, 2026.6, 2026.5, 2026.4 and 2026.3, and the held first form of 2026.5:** the match form of 2026.7 at `-DLV=75` into `build/lv75/`; the match and bot forms and the
   core of 2026.6 at `-DLV=74` with the build id `9fae9e3` into `build/lv74/`, against `tests/expected/builds-2026.6.sha256`
   and the two images (the rest of 2026.6 is 2026.5's); then the five sources once more, with the
   overlays and the play disk, at `-DLV=72` (LEO VII.2 in every form) with the build id `373ca1c` into `build/lv72/`,
   at `-DLV=72 -DFDSK=0` (2026.4's disk code) into `build/fdsk0/`, and at `-DLV=71 -DFDSK=0` with 2026.3's build id
   (`8f555b0`) into `build/lv71/`; every product against `../images/SHA256SUMS` and
   `tests/expected/builds-2026.5.sha256`, `builds-2026.4.sha256`, `builds-2026.3.sha256`. At `-DLV=72 -DFDSK=1` the first
   form of 2026.5, held on 21 Dec 2026 and never released, into `build/fdsk1/`, against
   `tests/expected/builds-2026.5-fdsk1.sha256` alone (its play disk `b9526c26...`, the disk its measurements used).
   A change of the program leaves the previous releases reproducible.
9. **Run the emulator-free tests:** `tests/run.sh` (the independent perft, the consistency of the expected results).

`build/` is generated and ignored by git. `sh ../build.sh` builds every C64 program of the repository and checks
`../images/SHA256SUMS` once more.

## 3. The three forms and their switches

The sources select code with assembly-time switches. The build files in `src/` set them; `src/chess64.a` and
`../../leo/engine/engine.a` give the defaults. The values in the four builds, read from their symbol lists:

| Switch | Exhibit | Bot | Match | Test core | Meaning |
|---|---|---|---|---|---|
| LV | 72 | 75 | 80 | 75 | the engine's version: LEO VIII in the match form, LEO VII.5 in the bot and the core, LEO VII.2 in the exhibit (it has no room for VII.4 and VII.5, calcsim #4757). (2026.7) 75 selects the tables `pst-t12.a` and `pst2-t12.a` and RCSET 5, the code is 74's. `-DLV=74` assembles 2026.6's forms byte for byte, with FCASR 0; `-DLV=72` assembles 2026.5's forms byte for byte; `-DLV=71` 2026.3's (LEO VII.1), the switches marked (2026.4) then off and FAKU 1, 0, 1, 2 |
| FMAT, FNET, FMPP, NNFORM | 0 | 0 | 1 | 0 | (2026.8) the network in place of the hand-made evaluation, with the passed pawns in end games (`../../leo/engine/nnet.a`, `nnform.a`) |
| FKL, FZPL, FZ1, FMIC, FSMK, FPPX, FSLP, FSPA, FSURE, FSEX, FADY, FAQP, FINK, FSTP, FVQR, FABT, FZP3 | 0 | 0 | 1 | 0 | (2026.8) speed, the same trees; each is described where `engine.a` (FZP3: `vars.a`) defines it |
| FZRC | 0 | 0 | 1 | 0 | (2026.8) draws by repetition counted with the search's keys, for a form without GKEYS |
| FQIRQ, FQBOT, FSPMV, FSPQ, FRKI | 0 | 0 | 1 | – | (2026.8) fewer interrupts and sprites while the program thinks; SPACE from the start of its turn (calcsim #5126); the status line at the start |
| FSEEO, FROOM | 0, 0 | 1, 2 | 1, 2 | 1, 2 | (2026.6, S1) a capture whose exchange loses is searched after the quiet moves (SRDEF); FROOM 2 leaves out code no path of these forms reaches (45 bytes, the same trees) |
| TTNB, ZROOM, TTG0, FTTSQ | 1, 0, 0, 0 | 2, 1, 1, 1 | 1, 1, 1, 1 | 2, 1, 1, 1 | (2026.6, S2) the transposition table's second bank of 512 entries (TTBK1: 12 pages at $8000-$8BFF, SANBUF's, and two at TTK1C $9800 and TTK1D $9C00 freed by ZROOM); the key tables without the holes of the four piece codes that do not exist (ZOB's first page of each plane free); the table's age set at the start; the table move's from-square tested (calcsim #4594) |
| SAN1 | 0 | 1 | 1 | 0 | (2026.6) the game record's move texts one byte a ply (`../../leo/engine/sanmv.a`), each text written from it when shown, so that the second bank can take SANBUF's pages; the exhibit's score file still needs the texts |
| FRCT, RCSET, ZGKR | 0, –, 0 | 2, 5, 1 | 0, –, 1 | 2, 5, 1 | (2026.6, T) the knight's, bishop's, rook's and queen's tables of both colours made at the root (`rcbld.a`, `rcinit.a`, the fitted weights in `rcws.a`; RCSET 2 at LV 74, 5 refitted with the fixed tables at LV 75, each within RCBLD's one byte a square by a check in `rcws.a`; Black's tables VTABB $A400, RCBLD at $A680); the game's keys as a ring of 256 |
| FDSK | 2 | 2 | 2 | – | (2026.5) the disk code of calcsim #4674: KLOAD's loads under a time limit (`program/kload.a`), and before each file the save writes the DOS's disk-change flag read (`program/scsave.a`). Only the exhibit and its overlays contain that code. 1 assembles the first form of 2026.5, held on 21 Dec 2026 (the disk's name and ID compared after "I0"; only `CHESS64.SAV` differs), 0 2026.4's, and with LV 71 2026.3's |
| FQS, FSEE, FSEEL | 1 | 1 | 1 | 1 | quiescence pruning; static exchange evaluation; its attacker lists |
| FCXS | 1 | 1 | 1 | 1 | the check extension only for checks that are safe by exchange, or discovered |
| FNULL, NULLD | 1, 2 | 1, 2 | 1, 2 | 1, 2 | null-move pruning, from DEPTH 2 |
| FNSTK | 1 | 1 | 1 | 0 | the null move's saved cells on the 6510 stack (the core keeps them at $BE00) |
| EPK1V, EPK2V | 16, 8 | 16, 8 | 16, 8 | 16, 8 | the mop-up's steps |
| FSBX, FSENT | 1 | 1 | 1 | 1 | speed, the same trees: SBX rays, the sentinel board |
| FKNL, FAKU | 1, 2 | 1, 1 | 1, 2 | 0, 2 | the attack test's size levers: FAKU 2 unrolls all eight rays of ATTKD, 1 the rooks' only (2026.3: 1, 0, 1 for room; 2026.4 has room again); the same results |
| FGU | 4 | 4 | 16 | 16 | (2026.4) GEN's captures-only slot loop: 4 copies of its body, or 16 (no count, no end test); the same results |
| FPPS, FPPC | 2, 2 | 2, 2 | 1, 1 | 1, 1 | (2026.4) PPNEW's clear of the files' masks (1 unrolled, 2 a loop) and the kept-pawns path's head (1 inline, 2 a subroutine): bytes against cycles; the same results |
| FKDT, KDTX | 0, 0 | 0, 0 | 1, 1 | 1, 0 | (2026.4) the king distances from the 256-byte table KDT (KDTX 1: in the match form's GKEYS block, 0: after the core's code) |
| KILLT | 1 | 1 | 1 | 0 | (2026.4) THINK clears only the killers it reads; the game's cells live in the killer table's tail ($65A0) |
| KEYQX | 1 | 1 | 0 | – | (2026.4) the type-ahead queue in unused engine cells ($74C0) |
| CODEG, CODESH | 0, 2 | 0, 2 | 1, 0 | – | (2026.4) room: the notation, TMQ and KDT in GKEYS' RAM (CODEG, the match form); the parser part of the notation in the high block (CODESH 2) |
| FCASR | 1 | 1 | 1 | – | (2026.4) castling redraws the rook's new square at once (calcsim #4569); (2026.7) in the bot's and the match form too, at LV 75 (calcsim #4775) |
| FAV, AVRUN | 0 | 1, $8E68 | 0 | 0 | (2026.4) the root's avoid list of the online bot (engine/avoid.a), in the high block's copy; (2026.6) AV17: 17 entries (`avoid-c64-17.a`) |
| FBOOK2 | 1 | 1 | 1 | 0 | the opening books in RAM |
| FPON, PONDEF | 1, 1 | 1, 1 | 1, 1 | 0 | pondering, on at start |
| FPONTT | 0 | 0 | 1 | 1 | the ponder search's expected reply from the transposition table |
| FAVGCAP, FCAPT | 1, 0 | 1, 0 | 1, 0 | 1, 1 | the average-time level with a bounded debt; who sets its slack (0: the shell) |
| FINC, FT1K, FNOFLG | 0 | 0 | 1 | 0 | the increment level 15 min + 10 s; no flag on the program's clocks |
| FARBEND | 0 | 0 | 0 | 0 | 1: draws are the arbiter's alone, as in the match form up to 2026.7 |
| TMQ | 0 | 0 | 1 | – | the increment level's allotment from move 40: the remaining time / 12.8 plus the increment |
| FNOGK | 0 | 0 | 1 | 1 | no 16-bit game keys (repetitions of the game are the arbiter's; the core counts none) |
| FNOVFLG | 0 | 1 | 1 | – | the opponent's flag on the program's clock does not end the game |
| FSCORE, FSTDISK | 1 | 0 | 0 | – | the score file and the statistics overlay on the play disk |
| NOCOPTXT | 1 | 0 | 0 | – | the visitor's texts of a build without the co-processor |
| CODEHI, SLBASE | 1, $8E00 | 1, $8E00 | 1, $0770 | –, $0770 | the resident high block; where the SEE lists lie |
| TABREL, STREL, SPIO | 1 | 1 | 1 | 0 | the tables, the start-up code and the SAN parser outside the code window |
| FCONS, FCAPE | 0 | 0 | 0 | 1 | the test console; the core compacts a full game record itself |
| LCDEF | 888 | 888 | 888 | 1440 | the default credit of the average level, in 1/100 s (the core's is the strength tests' 24 s level) |

The engine's search switches that are the same everywhere (FREP, FTT, FTT2, TTBNDFIX, TTFW 2, TTBUMP, FSTG, FRFP,
FLMR, FLMRT, FHIST, FPP, FQSC, FTP with the tables `TUNED` 11, FMU, FHM, FASP) are set in `src/chess64.a` and in
`src/chess64-core.a`. LEO VII's steps (the checks at the horizon's futile nodes, the kings' distances to passed pawns,
no reduction for threatening moves, the pawn endings, the passed-pawn cache, the SATK attack table, the zero-page
cells, the reduction thresholds) and LEO VII.1's two corrections (the e.p. square only when a pawn can take; the
root's frame cells zeroed at the search's start, with the kept passed-pawn term's side to move) carry no switch in
this release: their code is unconditional. So are LEO VII.2's speed parts that every form takes: SLMAKE reads the
attack table before the board, PPNEW scans only the root's pawn slots and keeps each pawn's file and rank, the white
pawns are tested in the scan, the passers of the last full test are listed for the kept-pawns path, the loop ends of
SLMAKE and THRT are patched immediates, and the hottest SEE and passed-pawn cells live in zero page $E0-$EF. In
`../../leo/engine` they stand behind the engine's version, `LV >= 72`. Its three corrections have a switch each there,
on from LV 72: `FPRT` (the ponder search sees the game's repetitions), `F50` (the fifty-move rule in the search) and
`FDEAD` (dead material); together 41 bytes in every form. A handful of switches for features that were
measured and not kept stay defined as 0 (`engine.a`, "Features that were built, measured and not kept"): their code is
not in this release.

**The start code of 2026.8 (calcsim #5174).** `MAIN` (`src/program/start.a`) switches the BASIC ROM out while `ZINIT` makes the
position keys, because `ZINIT` reads the side-to-move key back from `ZCE`, which lies under that ROM. Without this, as in every
version since 2026.1, LEO's search can overlook a draw by repetition, with Black, or with White after an odd
number of promotions. The program's announcement of draws is not affected.

**LV 81 (2026.9).** The block `!if LV >= 81` in `src/chess64-match.a` holds every switch LEO VIII.1 adds: the sixteen speed steps that CalcSim Chess C128 2026.3 has already
(`FSCN`, `FXPL`, `FMKA`, `FEVD`, `FEGP`, `FKQ5`, `FHIC`, `FSWP`, `FLRI`, `FSLI`, `FMIL`, `FSTQ`, `FPQ7`, `FEGJ`, `FCMS`, `FGTS`, each 1), four more (`FSQM` 1, `FAN6` 1, `FGPG` 2, `FNXL` 1), all with the same trees, and `FTSL` 1 (the clock); each is described where `engine.a` defines it. `RKIND`, the kind of the last search, from which the status
line takes "Book move", is cleared by `NEWGAME` (`src/program/disp.a`) and `REPLAY` (`src/program/inputc.a`). Both places save as many bytes as that needs, so
no address of the engine depends on it.

## 4. The products

| File (build/) | Where it goes | SHA-256 |
|---|---|---|
| `calcsim-chess-c64-2026.5.d64` | `../images/` | `f34e1289b1556c60ea004e9eabd08b81b3b436dcac4d5562efb67da29d80c1e2` |
| `calcsim-chess-c64-2026.5.prg` (= `chess64-exhibit.prg`) | `../images/`; `CHESS64.MAIN` on the disk | `73594a217107ab84190839c10c3195b75601761eee2448412d3f4fdce46eaee7` |
| `chess64-boot.prg` | `CHESS64` on the disk | `988b912557aaeb12a0a18d915ad09ddc41d80901db80bc99222c427df0519017` |
| `chess64-sta.prg` | `CHESS64.STA` on the disk | `20218b43f87b0576a70dee138e005be56eb975926846773bd4a9394cab5fde1e` |
| `chess64-sav.prg` | `CHESS64.SAV` on the disk | `19a6943ea5b32deb0f6d38d8edcb0a1ab619f9be202c96a5317e528c9f67843d` |
| `chess64-bot.prg` (= `calcsim-chess-c64-2026.7-bot.prg`) | the online bot; `../images/` | `9e7b15f12307c29981e1e247c5773c5426721195e90bdf1394ae3691b5d765b5` |
| `chess64-bot-viii1.prg` (= `calcsim-chess-c64-2026.9.1-bot.prg`) | the online bot with LEO VIII.1; `../images/` | `5e0112aa6996a72de555cb656fbd67008d3b99817482d17733cc6df270500161` |
| `chess64-bot-viii.prg` (= `calcsim-chess-c64-2026.8.1-bot.prg`) | the online bot with LEO VIII; `../images/` | `7d0a5b61d34de0e674b50af9b58c68bce796d0d6edece29b266eb028b81f427e` |
| `chess64-match.prg` | packed into the next one | `b7021a7d610c48d94af91970c60acc2b59d84d6cfe91af0a94daa9e7cc5d2eed` |
| `calcsim-chess-c64-2026.8.prg` | `../images/`; `CHESS64.MAIN` on its disk | `9b19832a712f490f70c6ce6b65ba064460309c09fa82a4786116cf636df9e986` |
| `calcsim-chess-c64-2026.8.d64` | `../images/` | `7a97a92aef25feff517aa64632c2e6206c9f885ba3a84c3ed86d533045e61ec4` |
| `calcsim-chess-c64-2026.8.tap` | `../images/` | `9521a2df0834dcfc75267c002ed7cf17a61920ee25640e1b69bbf6dd177c6f5c` |
| `chess64-boot-viii.prg` | `CHESS64` on 2026.8's disk | `4e5704dc40c745fcdc3011a563488ba66b52cce63b386d44ec66a906af912b49` |
| `chess64-match-viii1.prg` | packed into the next one | `4bbfca9b1113dabfcebd88d70800f95490bcbdacedd0253ef15c2f4c0c5f0a02` |
| `calcsim-chess-c64-2026.9.prg` | `../images/`; `CHESS64.MAIN` on its disk | `3c124f51cf1573cbaf7d160dc1abf7c180f81e11c08a9d4807281bc28db04ed3` |
| `calcsim-chess-c64-2026.9.d64` | `../images/` | `d58267f09072006a403a527c12c07e1e8cc292dff946c0713db1eee438073559` |
| `calcsim-chess-c64-2026.9.tap` | `../images/` | `37a7b563547b5bce54b216171c3c559f0e7f6cb236b871bf4b6d806b203101c6` |
| `chess64-boot-viii1.prg` | `CHESS64` on 2026.9's disk | `594823f88bace69e9c29e803c9d8052516869b859833a1d583968aec781c8b9f` |
| `lv75/chess64-match.prg` (= `calcsim-chess-c64-2026.7-match.prg`) | the match form of 2026.7 | `2d349885d5e85a8cd675e9252521160389d4ce06137dc6cec1d602cde1e4ddf1` |
| `chess64-core.prg` | the test harness | `ac407b855025856a3c210ddd5b650ebad344cd91f8ab9ba310e8ccd7df7b247f` |

The code windows end below the attack table SATK at $5800 (VTAB2 follows at $5900): the exhibit's at $57FF, the bot's
at $57F3, the match form's at $5794. The resident high block runs from $8C80 to $8DFA in the exhibit and the bot (the
parser part of the notation at its end), to $8F75 in the match form; the SEE lists from $8E00 (exhibit, bot); the
bot's avoid block from $8E68 to $8F7B. The match form's GKEYS block holds TMQ, KDT ($6B00) and the notation from $6AC0
to $6DC4. The game's cells lie in the killer table's tail from $65A0. The memory-map check reports 82 ranges and 17
load segments for the exhibit, 95 and 20 for the bot, 93 and 20 for the match form. (2026.6) The bot and the match
form also hold the second bank at $8000-$8BFF (where SANBUF lay) and in the key tables' freed pages $9800 and $9C00,
the notation's display tables and the input's key table in the freed pages ZRA $9000 and ZRB $9400, Black's piece tables at $A400 and RCBLD at $A680.

**The bot form at LV 80** (2026.8.1) has the switches of the match column, with these differences: FINC, TMQ and FT1K are 0, FAV and AV17 are 1.
Without the increment level's own clock (`program/finc.a`) the resident high block ends at $8D87, and the avoid block lies at $8E68-$8F7B, where
it lies in 2026.7. LEO VIII's programs draw their keys for one key table (FZ1), so a position has another key than in LEO VII: the list is
`avoid-c64-17-fz1.a`, the same 17 positions keyed again; `avoid.a` chooses it by FZ1. Everything else is the match form's, and the search is the
same outside the 17 positions.

**The bot form at LV 81** (2026.9.1) is the bot form at LV 80 with the same block of switches as the match form ("LV 81" above); the avoid list is unchanged. It carries a
build id of its own, `2ac33d1`, the commit of its development branch at which it was tested.

**Room for the next change.** Free below SATK: one byte in the exhibit, 13 in the bot, 108 in the match form of 2026.7. In the match form of 2026.8 SATK
lies at $5B00 and the code ends at $5A97: 105 bytes. The next
change to code that the exhibit contains needs room first. The assembler guards the limit in every form: `src/chess64.a`
ends the build with "the code runs into SATK" when a form's code window passes $5800. Tested on the exhibit: with one byte
more it assembles, with two it stops.

## 5. Reproducibility

- The build reads no clock and no path: ACME writes no dates, and a 1541 directory has no time stamps, so c1541 writes
  none. `SOURCE_DATE_EPOCH` is exported with the release date (21 Dec 2026, 00:00 UTC) for any tool
  that would look; changing it changes nothing.
- **The build id.** The program carries four bytes "BID" + the commit + a feature byte (src/chess64.a): during
  development the build script put the current commit there and set bit 7 of the feature byte for a build from a
  changed tree, so that every test game could name its exact source. The release keeps the commit it was cut from,
  `373ca1c`, as the constant `DEVCOMMIT` in `build.sh`, and `BUILDDIRTY` 0: that is what the released bytes contain.
  The exhibit and clock gates ran on exactly these bytes, the engine gates on the core and on test cores in the forms'
  layouts. (2026.8) The match form of 2026.8 still carries `4e4ed91`: the
  number was not renewed, and the bytes stay those that were tested; its sources are the development commit `d762178`.
  (2026.9) The match form of 2026.9 carries `4e4ed91` as well, for the same reason; its sources are the development commit `daf391d`, and the
  correction of the status line was made here.
  (2026.7) The bot, the match form and the core carry `4e4ed91` (2026.6: `9fae9e3`), the development commit they were cut from,
  and are its builds byte for byte; the exhibit and the loader keep `373ca1c`, so that the play disk stays 2026.5's.
  (2026.5) 2026.5 keeps `373ca1c`: its change, the disk code, was made in this repository and not in the
  development tree, and with the same id every form but the exhibit and its overlays is 2026.4's byte for byte. The
  disk gates of 2026.5 ran on its play disk as built here. A form built with another commit's id differs in the four BID bytes; the exhibit differs in two more, the
  bytes by which it recognises its own `CHESS64.STA`, and so does that overlay.
- **Dead bytes kept.** The bot and the exhibit carry PPSQ's 17 bytes, which no path calls in 2026.4 and 2026.5: the development
  tree assembles it for FPPS 2, and the edition keeps it so that it reproduces the gated builds exactly.
- **Long branches.** In development a wrapper around ACME rewrote any branch out of range into the inverse branch over
  a JMP, in the source. The release sources carry every such rewrite already; `build.sh` calls ACME directly and stops
  on any error.
- The cut from the development tree removed the conditional code of features that are off in every released form and
  rewrote comments; the check that matters is that the build still gives the released bytes, which `build.sh` makes
  on every run.

## 6. Generated sources

| File | Generator | Input | Note |
|---|---|---|---|
| `src/book/book2.a` | `tools/book/emit.py` | `src/book/white.lines`, `black.lines` | sorted, front-coded lines; `=` marks a move that is followed but never offered |
| `src/program/loadscr.a` | `tools/loadscreen.py` | the text in the script | screen codes and colours, run-length coded |
| `../../leo/engine/avoid-c64.a` | the development tree's `tools/avoid.py` (not in this release) | the online bot's lost games | the avoid list: per entry the root's Zobrist key and the move; the key from the engine itself, through the test harness |
| `../../leo/engine/kdt.a` | none: ACME evaluates the formula | | the king distance table, 256 bytes |
| `src/program/gfx/glyphs.a`, `glyph8.a`, `glyph24b.a` | `tools/gen_glyphs.py` (`--bold` for glyph24b) | geometric shapes in the script | needs Pillow |
| `../../leo/engine/pst-t11ks.a`, `pst2-t11.a` | the project's Texel tuner (not in this release) | 81,126 labelled positions | the tables are source here; `tools/check_ftpe.py` checks them |
| `../../leo/engine/tables.a` | generated once from CHESS8080-2026.ASM | | maintained by hand since |

## 7. Changing something

- A change to the engine that should keep the search must leave `tests/expected/bench-d4.txt`, `mates-d4.txt`,
  `mates-d5.txt` and `tactical-15s.txt` unchanged (run them with the project's test harness, `tests/README.md`).
- A change that moves bytes changes the published hashes: a new release gets new image names in `../images/`, its own
  entries in `../images/SHA256SUMS` and `tests/expected/builds.sha256`, and a section in `CHANGELOG.md`; the old images
  stay beside the new ones.
- A new memory range is declared in `tools/memmap.txt` before it is used.

## 8. 2026.10

**What it is.** The match form with LEO VIII.2. In the source LEO VIII.2 is LV 81 with the switches below; `build.sh` calls `build16.sh` for it, which can be run alone:

    DISK="leo viii.2,6a" sh build16.sh ../../leo/net/c16-1-fitted.turn OUT 4c9d918 -DFNUMS=4 -DFHLD=1 -DSTQW=21 -DFBLOW=2 -DFMVG=1 -DFSTL=1 -DFPHD=1 -DFMT1=2

| Product | Where it goes | SHA-256 |
|---|---|---|
| `calcsim-chess-c64-2026.10.prg` | `../images/`; `CHESS64.MAIN` on its disk | `fdcff4f2ee7c10d5f375be26f04fc34fd9332618f608a9a9d0d51e5659e582ea` |
| `calcsim-chess-c64-2026.10.d64` | `../images/` | `84e9b11c4ce902ac6b8d676a1e116b5f50a563887991d05e6a90be0481439326` |
| `calcsim-chess-c64-2026.10.tap` | `../images/` | `b421e2241f4d54d94800a9229528c5862a018b44b592661cb021ba5107b6442a` |
| `chess64-match-viii2.prg` | packed into the first one | `80ddfd1737770c214e557efec0412be85dd6864560b1531042bd9644737da55c` |
| `chess64-boot-viii2.prg` | `CHESS64` on its disk | `1fc21f3becfaf35fe8c649c30dbe2ba9ca5c0297948e016ed03fbc0a208fd24a` |

| Switch | Value | Meaning |
|---|---|---|
| NNH, FN12 | 16, 1 | the network with 16 sums a view, the views turned by their own kings; its sources are written from the file by `../../leo/net/netsrc12.py` |
| FNBK, FNBC | 1, 1 | a bare king without pawns is judged by rule, not by the network; bishop and knight drive it to the corner of the bishop's colour |
| FTUNE, FNUMS | 1, 4 | the numbers of the search, `src/nums-m29.a`: margins and limits set by games |
| FSTC, STPWN, STQW | 1, 1, 21 | the time a move in decided games while a pawn stands on the board: 21/64 of the usual when won, 16/64 when lost; at the 15 s level the mean of a game is held at 17.0 s a move at most |
| FHLD | 1 | reads from under the I/O area hold the interrupt for 17 or 18 cycles, not 26 |
| FBLOW | 2 | the last 20 s of a level by game are shared out in 1/50 or 1/60 s |
| FMVG | 1 | the move list stops at its end |
| FSTL | 1 | a move that gives stalemate in the last seconds of a won game is replaced |
| FMT1 | 2 | when the time ends before depth 2 is complete and LEO stands won, a mate in one is looked for and played (`../../leo/engine/nostalm.a`); 136 bytes at $A754, behind the last planes of the network, reached by one JMP, so that no other byte of the program and no address changes |
| MATEX | 52 | the limits for a mate lie above the largest material |
| FCHB | 1 | the board in characters (`src/program/gfx/board.a`, from `tools/gen_board.py`) |
| FPHD | 1 | no pondering while the opening book answers, and a guessed move is on the board as soon as it is typed (`src/program/ponhit.a`) |
| FFAST | 1 | the drawing between the visitor's RETURN and the search cut to what the move changes; set by `build16.sh` |
| FREL | 1 | the names: `src/program/release.a`, `textsd.a`, and the title screen `loadscr-viii2.a` |

**The build id** is `4c9d918`, the development commit it is built from.

**What was measured on which file.** The table of the levels below was read on the program before its last two steps, FPHD and FMT1; the 100 games in 5 minutes and the replayed
games of the match on the finished one. On every level, PAL and NTSC, the finished program plays 40 half-moves exactly as the one before FMT1. Its own reading at 15 s a move, in the 200 replayed
games: 14.37 s on average, 16.68 s in the slowest game, 31.80 s for the longest move.

**The match against 2026.9** (`CHANGELOG.md`) was played by a build of the same sources with another name in its title row, 31 bytes, and without FMT1. FMT1 changes 8 bytes of the program and fills 136 that were
zero; a search that completes depth 2 runs the same instructions at the same addresses. 200 of the 2,000 games were played again with this file: the same moves and results in all of them,
single times at most .081 s apart, because the packed file starts about 10 ms later.

**Levels, measured** in emulation, PAL and NTSC, times by the machine's own clock, from RETURN to the reply on the screen.

| Level | Games or moves | Mean of the moves | Losses on time |
|---|---|---|---|
| 5 s a move | 242 moves | 4.74 and 4.62 s PAL, 4.74 and 4.76 s NTSC (White, Black) | |
| 15 s a move | 200 games, 23,625 moves | 14.952 s PAL, 14.796 s NTSC; highest mean of one game 16.72 s; longest move 31.98 s | |
| 60 s a move | 80 moves | 59.64 s PAL, 60.02 s NTSC | |
| game in 5 min | 34 games, before FMT1 | | 10, all after move 150: moves 162, 185, 205, 207 (NTSC), 169, 175, 191, 197, 201, 209 (PAL) |
| game in 5 min | 100 games, stopped after move 160 | | 2: moves 151 and 157 |
| 15 min + 10 s | 24 games | | none; least time left 10.9 s |
| game in 60 min | 5 games | | none; least time left 23.6 s |
| 40 moves in 2 h | 4 games | | none; least time left 144.6 s; no game reached the control at move 80 |

At game in 5 min the program keeps its time for about 150 moves. In an NTSC game of the build before FPHD it had .1 s left at move 150, so there is nothing
to spare, and from move 151 on it can lose on time. Three won games of the 72 by the clock above ended in stalemate late in the game (`CHANGELOG.md`, "Known limits").

## 9. 2026.11

**What it is.** The match form with LEO VIII.3: LEO VIII.2 with the same network and the same numbers of the search, faster by a table of the passed pawns, and with repairs. The switches of section 8 and six more:

    REL=3 DISK="leo viii.3,6b" sh build16.sh ../../leo/net/c16-1-fitted.turn OUT 17b0335 -DFNUMS=4 -DFHLD=1 -DSTQW=21 -DFBLOW=2 -DFMVG=1 -DFSTL=1 -DFPHD=1 -DFMT1=2 \
      -DFPTB=\$bc00 -DFRES=90 -DFPHC=1 -DFMTV=1 -DFMTA=4

| File | Where | SHA-256 |
|---|---|---|
| `calcsim-chess-c64-2026.11.prg` | `../images/`; `CHESS64.MAIN` on its disk | `a3e09d220f961fc13ad017bf1158a1435e889b6eb23a5601a253a6cbaaf7d34a` |
| `calcsim-chess-c64-2026.11.d64` | `../images/` | `b1239ffc3f7282f976a631da9347a9f475b710d9473d4327ac1904c86e973098` |
| `calcsim-chess-c64-2026.11.tap` | `../images/` | `faa2aa8c9c62f53af9af1ebae4d88b3dc8a5140bfcc99273fe4433f469f6cf60` |

| Switch | Value | Meaning |
|---|---|---|
| FPTB | $bc00 | the passed pawns of 64 pawn structures are kept; the value is the ADDRESS of the table's 512 bytes. The same nodes, values and moves at equal depth on 2,322 boards, .7 to 3 % fewer clocks |
| FRES | 90 | 90 s are kept back at game in 60 min for a long endgame; the time per move there falls by 2.5 % |
| FPHC | 1 | after a guessed move the turn marker moves at once |
| FMTV | 1 | the mate in one of FMT1 is looked for whatever the value is, not only in a won game. No bytes; it runs only when the time ends before depth 2 is complete |
| FMTA | 4 | the look of FMTV is paid from the move's time: at a clock level the shortest whole second, given with under 60 s left, is four frames shorter (46 in place of 50 on PAL) until the last 20 s, which are shared out in frames already |
| REL | 3 | the names of 2026.11 and LEO VIII.3; the board's characters from `tools/gen_board.py "LEO VIII.3" board-viii3.a` |

**Played for harm.** The file with FPTB, FRES and FPHC, still under the names of 2026.10, played 3,000 games against 2026.10 on emulated C64s, books and pondering off: 50.20 % [49.27, 51.15] in
2,000 games at 15 s a move, 50.90 % [49.30, 52.50] in 500 games in 5 min, 49.20 % [45.80, 52.80] in 500 games in 60 min. No harm was seen and no gain is claimed; a loss of 2 or 3 Elo would not show in so few games.
At game in 5 min each side lost one game on time, both at move 149.

**The mate in one (FMTV) came after those games:** the 3,000 were played without it. Its own check is a replay of the 500 games in 5 min with it. 476 of the 500 are unchanged move for move. Ten end otherwise:
5 better, 3 worse, 2 with another kind of draw. No gain is claimed. At 15 s a move the moves and the clocks were the same on 3,100 boards. Not found: a mate by a line laid open can still be passed over.

**The price of the look (FMTA).** The look comes after the limit of the move, so the clock's rule did not know its time. In 100 long games at game in 5 min, compared with 2026.10 while both stood on the same board, it took .041 s
(+-.011, counted by games) in each of 685 moves, and nothing else took longer; 2026.11 without FMTA lost one of the 100 on time at move 148, before the bar of move 150. With FMTA no game was lost on time up to move 150: the same 100 games
(two losses, at moves 155 and 157; 2026.10 in the same games at 151 and 157) and 100 on 25 other openings (three, at moves 154, 155 and 158).

**The 500 games in 5 min once more, with the released file.** 50.90 % [49.10, 52.70]; no fault; 51 of 51 mates in one played with no depth beyond 1. The page written before the first game asked for no more losses on time than
2026.10. This point was not met: one loss, at move 153, against none. Compared with the first 500 games, 30 end otherwise: ten better, ten worse, ten with another kind of draw. No gain is claimed.

**The last second.** 80 boards with a mate in one, two or three were played with 20, 5, 2 and less than 1 s left, in three settings of the value, by 2026.11 and by 2026.10. With 2 s or more neither oversteps the time, and 2026.11
plays 40 of 40 mates in one, 2026.10 39 or, in one setting, 32. The page asked that 2026.11 overstep the time no more often than 2026.10. This point was not met: with less than one second left, 2026.11 oversteps the time slightly more often than 2026.10 (41 against 33 to 39 of 80 moves).
The look for the mate comes after the limit of the move and takes its time there too.

**The packed file and the program that plays the matches.** The matches play the program unpacked. The RAM at the program's first instruction was compared with that file, $0801-$BDFF and $E000-$EFFF, 50,687 bytes: from the program file and
from the disk on PAL and NTSC, from the tape on PAL, no byte differs; two bytes changed on purpose were found. The packer leaves $BE00-$DFFF out: the unpacked file has zeros there, after unpacking other bytes stand there. With such
bytes (PAL) and with random ones (NTSC) in that place the unpacked program played the same moves in the same time as with zeros, 12 half-moves on each of the eight levels.
