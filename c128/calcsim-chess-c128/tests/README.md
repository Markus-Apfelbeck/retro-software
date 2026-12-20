# CalcSim Chess C128: the checks

The checks ran in the project's test harness and in the museum's C128 (calcsim-native's c128 machine, driven
headless); this folder keeps what a build can check without either: `expected/builds.sha256`, the products of
`build.sh` besides the disk (which `../../images/SHA256SUMS` pins).

## The engine

`chess128-co.prg` is LEO's C128 core at LEO VII.2, `../../../leo/engine/cores/c128.a`, the same bytes as
`core-c128-vii2.prg` in `../../../leo/engine/SIGNATURES`, where its node counts on the gate sets stand (36 positions and
1,000 game positions at depth 4: 90,872 and 2,573,857 nodes; 2026.1's `core-c128.prg`: 90,843 and 2,576,135).
On the 36 positions at depth 5 it searches @D5N@ nodes in @D5S@ machine seconds. 2026.1's engine searched 239,489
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
| power-on with the disk in drive 8, PAL and NTSC | the board, "WHITE TO MOVE", after 69.5 machine seconds |
| a disk without the boot sector: `LOAD"CHESS128",8`, `RUN` | the board |
| two players (O): E2E5 refused, the Opera game typed to 17.Rd8 | "NOT A LEGAL MOVE"; "CHECKMATE: WHITE WINS"; a move back and the mate again |
| level 7 after 1.e4 | depth 5, 8,459 nodes, evaluation +0.03; the engine alone, given the same calls (INITT, NEWPOS, GENLEG and GAMEMV, GENLEG and INSUF, THINK): 8,459 nodes, score +3 |
| the program's cost per node | PAL: 1,058 ticks against the engine's 17.558 s, +0.43 %; NTSC: 1,019 ticks |
| level 1, the program against itself | a game to its end: a draw by repetition |
| the screen (looked at) | `../docs/images/start-pal.png`, `game-pal.png` |
