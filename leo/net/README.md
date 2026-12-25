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

- **Positions:** 2.9 million, all from games played by the project's engines: games of Willi, its 68000 engine, against
  itself, and the finished games of the project's ranking against other programs, with positions one or two random
  moves beside those games. Many of Willi's games began with openings chosen with Stockfish 19. None of the positions
  comes from LEO's own games. 2.7 million were used for training, the others to check it; the positions of the project's
  test sets were left out.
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
