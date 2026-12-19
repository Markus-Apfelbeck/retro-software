# CalcSim Chess C64 – 2026.3: build note

The build note of release 2026.3 (engine LEO VII.1). It is kept current with the code: a change to the build, a
switch, a memory range or a published hash changes this note in the same commit.

## 1. Tools

| Tool | Version | Used for |
|---|---|---|
| ACME | 0.97 ("Zem"); `build.sh` refuses any other release | assembling every program and overlay (`-f cbm`) |
| c1541 | from VICE 3.7 or newer (3.9 here) | formatting the play disk and writing its four files |
| Python | 3.8 or newer, standard library only | the overlay cutter, the memory-map check, the range check, the generators, the tests |
| Pillow | 11 (optional) | regenerating the figurines for the comparison in step 4 |

Nothing is downloaded during the build, and nothing outside this folder is read except `../images/SHA256SUMS` and
the engine's sources in `../../leo/engine` (LEO, one source for every 6502 machine since 19 Dec 2026).

## 2. The steps of `build.sh`

1. **Assemble** five sources from `src/`, each in one ACME run with the working directory `src/` (every `!source`
   path is relative to it, and the engine's, `engine/...`, to `../../leo` through ACME's search path `-I`): `chess64-exhibit.a`, `chess64-bot.a`, `chess64-match.a`, `chess64-boot.a`,
   `chess64-core.a`, into `build/<name>.prg` with its symbol list `.sym` and listing `.lst`. Two symbols come from the
   command line: `BUILDC`, the development commit `8f555b0` as a number, and `BUILDDIRTY` = 0 (section 5).
2. **Check the memory map** of the three program forms: `tools/memmap.py build/<form> tools/memmap.txt` evaluates
   every declared range over the build's symbols and fails on two ranges live at the same time that overlap (unless
   the pair is declared shared, with its reason), on overlapping load segments, and on a non-zero byte of the PRG
   outside every declared segment.
3. **Check the evaluation tables:** `tools/check_ftpe.py` proves that every end-game-minus-middle-game difference of
   the two piece-square sets fits a signed byte, which the incremental tapered score needs (section 6).
4. **Cut the overlays:** the exhibit is assembled once more with `-DSAVIMG=1`, which appends the statistics' display
   and the score file's disk code to the load image, each assembled for its run address. `tools/overlays.py` checks
   that every byte before them equals the exhibit, runs the memory-map check on that build, and writes
   `build/chess64-sta.prg` (load address $7C00) and `build/chess64-sav.prg` ($7900).
5. **Write the media:** `c1541 -format "chess64,c6" d64`, then the files in this order: `chess64` (the loader, first,
   so that `LOAD"*",8` finds it), `chess64.main` (the exhibit), `chess64.sav`, `chess64.sta`. The PRG
   `calcsim-chess-c64-2026.3.prg` is a copy of the exhibit.
6. **Regenerate the generated sources** into `build/gen/` and compare them with `src/` byte for byte:
   `tools/book/emit.py src/book/white.lines src/book/black.lines` → `src/book/book2.a`;
   `tools/loadscreen.py` → `src/program/loadscr.a`; `tools/gen_glyphs.py` and `--bold` → `src/program/gfx/glyphs.a`,
   `glyph8.a`, `glyph24b.a` (only when Pillow is installed).
7. **Compare the hashes:** the two images against `../images/SHA256SUMS`, the bot and match forms, the loader, the two
   overlays and the test core against `tests/expected/builds.sha256`. Any difference fails the build.
8. **Run the emulator-free tests:** `tests/run.sh` (the independent perft, the consistency of the expected results).

`build/` is generated and ignored by git. `sh ../build.sh` builds every C64 program of the repository and checks
`../images/SHA256SUMS` once more.

## 3. The three forms and their switches

The sources select code with assembly-time switches. The build files in `src/` set them; `src/chess64.a` and
`../../leo/engine/engine.a` give the defaults. The values in the four builds, read from their symbol lists:

| Switch | Exhibit | Bot | Match | Test core | Meaning |
|---|---|---|---|---|---|
| FQS, FSEE, FSEEL | 1 | 1 | 1 | 1 | quiescence pruning; static exchange evaluation; its attacker lists |
| FCXS | 1 | 1 | 1 | 1 | the check extension only for checks that are safe by exchange, or discovered |
| FNULL, NULLD | 1, 2 | 1, 2 | 1, 2 | 1, 2 | null-move pruning, from DEPTH 2 |
| FNSTK | 1 | 1 | 1 | 0 | the null move's saved cells on the 6510 stack (the core keeps them at $BE00) |
| EPK1V, EPK2V | 16, 8 | 16, 8 | 16, 8 | 16, 8 | the mop-up's steps |
| FSBX, FSENT | 1 | 1 | 1 | 1 | speed, the same trees: SBX rays, the sentinel board |
| FKNL, FAKU | 1, 1 | 1, 0 | 1, 1 | 0, 2 | the attack test's size levers: FAKU 2 unrolls all eight rays of ATTKD, 1 the rooks' only, 0 none (since 2026.3 the program forms take 1 and the bot 0, for room); the same results |
| FBOOK2 | 1 | 1 | 1 | 0 | the opening books in RAM |
| FPON, PONDEF | 1, 1 | 1, 1 | 1, 1 | 0 | pondering, on at start |
| FPONTT | 0 | 0 | 1 | 1 | the ponder search's expected reply from the transposition table |
| FQTT | 0 | 0 | 0 | 0 | 2: the quiescence's first ply probes the transposition table before its stand pat (tested for LEO VII.1, not adopted) |
| FAVGCAP, FCAPT | 1, 0 | 1, 0 | 1, 0 | 1, 1 | the average-time level with a bounded debt; who sets its slack (0: the shell) |
| FINC, FT1K, FNOFLG, FARBEND | 0 | 0 | 1 | 0 | the increment level 15 min + 10 s and the arbiter's rules |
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
this release: their code is unconditional. A handful of switches for features that were measured and not kept stay defined as 0
(`../../leo/engine/engine.a`, "Features that were built, measured and not kept"): their code is not in this release.

## 4. The products

| File (build/) | Where it goes | SHA-256 |
|---|---|---|
| `calcsim-chess-c64-2026.3.d64` | `../images/` | `4718d60c929a19bc4ab0e0be5a360d609bcb2344f3267daf450b27ded2d540c4` |
| `calcsim-chess-c64-2026.3.prg` (= `chess64-exhibit.prg`) | `../images/`; `CHESS64.MAIN` on the disk | `ef2b2e8077db917e3296d7cdab62997315e69d06f930b55c2d53d8dc26cae931` |
| `chess64-boot.prg` | `CHESS64` on the disk | `cb6f36851a5bc618ae5907d552193a8a6703e6ca413257508dae1949ce765e5c` |
| `chess64-sta.prg` | `CHESS64.STA` on the disk | `4c2a4b9bfdb78efc151cb3d9f00deefe34ac595015b20f15834294636ce97b82` |
| `chess64-sav.prg` | `CHESS64.SAV` on the disk | `2c1008fba9f4fd4f12326a11984ac6a706019c479dcddfe6d44c90d11c1addbe` |
| `chess64-bot.prg` | the online bot | `3e1856d046108e4578ad6b01aac6d54e0d75a85362e028ef9727b21e45cd65e7` |
| `chess64-match.prg` | matches under an arbiter (the build of the 300-game match against Quirkafleeg C64 v1.0.4) | `82c4f8fec89773f5e320d79e2a1a36f7a1f4b1b028462f67b27622815fc8a0e8` |
| `chess64-core.prg` | the test harness | `5511780f367a3793734553ae1b4d073da3b91a763bf907b207ca65332a437052` |

The exhibit's code window ends at $57DC, below the attack table SATK at $5800 (VTAB2 follows at $5900); the resident
high block runs from $8C80 to $8D87, the SEE lists from $8E00. The memory-map check reports 77 ranges and 17 load
segments for the exhibit.

## 5. Reproducibility

- The build reads no clock and no path: ACME writes no dates, and a 1541 directory has no time stamps, so c1541 writes
  none. `SOURCE_DATE_EPOCH` is exported with the release date (1797638400, 19 December 2026, 00:00 UTC) for any tool
  that would look; changing it changes nothing.
- **The build id.** The program carries four bytes "BID" + the commit + a feature byte (src/chess64.a): during
  development the build script put the current commit there and set bit 7 of the feature byte for a build from a
  changed tree, so that every test game could name its exact source. The release keeps the commit it was cut from,
  `8f555b0`, as the constant `DEVCOMMIT` in `build.sh`, and `BUILDDIRTY` 0: that is what the released bytes contain.
  The match form played the 300-game match against Quirkafleeg C64 v1.0.4 as the build of `ac889df`; built here with
  `8f555b0` it differs from that build in the four BID bytes only.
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
