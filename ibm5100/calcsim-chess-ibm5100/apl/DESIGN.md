# CalcSim Chess IBM 5100 APL: design notes

A small chess program for the IBM 5100 in its own APL (IBM 5100 APL Reference Manual SA21-9213, May 1976), written
in December 2026 as the third edition of CalcSim Chess IBM 5100 beside the BASIC and the PALM machine-code editions.
Its purpose is to show array programming on the 5100: the program has no loop over squares or pieces. Every step
works on whole arrays: all knights at once, all sliding pieces one step at a time in lockstep, every legal move
scored in one expression.

It is the slowest of the three versions and searches the least: one ply, or two plies in which the opponent's
replies are captures judged by static exchange. It plays legal chess (castling, en passant, promotion to any piece)
and runs on a stock 5100 with 32 KiB.

## The machine's limits

| Limit | Value (measured on the 5100 model with IBM's ROS) | Consequence |
|---|---|---|
| Speed of a primitive | About 3.5 to 4 ms an element. `(B=2)/⍳120` (find the knights by scanning the board) takes 1.5 s, `B∊¯4 ¯5` on 120 squares 1.1 s, a 64 x 8 outer product 1.5 s | Never scan the 120-cell board when a 64-square or 16-piece list will do; keep arrays short |
| Speed of a function line | About 0.1 s a line inside a function (a two-line loop of 100 passes: 20 s) | A loop is affordable when each pass does array work; a loop over squares is not |
| Workspace | 32 KiB machine: `⎕WA` 25,924 bytes in a clear workspace. The functions take about 12 KB in the workspace (more than twice their text) | `INIT` runs once and is erased before `)SAVE`; temporaries are freed before the search's inner loop. About 10,000 bytes stay free for the search |
| Statement length | A statement over 115 characters cannot be edited or written to tape (SA21-9213 p. 134) | All lines are short |
| Characters | No lower case; underscored letters are typed as letter, backspace, `_` | Black's pieces are shown as underscored letters, as APL terminals of the time wrote lower case |

## The board

`B` is a 120-element vector, a 10 x 12 mailbox: a8 = 22, h8 = 29, a1 = 92, h1 = 99. It is **always seen from the side
to move**: its pieces are 1 to 6 (pawn, knight, bishop, rook, queen, king), the opponent's are negative, squares off
the board hold 7 or ¯7. The side to move always moves "up" (-10), castles from 96 (e1) and promotes on row 2.

After each move the board is turned over for the other side in one expression:

    B←-B[FL]

`FL←,⊖12 10⍴⍳120` mirrors the ranks (not the files, so the kings stay on the e-file). The castling rights `C`
(own short, own long, opponent's short, opponent's long) swap halves with `C←C[3 4 1 2]`, the en passant square
is mirrored with `FL`. One move generator serves both colours; `S` (1 or ¯1) only remembers who is who for the
display and the move names.

Tests on the squares need no case analysis: `(V<1)∧V>¯7` is "empty or an enemy" whichever sign the off-board value
has.

## Move generation (`GEN`)

All moves of the side to move, pseudo-legal, as a 3-row matrix (from, to, promotion piece or 0):

- **Pieces:** one scan of the 64 squares (`I←(B[SQ]>0)/SQ`) gives the side's pieces; each kind is then picked from
  that list of about 16, not from the board.
- **Knights and the king:** an outer product of their squares with the eight offsets gives every target at once
  (`O∘.+DN`), filtered by `(V<1)∧V>¯7` on `V←B[T]`.
- **Sliding pieces:** each rook, bishop and queen contributes one ray per direction. All rays advance together, one
  step per pass of a short loop: the targets of the step are `Q←Q+D`, the empty or enemy ones become moves, and only
  the rays that stand on an empty square go on (`J←V=0`, `Q←J/Q`, `D←J/D`). The loop ends when no ray is left, after
  two or three passes in the opening and seven at most. An earlier version computed all seven steps of every ray as a
  matrix with a blocking scan (`∧\`); it did about four times the element work and is described in the notes below.
- **Pawns:** single and double pushes and the two captures (including en passant) are computed for all pawns at once;
  promotions are copied four times with the pieces 5 4 3 2.
- **Castling:** the rights, the rook and the empty squares; attacked squares are left to `LEGAL`.

## The attack map (`MAP`)

`MAP BB` lists every square the negative side of the board `BB` attacks: leapers by outer products, pawns by two
offsets, sliding pieces by the same lockstep rays (each ray's target list includes its first blocker of either
colour). From the list of targets and the attacker's value for each, it returns a 2 x 120 matrix:

- row 1: the value of the **least valuable attacker** of each square (0 if none). The targets are sorted by
  descending attacker value (`⍒`), then assigned; with repeated indices the 5100 keeps the last assignment
  (measured: `Z[1 1 2]←3 4 5` gives `4 5`), so the cheapest attacker wins;
- row 2: the **number of attackers** of each square, from the run lengths of the sorted target list.

The side's own king is taken off the board first, so a sliding piece attacks through it (a king in check may not
step back along the line of the check).

## Legal moves (`LEGAL`)

A pseudo-legal move is illegal when it leaves the own king attacked. Instead of making each move and testing, `LEGAL`
looks once along the king's eight rays (an 8 x 7 matrix of squares and contents):

- the first piece on a ray is a **checker** when it is an enemy rook or queen (straight rays) or bishop or queen
  (diagonals); knights and pawns that check are found by offsets;
- an own piece first and such an enemy slider second is **pinned**: it may only move along that ray;
- with one checker, the other pieces may only capture it or block the ray (a 120-element mask of allowed targets);
  with two, only the king may move;
- the king may go only to squares the attack map leaves unattacked, and may castle only out of, through and into
  unattacked squares;
- an en passant capture (at most two a position) is tested on a copy of the board by `INCHK`, because it removes two
  pawns from one rank at once.

The filter is one expression over all moves:

    J←(~X)∧(NC<2)∧BL[T]∧(PR[F]=0)∨PR[F]=PL[T]

## Making moves and perft

`MAKE` moves the piece, removes a pawn taken en passant, moves the rook when castling, updates the rights and the en
passant square, and turns the board over. `PERFT D` counts the legal move sequences of depth `D` by saving
`B E C S` in locals and restoring them after each move.

## Evaluation and search (`GAIN`, `THINK`)

**`GAIN`** gives every move's value change for the mover in one expression: the captured piece (100 320 330 500 900),
the piece-square difference (`CW[X]×CN[T]-CN[F]`: a centre table 0 to 6 weighted 3 for knights, 2 for bishops, 1 for
rooks, -2 for the king; pawns by advance, double on the d and e files), and the promotion.

**Level 1** scores every legal move at once with the two attack maps of the position (the opponent's, kept from
`LEGAL`, and the side's own, `MAP -B[FL]`):

    score = gain + the value rescued from an attacked square − the value put en prise

A piece of value W on a square attacked by an enemy whose cheapest attacker is A loses W if the square is not
defended, and W−A (at least 0) if it is. At the target the moving piece does not count as its own defender (its
attack on that square is subtracted, except for pawn pushes).

**Level 2** (the default) takes the six best moves of level 1 (`NX`), makes each, and computes the opponent's best
capture reply from the attack maps of the new position, all replies at once: for each own piece, the static exchange
value of losing it. The move's score is its gain minus that reply (a reply is worth at least 0: a quiet move). This is
two plies in which the second ply is every capture of the opponent, scored without making it.

What the search does not see: mates (it announces mate and stalemate when they happen, but does not look for them),
threats other than captures, the third ply. The 50-move rule and repetitions are not kept.

## Times on the 5100's clock

| What | Time |
|---|---|
| Typing the functions | about 21 minutes |
| `GEN` (start position / kiwipete) | 14 s / 21 s |
| `MAP B` | 13 s / 19 s |
| `LEGAL` | 41 s / 56 s |
| Perft 1, 2 from the start | 42 s, 15.9 minutes |
| Perft 2, kiwipete (2,039) | 46.8 minutes |
| A move at level 1 | about 1.5 to 2 minutes |
| A move at level 2 | about 3.5 to 6 minutes (5.5 to 5.9 in a 30-ply game, `tests/selfplay-apl.log`) |

Each move also includes one more `LEGAL` (about 45 s) after the 5100's move, to announce check, mate or stalemate
and to have the opponent's legal moves ready.

## Workspace

| Function | Bytes in the workspace |
|---|---|
| `GEN` | 1,888 |
| `LEGAL` | 1,720 |
| `THINK` | 1,500 |
| `MAP` | 1,312 |
| `MAKE` | 720 |
| `MOVE` | 636 |
| `SETUP` | 624 |
| `PERFT` | 504 |
| `GO` | 428 |
| `GAIN`, `INCHK`, `NEW`, `SHOW`, `NAME`, `CHESS`, `SQX` | 184 to 348 each |
| `INIT` (erased before `)SAVE`) | 900 |

## Saving and loading

The workspace is saved on the cartridge as file 4 by the 5100 itself: after the functions are typed, `INIT` sets
the tables, `)ERASE INIT` removes it, `⎕LX←'CHESS'` makes the program start when the workspace is loaded,
`)MARK 20 1 4` marks file 4 with 20 KB and `)SAVE 4 CHESSAPL` writes it (21 data records, 10,752 bytes). On a 32 KiB
5100, `)LOAD 4 CHESSAPL` takes 82 seconds and shows the board.

The saved workspace is the APL interpreter's own storage image, so it cannot be built from the source text by a
tool. The repository keeps it as the 5100 wrote it, record for record (`build/CHESSAPL.rec`), and checks its
structure and CRCs. Finding: APL's `)MARK` leaves the records it marks with the CRC X'0000', where BASIC's `MARK`
gives them the CRC of a header.

## Notes

- **The first version** computed all seven steps of every ray as a matrix, with `∧\` for the blocking, and scanned
  the 120-cell board for each piece kind. `GEN` took 24 s and `LEGAL` 54 s. The piece list and the lockstep rays
  brought them to 14 s and 41 s, with the same perft counts.
- **The first search** made every legal move and generated all the opponent's replies: about 20 minutes a move. The
  static exchange from attack maps does the same work for captures without making the replies.
- **Workspace:** with `INIT` still in it, a 32 KiB 5100 ran out of workspace (`WS FULL`) in the third move of a game.
  Without it, and with the search's temporaries freed before its loop, a 30-ply game ends with 10,064 bytes free.
