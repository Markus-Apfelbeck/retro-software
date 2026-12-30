# The network of LEO VIII NN8

`m8-1c.net` is the network that judges a position in LEO VIII (`../engine/nnet.a`). It is the project's own work and
published under the MIT License with the engine (`../LICENSE`).

## Form

Two views of the board, one from each side, share one set of weights: for the other side's view colours and ranks are
exchanged. Each view has 8 sums. A sum adds one signed byte for every man on the board, chosen by the man's kind, its
colour and its square: 768 x 8 weights, 6,144 bytes. A sum is clipped to 0 .. 32 and passes a ramp of 0 .. 100
centipawns, the same for all sums; the signs of the eight sums alternate. The network's answer is added to the count of
material (P 100, N 300, B 320, R 500, Q 950).

The 6510 has no multiplication, so the form was chosen to need none: a move changes a sum by one subtraction and one
addition for each man that moves or leaves, a sum fits one byte, and the ramp is one table of 256 bytes.

Under a root with an end game LEO VII's passed pawns and its mop-up are added; the network was trained without them.

## Training

The network learned from the judgement of two other programs, Stockfish 19 and Rebel 17. Both were run as programs,
through their UCI interface only. Neither their source code nor their networks were read, and nothing of them is in this
repository.

- **Positions:** Of the 2,717,016 positions it learned from, 79.1 % come from games of the project's own programs
  against themselves and each other. 6.5 % come from games in which other programs played, most of them of the
  project's ranking: 4.1 % from games with Quirkafleeg (versions beta 11, 1.0.3, 1.0.4, 1.2.0 and 1.3.0 for the C64,
  2.9 and 2.94 for the ZX Spectrum 48K, 1.0 and 1.2 for the 128K, and the one for the Amiga 500), 2.4 % from games
  with others, among them The Final ChessCard, Colossus Chess, Cyrus and the ChessMachine. Some of these games, with
  1.7 % of all positions, were between two other programs. The remaining 14.3 % lie one or two random moves beside a
  game position; from which game was not recorded (shares rounded). Many of the games of Willi, the project's 68000
  engine, against itself began with openings chosen with Stockfish 19. Another 183,838 positions only checked the
  training; the positions of the project's test sets were left out. (Corrected on 29 December 2026: before, this page
  said that all positions came from games played by the project's engines, and none from LEO's own games.)
- **Labels:** the mean of the two programs' scores at 5,000 nodes, Rebel's scale brought to Stockfish's by the results of
  games; positions that either scored beyond 10 pawns were left out.
- **Training:** 24 passes with the Adam method; one ramp and fixed output signs from the start, and a penalty that keeps
  the sums inside their byte. The weights were rounded to whole numbers for the file.

On the five test sets the error against the labels was 33 to 42 % smaller than that of LEO VII.5's hand-made terms in the
middle game and 15 to 29 % smaller in the end game. That is the error of an evaluation and not strength; what was
measured in games stands in `../../c64/calcsim-chess-c64/CHANGELOG.md`.

## From the file to the program

`python3 netsrc.py m8-1c.net ../engine` writes `../engine/nnw.a`, `../engine/nnw128.a` (the C128's places) and
`../engine/nnwt.a`, the network as assembler sources. The builds of CalcSim Chess C64 and C128 do the same and compare. The head of `netsrc.py` describes the file's format.

# The network of LEO VIII.2 for the C64: `c16-1-fitted.turn`

sha256 `cd00a68069a1302d8fef5d12671196623facbfc6982b6c57ed424f88d426be00`. The project's own work, published under CC BY 4.0
(https://creativecommons.org/licenses/by/4.0/); the engine around it stays under the MIT License.

**Form.** Two views as above, 16 sums each: 768 x 16 weights of one signed byte. A view is mirrored so that its own king
stands on files e to h. All sums share one curve of 33 points, at most 39 centipawns, and the signs alternate.

**It came about in three steps.** `CD00A680-ORIGIN.md` tells them in full, with the tests.

1. **The network before the fit** (not in this folder)**.** 5,256,909 positions from training games of Simon, the project's engine for small boards,
   against itself; 653,026 more were only used for checking. The label is the score of Stockfish 19 at 5,000
   nodes. 24 passes, then 12 more with made-up positions with many queens that pull the sums into their byte. The positions
   that taught this network come only from games of CalcSim's own programs against themselves and each other; none comes
   from a game against another program.
2. **Eight further trainings from there,** 4 passes each, half on the rows of step 1 and half on others: positions from LEO's
   games against itself, by kind (middle game, many men, few men, kings on opposite wings, kinds of position in which LEO lost
   points). The scores are again Stockfish 19's; one training mixed in how the games ended. They served as directions only.
3. **A fit by games.** In 600,000 pairs of games of LEO against itself, 84 numbers were moved: the curve, the start values, the
   eight directions, the worth of the kinds of men, and directions from the results of LEO's own games. This step read
   no score of another program. 6,954 of the 12,288 weights changed.

Stockfish 19 was run as a program, through its UCI interface only; neither its source code nor its network was read.

In 40,000 pairs of games against itself on new openings, the fitted network scored +33.9 Elo [+31.7, +36.1] over its start.
Correction, 30 December 2026: this was measured in the C model, on both sides with a search rule that the released program does not yet contain.
That is self-play; against other programs the gain is smaller or not shown.
