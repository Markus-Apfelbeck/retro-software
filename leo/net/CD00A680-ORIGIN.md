# LEO for the Commodore 64: where its network comes from
29 December 2026, from the records of the work. Network file: 13,418 bytes, sha256 `cd00a68069a1302d8fef5d12671196623facbfc6982b6c57ed424f88d426be00`. **M** = measured.

**In short.** The network was first taught by the scores of Stockfish 19 on positions from games of CalcSim's own programs. Then it was improved by 600,000 pairs of games of LEO against itself. No score of any other program taught it.

## What it is
A small evaluation network for a 1 MHz machine: 768 inputs (which man stands where), 16 sums, one curve of 33 points for all of them, whole numbers in single bytes. The plain worth of the men and a bonus for the side to move are in the program, not in this file.

## Step 1: the network before it (`ab337b8d…`)
- **Teacher:** Stockfish 19 alone, 5,000 nodes a position. Only the finished program was asked for its scores; none of its code and no part of its network is in this one.
- **Positions:** 5,256,909, from 500,000 games of Simon, another program of the CalcSim family, against itself. It was an early state of Simon with a network of its own, at 5,000 nodes a move. The games began with 8 or 9 random moves by the two sides together, kept if Simon saw neither side more than a pawn and a half ahead; no opening book was used.
- **Which positions:** taken at random from the quiet ones: no check, and neither a capture nor a promotion as the best move. Mates and scores of 15 pawns and more were left out.
- **What was learnt:** Stockfish's score alone. How the game ended had no share.
- **A check:** 653,026 more positions were held back, only to measure the network's error.
- The training began from random numbers.

## Step 2: improved by games
- **84 numbers could move,** each a direction for many weights at once: 16 start values, 32 points of the curve, its size, and 35 directions in the first layer.
- **Eight of the 35 were lessons:** the network was taught a little further, one time with the same positions again, seven times with others beside them, such as its own games, few men, many men, or kings on opposite wings. **The teacher was again Stockfish 19 alone, 5,000 nodes;** one lesson also took half of its target from how LEO's own games had ended. The games for the lessons were played by three trial networks of LEO that learnt from the same positions and the same teacher. The other 27 came from the worth of the men and from the results of 16,000 games of the network before it against itself.
- **The games decided how far to go in each direction.** LEO played 600,000 pairs against a slightly changed LEO, and 6,000 more to measure what a change costs. Each pair is one opening with colours exchanged. The lessons brought by far the largest part.
- **Whole step or half?** 24,000 games against Karl, another program of the CalcSim family, favoured the whole one. No other program had a say in this choice.
- **Result:** 6,954 of the 12,288 weights of the first layer changed. The curve now ends at 39 instead of 42, and the network's part of the evaluation is about a tenth smaller.
- **Rounding:** the weights are whole numbers. They were chosen so that the finished network stays as near as possible to the unrounded one: 6.7 hundredths of a pawn on average, against 10.4 with plain rounding (M).

## What it is worth
Against the network before it, **in self-play on fresh openings,** the same clock for both (M, 95 %):

| Test | Pairs | Gain |
|---|---:|---|
| The final, read once | 40,000 | **+33.9 Elo [+31.7, +36.1]** |
| Repeated with a second match program | 10,000 | **+31.0 Elo [+26.7, +35.4]** |

**Correction, 30 December 2026:** both were measured in the C model, on both sides with a search rule that the released program does not yet contain.

**Self-play flatters.** Against other programs the gain was smaller, and the tests did not settle how large it is.

## Checks (M)
- No sum leaves its byte on 36,000 test positions in six classes, most of them made up with many queens. Boards can be constructed on which a sum would leave its byte; none of the test positions is one.
- In searches to depth 4 from 18,000 test boards a sum left its byte in 91 of 26.3 million nodes, all of them from 16 made-up boards with many queens or a whole army of heavy pieces; in 3,000 positions from games: none. On one of the 16 this changed the move, in a position that was lost either way.
- LEO's program for the C64 gives the same value as its model on 2,787 of 2,787 boards.
- Queen, rook or two bishops against the bare king: 100 wins of 100 each, as with the network before. In the other endings and mates tried, the two differ by one position at most.
- Both sides took 14.17 s a move on average in the final; no game averaged above 17.0 s.

## Licence
The network: CC BY 4.0. The program: MIT; it goes back to Peter Jennings' MicroChess of 1976, whose notice stands in the program's LICENSE. The games are those of CalcSim's own programs against themselves; the rows are not published. Stockfish is a program of its authors under the GPL version 3 and is not contained here. Thanks go to them.
