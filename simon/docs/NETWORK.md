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
hand-set evaluation, and needs 21 to 22 KB less flash and 6 KB less memory at least.

## What it is worth

Networks of 8, 16, 24 and 32 sums were trained, each three times. Of each size the one
with the least error on positions kept from the training went into a match against the hand-set
evaluation of version 0.3, with as many positions as cost an ESP32 the same work, by the
estimate of the cycles. More sums judge better and take longer:

| Sums | Positions a move, against 12,000 | Elo points | Games |
|---|---|---|---|
| 8 | 18,800 | +71 [+52, +91] | 1,000 |
| 16 | 17,650 | +183 [+163, +206] | 1,000 |
| **24** | 15,060 | +221 [+199, +246] | 1,000 |
| 32 | 14,410 | +217 [+195, +241] | 1,000 |

24 and 32 sums cannot be told apart, not in a match against each other either: -5 [-15, +5]
for 24 in 3,000 games. The rule set before the first game was to take the smaller of two that
are within 10 points. (The match of 8 sums was played with the first of its three networks, on
other openings; none of the three had a clearly smaller error.)

**The final match.** The finished network, chosen before, then played version 0.3 on openings
no game had been played from, with 76,400 positions a move against 60,000, which again is the same
work by the estimate: 670 games won, 176 drawn, 154 lost, +198 points [+177, +221]. That is Simon
against Simon and says nothing about other opponents.

**With chess clocks.** Two matches of 1,000 games against version 0.3, again on openings not used
before, with a made-up clock that moves on with the positions searched: 66,000 a second for the
network and 52,000 for 0.3, the estimate in whole thousands. Each move took half a millisecond more
than the engine saw, and there were pauses of up to 20 ms.

| Clock | Won, drawn, lost | Elo points | Lost on time |
|---|---|---|---|
| 10 seconds a game and 0.1 a move | 698, 167, 135 | +221 [+200, +244] | none |
| 60 seconds a game | 692, 180, 128 | +222 [+200, +245] | none |

That is no clear difference from the final match.

**How much depends on the speed.** No real board has confirmed the estimate. With the same number of
positions as the hand-set evaluation, 12,000 a move, the network won by 152 points [+126, +180],
with half as many it lost by 50 [-76, -25], in 600 games each. Between the two, by
interpolation, it breaks even at 0.59 times the positions. The estimate is 1.27 times as many.
In endgames it is only 1.04: there the network is hardly faster.

**On positions never used.** The share kept closed was looked at once, with the finished network. Mean
squared error, of 1, for each evaluation with the scale that suits it best:

| 3,823,609 positions | Mixture trained for | Result of the game | Score of the search |
|---|---|---|---|
| hand-set evaluation | 0.015735 | 0.107414 | 0.006115 |
| network | 0.014816 | 0.103818 | 0.006344 |

The network foretells results better, and follows the scores of the search a little less closely.
Its error is the same as on the share that chose it (0.014827).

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

`H` is the number of sums: 8, 16, 24 or 32. The engine takes the file with
`-DNET_FILE='"weights.h"'`.

How well the finished integers do is told by the engine, not by the trainer:
`netdata evals 8 < positions.bin`, built with the network, writes the value of every
position of a share as 16-bit numbers.

## What was used

The games were made by a version of the engine between 0.2 and 0.3. A later version plays
other games, because it searches differently; the way is the same.

| | |
|---|---|
| Games | 472,000: numbers 0 to 395,999, 400,000 to 439,999, 500,000 to 535,999 |
| Length | 138 half-moves on average |
| Results | White won 179,437, drawn 126,293, Black won 166,270 |
| Positions for training | 30,829,930 |
| Positions to decide when to stop | 3,817,225 |
| Positions kept closed | 3,823,609 |

No other engine played, scored or chose anything here.
