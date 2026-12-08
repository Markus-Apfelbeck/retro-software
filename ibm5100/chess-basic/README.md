# CHESS 5100

Chess for the IBM 5100 in IBM 5100 BASIC, written in December 2026. It plays legal chess (castling, en passant,
promotion to any piece), searches with alpha-beta at three levels, and runs on a stock 5100 with 32 KiB. No chess
program for the 5100 is known from its time (`../docs/HISTORY.md`); this one is new.

![The 5100 after 1.e4 e5 2.d4 Bb4+](chess5100-game.png)

## Running it

1. Insert the cartridge (`../images/CHESS5100.tape`), set the BASIC/APL switch to BASIC.
2. `LOAD 1` (the program is a source file; the 5100 shows each line as it takes it in, about a minute and a half),
   then `RUN`. After about 45 seconds the board appears with `MOVE (E.G. 5254=E2-E4), 0=GO, 1-3=LEVEL?`.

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

**CHESS 5100 TEST** (file 2, 64 KiB) is the same program with two more commands: `6` sets up a position (eight
ranks of two characters a square, `'WR'`, `'BK'`, `'--'`, each in quotes, then side `1`/`-1`, the four castling
rights `1`/`0` and the en passant square as file-rank digits or `0`) and `7` counts perft.

## How it works

`DESIGN.md` explains the design and each limit of the machine that shaped it: board, piece lists, evaluation, move
generation, search, measured speed and storage. In short: a 10 x 12 board, piece lists and king squares, a
material-plus-position evaluation updated with every move, and pseudo-legal move generation with captures stored
first. The search is negamax alpha-beta with a recapture test, futility pruning at the last full ply, and an
eight-line opening book.

## Building

`src/CHESS.LBAS` is the source with labels instead of line numbers. `tools/lbas` numbers it into
`build/CHESS.BAS` (the play build) and `build/CHESST.BAS` (the test build). `sh build.sh` repeats it and compares
the results byte for byte. `tools/mktape5100` writes both programs onto the cartridge as BASIC source files, record
for record as the 5100's own `SAVE n,SOURCE` writes them (`sh ../build.sh`).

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

The program is MIT (`LICENSE`). `DESIGN.md` and the documents in `../docs/` are CC BY 4.0. The test logs are CC0.
