# CalcSim Chess CPC

A chess program for the Amstrad and Schneider CPC 6128. Its engine is **Xaver V NN32**, the engine of CalcSim Chess MSX and ZX Spectrum, assembled from the same source
(`../../xaver/engine`); the program around it was written for this machine.

**2026.1 alpha 3** (30 Dec 2026) is a test version: its levels are averages now, as on the ZX Spectrum. **It has not run on a real CPC yet:** every check so far ran on the project's emulated 6128. Reports from real
machines are what it is for.

![The machine plays against itself](docs/shots/calcsim-chess-cpc-2026.1-alpha.3-game.png)

More pictures: [German](docs/shots/calcsim-chess-cpc-2026.1-alpha.3-de.png), [a mate](docs/shots/calcsim-chess-cpc-2026.1-alpha.3-mate.png), [loading](docs/shots/calcsim-chess-cpc-2026.1-alpha.3-loading.png).

## Run it

It needs 128 KB, so a CPC 6128. It does not run on a 464 or 664 with 64 KB. Put the disk image `../images/calcsim-chess-cpc-2026.1-alpha.3.dsk` (data format) in drive A and type

    RUN"CHESS"

`RUN"README"` shows a short text in English, `RUN"LIES"` one in German; both are in `texts/` too.

**From expansion ROMs.** The same program as four plain images of 16 KB, `../images/calcsim-chess-cpc-2026.1-alpha.3-1.rom` to `-4.rom`, for boards that hold upper ROMs. They
start with

    |CHESS

- Number 1 brings the command, so it needs a number that the firmware looks at when it starts: 1 to 15 on a 6128, except 7, which the disk system has.
- Numbers 2 to 4 may have any free number from 1 to 251, in any order: the program finds them by a mark. If one is missing or of another version, it says which.
- The ROMs take no memory until `|CHESS` comes and leave the disk system alone. Like `RUN"`, `|CHESS` clears the program in memory. The 128 KB are needed too.

| Key | What it does |
|---|---|
| arrows or joystick 1, then ENTER, COPY, space or fire | find a square, take it; a second square ends the move |
| `E2E4` | a move can also be typed |
| ESC or DEL | let go of the man taken |
| N | new game |
| T | take back |
| S | the player's side: White, Black, both (two players), none (the program plays against itself) |
| L | the level: AVG5S, AVG10, AVG30 or AVG60, an average of 5, 10, 30 or 60 seconds a move; AVG10 at the start |
| O | German or English |
| Q, then Q | leave: the machine starts anew |

Keys typed while it thinks are not obeyed: nothing on the screen would show them. (With S on "none" one key is kept until the move is made: N, T, S, L, O and
Q work there between two moves.)

**A pawn on the last rank** asks for its new piece: Q, R, B or N. ENTER, COPY, space or fire give the queen, ESC or DEL give the move up. An illegal move is refused
without the question.

The program knows mate, stalemate, the threefold repetition, the 50-move rule and too little
material. A game has at most 400 half-moves.

## What would help

1. Which computer, and is the monitor colour or green?
2. Does it start? If not, what is on the screen?
3. Are colours and pieces clear?
4. Does the clock on the screen agree with a watch after ten minutes?
5. One whole game: did anything go wrong? If so, the moves, please.

Answers are welcome in this repository's [issues](https://github.com/Markus-Apfelbeck/retro-software/issues), where there is a form for reports from real machines.

## Not there yet

- No saving and loading of games, no set-up of positions, no hints, no opening book.
- Nothing is known about its strength: it has played no match.
- Not run with other disk systems, or on any board with ROMs or memory; the ROMs too were tried in emulation only.

## The engine and its network

The engine is that of CalcSim Chess ZX Spectrum 128K 2026.6: its addresses lie 8000h lower and its banks are 4 to 7. `tests/searches` runs both builds on a bare Z80; the same
searches give the same moves, values, counts of positions and lines. Two cures lie outside the search: a new game clears the engine's history and table (`FNGC`; the values kept by position are cleared by the program), and
bishops all on squares of one
colour are a draw (`FBCO`).

The network is the same file as in ZX Spectrum 128K 2026.6 and MSX 2026.9 and 2026.10, `../../xaver/engine/data/zx128-net32.zn`. It was trained on positions labelled by **Stockfish 19** and **Rebel 17**, both run as separate programs. The network learned from
7,360,645 positions; 184,472 more only checked the training. They come from games of the project's engines against themselves and
each other and from games in which another program played, most of them of the project's ranking. At least 473,361 of the
positions it learned from (6.4 per cent) were taken from games in which another program played: at least 315,627 of these from
games of Quirkafleeg, and at least 112,174 from games between two other programs, some of them with Quirkafleeg. A further 593,653
(8.1 per cent) lie one or two random moves beside a game position; from which game was not recorded. No code and no network of another
program was used.

## Memory

The map is at the head of `src/main.asm`. The engine's code and RAM lie in the first 32 KB, so the second 64 KB can be shown at 4000h-7FFFh, one bank at a time: two for the
network, one for the table of positions, one for values kept by position. Program, firmware and screen lie above 8000h.

## Time

**The levels are averages,** by the rule of CalcSim Chess ZX Spectrum: a move that ends early saves its time for later ones, and a single move can take a little more than twice the average. A clearly won or
lost game gets a quarter of the time while a pawn is on the board. In eight games of the program against itself at AVG10, 833 searched
moves on the emulated machine's clock, a move took 9.3 seconds on average; no side of a game stood above 10.4, and the longest move took 19.8.

The gate array interrupts 300 times a second (300.48: 4,000,000 / 79,872 pictures a second with six interrupts each); one in six is a tick of the engine's clock, and all are
counted by the clock on the screen. In ten minutes, most of them spent thinking, that clock was about 0.1 seconds off the emulated machine's time. While the engine works, the
interrupt does no more than count and look at the keyboard (5 to 7 % of the time; the firmware's whole interrupt took 12 %). The firmware's clock is put right afterwards.

## Build it

`sh build.sh` builds the engine, the program, the disk and the ROMs and compares them with `../images/SHA256SUMS` (sjasmplus 1.21.0, Python 3). `sh ../build.sh` runs the tests too.

## Licence

The program is MIT, with the MicroChess notice (`LICENSE`); `NOTICE` names its parts. The texts are CC BY 4.0. No ROM is here or on the disk; the program uses the firmware in the machine
through its published entries.
