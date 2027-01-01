# Karl, the chess engine for Windows NT 4.0

Karl is the CalcSim project's chess engine for 32-bit x86: a console program that speaks UCI, meant for a Pentium Pro
under Windows NT 4.0. It is native x86 code, compiled from C for that processor. It contains no 68000 code and emulates
no 68000.

Karl started as Willi III.3's C engine, compiled for the Pentium Pro, and is developed on its own from there. It has its
own sources since the first assembly routine: the switches between C and assembly are in the C files, and the data will
be laid out for this processor. Its evaluation is now a small network of its own (`net/`, below). With the evaluation it
had before (`make NET=`), it searches Willi III.3's tree, node for node.

| Folder | What |
|---|---|
| `c/`, `uci/` | the engine and its UCI program, strict C89, for 32 and 64 bits |
| `p6/` | the hot paths in assembly for the Pentium Pro (below) |
| `net/` | the network that evaluates a position: its C, its assembly and its weights |
| `win32/` | what the Windows program asks of its system |
| `window/` | CalcSim Chess, the window for Windows NT 4.0 in which Karl is the opponent |
| `bare/` | the few functions the engine needs in place of a C library and a system, for the clock model and a bare PC |
| `tests/` | the signatures, the comparison of assembly and C, and the planted faults |
| `tools/` | the clock model of the Pentium Pro (`p6sim.c`), its test and the tables made from its counts; the network's data (`netdata.c`) and training (`nettrain.c`); `tests/netdata_check.py` repeats the rules that keep training, validation, test and match lines apart (needs python-chess, not part of `build.sh`) |

**The newest version is CalcSim Chess Windows NT 27.1 of 2 January 2027, with the engine Karl I NN32**: a floppy with both programs. The first was 2026.1 of 25 December 2026. The versions are in
`CHANGELOG.md`. Its playing strength on a Pentium Pro or under Windows NT has not been measured; "Test matches" below has two matches of the
engine on a modern computer. Under Windows NT it has run on an emulated PC only.

| Target | Status |
|---|---|
| Linux, 32 bits: `karl` | builds and is tested by `build.sh`, also in CI |
| Windows NT 4.0, console: `karl.exe` | builds. On Windows NT 4.0 (Service Pack 6) on the project's emulated Pentium Pro PC it gives `bench 5`, `6` and `8` with the expected nodes and signatures. Before the network, on Windows 11, the C and the assembly program give the signatures of `bench 8`, `11` and `12` and Linux's answers in a dialogue |
| Windows NT 4.0, window: `cschess.exe` | plays under Windows NT 4.0 (Service Pack 6) on the same emulated PC; English texts only ("The window", below) |

## Build it

```
sh karl/build.sh        builds karl/build/karl, karl/build-win/karl.exe and karl/build-window/cschess.exe and checks them
```

It needs Python 3, make, binutils and a C compiler with its 32-bit C library (`gcc-multilib` on Debian and Ubuntu, a
package that cannot be installed beside the m68k cross compiler, so Willi and Karl have a CI job each). `CC32` names the
compiler for the 32-bit build if it is not `CC`. The Windows program needs `gcc-mingw-w64-i686` and is left out without
it.

## What is checked

- **Processor.** The program is compiled for the Pentium Pro (`-march=pentiumpro`), which has neither MMX nor SSE. The
  build disassembles its objects and fails if one of those instructions is in them.
- **Search.** Every line of `tests/signatures.json`: 24 benches with different options, the perft suite, the tree
  self-test and the search's A/B test, in four builds: the C alone in 64 and in 32 bits, the program with its assembly,
  and the check build below. A node that differs is a failure.
- **The evaluation before the network.** The same four builds with `NET=`, against 33 benches and the rest. These lines
  are Willi III.3's (`../willi/tests/signatures.json`), and the build compares the two files.
- **Assembly.** A check build runs every assembly routine beside its C on each call and stops at the first difference.
  `tests/twins.c` gives both all their arguments on the positions of random games. `tests/faults.py` plants 126 faults in
  the assembly and `tests/netfaults.py` 13 in the network's, one at a time, and each must be found.
- **Endings.** `tests/endings.py` plays won positions against a bare king to the mate, before the fifty-move rule makes them draws.
- **The last moment.** `tests/lastmoment.py` gives Karl 66 won positions with 1, 600 and 650 ms left for the game, on a clock that counts
  nodes: it may not stalemate where another move does not. With the fault of 2026.1 planted it does.
- **Dialogue.** `test_uci.py` gives Karl and a second program the same UCI lines: Karl's C built for the host, and Willi for
  the build with the evaluation before the network. The answers must be the same except for the name: castling, en passant, promotion, mate, stalemate, a game of 240 half-moves, options, both kinds
  of line end, a time limit, orders that come while it thinks (`stop`, `isready`, `quit`), the signal to move now, and the
  end of the input.
- **Windows NT 4.0.** `karl.exe` uses the C library that comes with NT, and `win32/system.c` supplies the clocks. It may
  import only the functions in `win32/imports.txt`, each of which was found in the DLLs of NT 4.0 with Service Pack 1.
  The build checks the names; the behaviour was seen on NT 4.0 with Service Pack 6, on an emulated PC.

- **The window.** `window/test_game.c` checks on any host its rules, the short notation, the ends of a game, and reading and
  writing games. The build compares its imports with `win32/imports-window.txt`, names found in NT 4.0's own DLLs with Service Pack
  6a. How the window looks and answers was seen by hand and by script on the
  emulated PC; the self-test (below) covers only that it opens, plays and keeps a game.

## On which Windows does it run?

`cschess.exe /selftest` opens the real window, plays three moves, writes and reads a game, and ends by itself. It writes `SELFTEST.TXT` and, for the engine, `KARLTEST.TXT` beside
the program; `karl.exe selftest` does the engine's part alone. Each step is on the disk before it is taken, so the last line of a broken-off report shows where the program stopped. The reports hold no
names and no folders. A report from a Windows that is missing here is welcome as an issue.

| Windows | Window | Engine |
|---|---|---|
| NT 4.0, Service Pack 6, emulated PC | runs, self-test | runs, expected search |
| ReactOS 0.4.16, emulated PC | runs, self-test | runs, expected search |
| Server 2022 (build 20348) | runs, self-test | runs, expected search |
| Server 2025 (build 26100) | runs, self-test | runs, expected search |
| 11 on an ARM processor (build 26200) | runs, self-test | runs, expected search |
| 11 on an x86 processor (build 26300) | runs, self-test | runs, expected search |
| 95, 98, Me | not tried | not tried |
| 2000, XP, Vista, 7, 8, 10 | not tried | not tried |

The table holds for 2026.1's programs with the self-test built in and for 27.1; the latter was run with the wide and with the narrow text functions, on Windows 11 with an x86 processor with 27.1 and the wide ones alone. "Self-test" means: the window opened, three moves were played and answered, a game was written and read again (29 to 31 December 2026). NT 4.0 and ReactOS ran on an emulated
Pentium Pro PC, Server 2022, Server 2025 and 11 on ARM on hosted machines, 11 on x86 on a PC of the project; on the last four nobody looked at the window. The self-tests on Server 2022, Server 2025 and 11 on ARM ran with files
built from the same source by another version of the compiler, not with the release's files. ReactOS and 11 on x86 found a sound output, but nobody listened there, so the sound is not tested. On NT 4.0 the released
`KARL.EXE` of 2026.1 also gave the expected search to depth 8.

Both programs need the CMOV instructions of the Pentium Pro and say so on an older processor; that message has not been seen on such a processor yet. Windows 95 and 98 have most of the wide text functions only as
empty shells, so the window has a second way with the narrow ones (`window/wide.c`). `/narrow` takes it on any Windows. Whether that is enough for the two is not known. NT 3.51 does not start programs made for 4.0.

## The window

`cschess.exe` and `karl.exe` belong into the same folder. The window starts Karl as a process of its own and talks to it by UCI
over two pipes; Karl thinks just below the window's priority, so the window answers while it does.

- **Moves:** draw a piece to its square, click both squares, or use the arrow keys and Enter. Dots show where a piece can go.
- **Levels:** 2, 5 or 15 seconds, 1 or 3 minutes a move; 5 minutes, 30 minutes or 2 hours a game, where the clocks run down and time
  decides. At the levels by the move the clocks count the time used.
- **Move:** take back, move now, play White, Black, or two players.
- **Karl's line:** the depth, the score as White sees it, and the moves Karl expects. View turns it off.
- **Games:** Open and Save As read and write PGN; a file with several games gives its first. Copy Game, Copy Position (FEN) and Paste
  use the clipboard. After a game is opened or pasted two players are set; choose a side and Karl plays the other.
- **The release** is a 1.44 MB floppy, `karl/build-window/calcsim-chess-nt.img` (`window/floppy.py`): the two programs, `README.TXT`, the licence and the terms of the parts that come from the compiler (`NOTICE.TXT`).
  The same sources and compiler give the same bytes. Each version's floppy has a serial number made from the version number, 2027-1001 for 27.1,
  and the build fails if a released version already has it (`tests/serials.py`).
- **Ends:** mate, stalemate, the third repetition, fifty moves, too little material and time are recognised and named. The two kinds of draw
  that a player would have to claim are given at once.
- **Weaker play, the opening book** (Level) and **the language** (View): eight weaker opponents (`uci/skill.c`); a book from Karl's own searches
  (`uci/book.c`), off at full strength and on for a weaker Karl unless told otherwise; English, German, French and Japanese (`window/texts.def`).
- **Kept:** the window's place, the side, the level, the language and Karl's line, in one registry key (`HKEY_CURRENT_USER\Software\CalcSim\CalcSim
  Chess`). Nothing else is written there.

## C and assembly

The C is the specification. The parts that take most of the time have twins in assembly, written for the Pentium Pro,
one switch per routine (`c/asm.h`). Each twin gives the C's result on every call, so the nodes stay the same.
The quiescence search calls itself and changes the hash table, so it cannot run beside its C; two programs write down every node
of it instead, with the arguments, the value and the table's entries, and the two lists must agree (`tests/qtrace.py`).

| Part | Runs as |
|---|---|
| exchange evaluation, attacked pieces, attack test | assembly (`p6/exchange.S`) |
| captures and move generation | assembly (`p6/moves.S`); castling in C |
| make and unmake a move | assembly (`p6/make.S`); castling, en passant, promotions and double steps in C |
| checks, pins, the legal moves out of check | assembly (`p6/checks.S`); evasions and more than one pin in C |
| the network: its sums after a move, its output | assembly (`net/net_p6.S`); castling, en passant and promotion in C |
| the evaluation before the network, for pawns and kings that the pawn table knows | assembly (`p6/evaluate.S`); otherwise C |
| the quiescence search with its use of the hash table, the legality of a move out of check | assembly (`p6/qsearch.S`); a node in check in C |
| the order of a node's quiet moves | assembly (`p6/picker.S`); with the options of earlier versions in C |
| search, the other moves' order, the hash table for the search | C |

Counted and calculated on 23 Dec 2026 with `tools/p6sim.c` for the 41,341 nodes of `bench 5`, with the evaluation before the
network. The instructions are
exact. The clocks and wrong guesses are the model's: they follow Intel's optimisation manual (242816-003, 1997) and
published measurements, and no real Pentium Pro has confirmed them. The clocks are the mean of four orders of linking,
because the place of the code alone moves them by up to 2 %.

| Step | Instructions a node | Wrong guesses a node | Clocks a node on the model `p6sim` | Clocks a node on the second model |
|---|---|---|---|---|
| the C it started from | 3,038 | 64 | 2,820 | 3,080 |
| + exchanges in assembly | 2,527 | 50 | 2,370 | 2,580 |
| + move generation, attack test, make and unmake; king terms kept with the pawns | 2,100 | 40 | 2,010 | 2,150 |
| + checks and legality; evaluation without branches | 1,956 | 38 | 1,850 | 1,980 |
| + the evaluation's common way | 1,908 | 38 | 1,810 | 1,910 |
| + captures kind by kind | 1,902 | 33 | 1,740 | 1,830 |
| + the quiescence search's next capture without jumps | 1,892 | 32 | 1,720 | 1,790 |

The second model is the clock of the project's own emulated Pentium Pro, written from the same manual by someone else.
Both columns are means of four orders of linking. The two were compared on small loops, which corrected two rules of
`p6sim`. Both are calculations. Neither column has paging: with pages of 4 KB, as a program under Windows NT has them,
the last line's program takes about 13 clocks a node more on the second model with the 8 MB hash table.

The quiescence search came after the network, so it is counted with it, here and in the next section the first one with 16 sums ("The network" has the clocks with 32), over the 38,990 nodes of today's `bench 5` and
again as the mean of four orders of linking:

| Step | Clocks a node on the model `p6sim` | Clocks a node on the second model |
|---|---|---|
| the network, the quiescence search in C | 1,654 | 1,745 |
| + the hash table's entry fetched before the network's step | 1,636 | 1,734 |
| + the quiescence search and the legality test in assembly | 1,564 | 1,666 |
| + the order of the quiet moves in assembly | 1,474 | 1,566 |
| + the search compiled with its options as constants | 1,445 | 1,541 |
| + a capture's exchange calculated only when its turn comes | 1,387 | 1,480 |

The main search is compiled twice from one source: once with the build's own options as constants, for games, and once for
any other setting. A capture that would lose material is now found when its turn comes instead of before the first is
tried, so a cut-off saves the exchanges of the rest; the order of the moves is the same.
`tests/picks.c` compares whole lists with the order that the C specifies, and `tests/options.py` turns every option over
in the C and in the program with the assembly.

The table's entry is fetched by a store of the 0 that is already there (`tt_touch()`, `c/tt.h`): a Pentium Pro has no
instruction to fetch a line in advance. A load in its place holds up what follows and costs 26 and 11 clocks a node more on
the two models. `p6sim` does not count that such a line is later written back to memory.

On a processor of today (Core i9-13900T, shared with other work) ten runs of `bench 12` took 3.5 s in the middle at the
start and 2.6 s after the fourth line of the table. The single runs of one program differed by almost a factor of two,
so this shows the direction and no more.

### Where a node's time goes, and what was tried last

Counted on 25 Dec 2026 on `p6sim` for `bench 5` (38,990 nodes, one order of linking): 1,596 instructions and 1,398 clocks a node.

| Part | Share of the clocks |
|---|---|
| move generation | 21.5 % |
| search and quiescence | 21.3 % |
| exchanges | 14.6 % |
| network | 13.7 % |
| make and unmake | 11.9 % |
| checks and legality | 9.3 % |
| move choice | 4.3 % |
| hash table | 1.0 % |
| evaluation by hand | 0.1 % |
| other | 2.3 % |

`bench 7`, with four times the nodes, moves no share by more than 1.2 points. The second model counts whole runs only: 1,490
clocks a node with pages of 4 KB, the mean of four orders of linking.

Three changes were looked at. None is in the program:

| Change | `p6sim` | Second model |
|---|---|---|
| exchanges: all attackers found in one pass over the pieces | -2.3 % | -0.2 % |
| the functions placed in an order found by trial | -1.7 % | -1.4 %, less than orders of linking differ by themselves (2.6 %) |
| the network's step only when a value is asked for, and a memory of values | about -1 %, an estimate | not measured |

**Open:** the two models disagree on the first change, and the reason is not known. A step is taken only if both models show it
beyond the differences between orders of linking.

Judging a position before its move is made was tried as well. Four nodes in ten end at once, so their boards need not be
made. The tree stayed the same and a node took 40 instructions less, but slightly more clocks: 1,367 against 1,356 on `p6sim`.

## The network

The network has 768 inputs, one for each kind of piece on each square, seen from both sides, one layer of 32 sums a side and
64 output weights, all whole numbers (`net/net.c`). A move changes the sums by the rows of the pieces it moves or takes. On the
Pentium Pro two sums share a 32-bit word and one addition adds both. Positions with kings and pawns only, or with one
side's king alone, keep the evaluation of `c/eval.c`; against a bare king it is also told which way the mate lies.

It is the second network. The first, with 16 sums a side, is in CalcSim Chess Windows NT 2026.1, the one described here in 27.1.

**Trained on the games of Karl and its own earlier programs only.** 600,000 games: 400,000 of Karl against itself and 200,000 against three
earlier programs built from Karl's own sources. Eight tenths of the games gave the 40.2 million training positions, with the search
scores, all of them Karl's, and the games' results. No score, weight or game of a program that is not the project's own was used. One older link exists: the evaluation that scored
the first 200,000 games had been fitted to the results of Willi's games against itself, and their first 8 plies had been chosen with
Stockfish 19 as the judge. No score of that program entered the fit.

**Chosen by games, not by its error.** Networks with 16, 24 and 32 sums were trained; 32 were the best at equal reckoned time. Twelve networks of 32 sums, two ways of training
with six starts each, then played 2,000 games each against the first network, and the best went on. It had the highest error of the twelve on
positions held back from training. Its score in that choice is not quoted, because the best of twelve looks better than it is.

**What it costs.** 32 sums take more work a node: 1,574 and 1,688 clocks on the two models of the Pentium Pro against 1,458 and 1,565 for the first network
(32 positions of real games, four orders of linking). In every match below it therefore had 92,634 nodes for 100,000 of the version before.

**What it gains.** Each bar was written down before the first game. All matches ran on a modern computer with the C code, limited by nodes, on given
opening lines, each played with both colours. None of the figures is a rating, and none was measured on a Pentium Pro.

| Match | Nodes a move, new and old | Games | Score of the new one | 95 % interval |
|---|---|---|---|---|
| network alone, against the first network at its best output size | 92,634 and 100,000 | 10,000 | 65.1 % | 64.4 to 65.9 % |
| 27.1 against 2026.1 | 185,268 and 200,000 | 8,000 | 71.8 % | 71.0 to 72.5 % |
| the same | 463,170 and 500,000 | 8,000 | 71.0 % | 70.3 to 71.8 % |
| the same | 1,852,680 and 2,000,000 | 1,000 | 73.3 % | 71.3 to 75.2 % |

A match against its own earlier version overstates a gain. Against a program that is no relative the gain was much smaller: 6.4 points in a hundred ("Test matches", below).

The opening lines were random ones that Karl's own search had found nearly balanced. 17 of the 4,000 of the last three matches were found afterwards in games or lines that had taught or fitted one of the project's programs. Without them every score is
the same to within 0.1 points in a hundred. The three matches were played before the last change of the program, the bishop and knight ending; that change
left the search of 1,995 of 2,000 positions from the games as it was, and the other five had eight men or fewer.

### The first network

**Trained on Karl's own games only as well.** For the first network, with 16 sums a side, Karl played 200,000 games against itself at 8 plies a move, from random openings
that it had checked itself. The 13.8 million training positions carry Karl's own search scores and the games' results;
no game, score or weight of another program was used for it. One older link exists: the evaluation that gave those scores had
been fitted to the results of Willi's games against itself, and their first 8 plies had been chosen with Stockfish 19 as the judge.
No score of that program entered the fit. Another tenth of the games was held back: on its 1.7 million positions the
network's squared error is 0.0141, against 0.0154 for the evaluation before.

**One match decided.** The plan was written before the first game: the two versions at equal clocks on the project's own
models of the Pentium Pro, on openings that no test had played, at most 20,000 pairs. The clocks a node came from 32 positions of
real games, and the ratio less favourable to the network set the nodes a move.

| Phase | Before, clocks a node | Network, clocks a node | Nodes a move, before | Nodes a move, network |
|---|---|---|---|---|
| middle game | 2,037 | 1,983 | 100,000 | 102,682 |
| end game | 1,746 | 1,732 | 100,000 | 100,777 |

The network won 3,402 games, drew 1,052 and lost 746 of 5,200: a score of 0.755, or +196 Elo [+187, +205] against its own
previous version, at equal clocks on the project's own model of the Pentium Pro. That is not a rating. It says nothing about other
opponents or a real Pentium Pro.

A second check, not a verdict, used another opponent, though still a relative: Willi III.2 with 200,000 nodes a move, 1,000 openings
with both colours, the same for both versions of Karl. The network version, with the nodes of the table, scored 1,476 of 2,000 points
and the version before it 1,025. The network was to be adopted if it scored at least as many.

## The hash table's size

The UCI option `Hash` sets it, 1 to 256 MB, 8 MB unless told otherwise; `HashKB` does the same in kilobytes. A larger
table saves nodes only in long searches (measured with the evaluation before the network): `bench 13` takes 6.95 million nodes with 8 MB, 6.56 with 16, 6.44 with 32 and
6.65 with 64; `bench 11` saves 0.2 % with 32 MB. A larger table costs little time a node: on the second
model with pages of 4 KB, the search of `bench 9` takes 1,954 clocks a node with 8 MB, 1,955 with 16 and 1,959 with 32
(one order of linking; without pages 1,941 with each). Clearing it for a new game takes about 0.15 s with 8 MB and 0.54 s
with 32 on that model. The default stays 8 MB, because no match has shown a gain yet.

## Test matches

Its playing strength on a Pentium Pro or under Windows NT has not been measured. The engine's C code of 2026.1 played two test matches against Stockfish 19,
built and run on a modern computer; it was not the program under Windows. The second match was played again with that of 27.1.

| Karl's version | Stockfish 19 set to | Games | Won | Drawn | Lost | Karl's score | 95 % interval |
|---|---|---|---|---|---|---|---|
| 2026.1 | 2300 | 1,400 | 1,067 | 67 | 266 | 78.6 % | 76.5 to 80.7 % |
| 2026.1 | 2800 | 1,400 | 155 | 304 | 941 | 21.9 % | 20.1 to 23.7 % |
| 27.1 | 2800 | 1,400 | 229 | 335 | 836 | 28.3 % | 26.4 to 30.3 % |

Line by line 27.1 scored 6.4 points in a hundred more than 2026.1, 95 % interval 3.8 to 9.0. Stockfish had 100,000 nodes a move and so had 2026.1; 27.1
had 92,634, because its larger network costs more time a node. Karl played without an opening book. 700 given opening lines were played twice in each match, with colours
changed; the lines had been chosen as balanced with Stockfish 19 as the judge. Stockfish was limited by its own option UCI_Elo. Each score holds only
against that setting: it is no rating of Karl, and it is not comparable with the scores of the project's other programs against Stockfish, which had
other numbers of nodes. No game of these matches is used to train Karl.

The first match was interrupted after 238 games by the time limit of the run, and their score had been seen before it went on. The planned number of
games stayed. The match program then looked for input less often; before going on it gave every move of the 238 games again. The full record will
follow on the challenge site.

The match of 27.1 was started twice: in the first run a fault of the match program kept every game from beginning, so nothing had been seen before the second.

The two matches of 2026.1 were played with the sources of 24 December 2026, before the release. Every file of the evaluation, the network and the search is the same, byte for byte, in
the release; of the engine's C only a comment in `c/perft.c` differs. The match program was built without the assembly, stopped at exactly the number
of nodes asked for, and looked for input less often.

## What it does not do yet

Karl does not think on the opponent's time (`go ponder`). The window's Japanese texts have been seen
under an English Windows NT 4.0 in a trial with a Japanese font added, at the window's least size, but not on a Japanese Windows yet.

No speed on a real Pentium Pro is claimed here; it has not been measured.

## Licence

MIT, the project's own code (`LICENSE`, `NOTICE`, `PROVENANCE`).
