# CalcSim Chess Amiga UCI 27.1 alpha 1

The chess engine of CalcSim Chess Amiga 2027 RC1 as a program of its own, without a screen. It speaks UCI, the Universal Chess Interface, over its
standard input and output. So it can be used from a shell, or by any program for the Amiga that talks to its engines over these two.

It is one more front end on the one source tree of the engine Willi: the same search, the same network, the same moves as the disk with the board.
This is an **alpha**: it is tested in emulation only, and reports from real machines are very welcome (the issue form *Report from a real machine*).

## The files

| File | For | Free memory it needs | Hash table at the start |
|---|---|---|---|
| `Willi_000` | 68000 and later | about 800 KB, 192 KB of it in one piece | 192 KB |
| `Willi` | 68020 and 68030 | about 1.6 MB, 1 MB of it in one piece | 1 MB |
| `Willi_040` | 68040 and 68060 | the same | 1 MB |

`Willi` and `Willi_040` are the same file, byte for byte. Front ends that keep two files for an engine, one of them with the ending `_040`, find both names.
All three are written in the 68000's instructions: on the models of a 68020, 68030 and 68040 these routines are faster than the ones written for these
processors, which do not know a network of this size yet.

- **No FPU is needed.** The build looks through the program and refuses an instruction of one.
- **No library but dos.library** is opened, and no file.
- **The shell's stack does not matter:** the program takes 96 KB of its own.
- **Less memory than that:** the table is halved until it fits, down to 32 KB.

## What has been tested

All of it in emulation, on the CalcSim project's own emulated Amigas. No real machine has run it yet.

| Machine | System | File | From a shell | Through `PIPE:` |
|---|---|---|---|---|
| Amiga 500, 1 MB, 68000 | Kickstart 1.3 | `Willi_000` | a conversation, `stop`, CTRL-C | not tested |
| Amiga 4000, 68040, 18 MB | Kickstart 3.1 | `Willi_040` | a conversation, CTRL-C | a whole game against itself to mate (116 moves of both sides), 20 times `stop` in a search, each answered within 1/25 s, `ponderhit`, a hash table too large for the machine, `quit` and CTRL-C in a search |
| Amiga 4000, 68040, 34 MB | AROS of 31 December 2026 | `Willi_040` | not tested | four searches to depth 7 with the moves, values and nodes of the C, `quit` |

- **The same engine as on the disk:** 60 positions to depth 5 give the same moves, values and numbers of nodes as the program of CalcSim Chess Amiga 2027 RC1.
- **Nothing is left behind:** after CTRL-C in a search, and again after CTRL-C at rest, the machine had the same free memory (Kickstart 3.1). The very first use of
  `PIPE:` took 2.6 KB once, for its handler.
- **68020, 68030 and 68060:** no machine with one has run these files. On models of the 68000, 68020 and 68040 they give the same moves, values and nodes as the C.

## From a shell

```
1> Willi_040
uci
id name Willi V NNUE 96
id author the CalcSim project
option name Hash type spin default 1 min 1 max 256
option name Ponder type check default false
uciok
isready
readyok
go infinite
info depth 1 seldepth 1 score cp 24 nodes 23 time 20 nps 1150 hashfull 0 pv d2d4
info depth 2 seldepth 2 score cp 26 nodes 108 time 60 nps 1800 hashfull 0 pv d2d4 d7d5
info depth 3 seldepth 3 score cp 12 nodes 367 time 220 nps 1668 hashfull 1 pv d2d4 d7d5 g1f3
info depth 4 seldepth 4 score cp 28 nodes 654 time 340 nps 1923 hashfull 1 pv d2d4 d7d5 g1f3 g8f6
info depth 5 seldepth 5 score cp 24 nodes 1310 time 740 nps 1770 hashfull 6 pv e2e4 e7e5 g1f3 g8f6 f3e5
stop
bestmove e2e4 ponder e7e5
position startpos moves e2e4 e7e5
go movetime 5000
...
quit
```

The figures are those of an emulated Amiga 4000 with a 68040 at 25 MHz.

After `go infinite` the engine thinks until `stop` is typed. CTRL-C ends the program, in a search, too; on a console it then asks for Return, because
AmigaDOS cannot take back a question to the console that is under way.

Another program starts it with its standard input and output redirected, for instance to two pipes:

```
Run >NIL: Willi_040 <PIPE:to-engine >PIPE:from-engine
```

AROS opens a pipe for reading only when it has been opened for writing before: there the other program opens `PIPE:to-engine` first, then starts the
engine, then opens `PIPE:from-engine`.

It reads its input while it thinks, without a second task, by an open request to the handler of the file (`amiga.c` tells how). While it runs its priority is
one below that of the program that started it, so that a front end is never kept waiting.

**Another way of talking** can be put in its place: all input and output sit in one file, `amiga.c`, behind a few small functions (`uci.h` names those for
input), so that an Exec message port, for instance, needs changes there and nowhere else.

## What it understands

| Command | |
|---|---|
| `uci`, `isready`, `ucinewgame`, `quit` | `isready` is answered during a search, too |
| `position startpos` or `position fen ...`, each with `moves ...` | at an illegal move the list ends, and the position before it stands |
| `go` with `depth`, `movetime`, `nodes`, `wtime btime winc binc movestogo`, `infinite`, `ponder` | |
| `stop`, `ponderhit` | |
| `setoption name Hash value N` | megabytes, 1 to 256; with too little memory the largest table that fits, and an `info string` says so |

Everything else is passed over. `go infinite` and `go ponder` keep their answer until `stop` or `ponderhit`, even when a mate has been found.

## Known limits

- One line of play only: no MultiPV, no `searchmoves`, no `go mate`.
- No opening book and no endgame tables: that is left to the front end.
- No setting for a weaker game but a small `depth` or few `nodes`.
- The clock of AmigaDOS counts in 1/50 s, so times are exact to 20 ms at best.
- After 888 moves (of both sides) in one `position` line the repetitions before that point are forgotten.
- A table of many megabytes is cleared when it is made and at `ucinewgame`; on a 68040 with slow memory 64 MB take some ten seconds (reckoned).
- On rare positions with many queens one of the network's sums can leave its byte; the value of that one position is then wrong by about a pawn.
- The weaknesses of the engine itself are those of 2027 RC1 ([README of Willi](../README.md#calcsim-chess-amiga-500)).

## Build it

Needed: Python 3, and GCC and binutils for `m68k-linux-gnu` (on Debian and Ubuntu the packages `gcc-m68k-linux-gnu` and `binutils-m68k-linux-gnu`).

```
git clone https://github.com/Markus-Apfelbeck/retro-software.git
cd retro-software
python3 willi/headless/build.py --out out
cd out && sha256sum -c ../willi/headless/images/SHA256SUMS
```

The published files were built with **GCC 14.2.0 (Debian 14.2.0-19) and GNU binutils 2.44,** those of Debian 13. With these the result is the same byte for byte;
another GCC makes another file that plays the same moves.

The tests, for which a C compiler for the host and Rust (`cargo`) are needed as well:

```
cargo build --release --offline --manifest-path tools/m68k-run/Cargo.toml
python3 willi/headless/talk.py
python3 willi/headless/test.py --runner tools/m68k-run/target/release/m68k-run --dir out
```

The first of the two holds a front end's side of a conversation (`dialogue.txt`), the second compares moves, values and nodes with those of the C.
`sh willi/build.sh` runs them with everything else, and compares the program with that of the disk on 60 positions (`same.py`).

| File | What |
|---|---|
| `amiga.c` | the program for AmigaOS: input, output, memory, start and end |
| `model.c` | the same front end for the tests, on the host and on the processor's model |
| `../uci/uci.c` | the commands, shared with the engine's other builds |
| `build.py`, `pack.py` | the three programs; the archive of a release |
| `talk.py`, `dialogue.txt`, `test.py`, `same.py` | the tests |
| `images/` | the published programs and their sums |

## Licence

The program is the CalcSim project's own work under the **MIT licence** ([LICENSE](../LICENSE)). The weights of its network (`../c/net_weights.h`) may be used under
**CC BY 4.0** ([LICENSE](../../networks/LICENSE)) as well, for instance in another program; please name the CalcSim project then. How the network was
taught, and with what help, is told in [NOTICE](../NOTICE), section 6.
