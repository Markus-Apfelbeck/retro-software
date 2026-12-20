# CalcSim Chess IBM 5100 2026.1, BASIC edition

Chess for the IBM 5100 in IBM 5100 BASIC, written in December 2026. It plays legal chess (castling, en passant,
promotion to any piece), searches with alpha-beta at three levels, and runs on a stock 5100 with 32 KiB. No chess
program for the 5100 is known from its time (`../../docs/HISTORY.md`); this one is new.

![The 5100 after 1.e4 e5 2.d4 Bb4+](chess5100-game.png)

## Run it

**In the exhibit** (the IBM 5100 in the project's museum): open the Library entry *CalcSim Chess IBM 5100* and press
Run, or choose its ready-to-run start *CalcSim Chess IBM 5100 BASIC* (`ibm5100.bundle.chess5100-chess`; the test
build: *CalcSim Chess IBM 5100 BASIC, test build*, `ibm5100.bundle.chess5100-test`, on a 64 KiB 5100). The start
puts the cartridge in the tape unit, sets the switch to BASIC, restarts the 5100, types `LOAD 1` (or `LOAD 2`) and
`RUN`, and is ready when the board shows with the move prompt. To do it by hand in the exhibit, insert
`../../images/CHESS5100.tape` into the built-in tape unit and follow the steps for a real 5100 (on a PC keyboard
Enter is EXECUTE).

**On the IBM 5110** (in the exhibit: the ready-to-run starts `ibm5100.bundle.chess5110-chess` and
`ibm5100.bundle.chess5110-test`): insert `../../images/CHESS5110.imd` into drive 1 of the 5114, set the switch to
BASIC, and type `LOAD 'CHESS',D80` (the test build: `LOAD 'CHESST',D80`) and `RUN`. The 5110 plays as the 5100 does.

**On a real IBM 5100** with BASIC and at least 32 KiB (64 KiB for the test build):

1. Write the cartridge image to a data cartridge (DC300), or type the program in (below). Insert the cartridge, set
   the BASIC/APL switch to BASIC and press RESTART. `LOAD 0` appears.
2. Type `LOAD 1` and press EXECUTE (the program is a source file: the 5100 shows each line as it takes it in, about a
   minute and a half). For the test build: `LOAD 2`.
3. Type `RUN` and press EXECUTE. After about 45 seconds the board appears with
   `MOVE (E.G. 5254=E2-E4), 0=GO, 1-3=LEVEL?`.

The 5100 plays Black. A move is four digits: the file and rank of the from square and of the to square (`5254` is
e2-e4). Files are numbered 1-8 (A-H) under the board. Castling is the king's move (`5171` is O-O). A fifth digit
chooses the promotion piece: 2 knight, 3 bishop, 4 rook, 5 queen (the default). Other inputs:

| Input | Effect |
|---|---|
| `0` | the 5100 plays the side to move, from now on |
| `1`, `2`, `3` | the level: 1 about one to three minutes a move, 2 about seven to fifteen, 3 an hour or more |
| `5` | show the board |
| `8` | new game |
| `9` | end the program |

Black pieces are marked with `*`. The 5100 announces `CHECK.`, `CHECKMATE.`, or, when it has no move,
`CHECKMATE. YOU WIN.` or `STALEMATE. DRAW.`

**CalcSim Chess IBM 5100 BASIC, test build** (file 2, 64 KiB) is the same program with two more commands: `6` sets
up a position (eight ranks of two characters a square, `'WR'`, `'BK'`, `'--'`, each in quotes, then side `1`/`-1`,
the four castling rights `1`/`0` and the en passant square as file-rank digits or `0`) and `7` counts perft.

## How it works

`DESIGN.md` explains the design and each limit of the machine that shaped it: board, piece lists, evaluation, move
generation, search, measured speed and storage. In short: a 10 x 12 board, piece lists and king squares, a
material-plus-position evaluation updated with every move, and pseudo-legal move generation with captures stored
first. The search is negamax alpha-beta with a recapture test, futility pruning at the last full ply, and an
eight-line opening book.

## Build it

Tools, all in this repository and pinned with it: `tools/lbas` (numbers the labelled source), `tools/mktape5100`
(writes the cartridge), `tools/bas5100` (a host interpreter of the 5100 BASIC subset, for the logic tests only).
Python 3, no packages. From the repository root:

    sh ibm5100/build.sh

builds every program of the cartridge and the cartridge itself and checks each byte for byte (this program alone:
`sh ibm5100/calcsim-chess-ibm5100/basic/build.sh`). What it does here:

| Output | From | SHA-256 | Check |
|---|---|---|---|
| `build/CHESS.BAS`, the play build (file 1) | `src/CHESS.LBAS` by `tools/lbas` | `f21b6429e50781833d4048026920d991284ecaf9287df545f7817da176d971c0` | rebuilt and compared byte for byte |
| `build/CHESST.BAS`, the test build (file 2) | `src/CHESS.LBAS` by `tools/lbas --build test` | `762863f26bdd24cf7ff2818a23f0c22d3153c0bbe2ad71b8a2fcc1e5dc5e65a4` | rebuilt and compared byte for byte |
| `../../images/CHESS5100.tape`, files 1 and 2 | both builds by `tools/mktape5100`, as BASIC source files, record for record as the 5100's own `SAVE n,SOURCE` writes them | see `../../README.md` | rebuilt and compared byte for byte by `../../build.sh`, and against `../../images/SHA256SUMS` |

To type the program in instead: `LOAD 0`, then the lines of `build/CHESS.BAS`. The `DIM` lines must come first, so
type them in line-number order. Typing takes about 47 minutes.

## Verification

- **Perft** (legal move sequences, against the published counts): on the 5100 emulator with IBM's ROS, depth 1 and
  2 on seven positions, 14 of 14 (`tests/perft-emu-d12.log`); depth 3 in `tests/perft-emu-d3.log`. Depth 3 on all
  seven positions in the host interpreter `tools/bas5100` (`tests/perft-host-d3.log`).
- **Tactics** at levels 1 and 2 (`tools/bas5100/tactics_host.py`): `tests/tactics.log`.
- **The cartridge** loads on the emulator with IBM's ROS: `UTIL DIR` lists both files, `LOAD 1` and `RUN` play, and
  `LOAD 2` and `RUN` give perft 1 = 20 on 64 KiB.

## Licence

The program is MIT (`LICENSE`). `DESIGN.md` and the documents in `../../docs/` are CC BY 4.0. The test logs are CC0.
