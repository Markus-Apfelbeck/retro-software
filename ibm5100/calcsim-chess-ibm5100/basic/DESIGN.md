# CalcSim Chess IBM 5100 (BASIC): design notes

A chess program for the IBM 5100 in its own BASIC (IBM 5100 BASIC Reference Manual SA21-9217-3, July 1977), written
in December 2026. It plays legal chess (castling, en passant, promotion to any piece), searches with alpha-beta, and
runs on a stock 5100 with 32 KiB of storage. This file explains how it works and why it is built this way. The 5100
sets every limit; each one is described below with the number that was measured.

## The machine's limits

| Limit | Value | Consequence |
|---|---|---|
| Speed | About 100 simple statements a second (`A=A+1` 10.6 ms, an array read in an expression 24 ms, `IF` 24 ms, `GOSUB`+`RETURN` 3.7 ms, `GOTO` 1.5 ms); the chess code averages about 60 statements a second | Every statement in the inner loops counts. Arithmetic is decimal floating point (13 digits), so the costly part of a statement is its arithmetic, not the jump |
| Storage | 32 KiB machine: 28,265 bytes of work area. The program takes about 18 KB of it as entered lines (about 27 bytes a line, one statement a line), arrays 8 bytes an element, scalars 12 bytes | Piece-square values come from a formula, not a DATA table. The move stack has 210 entries. After the arrays, 534 bytes are left for variables and the GOSUB stack |
| Statements | One statement per line, at most 64 characters; `IF ... THEN line` only (no ELSE); names one letter plus one digit; arrays one letter, at most two dimensions of at most 255 | The source is written with labels and numbered by a tool (`tools/lbas/lbas.py`) |
| GOSUB nesting | Between 20 and 30 levels (ERROR 220 measured at 30) | The search recurses through GOSUB with two levels a ply; level 3 needs about 14 |
| Input | `INPUT A$` accepts only quoted character constants (ERROR 159 for `E2E4`) | Moves are entered as four digits: file and rank of the from and the to square (`5254` = e2-e4; a fifth digit chooses the promotion piece: 2 N, 3 B, 4 R, 5 Q) |
| Arrays at entry | An array referenced in a typed line is declared then and there (implicitly, 10 elements); a later `DIM` is ERROR 153 | The `DIM` lines are typed first (the program is typed in line-number order) |

## The board and the pieces

- **Board.** `B(120)`: a 10 x 12 mailbox, a1 = 22, h1 = 29, a8 = 92, h8 = 99. Squares off the board hold 0.5. Pieces
  are 1-6 (pawn, knight, bishop, rook, queen, king), white positive and black negative. For the side to move `C`
  (+1 or -1), `Q*C` classifies a square in one product: 0 empty, at most -1 an enemy, at least +0.5 the own side or
  off the board. The off-board value 0.5 never equals a piece in any comparison.
- **Piece list.** `L(1-16)` holds the white pieces' squares, `L(17-32)` the black ones'; `I(square)` gives a piece's
  slot. Move generation walks 16 slots instead of 64 squares, which saves about 2.5 seconds a generation.
- **King squares.** `W1` and `W2` are kept up to date by the move routines, so "is the king attacked" is one call of
  the attack routine (about 70 statements) instead of a move generation (about 600).
- **Castling rights** `R1`-`R4` (white king's side, white queen's side, black king's side, black queen's side).
  Moves from or to a1, h1, e1, a8, h8 and e8 clear them. These six squares carry the codes -1 to -6 in the pawn row of
  the evaluation table; pawns never stand on the first or last rank, so the cells are free. The check costs two
  comparisons a move.

## The evaluation

`T(7,78)` holds material plus a piece-square value for each piece type and square. Row 7 is the king in the endgame.
The index is `39.5+C*(S-60.5)`: white reads square S-21, black reads 100-S. The tables are symmetric between the
files, so a 180-degree turn equals the mirror image. The values come from formulas at start-up (a DATA table would
cost about 3 KB of a 32 KiB machine), in the spirit of T. Michniewski's "Simplified Evaluation Function":
`X1` and `Y1` are a square's distances from the nearest file and rank edge.

| Piece | Value | Formula (added to the material) |
|---|---|---|
| Pawn | 100 | 5 per rank advanced, twice that on the d and e files, +30 on the seventh rank |
| Knight | 270-342 | 12 x (X1 + Y1) |
| Bishop | 310-340 | 5 x (X1 + Y1) |
| Rook | 500 | +10 on the seventh rank |
| Queen | 880-904 | 4 x (X1 + Y1) |
| King, middle game | 20000 | 30 - 10 X1 - 20 x rank, at least -50: the back rank's corners |
| King, endgame | 20000 | -50 + 15 x (X1 + Y1): the centre |

The evaluation `S` (from White's side) is updated by every move (the difference of the moved piece's two table
values plus the captured piece's value), so a position's value costs nothing at the leaves. The endgame king table
is switched on once the pieces other than pawns and kings are worth 1,800 or less (both sides together).

## Move generation

All moves are pseudo-legal. A move that leaves its own king attacked is caught when the next ply finds the king
capturable. Each ply has a region of 70 entries in `M` (from square, plus 200 x k for an under-promotion to knight,
bishop or rook) and `W` (to square). Captures are stored upward from the bottom of the region, quiet moves downward
from the top. Captures therefore come first without any sorting, and both kinds share one region. A position with
more than 70 pseudo-legal moves sets a flag, and the perft command reports it.

There are two code paths for each piece kind:

- **all moves** (full plies);
- **captures and queening only** (quiescence): a sliding piece then costs 3 statements an empty square (`IF B(T)<>0`,
  `T=T+D1`, `GOTO`) instead of 7.

The search stops the generation at once when it finds a capture of the enemy king; the position before it was then
illegal.

Castling needs the king's square and the crossed square free of attack. Both are tested with the attack routine;
the destination square is caught like any other illegal move.

## The search

Negamax with alpha-beta, recursive through `GOSUB` with the state of each ply in arrays: alpha `A()`, beta `N()`,
best value `V()`, move index `J()`, the move made `X()`/`Y()`, captured piece `K()`, en passant square `E()`,
rights `R()`, evaluation `G()`, special move kind `P()`, captured slot `Q()`.

- **Levels.** Level n searches n full plies. Level 1 adds a quiescence ply of the opponent's captures (with stand
  pat) and then a recapture test. Levels 2 and 3 add only the recapture test: if the last move was a capture and its
  square is attacked, the value of the piece standing there can be won back. This keeps level 2 at minutes rather
  than half an hour (measured below).
- **Order.** Captures by most valuable victim (one selection pass per move). At the root and at the last full ply the
  quiet move with the best static gain goes first.
- **Futility at the last full ply.** A quiet move whose static value (evaluation plus its table gain) cannot raise
  alpha is not made at all; the quiescence below it can only lower the value. This only starts once a legal move has
  been found at that node, so a position without legal moves is still searched completely and mate is recognised.
- **Delta pruning in quiescence.** A capture that cannot raise alpha even with 200 to spare ends the capture loop
  (the captures are ordered by value).
- **Mate and stalemate.** A full ply without a legal move returns a mate score (ply - 20000). At the root the program
  tests for check to tell checkmate from stalemate. Deeper in the tree stalemate counts as a loss: a simplification
  that costs one attack test per node to avoid.
- **Opening book.** Eight lines of four plies (1.e4 e5 2.Nf3 Nc6; 1.e4 c5 2.Nf3 d6; 1.d4 d5 2.c4 e6; 1.d4 Nf6 2.c4
  e6; 1.c4 e5 2.Nc3 Nf6; 1.Nf3 d5 2.d4 Nf6; 1.e4 e6 2.d4 d5; 1.e4 c6 2.d4 d5), one chosen at random among the lines
  that match the game so far.

## What it does not do

No repetition or 50-move-rule detection; no check extension; at levels 2 and 3 no captures after the opponent's
reply other than the recapture test (forks are seen from level 3 on); stalemate inside the search counts as a loss;
promotion in the search is to a queen (the generator produces all four for perft and for the player).

## Commands

`MOVE (E.G. 5254=E2-E4), 0=GO, 1-3=LEVEL?` A four-digit move; `0` lets the 5100 play the side to move (and keep
playing it); `1`-`3` set the level; `5` shows the board; `8` starts a new game; `9` ends the program. The test
build (64 KiB) adds `6`, set up a position (8 ranks of 2 characters a square, `'WK'`, `'BP'`, `'--'`, then side,
castling rights and the en passant square), and `7`, perft.

## Verification

- **Perft** (the number of legal move sequences, against the published counts, chessprogramming wiki "Perft
  Results", cross-checked with python-chess). The test build ran on the 5100 model (IBM's ROS, 64 KiB). Its counts
  are in `tests/perft-emu-*.log`, with the time on the 5100's clock.
- **Tactics** at levels 1 and 2 (`tools/bas5100/tactics_host.py`): mates in one, a hanging queen and rook, an attacked
  knight, promotion, recapture.
- **Host interpreter** (`tools/bas5100/bas5100.py`): a small interpreter of the BASIC subset used here, for the
  edit-test loop (perft to depth 3 in seconds). It is not a 5100 BASIC, and the emulator run is the authority.

## Measured times (the 5100 model's clock, 32 KiB)

| What | Time |
|---|---|
| Typing the program (13,034 characters, 677 lines) | 47 minutes |
| `RUN` to the first prompt (tables, board) | about 45 seconds |
| A book move (incl. the board) | about 43 seconds |
| Level 1 move in the opening | 1 to 3.5 minutes |
| Level 2 move in the opening | 7 to 15 minutes |
| Level 3 move | half an hour to hours |
| Perft 2 from the start (400) | 21.6 minutes |
| Perft 3 from the start (8,902) | 7.9 hours |
