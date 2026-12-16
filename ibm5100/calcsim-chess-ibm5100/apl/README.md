# CalcSim Chess IBM 5100 2026.1, APL edition

The third edition of CalcSim Chess IBM 5100: a small chess program in the IBM 5100's own APL, written in December
2026 as a showcase of array programming on the 5100. It has no loop over squares or pieces. All knights move at
once, all sliding pieces step together, and every legal move is scored in one expression. It plays legal chess
(castling, en passant, promotion to any piece) on a stock 5100 with 32 KiB.

It is **the slowest of the three editions and searches the least**: one ply, or two plies in which the opponent's
replies are captures judged by static exchange. A move takes about 1.5 to 2 minutes at level 1 and 3.5 to 6 minutes
at level 2 on the 5100's clock. The BASIC edition searches deeper, and the PALM edition searches about two thousand
times faster than the BASIC one.

![CalcSim Chess IBM 5100 APL after 1.e4 e5 2.Nf3 Nc6 (Black's pieces underscored)](chess5100a-game.png)

## Run it

**In the exhibit** (the IBM 5100 in the project's museum): open the Library entry *CalcSim Chess IBM 5100* and
choose the ready-to-run start *CalcSim Chess IBM 5100 APL* (`ibm5100.bundle.chess5100-apl`). It puts the cartridge
in the tape unit, sets the BASIC/APL switch to APL, restarts the 5100 and types `)LOAD 4 CHESSAPL`; the start is
ready when the board shows. To do it by hand in the exhibit, insert `../../images/CHESS5100.tape` into the built-in
tape unit and follow the steps for a real 5100. On a PC keyboard, Ctrl is CMD and Enter is EXECUTE; the APL
characters are on the on-screen keyboard.

**On the IBM 5110** (in the exhibit: the ready-to-run start `ibm5100.bundle.chess5110-apl`): insert
`../../images/CHESS5110.imd` into drive 1 of the 5114, set the switch to APL, and type `)LOAD 11003 CHESSAPL`.

**On a real IBM 5100** with APL and at least 32 KiB:

1. Write the cartridge image to a data cartridge (DC300), or type the program in (below). Insert the cartridge.
2. Set the BASIC/APL switch to APL and press RESTART. `CLEAR WS` appears.
3. Type `)LOAD 4 CHESSAPL` and press EXECUTE (CMD with `1` enters `)LOAD`). After about 80 seconds `LOADED 1004
   CHESSAPL` appears, then the board.

Moves are entered as APL expressions:

| Input | Effect |
|---|---|
| `MOVE 'E2E4'` | your move (the quote is shift K); the 5100 replies at once. Castling is the king's move (`MOVE 'E1G1'`), a fifth letter chooses a promotion: `MOVE 'A7A8N'` (queen if none) |
| `GO` | the 5100 plays the side to move (to let it play White, type `GO` first) |
| `LV←1` or `LV←2` | the search: one ply, or two (the default) |
| `NEW` | a new game |
| `SHOW` | the board |

White's pieces are letters, Black's are underscored letters (as APL terminals of the time wrote lower case), empty
squares are dots. The 5100 announces `CHECK`, `CHECKMATE`, `STALEMATE`, and `ILLEGAL MOVE` for a move that is not
legal.

The workspace also holds the test functions: `SETUP 'board side castling ep'` sets up a position (64 squares from a8
to h1: `.` empty, `PNBRQK` White, underscored `PNBRQK` Black; `W` or `B`; castling as `K`, `Q`, underscored `K`, `Q`
or `-`; the en passant square or `--`; `src/fen2apl.py` turns a FEN into it) and `PERFT n` counts the legal move
sequences of depth n.

**Typing it in** instead of loading it: on a 5100 with APL, type the lines of `build/CHESS.typed` in order (a line
starting with `∇` opens or closes a function, the lines in between are its statements; underscored letters are typed
as the letter, backspace, `_`; overstruck characters such as `⍒` as the two characters with backspace between). The
last five lines set the tables, start the program on loading, mark file 4 and save the workspace. Typing takes about
21 minutes on the 5100's clock.

## Build it

Tools: Python 3 (no packages). From the repository root:

    sh ibm5100/build.sh

builds every program of the cartridge and the cartridge itself and checks each byte for byte; `sh
ibm5100/calcsim-chess-ibm5100/apl/build.sh` checks this program alone. What it does here:

| Output | From | SHA-256 | Check |
|---|---|---|---|
| `build/CHESS.typed`, the lines typed into 5100 APL | `src/CHESS.APL` by `src/typed.py` (drops the notes, adds the five commands that save the workspace) | `a2a417ef80de46c2b21bc99ff10f3f60ee5dfb20553054fc5b6f5f02eceaefb4` | rebuilt and compared byte for byte |
| `build/CHESSAPL.rec`, file 4 of the cartridge as the 5100 wrote it | the 5100: the typed lines, `)SAVE 4 CHESSAPL` | `83ea9727d13129ad40db732ab547906674ffaa1cc976388201c94769dd4fff8f` | `src/checkrec.py`: header (type X'07', file 4, 20 KB, ID `CHESSAPL`), 21 data records in sequence, every CRC, the end-of-data record, the 18 marked records; and the SHA-256 (`build/SHA256SUMS`) |
| `../../images/CHESS5100.tape` (file 4 of it) | `tools/mktape5100` with `build/CHESSAPL.rec:RECORDS` | see `../../README.md` | rebuilt and compared byte for byte by `../../build.sh` |

A saved APL workspace is the interpreter's own storage image: only APL itself can write it. So `build/CHESSAPL.rec`
is published as the 5100 wrote it, one line a record (`KIND SEQ DATAKIND CRC HEX`), and `tools/mktape5100` copies it
onto the cartridge record for record. To make it again, type `build/CHESS.typed` into a 32 KiB 5100 with APL, with
the three-file cartridge of the previous version in the tape unit (`../../docs/evidence/apl-save.script` and `.log`: the
emulator session that wrote it). The cartridge built from this repository and the cartridge the 5100 wrote have the
same 121 records, byte for byte, with the same CRCs.

## How it works

`DESIGN.md` explains the board (always seen from the side to move, turned over by `B←-B[FL]`), move generation by
array operations, the attack map, the legality filter along the king's rays, the evaluation and the search, with the
measured times and workspace sizes. The source is `src/CHESS.APL` (the notes in it are not typed).

## Verification

All on the IBM 5100 emulator with IBM's ROS, 32 KiB, in the workspace loaded from the cartridge:

- **Perft** depth 1 and 2 from the start position and on three test positions (kiwipete, positions 3 and 4 of the
  usual set, which test castling, en passant pins, checks and promotions): 8 of 8 equal to the published counts
  (`tests/perft-apl.log`).
- **Tactics** at levels 1 and 2: a hanging queen, a queen attacked by a pawn, a defended pawn not taken, promotion,
  a hanging rook for Black, a recapture: 12 of 12 (`tests/tactics-apl.log`, positions in `tests/tactics.tsv`).
- **A game** of 30 plies, the 5100 playing both sides at level 2: 5.5 to 5.9 minutes a ply, 10,064 bytes of
  workspace free at the end (`tests/selfplay-apl.log`).
- **The cartridge:** `)LOAD 4 CHESSAPL` from the built cartridge, two moves played
  (`../../docs/evidence/apl-load-game.*`).

## Limits

The search does not look for mates or threats other than captures, and stops after two plies. The 50-move rule and
repetitions are not kept.

## Licence

MIT (`../basic/LICENSE`). `DESIGN.md` CC BY 4.0, the test logs CC0.
