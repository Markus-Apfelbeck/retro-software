# The small network

The engine can be built with a small neural network in the place of its hand-set
evaluation. This page says what the network is, how its weights came about, and how to
make them again. Everything needed is in this repository; the data come from Simon
alone.

## What it computes

Each piece on its square adds a row of weights to a row of sums, once as White sees the
board and once as Black does, with the board turned over and the colours exchanged. The
sums are clipped to 0..127, multiplied with one output weight each, those of the side to
move first, and added up. That is the value of the position in hundredths of a pawn.

- Inputs: 768, one for each kind of piece, colour and square.
- Weights: one byte each, in flash. 768 bytes for each sum.
- All in integers, no floating point.
- A move changes two or three rows only, so the sums of a position follow from those of
  the position before (`src/simon_net.c`).
- Without pieces, or against a bare king, the hand-set evaluation is used. It knows how
  such endgames are won.

The network is on unless the engine is built with `-DSIMON_NET=0`. It then uses the
hand-set evaluation, and needs 27 to 29 KB less flash and 8 KB less memory at least.

## What it is worth

All matches are Simon against Simon, on openings made and judged by Simon, and say nothing
about other opponents. Positions a move are chosen so that both sides cost an ESP32 the same
work, by the estimate of the cycles in `SPEED.md`.

**Two generations.** The first network was trained on games that Simon had played with its
hand-set evaluation, and became version 0.4. Then a network of that kind played new games
against itself, and the present one learned from those.

| Match | Positions a move | Elo points | Games |
|---|---|---|---|
| First network, 24 sums (0.4), against the hand-set evaluation (0.3) | 76,400 against 60,000 | +198 [+177, +221] | 1,000 |
| Second generation, 24 sums, against 0.4 | 60,000 each | +44 [+32, +57] | 2,000 |
| Second generation, 32 sums, against 24 | 56,700 against 60,000 | +42 [+33, +50] | 4,000 |
| **The present network, 32 sums, against 0.4** | 57,600 against 60,000 | **+87 [+75, +100]** | 2,000 |

The gains of single steps must not be added; the last line is the one measured directly.

**Which games.** Trained on the games of both generations together, 24 sums gained less against
0.4, +34 [+15, +52], than on the second alone, +70 [+53, +88], in 1,000 games each with 12,000
positions a move. That match only chose between the two. The better of two looks a little better
than it is, and the line in the table comes from a new match.

**How many sums.** In the first generation networks of 8, 16, 24 and 32 sums played the hand-set
evaluation, 1,000 games each: +71, +183, +221 and +217. 24 and 32 could not be told apart, and
0.4 took the smaller. With the games of the second generation 32 sums are the better ones, as the
table shows. For each size three networks were trained, and the one with the least error on
positions kept from the training played.

**With chess clocks.** The present network against 0.4, 1,000 games each, on other openings, with a
made-up clock that moves on with the positions searched: 64,000 a second against 66,000, the
estimates in whole thousands. Each move took half a millisecond more than the engine saw, and there
were pauses of up to 20 ms.

| Clock | Won, drawn, lost | Elo points | Lost on time |
|---|---|---|---|
| 10 seconds a game and 0.1 a move | 476, 252, 272 | +72 [+54, +90] | none |
| 60 seconds a game | 495, 292, 213 | +101 [+83, +119] | none |

Neither differs clearly from the match in the table above.

**How much depends on the speed.** No real board has confirmed the estimate. The first network
won with the same number of positions as the hand-set evaluation, 12,000 a move, by 152 points
[+126, +180], and lost with half as many by 50 [-76, -25], in 600 games each: between the two,
by interpolation, it broke even at 0.59 times the positions. For the present network this was not
played again.

**On positions never used.** The share of the second generation that was kept closed was looked at
once, with the finished network. Mean squared error, of 1, for each evaluation with the scale that
suits it best:

| 4,153,787 positions | Mixture trained for | Result of the game | Score of the search |
|---|---|---|---|
| hand-set evaluation | 0.018094 | 0.103781 | 0.008866 |
| network of 0.4 | 0.014980 | 0.099712 | 0.006162 |
| present network | 0.014274 | 0.098191 | 0.005804 |

The present network is the best of the three in every column. The scores were given by a search with
a network, which favours networks over the hand-set evaluation in the first and the last column.
The figures cannot be compared with those of other sets of positions.
## Making the weights again

Three steps, with a C compiler for the desktop, about 2 GB of disk and 2 GB of memory.

**1. Games.** Simon plays against itself, with the hand-set evaluation, 5,000 positions a
move, without its opening book:

```
cc -O3 -std=c11 -Iinclude -DSIMON_NET=0 -o netdata tune/netdata.c src/*.c
./netdata games 0 1000 5000 > games-0        # games number 0 to 999
```

Every game is decided by its number alone: eight or nine legal moves by lot, kept if
Simon's own search sees neither side ahead by more than a pawn and a half, then the
play. The same number gives the same game on every computer, so the work can be divided
as one likes.

**2. Positions.** From these games the quiet positions are taken, each once: the side to
move is not in check, and its best move neither takes a piece nor promotes. With each go
the score of Simon's search and the result of the game.

```
./netdata positions positions.bin games-*
```

Of every ten games eight are for training, one tells when to stop, and one is kept closed
until the network is finished. A position that occurs again counts only the first time, so
the files belong in the order of their numbers if the result is to be the same bit for bit.

**3. Training.** The network learns to predict a mixture of 0.7 parts score and 0.3 parts
result:

```
cc -O3 -march=native -ffast-math -std=gnu99 -DH=16 -o nettrain tune/nettrain.c -lm
./nettrain positions.bin 1 weights.h         # 1 is the seed
```

With two more arguments, `60 state.bin`, the training stops after at most 60 epochs, as it does
without them, and keeps its state in that file. Started again in the same way it goes on from
there, and gives the same weights as without the interruption.

`H` is the number of sums: 8, 16, 24 or 32. The engine takes the file with
`-DNET_FILE='"weights.h"'`.

How well the finished integers do is told by the engine, not by the trainer:
`netdata evals 8 < positions.bin`, built with the network, writes the value of every
position of a share as 16-bit numbers.

**4. The second generation.** The same three steps once more, with one difference: the games are
played with a network of the first generation instead of the hand-set evaluation.

```
./nettrain positions.bin 1 first.h           # built with -DH=24, on the games of step 1
cc -O3 -std=c11 -Iinclude -DNET_FILE='"first.h"' -I. -o netdata2 tune/netdata.c src/*.c
./netdata2 games 1000000 1000 5000 > games-1000000
```

The positions are taken from the new games alone, and the training with `-DH=32` gives the weights.

## What was used

| | First generation | Second generation |
|---|---|---|
| Played with | the hand-set evaluation | a network of the first, 24 sums, seed 1 |
| Games | 472,000: numbers 0 to 395,999, 400,000 to 439,999, 500,000 to 535,999 | 500,000: numbers 1,000,000 to 1,499,999 |
| Length, half-moves on average | 138 | 137.5 |
| White won, drawn, Black won | 179,437, 126,293, 166,270 | 190,118, 132,672, 177,210 |
| Positions for training | 30,829,930 | 33,527,520 |
| Positions to decide when to stop | 3,817,225 | 4,164,518 |
| Positions kept closed | 3,823,609 | 4,153,787 |

The games of the first generation were made by a version of the engine between 0.2 and 0.3, those of
the second by one between 0.3 and 0.4. A later version may play other games, if it searches
differently; the way is the same. The weights in `src/simon_net_weights.h` are those of 32 sums,
trained with seed 3 on the second generation.

No other engine played, scored or chose anything here.
