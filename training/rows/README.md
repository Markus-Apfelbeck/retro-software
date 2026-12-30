# Training rows

One position is 32 bytes. All numbers are little-endian.

| Bytes | Content |
|---|---|
| 0 to 7 | a bit for each occupied square, a1 = bit 0 of byte 0, h8 = bit 7 of byte 7 |
| 8 to 23 | the men on these squares in the same order, four bits each, the lower half first: White's P N B R Q K = 0 to 5, Black's = 6 to 11 |
| 24, 25 | the teacher's score in centipawns for the side to move, signed |
| 26 | the game's result for the side to move: 0 loss, 1 draw, 2 win; 3: no game was played from here |
| 27 | side to move: 0 White, 1 Black |
| 28 | share, 0 to 9: the last digit of the game's number |
| 29, 30 | a second teacher's score, where there is one |
| 31 | kind of row; 0 for a position from a game |

- **The share keeps games whole.** Positions of one game are alike. If some of them train and others judge, the error looks smaller than it is. Shares 0 to 7
  train, 8 decides when a training stops, 9 is opened once at the very end.
- **Only quiet positions.** A position in check, or one whose best move captures or promotes, is left out: in the search the evaluation is asked only
  after the captures.
- **No position from a line that a match will start from,** also not with colours exchanged or files mirrored.
- **Rows with few men won early are rare in games.** A network then does not know what a rook is worth while the others stand at home.
  `gate/early_men.py` finds that out.

| Program | Task |
|---|---|
| [`karl/tools/netdata.c`](../../karl/tools/netdata.c) | openings, games of the engine against itself, and from these games the rows |
| `asked.c` | positions at which an engine's own search asks its network |
| `score-rows.c` | gives them the score of any UCI engine and keeps the quiet ones |
| `fen2rec.py` | FENs to rows without a value, for the trainers' argument PULLED |

Another engine's score may stand in bytes 24 and 25. The programs of others are not part of this folder: they are run by UCI, unchanged, and their licences hold.
Stockfish is at <https://stockfishchess.org>.
