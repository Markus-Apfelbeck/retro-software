# CalcSim Chess C128: the checks

## 2026.3

| Check | Result |
|---|---|
| power-on with the disk in drive 8, PAL and NTSC; a disk without the boot sector: `LOAD"CHESS128",8`, `RUN` (PAL) | the board |
| level 7 after 1.e4, PAL and NTSC | 5,472 nodes, as the engine alone; 678 ticks of 1/60 s = 11.30 s against 11.251 s |
| SPACE while the program thinks, then a move typed | the move is taken; 2026.2 refuses it (the test's control) |
| the program against itself, four games to the mate | 569 plies, all legal |
| the board after each of 167 positions, all take-backs, PAL and NTSC | no square wrong |
| other contents of the RAM at power-on, PAL and NTSC | the runs are equal, and every read of a byte that nothing has written is explained |
| 302 screens against 2026.2's, outside the version line and the clocks | 301 equal; one was caught in the middle of drawing, the next picture is equal |

The match against 2026.2 stands in `../CHANGELOG.md`. The figures below are those of 2026.2 and 2026.1.

The checks ran in the project's test harness and in the museum's C128 (calcsim-native's c128 machine, driven
headless); this folder keeps what a build can check without either: `expected/builds.sha256`, the products of
`build.sh` besides the disk, and `builds-2026.2.sha256`, `builds-2026.1.sha256` for the earlier releases (the disks `../../images/SHA256SUMS` pins).

## The engine

2026.2's `chess128-co.prg` is LEO's C128 core at LEO VII.2, `../../../leo/engine/cores/c128.a`, the same bytes as
`core-c128-vii2.prg` in `../../../leo/engine/SIGNATURES`, where its node counts on the gate sets stand (36 positions and
1,000 game positions at depth 4: 90,872 and 2,573,857 nodes; 2026.1's `core-c128.prg`: 90,843 and 2,576,135).
On the 36 positions at depth 5 it searches 239,486 nodes in 483.3 machine seconds. 2026.1's engine searched 239,489
nodes in 500.8 machine seconds at 2 MHz (`--machine c128` in the harness, which models the MMU's banks), the C64's
table 245,148 nodes in 510.6 s; at 1 MHz on a C64 the same 245,148 nodes take 980.7 s (2 MHz runs 1.9206 times as
many cycles a second: 121 in each 63-cycle line of the 1 MHz clock).

Built at LEO VII (`-DLV=70`), the engine file is `dd61b1b8`, the core of the self-play test c128-tt8 (18 Dec 2026:
+35.5 Elo [+20.8, +50.4], 1,168 games, against the C64 core `cd31ee3f`), and it searches the 36 positions at depth 5
in 239,922 nodes, fingerprint `7f4013ae6f151c4a`, the figure that test recorded in the harness and in the museum's
C128.

## The program, in the museum's C128

| Check | Result |
|---|---|
| power-on with the disk in drive 8, PAL and NTSC | the board, "WHITE TO MOVE", after 72.1 machine seconds (2026.1: 69.5; the engine file is 905 bytes longer) |
| a disk without the boot sector: `LOAD"CHESS128",8`, `RUN` | the board |
| two players (O): E2E5 refused, the Opera game typed to 17.Rd8 | "NOT A LEGAL MOVE"; "CHECKMATE: WHITE WINS"; a move back and the mate again; the mating move stands in the move list |
| level 7 after 1.e4 | depth 5, 8,459 nodes, evaluation +0.03; the engine alone, given the same calls (INITT, NEWPOS, GENLEG and GAMEMV, GENLEG and INSUF, THINK): 8,459 nodes, score +3 |
| the program's cost per node | PAL: 1,025 ticks against the engine's 17.021 s, +0.37 %; NTSC: 988 ticks |
| level 1, the program against itself | a game to its end: a draw by repetition |
| power-on RAM, the clock running: the same machine state at the boot sector's first instruction, then every cell nothing has written gets the fill (`$FF`, two patterns, three random ones), PAL and NTSC | 11 checkpoints at the same cycle as with zeroed RAM, with the same record, search results and picture; the build without the settings at the start fails: 2,041 instead of 2,078 nodes in the first timed search (PAL) |
| the book's choice, the engine's counter modulo the number of candidates | the same counter, the same move; from power-on the counter differs (43, 40 and 46 under three fills) and with it the move |
| the screen (looked at) | `../docs/images/start-pal.png`, `game-pal.png` |
