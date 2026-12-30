# Willi

Willi is the chess engine of the CalcSim project for the Motorola 68000 family: one source tree from
which every 68k machine builds its chess program, so that the engine is developed, measured and
strengthened in one place. It is what LEO is for the 6502 (C64, VC 20, NES) and Xaver for the Z80 and
R800 (MSX).

| Program | Machine | Processor | Status |
|---|---|---|---|
| CalcSim Chess NeXT | NeXTstation and NeXTcube Turbo, OPENSTEP 4.2 | 68040, 33 MHz | engine Willi III.3 since 2026.3; the program is in [`next/calcsim-chess-next/`](../next/calcsim-chess-next/README.md) |
| CalcSim Chess DS90 | DIAB DS90-10, D-NIX 5.3, with a DEC VT340 | 68010, 10 MHz | the light profile; `ds90/` |
| CalcSim Chess Amiga 500 | Amiga 500, Kickstart 1.3, 1 MB (512 KB chip, 512 KB expansion) | 68000, 7.09 MHz (PAL) | engine Willi V NNUE 96, from the Willi III tree; `amiga/` (section "CalcSim Chess Amiga 500") |
| CalcSim Chess X68000 | Sharp X68000 with 2 MB, Human68k | 68000, 10 and 16.67 MHz | engine Willi II.4 light, as in the Amiga 500's 2026.9; `x68000/` (section "CalcSim Chess X68000") |
| CalcSim Chess Amiga | A1200 to A4000 | 68020 to 68060 | planned |
| CalcSim Chess Falcon | Atari Falcon030 with 4 MB, TOS 4 or EmuTOS | 68030, 16 MHz | engine Willi II.4 light, as in the Amiga 500's 2026.9; `falcon/` (section "CalcSim Chess Falcon") |
| `willi` | any host with a C compiler | — | the command-line program: UCI, bench, perft, the self-tests |

The engine has a current version for each kind of machine (section "Profiles", `CHANGELOG.md`):

- **Willi III.3,** the full profile, for the 68020 and later.
- **Willi II.1 light,** the light profile, for the 68000 and 68010.
- **Willi V NNUE 96,** Willi V for short, for CalcSim Chess Amiga 500 since 2027 RC1 (2026.11: Willi IV.1 NN64, 2026.10: Willi IV NN64): the light
  profile with QSearchTT, TTEval, GradedThreats, Razoring and SecondFit on, and with a small neural network
  in the place of the hand-set evaluation.

## What is in it

```
c/                  the engine in C89: the reference that defines the search
  config.h          what differs between targets, as settings (-DDNIX: the DIAB DS90; the profile)
  asm68k.h          which routines come from assembly, one switch each
uci/                the command-line program (main.c) and its UCI dialogue (uci.c)
m68k/
  68020-040/        the hand-scheduled routines for the 68020, 68030, 68040 and 68060
  68020-030/        the same routines in the forms the 68020 and 68030 run faster (to68030.py; net.s by net020.py)
  68000/            the same routines for the 68000 and 68010
  layout.h          the structure offsets the routines assume (checked at start-up)
  gen/              gen_asm68k.py, which writes both sets; to68000.py, the 68000 back end;
                    dnix2gas.py, which lets GNU as read the 68000 set
tests/              signatures.json (the versions' signatures), check.py, the perft suite, the A/B positions
  m68k/             the engine freestanding on the 680x0 models of tools/m68k-run: run.py, identity.c,
                    a small C library (libc.c), the start-up code and the linker script
tools/              the KPK and late-move-reduction table generators, the profile mappers (profmap.py
                    for the NeXT's sampler, m68kprof.py for m68k-run's exact profile), lint_public.py;
                    elf2hunk.py (an ELF to an AmigaOS load file) and mkadf.py (an AmigaDOS disk);
                    elf2x.py (an ELF to a Human68k program) and mkxdf.py (a Human68k floppy);
                    elf2prg.py (an ELF to a TOS program) and mkst.py (an Atari floppy)
front/              what the drawn boards share, without a call of any machine: opening names, gambits and
                    the lesson (front.c, openings.txt, gambits.txt), all texts in one table (text.h), the
                    pieces, letters, sounds, tune and title picture as recipes (pieces.py, sounds.py, title.py)
amiga/              CalcSim Chess Amiga 500: the front end (a500.c), its drawn board (view.c, gfx.c, menu.c,
                    screen.c, screen_script.c for the tests), sounds (sound.c), the intro (intro.c), the boot block (boot.c), the machine without AmigaDOS (bare.c), the AmigaOS layer
                    (amigaos.s, amigaos.c), the linker script, build.py (program and disk) and test.py
board68k/           the game with a drawn board of 640 x 480 for machines with a mouse: game.c, view.c, the pieces
                    (pieces.py, pieces.h), sys.c (the library's calls), screen_script.c and test.py for the tests;
                    a machine adds the calls of machine.h and view.h
x68000/             CalcSim Chess X68000: Human68k's calls (x68os.s, x68machine.c), the graphics screen and mouse
                    (screen.c), the linker script and build.py (program and floppy)
falcon/             CalcSim Chess Falcon: TOS's calls (tos.s, tos.c), the screen, mouse and keys (screen.c), the
                    linker script and build.py (program and floppy)
docs/               HISTORY.md (how the engine came about), MEASUREMENTS.md (the figures behind it),
                    ABI.md (the routines' C and register entries)
build.sh, Makefile  the host build and every check
```

**The engine.** A 0x88 board with piece lists; iterative deepening with aspiration windows,
principal variation search, a transposition table (also in the quiescence), quiescence with
static exchange evaluation, staged move picking by killers, countermove, a bounded history and
a continuation history, check extension, adaptive verified null move, reverse futility and
futility pruning, late-move pruning and late move reductions, under a threat policy that never
prunes or reduces a move that answers a threat; a tapered evaluation with mobility and an attack
on the king, its weights fitted to game results (Texel's method). The games of that fit were
played by Willi against itself; their opening positions had been chosen as balanced with the
help of the engine Stockfish 19, and no score of that engine entered the fit. The sources cite
the literature each technique comes from.

**The C is the specification.** Every routine in assembly has a C twin that it must equal: built
with `-DASM68K_CHECK`, the engine runs both on every call and stops at the first difference. A
speed step that changes a single node is a failed step. That is what lets the assembly grow
routine by routine without a playing test for each step.

**The assembly is generated.** `m68k/gen/gen_asm68k.py` writes the routines, so that the step
tables come from the same numbers as the C and the structure offsets are written in one place;
the 68020-030 set is the 68020-040 set with the forms the 68020 and 68030 run faster
(`to68030.py`: no long immediate where a free register takes a MOVEQ, LEA for ADDA.W #, TST for
CMP #0, each where the result cannot differ); the 68000 set is the 68020-040 set translated by
`to68000.py`, with 68000 forms written where the
translation cannot express an operand. The generated files are committed (the machines build
them without Python) and `build.sh` checks that they are the generator's output.
Routines written for the 68000 baseline (the first: `pawnfill.s`) use 68000 instructions only: both
sets carry the same instructions, in each assembler's spelling.

**One tree, several compilers.** The C builds unchanged with NeXT cc 2.7.2.1 (OPENSTEP 4.2), with
the 1989 Diab D-CC of D-NIX 5.3 (`-DDNIX`) and with any modern C compiler. `c/config.h` lists what
differs and why; no source is edited for a port.

## Profiles

A Willi II change is kept only if it gains more than it costs, and on the 68000 the cost is counted in
clocks as well as in nodes: a term that makes every node dearer has to win that time back. Two of
Willi II's terms do not on the 68000: mobility and the attack on the king are computed in C, and with
either on the evaluation leaves its assembly routine, which triples the clocks a node (2.6 times on
the 68040); the table in the quiescence, with a 512 KB machine's small table, also lost at equal
68000 time. Willi II
therefore comes in profiles, chosen per machine when the engine is built (`c/config.h`,
`WILLI_PROFILE`; the default follows the processor the compiler targets) and switchable when it
starts (the UCI option `Profile`, or `willi bench D Profile=light`):

| Profile | Default for | What is on | Tables |
|---|---|---|---|
| `full` | the 68020 to 68060, hosts | every change of Willi II but Mobility and KingAttack, LazyEval (Willi III), PartialRoot (Willi III.1), GatedVerify (Willi III.2) and TTEval, GradedThreats, Razoring and SecondFit (Willi III.3) | the build's (`WILLI_TT_MB`, 8 MB by default) |
| `light` | the 68000, 68010, the DIAB DS90 | the same without Mobility, KingAttack, LazyEval, QSearchTT and the continuation history; PartialRoot (Willi II.1 light) | pawn table 1,024 entries; on a 512 KB machine a 64 KB transposition table (`HashKB=64`) |
| `willi-I` | (the reference) | Willi I, node for node | |

The light profile is built to run in a machine of 512 KB in all: the continuation history's table
(1,179,648 bytes) is left out of the build, and the pawn table is 38,912 bytes instead of 622,592.
`tests/m68k/run.py` runs it on the 68000 model with 512 KB of RAM.

Measured against Willi I at 50,000 nodes a move: full +241.3 Elo [+227.3, +256.0], light (as it runs
in 512 KB) +152.1 [+136.3, +168.5]. At equal time, by the clocks a node of the processor models and
+160.4 Elo a doubling of nodes: full about -20 on the 68000 and +18 on the 68040, light about +147
on the 68000 and +146 on the 68040. A 16 MB transposition table instead of the light profile's
64 KB is worth +39.1 Elo [+30.7, +47.5] at 50,000 nodes a move (2,000 pairs); what the 512 KB floor
costs in full, the continuation history included, is not measured. (Corrected 21 Dec 2026: this
sentence gave the floor's cost as about 44.5 Elo [24.7, 64.6], an interim figure from 314 pairs of
the same match. That match was registered to play light with the continuation history and a 16 MB
table against light in 512 KB, but the self-play harness never sent an option whose value equalled
the engine's declared default, so the continuation history was off on both sides and the match
compared the two table sizes alone; `docs/MEASUREMENTS.md` gives the details.) Each profile is a
version with its own signatures, and each was measured against Willi I at fixed nodes and converted to equal time
(`CHANGELOG.md`, `docs/MEASUREMENTS.md`): by those estimates the light profile is the stronger one at
equal time on every 68k processor; the full profile is the default for the 68020 and later as decided
for this release, and the stronger one only where nodes, not time, are counted.

Willi III (19 Dec 2026) measured the full profile at equal 68040 time directly, by self-play
against Willi II as released, each side with the nodes the same 68040 time buys: mobility and the
king attack cost more time than they gain even when evaluated lazily (-25.3 Elo [-37.0, -13.8]),
and the full profile without them, LazyEval on, is **+180.0 Elo [+168.1, +192.2]** stronger than
Willi II at equal 68040 time (2,726 games). Its clocks a node on the 68040 are about Willi I's.
Willi III.1 (21 Dec 2026) plays, when the clock stops an iteration, the best root move that the
stopped iteration searched to its end: against Willi III at 100,000 nodes a move, about the
68040's 15 s, **+21.1 Elo [+12.7, +29.5]** (2,752 games). It searches the same nodes.
Willi III.2 (21 Dec 2026) verifies a null-move cut-off only where the remaining depth is 8 or more
or the side to move has at most a rook's worth of pieces besides pawns, and tries no null move
under a table upper bound below beta: against Willi III.1 at equal 68040 time (95,600 nodes a move
against 96,000, about 15 s), **+13.4 Elo [+5.3, +21.6]** (4,058 games).
Willi III.3 (22 Dec 2026) takes over the four changes of Willi II.4 light (TTEval, GradedThreats,
Razoring, SecondFit): against Willi III.2 in self-play at equal 68040 time, about 15 s,
**+125.1 Elo [+115.8, +134.6]** (4,000 games).

## CalcSim Chess Amiga 500

`amiga/` builds **CalcSim Chess Amiga 2027 RC1, engine Willi V NNUE 96**: an AmigaDOS program and a
bootable 880 KB disk for an Amiga 500 with Kickstart 1.3 and 1 MB of memory (512 KB of chip memory
and the 512 KB expansion). This is a release candidate, made and tested for the Amiga 500. The engine is Willi V NNUE 96, Willi V for short.
A small neural network with 96 sums for each side judges the positions (NN64 in the names of earlier versions stands for 64 sums); in endings of kings and
pawns alone, and against a lone king, the hand-set evaluation stays. In the tree it is the light profile with eight
defaults of this program: QSearchTT (the quiescence search probes and stores the transposition table), TTEval
(a stored search bound takes the static evaluation's place in the pruning rules), GradedThreats
(a piece en prise spares only the moves that answer the threat from pruning), Razoring (far below
alpha next to the horizon the quiescence decides), SecondFit (the evaluation weights of the second
fit, `c/eval_fit2.h`), Net (a small network evaluates; the section below),
NetMargins (the pruning constants fitted with it, `c/tune.h`) and BarePawns (pawns against a king alone; `CHANGELOG.md`). QSearchTT alone is Willi II.2 light, with TTEval and GradedThreats it is Willi
II.3 light, with Razoring and SecondFit Willi II.4 light, and with the network, Net and NetMargins, Willi IV NN64 (2026.10) and, with its second network, Willi IV.1 NN64 (2026.11); BarePawns makes it Willi IV.2 NN64, and the root's lower bound after a fail low, the proven root move after a stop, reverse futility without the men in danger, full depth for moves that threaten a man and output weights fitted on games (T_RFL, T_PRN, T_RFPE, T_TMR, `CHANGELOG.md`) Willi IV.3 NN64, the build of the counted matches; a second round of the fit and T_NVU with more use of the time make it Willi IV.4 NN64, not released; the network with 96 sums and a table of 192 KB with shorter entries make it Willi V. The light profile itself, Willi II.1 light,
is Willi II light with PartialRoot on, which plays the best move of an unfinished iteration where one
was searched to its end (`CHANGELOG.md`).

**What Willi V changes against Willi IV.4 NN64.** The network has 96 sums for each side instead of 64, with a tail at both ends of each output curve. It was trained from nothing, and the numbers of its output were then fitted on 202,500 pairs of games of the engine against itself. An entry of the transposition table takes 12 bytes instead of 16, so that 192 KB hold as many as 256 KB did, and the network's larger tables have room. A node takes about 15 % more 68000 clocks in middle games and 14 % more in end games (11,157 to 12,857 and 9,676 to 11,009, on 60 positions). The total of the network is watched: a very large one is added again in 32 bits and held to the word.

**Willi V against Quirkafleeg A500 0.9.5.** **56.15 %** (+455 =213 -332) [53.4, 58.9] in 1,000 games, registered before the first game. Under these conditions Willi V was the stronger program: the whole 95 % interval, in brackets, is above 50 %. The games were played with the match disk (sha256 `56962bdf853795130f6be6d0c69da6c76afa65980a6e3f9532edd78a3305bb7e`). It is the same program byte for byte as the released disk (sha256 `747af3b2b9ff96cd0969cf7b85e4cbcad612baec1b7c46330141e4e0999ac504`), except for its name and the title picture that shows it, and the packing and the block checksums that follow from them. The match ran on the project's emulated Amiga 500 (Kickstart 1.3, 1 MB). Quirkafleeg played at its level of 15 seconds a move, CalcSim Chess at 15 seconds a move on average, one move at most 17.1 seconds by its own clock; by the match's clock CalcSim Chess took 14.23 seconds a move on average and 17.03 at most, Quirkafleeg 15.32 and 16.41. No opening books, neither side thinking on the other's time. The version was chosen after 800 practice games of two earlier builds against the same challenger, 400 each; they are not counted here. The result holds for this challenger and these conditions only.

**Matches of the builds before, not released.** Willi IV.3 NN64 (disk `f97d3b07…`) scored 53.80 % [51.1, 56.5] in 1,000 games against Quirkafleeg A500 0.9.4 and 48.12 % [43.8, 52.4] (+146 =93 -161) in 400 games against version 0.9.5; in the second match the interval includes 50 %. Willi IV.4 NN64 scored 48.50 % [44.4, 52.6] in 400 games against version 0.9.5, a test that decided about its further use and is not counted; that interval includes 50 % too. An earlier build of Willi V with the same network scored 56.6 % [52.5, 60.8] (+177 =99 -124, 226.5 points) in 400 practice games against version 0.9.5, on other opening lines. It is not counted either: it decided that this version plays the 1,000 games.

**What Willi IV.4 NN64 changes against Willi IV.3 NN64.** The network's 128 output weights come from a second round of fitting on games (2,152,000 pairs of the engine against itself), with a slope for each of the 128 output curves. And after a null move the check against zugzwang is made only when the side to move has few pieces left, or far from the horizon (`T_NVU`). Together the two brought +9.6 Elo [+6.5, +12.7] in 31,936 games of self-play against Willi IV.3 NN64. By themselves the weights missed a first final (+4.1 [-0.3, +8.5] in 16,000 games) and passed a second on new lines (+4.1 [+1.1, +7.2] in 31,958 games); both finals together give +4.1 [+1.6, +6.6]. The rule by itself had missed its final (+3.8 [-0.6, +8.2] in 16,000 games); it is proven only together with the weights. **It uses more of its time:** a move takes 2.6 % more thinking on average. The average of a game still never passes 15 seconds a move, but one move may take up to 17.1 seconds (Willi IV.3 NN64: 16.35). With this clock the whole of Willi IV.4 NN64 scored 52.77 % against Willi IV.3 NN64 with its own clock, +19.3 Elo [+16.2, +22.3], in 31,936 games. With the old clock it was the +9.6 above, so about half of the gain is more time. All of this is self-play in a model of the 68000's speed; it says nothing about other programs.

**Willi IV.3 NN64 against Quirkafleeg A500 0.9.4.** 1,000 games in two parts, both registered before the first game. First part, 400 games: **51.50 %** (+161 =90 -149) [47.1, 55.9]. Second part, 600 games on other opening lines: **55.33 %** (+268 =128 -204) [51.9, 58.7]. All 1,000 games: **53.80 %** (+429 =218 -353) [51.1, 56.5]. In the first part that build was ahead of 0.9.4; the interval includes 50 %, so it is not shown to be the stronger program. In the second it was stronger than 0.9.4 under these conditions: the whole interval is above 50 %. The brackets give the 95 % interval. Willi IV.3 NN64 played, the build before the released one, on the project's emulated Amiga 500 (Kickstart 1.3, 1 MB). Quirkafleeg played at its level of 15 seconds a move, CalcSim Chess at 15 seconds a move on average, one move of that build at most 16.35 seconds by its own clock; measured by the match's clock, CalcSim Chess took 14.00 seconds a move on average and 16.21 at most, Quirkafleeg 15.33 and 16.41. No opening books, neither side thinking on the other's time. That build was chosen after 500 unregistered games of earlier builds against the same challenger; they are not counted here, and it had played none of them. The result holds for this challenger and these conditions only.

**Willi IV.4 NN64 against 2026.11.** All of this is in 2027 RC1, too. Willi IV.4 NN64, not released, has the network of 2026.11 with output weights fitted on games of the engine against itself. A node of its
search takes about 36 % fewer 68000 clocks in middle games and 37 % fewer in end games (17,362 to 11,157 and 15,317 to 9,670, on 60 positions at 4,590 nodes each). It promotes a safe pawn against
a king alone at once, treats the seconds a move as an average, and has five new rules in its search, listed in `CHANGELOG.md`. The two versions have not played a counted match with each other. Measured
by themselves in self-play, each against the program without it: the network in fewer clocks together with the pawns against a king alone +11.9 Elo [+5.7, +18.1] (8,000 games against
2026.11); the average time with a clear move ending early +12.9 [+7.3, +18.4] (10,000 games) against a strict limit for every move; and in 16,000 games each the bound after a fail low at the root
+10.9 [+6.6, +15.2], the move already found better when the time runs out +25.8 [+21.7, +30.0], reverse futility without its question +12.7 [+8.3, +17.1], threatening moves at full depth +10.4 [+6.1, +14.8]
and the fitted output weights +11.9 [+7.6, +16.3]. The last four together, with the speed gained since, scored +60.3 [+55.8, +64.8] in 16,000 games against the test version before them. These
figures must not be added up, and they are not rating gains against other programs.

**2026.11 against 2026.10.** 2026.11, engine Willi IV.1 NN64, has a second network of the same shape and pruning constants fitted once more. In self-play at 74 million
modelled 68000 clocks a move for both it scored **+23.0 Elo [+14.7, +31.2]** against 2026.10, engine Willi IV NN64 (5,000 games, +1996 =1338 -1666, registered before the
first game). This is a gain over the version before in games between the two; it is not a rating gain against other programs.

**2026.10 was tested as "Willi II.5 light, test version".** In its match of 800 games the same engine played under this working name; since
then the name, the title picture and the page of keys have changed, and the opening book, which was off in those games, is loaded in
smaller pieces. The search, the evaluation, the network, the tables and the clock are the same, byte for byte. The challenger was Quirkafleeg A500 0.9, on the project's
emulated Amiga 500 with 1 MB and Kickstart 1.3, 15 s a move. The opening book was off for both
programs, neither side thinking on the other's time, and gambits and the average time were off for Willi. The match was registered before its first game.

| Challenger Quirkafleeg A500 0.9 | Games | Score | 95 % interval |
|---|---|---|---|
| **2026.10** (as Willi II.5 light, test version), all games | 800 | 82.6 % (+603 =116 -81) | [80.4, 84.8] |
| the same, the first 500 alone (the opening lines of 2026.7's match) | 500 | 82.2 % (+378 =66 -56) | [79.3, 85.1] |
| 2026.7, engine Willi II.4 light | 500 | 35.5 % (+126 =103 -271) | [31.8, 39.2] |
| 2026.9, the same engine with a drawn board | 400 | 36.8 % (+102 =90 -208) | [32.6, 40.9] |

The engine of 2026.11 played 800 games against the same challenger under the same conditions, on other opening lines and on the test disk
before the engine's name was changed: **81.2 % (+593 =113 -94) [78.9, 83.5]**. An earlier test build, engine Willi IV.2 NN64, never
published, played 800 more, again on other lines: **84.6 % (+627 =99 -74) [82.3, 86.8]**. The lines differ from match to match, so the three results can be compared only roughly.

These figures hold for this one challenger, Quirkafleeg A500 0.9, under these conditions, and for the releases named. They say nothing about its version 0.9.4, published on
26 December 2026; the match against that version stands above. In self-play at equal 68000 time the engine of 2026.10 scored **+439.6 Elo
[+416.1, +466.1]** against Willi II.4 light, the engine of 2026.7 and 2026.9 (2,000 games).

The step before: in self-play at equal 68000 time, 3,244 nodes a move for Willi II.2 light (about 15 s), Willi II.4
light scored **+96.8 Elo [+92.4, +101.3]** against Willi II.2 light (20,000 games). The figures from self-play are gains over
the version before in games between the two; they are not rating gains against other programs, which
only games against them can show.

**The network.** Willi V evaluates with a small network (`c/net.c`; the weights in `c/net_weights.h`). This section describes the network
of 2027 RC1; the weights in this tree are a further one, taught on from it and not released (`NOTICE`, section 6). Its
inputs are the 768 pairs of a man and a square. For each side it keeps 96 sums, which change by one row of the table for
each man that moves; each sum is clipped, squared and weighted, and the total is the value. The sums are bytes, four in a long
word, so a 68000 without a fast multiplication updates them with additions, and it takes the products from a table. Some units
are silent in nearly every middle game position: `tools/net_order.py` puts these first in a weights file, the last step after
every change of the weights, and the 68000 then asks four of them at once. With
nothing but kings and pawns on the board, or a lone king, the hand-set evaluation stays. The project trained the network
from nothing on 12,451,976 positions from games of its engines Simon and Willi against themselves, with **scores computed by
Stockfish 19** and the games' results; 1,563,794 more were held back as a check. Stockfish 19 also selected the balanced openings of Willi's
games. It was run as a separate program; no code, network or table of Stockfish is in Willi. The numbers of the output were then fitted on
202,500 pairs of games of the engine against itself (`NOTICE`, section 6). Willi IV NN64 to Willi IV.4 NN64 have 64 sums for each side, Willi V has 96. The total of the products is added in 16 bits; a very large one is added again in 32 bits and held to the word (`c/net.c`, `net_total()`). Each hidden sum
is one byte, and with extra queens one can leave it. With two or more queens on one side, in rare cases with one, the network's value can be wrong:
in made-up positions with up to four queens on the board by up to 487 centipawns (4 of 75,850 values), with more queens by up to 2,244, and in searches from such positions by up to 487.
In 967,820 values from positions of the program's own games with two or more queens on a side it did not happen. The C and the 68000 give the same value in every case.

**Known weaknesses.** Willi V often fails to win a queen against a lone knight or bishop. From 100 won positions (50 of each), against a defender that always plays the best defence, it won 24 at 9,900 nodes a move; Willi IV.4 NN64 won 41 and 2026.11 won 33. With best play each of these positions leads to mate or to the loss of the last man in at most 18 moves. On an Amiga 500 Willi V searches about 7,500 nodes in 15 seconds, so it may win fewer there. With many queens on the board the network can be wrong, as described above.

**Why the light profile.** The full profile differs from the light one by the table in the
quiescence and the continuation history. The continuation history's table alone (1,179,648 bytes)
is larger than the machine's whole megabyte. The table in the quiescence lost at equal 68000 time
with a 64 KB table at 10,000 nodes a move (section "Profiles"); at this program's 256 KB table and
its 15 s a move it gained +18.6 Elo [+14.9, +22.4] (23,424 games) at equal 68000 time; the figure
first given, +39.4 [+35.7, +43.2], was measured at equal nodes (correction of 21 Dec 2026 in
`CHANGELOG.md`, Willi II.2 light), so the A500 program has it on, as a
default of the program and not of the light profile. The other four are defaults of the
program for the same reason. The DS90's program keeps the light profile
as it is until the options are measured at that machine's own table and budget. The light profile is also the one measured as the
stronger at equal time on the 68000.

**Memory.** The program is 222,750 bytes of code and constant data, 65,536 bytes for the last 32 of the 96 sums (their weights and products), and 239,480 bytes of uninitialised data (the
board, the pawn table, the search's tables); it takes a stack of 96 KB from the system for itself
and the transposition table from the heap. The table is 192 KB (`-DWILLI_TT_KB=192`) with entries of 12 bytes, as many entries as 256 KB hold at 16 bytes (`c/tt.h`): what the
megabyte leaves room for beside Kickstart, the CLI, the program, the drawn board and the opening book. With
one disk drive about 44 KB stay free on Kickstart 1.3, 30 KB with KickSlopStart and 4 KB on AROS (the table under "Free memory" below).

**The stack's floor.** The A500 build limits how deep the search's frames may go: 72 KB below the
program's start (`search_stack_floor`, set in `amiga/a500.c`), with the last 24 KB of the 96 KB
stack left for the quiescence and the evaluation below the deepest search frame. A node of the
search below that floor is scored like a node at the ply limit, by the evaluation alone. Since 2027 RC1
the quiescence search has a floor as well, 18 KB below the first (`SEARCH_QUIET`, `c/search.h`). A frame of
the search took about 4.5 KB on the 68000 when this was measured (in 2027 RC1 a ply takes about 1.6 KB), and iterative deepening inside a node (IID) can stack
about d/2 of them at one node of depth d. In lost endgames a 15 s search runs its iterations to
depth 75-119 and, without the floor, needed 335-528 KB of stack on m68k-run's 68000. On the A500
model, the first gate against The Chessmaster 2000 lost six of 20 games this way: the program
stopped answering. With the floor, the same six positions are answered on the 68000 model with at
most 77,825 bytes of stack, in 4.6-15.0 s, and 26 positions sampled from the gate's games reached at
most 56,785 bytes. Above the floor the search is unchanged, node for node, so the bench signatures
hold. Every other target has no floor.

The light profile with 256 KB, or 192 KB at 12 bytes an entry, has its own signatures in `tests/signatures.json`
(bench d4 51,099 nodes 40a5932c, the same for Willi II light and Willi II.1 light; Willi II.2 light
40,019 nodes 89c58a1c, Willi II.3 light 21,209 nodes 6c2177b2,
Willi II.4 light 19,612 nodes ef66c9a5, Willi IV NN64 12,652 nodes 88469d2e, Willi IV.1 NN64 and Willi IV.2 NN64 10,063 nodes f4e2ffbb, Willi V 8,699 nodes 11afcdd6). Against itself with a 64 KB table, 150 openings each with both
colours (300 games a point), the 256 KB table scored 0.522 at 4,096 nodes a move (+15 Elo
[-18, +48]), 0.540 at 16,384 (+28 [-4, +61]), 0.543 at 65,536 (+30 [+1, +60])
and at 262,144 +64 Elo [+36, +94].

**Speed.** On the project's A500 model (`exhibits/amiga` of CalcSim, PAL, 7,093,790 Hz, Kickstart
1.3, the program loaded from its disk), measured with the program's own clock (dos `DateStamp()`,
steps of 20 ms):

| Measurement | A500 model | m68k-run 68000 model, 1 MB |
|---|---|---|
| `willi bench 4` (51,099 nodes) | 342 nodes a second (149.1 s) | 365 (139.8 s) |
| `willi nps 60`, the start position | 244 nodes a second (14,720 nodes, depth 6) | 266 |
| `willi nps 60 -b`, the display's bitplanes off | 250 nodes a second (15,040 nodes) | |

The table was measured with Willi II.1 light. The `willi bench 4` of 2026.10 searches 12,652 nodes in 33.3 s on the
A500 model (380 nodes a second), its `willi benchnodes 5000` 45,243 nodes in 118.8 s. Willi II.2 light's `willi bench 4` searches 40,019
nodes in 118.3 s on the m68k-run model (338 nodes a second): each node costs more, the depth fewer
nodes.

The program and its data lie in the expansion memory at $C00000, which the A500 reaches over the
chip bus, so the display's fetches take cycles from the engine; m68k-run's model has no chip bus.
A search given 10 s took 10.1 s on both, and one given 60 s took 60.1 s: the engine looks at the
clock every 32 nodes, in the quiescence's assembly as in the C (`QsEnv.poll_mask`). The reply also
takes the time in which the program prints its board on the console. Since 21 Dec 2026 the board is
built in memory and written with one dos `Write()`, where each of its 84 lines and fields was one
call before: with 2 s a move, the time from the `go` key to the reply beyond the search went from
1.273 s to 0.524 s on the A500 model (mean of 8 moves from the start position; the text on the
screen is the same, character for character).

**Playing.** The disk starts `willi board`, a drawn board on a screen of its own: the engine plays Black,
15 s a move. A click on a piece and a click on its square make a move; a pawn on the last rank is offered
its four pieces. The menu (the button, the right mouse button or Tab; cursor keys and Return) has new games, a move
taken back, the level, gambits, sound, the tune, colours, the board turned and the keys. `willi play` is the same game with a printed board. In both,
moves are typed as `e2e4` or `e7e8q`; further commands are `go` (the engine moves now and takes that side), `new`,
`new white|black|two`, `back`, `gambits off|sometimes|often`, `sound on|off`, `music on|off`,
`colours midnight|walnut`, `flip`, `fen FEN`, `engine white|black|none`, `time S`, `average on|off`, `depth D`, `ponder on|off`, `position`, `board` and `quit`. The
program announces checkmate, stalemate, threefold repetition, the fifty-move rule and insufficient
material. The printed board shows White's pieces as capitals and Black's as small letters in inverse video.
The disk runs on Kickstart 1.3 and on KickSlopStart, the free Kickstart. At the CLI, `willi bench D`, `willi benchnodes N`, `willi nps S [-b]` and `willi mem` measure. The program
also keeps its state in a record in memory (the mailbox, described in `amiga/a500.c`), which a
test harness reads without reading the screen.

**The time a move.** From 2027 RC1 the seconds a move are an average, no longer the most for every move; `average off` brings the
old rule back, and the menu names the rule beside the level. The rule: (1) the engine's searches in a game together never take
more than the level times their number; the account starts empty and is never overdrawn. **In this tree, not yet released,** a decided game gets less: after two
searches in a row that find the engine 5 pawns or more behind, or 7 or more ahead, a move gets a quarter of the level, and every other move
1.12 times the level. So the average holds over many games, and that of a single game may reach 1.12 times the level, 16.8 s at 15 s a move. (2) No single move takes more than
1.14 times the level, 17.1 s at 15 s a move, whatever has been saved. (3) Only searches on the engine's own time
count. A move from the book is no move of this account, and neither is an answer that was searched on the player's time, which gets
at most the level: both save nothing. Time is saved where only one move is legal and where the choice has been steady, and goes to the moves whose choice has
just changed or whose score has fallen (`TimeBank`, `c/search.c`; checked by `tests/time_bank.c`). Up to 2026.11 the level was the
most for every move, so results of the two rules are kept apart.

**Thinking on the player's time.** With "Willi thinks on your time" in the menu, `ponder on` or `-p` after
`willi board`, the engine searches the position after the reply that it expects while the player thinks. If that
move is played, the search goes on with what it has found and gets the engine's own time in full; at any other move it
stops within 32 nodes, and the engine thinks as it does without the switch. `ponder` alone names the expected
move. The search runs in an exec task of its own below the program's priority, so that a key or a click is
answered as soon as without it, and it takes no memory: its board stands in undo records that a game does not reach
(after about 750 plies the engine thinks on its own time only), its stack is the engine's room in the program's.
In a model, 600 games at 4,600 nodes a move on a host against the same engine without the switch, it was worth +143.8 Elo [+119.9, +169.0].
That holds against an opponent that does not think on the other side's time; it was not measured against one that does.
The switch is off at the start. With it off the program's moves, scores and nodes are the same as before.

The drawn board has sixteen colours and takes 40 KB of chip memory while it stands, the sounds 8 KB. Nothing moves and no
handler runs while the engine thinks; a sound that has begun is played by Paula alone. The figures are in `CHANGELOG.md`.

**The opening book.** The disk carries a book, `s/willi.book` (23,320 bytes; `amiga/willi.book`), which the program
reads into memory at its start, the last thing it asks memory for, and asks before each of its moves (`amiga/book.c`). It is a set of
3,825 positions with 5,400 moves, found by the engine's own position key, so a game that comes to one of
them by another order of moves is in the book too; where a position has several moves, one is drawn by
weight. A move from the book is played at once and costs no search. `book off` and `book on` switch it, `willi play
-b off` starts without it, `seed N` makes its choices repeatable. The file carries a check sum: where it is
missing, short, damaged or finds no memory, the program plays without it and says so on the bottom line. In a game from
a position set up it is not asked. `bench`, `benchnodes` and `nps` never use it.
**The moves of the book are Stockfish 19's own choice**, not only scored by it. It was run as a separate program over UCI: it proposed the moves
and scored every position (`tools/book/makebook.py` has the rules, `tools/book/scores.json.gz` and
`checks.json.gz` the scores). The replies it prepares for are Stockfish's best ones and those that
`tools/book/theory.txt` and `gambits.txt` name from general opening theory. It contains no other program's book.
With the engine of 2026.10 the book scored 53.6 % against the same engine without a book, from the initial position (4,000 games, 4,590 nodes
a move, +25.1 Elo [+16.4, +34.0]). That engine without a book always opened 1.Nf3, so the games are not independent and the figure says little
about other programs. From 16 usual openings no gain was shown (4,096 games). It was not measured again with this version.
`tools/book/book.lines` is the book in readable form; `build.sh` packs it again and compares, and
`tools/book/provebook.py` checks its properties.

**Gambits.** `front/gambits.txt` has 30 gambits with what is given and what is gained. Each line was checked with
Stockfish 19 (`front/score_gambits.py`, `front/gambits-scores.txt`): none leaves its side worse than 0.90 pawns behind.
The menu shows each on the board step by step, and a lesson explains what a gambit is. With "Willi plays
gambits" on, the engine opens with one where the game lets it, in one game of four or in three of four. It is off
as delivered.
Played at every chance, against the same engine without gambits, it scored 49.2 % (+-1.9, 2,000 games of 2,800 to 4,200 nodes
a move on a host, no book, with the program's own settings). So these games do not show for certain that the gambits cost anything. Only four of
the 30 came about to their end, all with White: the Smith-Morra Gambit, the Sicilian Wing Gambit, the Queen's Gambit and the
Blackmar-Diemer Gambit. (An earlier form of this text said 48.4 %. That run had no network and five other settings of the program off, on both
sides.)

**The start.** The disk runs `c/intro`, which shows the title and plays the tune while it reads `c/willi.pak`, the
packed program, by whole tracks. A key or a click ends the tune. The player's turn comes 29 s after power-on on
Kickstart 1.3 and 34 s with KickSlopStart, the opening book included. The intro gives its memory back, and its screen
becomes the board's.

**Checked in emulation only.** Every check ran on the project's emulated Amiga 500. The disk has never been run on a real Amiga 500.

**What it runs on.** The program needs 1 MB and starts on Kickstart 1.3, on KickSlopStart, the free Kickstart, and on the Amiga 500's AROS ROM. On an Amiga 4000 it starts with Kickstart 3.1 and with the AROS ROM (tested in emulation). Kickstart 2.x and 3.1 on an Amiga 500 are not tested. Where a table of 192 KB does not
fit, the program takes a smaller one and says so on the bottom line. Where the book finds no room, it stays on the disk, and the program says that too.

**On the AROS ROM** the game runs without AmigaDOS, which would leave too little memory. The boot block (`amiga/boot.c`) finds out which ROM it is
on; on AROS it loads the title itself, and the program shows its picture by a copper list of its own, takes keys and mouse from input.device
in front of the ROM's windows, and reads the book by blocks (`amiga/bare.c`). There is no prompt behind the game, so `quit` starts the machine again.

**Free memory** with the board open, the table of 192 KB and the opening book, on the emulated Amiga 500 with 1 MB; a second disk drive
takes some even when it is empty:

| Start | One drive | Two drives |
|---|---|---|
| Kickstart 1.3 | 44 KB | 21 KB |
| KickSlopStart | 30 KB | 26 KB |
| AROS | 4 KB | 4 KB |

`python3 willi/amiga/build.py` builds the program and the disk with GCC for the 68000
(`gcc-m68k-linux-gnu`); `amiga/test.py` plays every kind of move for both colours and every end of
a game, typed and by clicks, on the host and on m68k-run's 68000 model; `build.sh` runs both.

**The disks.** `amiga/images/calcsim-chess-a500-2027-rc1.adf`, CalcSim Chess Amiga 2027 RC1, engine Willi V NNUE 96, is the disk
that the tree of its tag builds, byte for byte. This tree builds a test disk of the version in the making (`CHANGELOG.md`), which is not among the images. `amiga/images/calcsim-chess-a500-2026.11.adf` is 2026.11, engine Willi IV.1 NN64. `amiga/images/calcsim-chess-a500-2026.10.adf` is 2026.10, engine Willi IV NN64, the first with the network. `amiga/images/calcsim-chess-a500-2026.9.adf` is 2026.9, the first with a drawn board. `amiga/images/calcsim-chess-a500-2026.7-r2.adf` is 2026.7
revision 2. The engine of both is Willi II.4 light, the search of
`amiga/images/calcsim-chess-a500-2026.7.adf`, 2026.7 (bench 4 ef66c9a5, benchnodes 5000 fc019942); the revision changes the program's text and its return
code (`CHANGELOG.md`). `amiga/images/calcsim-chess-a500-2026.8.adf` was the build image of the tree of
Willi III.3, with the same search: it was never tagged and is not a release. The earlier released disks are
`amiga/images/calcsim-chess-a500-2026.4.adf`, CalcSim Chess Amiga 500 2026.4, engine Willi II.2
light, `amiga/images/calcsim-chess-a500-2026.2.adf`, CalcSim Chess Amiga 500 2026.2, engine Willi II.1
light, and `amiga/images/calcsim-chess-a500-2026.1.adf`, 2026.1, engine Willi II light; each is
rebuilt byte for byte from the tree of its release. `amiga/images/calcsim-chess-a500-2026.3.adf`
was the build image of the tree of Willi III.1 (engine Willi II.1 light, the search of 2026.2): it
was never tagged and was superseded by 2026.4 before any release. `amiga/images/calcsim-chess-a500-2026.5.adf`
was the build image of the tree of Willi III.2 (engine Willi II.2 light, the search of 2026.4): it was
never tagged and is not a release. `amiga/images/calcsim-chess-a500-2026.6.adf` (engine Willi II.3 light)
was ready for release and was superseded by 2026.7 before it was published. Their SHA-256 stand in `amiga/images/SHA256SUMS`. The bytes depend on
the compiler. The image is reproduced exactly by Debian's cross tools: GCC 14.2.0-19
(`gcc-14-m68k-linux-gnu`, `m68k-linux-gnu-gcc (Debian 14.2.0-19) 14.2.0`) and binutils 2.44-3
(`binutils-m68k-linux-gnu`). Ubuntu's GCC 13.3.0 builds a disk of the same search with other code.
Under that Debian toolchain `build.sh` compares the disk it builds with this
image and stops at the first byte that differs. Under any other toolchain it prints the sum of
the disk it built and says it was not compared. A change of the program's bytes is a new image
under a new name and a new row in the list. The ranked games and their results are published on
the project's challenge site.

## CalcSim Chess X68000

`x68000/` builds **CalcSim Chess X68000, engine Willi II.4 light**: `CHESS.X`, a program for Human68k on a
Sharp X68000 with 2 MB of memory, and a 1232 KB floppy that holds it. The floppy does not start by itself: it goes
into the second drive beside a Human68k disk, and `B:CHESS` starts the game. The engine is that of the Amiga 500's
2026.7 and 2026.9, with the same options, the same routines for the 68000 and the same table of 256 KB, and it searches the same nodes.

**The game** (`board68k/`) draws a board of 640 x 480 with fourteen colours and pieces of 48 x 48 drawn for it, in
the middle of the X68000's 768 x 512 graphics screen at 31 kHz. It is played with the mouse or by typing moves; a
button steps through 5, 15, 30, 60 and 180 seconds a move. `x68000/README.TXT`, on the floppy, lists the commands.
`B:CHESS PLAY` keeps to text.

**How it is made.** GCC and GNU binutils for the 68000 build it; no compiler, library or header of Sharp's is used.
The system's calls are written from Sharp's printed programming manuals. These give no layout of an .X file: the
layout was read off the programs of the Human68k 3.02 disk that Sharp released in 2000, and `tools/elf2x.py`
describes it. The letters on the screen come from the machine's own character ROM while the game runs; none are
in the program or on the floppy.

    python3 x68000/build.py        # build-x68000/CHESS.X and calcsim-chess-x68000.xdf

`x68000/images/calcsim-chess-x68000-2026.1.xdf` is the released floppy, CalcSim Chess X68000 2026.1. **Its tag,
`x68000-calcsim-chess-2026.1`, builds it byte for byte** with the compiler of the release. This tree holds work towards the next
version and builds other bytes: still Willi II.4 light and the same search, on an engine source that has moved on. A click that chooses nothing
leaves a typed line alone. `build.sh` checks the search and the game, and the released floppy against `x68000/images/SHA256SUMS`.

## CalcSim Chess Falcon

`falcon/` builds **CalcSim Chess Falcon, engine Willi II.4 light**: `CHESS.PRG`, a program for TOS 4 and EmuTOS on an
Atari Falcon030 with 4 MB of memory, and a 720 KB floppy that holds it. It is opened from the desktop. The engine has
the options of the Amiga 500's 2026.7 and 2026.9 and their table of 256 KB and searches the same nodes, with the routines for the 68030.
It uses neither the DSP56001 nor a coprocessor.

**The game** (`board68k/`) draws a board of 640 x 480 with fourteen colours and pieces of 48 x 48 drawn for it. It is
played with the mouse or by typing moves; a button steps through 5, 15, 30, 60 and 180 seconds a move. On a VGA
monitor it fills the screen; on a colour monitor or a television it stands in the middle of 768 x 480, with overscan
and interlace. The picture is memory of the program's own, so that leaving the game brings the desktop back with its
mode and colours. The pointer moves while the engine thinks. With a monochrome monitor, or too little memory for the
picture, the board is printed as text. `falcon/README.TXT`, on the floppy, lists the commands.

**How it is made.** GCC and GNU binutils for the 68000 family build it; no library or header of the Atari's is used.
The system's calls, the program file and the floppy's layout are written from The Atari Compendium (1994) and Atari's
Falcon030 Developer Documentation (1993); TOS and EmuTOS were only run, not read. `tools/elf2prg.py` writes the
program file and compares its relocations with a second link at another address. The letters on the screen are the
system's own font while the game runs; none are in the program or on the floppy.

    python3 falcon/build.py        # build-falcon/CHESS.PRG and calcsim-chess-falcon.st

`falcon/images/calcsim-chess-falcon-2026.1.st` is the released floppy, CalcSim Chess Falcon 2026.1. **Its tag,
`falcon030-calcsim-chess-2026.1`, builds it byte for byte** with the compiler of the release. This tree holds work towards the next
version and builds other bytes: still Willi II.4 light and the same search, on an engine source that has moved on. Keys and clicks are
taken in the order in which they were made, and a click that chooses nothing leaves a typed line alone. `build.sh` checks the search
and the game, and the released floppy against `falcon/images/SHA256SUMS`.

## Versions and signatures

A Willi version names a search. `tests/signatures.json` lists, for each version (Willi I, Willi II,
Willi II light, Willi III, Willi II.1 light, Willi II.2 light, Willi II.3 light, Willi II.4 light, Willi V (its predecessors with a network have their lines in their releases' tags), Willi III.1, Willi III.2, Willi III.3)
and table size,
the bench signatures (ten positions searched to a fixed depth: nodes, best moves and scores folded
into one number), the perft suite's sum, the tree self-test and the search's A/B test. A search
to a fixed depth never stops in an iteration, so what a version does with an unfinished iteration
shows only in `benchnodes`, the same positions each stopped after N nodes (seen where the clock
is read, every `WILLI_POLL` nodes: 1,024 in a default build, 32 on the 68000 and in the DS90's
configuration, which therefore have their own lines): Willi II.1 light and Willi II light, and
Willi III.1 and Willi III, differ there alone (Willi III.2 differs from Willi III.1 at every depth). Every build of every machine must reproduce them:

```
build/willi bench 6               bench total d6 nodes 73549 signature e9983e4d
build/willi bench 6 Hash=1        bench total d6 nodes 73571 signature bf718fa3
build/willi bench 6 Profile=light bench total d6 nodes 233594 signature 2e28cdbb
build/willi bench 6 Profile=willi-I  bench total d6 nodes 369953 signature d9cad803
build/willi benchnodes 5000 Profile=light                    bench total n5000 nodes 46110 signature bcf46fef
build/willi benchnodes 5000 Profile=light PartialRoot=false  bench total n5000 nodes 46110 signature b367ef3e
```

Willi I is not only a commit in the history: every tree since Willi II searches it node for node with
all of Willi II's options off (`Profile=willi-I`, or a build with `-DWILLI_PROFILE=0`), and
`build.sh` checks that build against Willi I's signatures.

A change of play makes a new version only after a self-play test against the version before
(`CHANGELOG.md` says how). Speed work, new routines and new machines search the same tree and
keep the version.

## Build it

On a host with Python 3, make and a C compiler:

```
sh willi/build.sh
```

It checks the public-text rules, generates the routines, the KPK bitbase and the reduction table
again and compares them with the committed files, builds the C as strict C89 five times (Willi III.3
and Willi II.1 light on the host, Willi III.1, Willi III and Willi II from the first and Willi II light from the
second by their options, the DS90's configuration, Willi I in both configurations) and runs each
against its version in `tests/signatures.json` (about a minute). With
GNU as for m68k installed (`binutils-m68k-linux-gnu`) it also assembles both routine sets.

With the m68k cross compiler (`gcc-m68k-linux-gnu`) and Rust's cargo as well, it runs the engine on
the 68000, 68010, 68020, 68030 and 68040 models of [`tools/m68k-run`](../tools/m68k-run/README.md), the
project's own processor models (about three minutes more): each processor runs a build in C, a
build with every assembly routine checked against its C on every call, and a build with the
routines alone, and every one must search the host's tree node for node (`tests/m68k/run.py`).
The 68000 and 68010 run the DIAB DS90's configuration and the 68000 routines (the light profile),
the 68020 and 68030 the default configuration and the 68020-030 routines, the 68040 the default
configuration and the 68020-040 routines (the full profile). Two more runs: the light profile on
the 68000 with 512 KB of RAM in all and a 64 KB table, and Willi I with every routine beside its C
on the 68000, 68030 and 68040 (with Willi II's terms off, the evaluation and the quiescence stay in
their routines, so this is where those two are compared with their C). CI runs all of it.

The program alone: `make -C willi` builds `willi/build/willi`; `make -C willi B=build-dnix
CFLAGS="-O2 -DDNIX"` the DS90's configuration. On a NeXT, inside OPENSTEP 4.2 with its Developer
tools: `make CC=cc CFLAGS="-O3 -fomit-frame-pointer -m68040" CODEMODEL=-static ASM68K=-DASM68K`
(GNU make; the Makefile's head explains each setting).

```
willi                     the UCI engine
willi bench D [OPT=VAL]   the bench positions to depth D, with UCI options
willi benchnodes N [OPT=VAL]  the same, each position stopped after N nodes
willi perft D [FEN]       leaf count;  willi verify D [FEN]: the tree self-test
willi suite FILE D        every position of a perft suite to depth D
```

## Licence

MIT (`LICENSE`); what the engine owes to others is in `NOTICE`, where it came from in `PROVENANCE`.
