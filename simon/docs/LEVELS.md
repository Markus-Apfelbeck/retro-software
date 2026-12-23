# Playing strength

The setting `level` goes from 0 to 20. A firmware can show the number, the name, or
only the groups.

| Level | Name | Looks at most at | Half-moves ahead | Overlooks a move | Margin | Book, half-moves |
|---|---|---|---|---|---|---|
| 0 | Beginner 1 | 600 positions | 1 | 51 % | 90 | 2 |
| 1 | Beginner 2 | 600 positions | 1 | 43 % | 75 | 2 |
| 2 | Beginner 3 | 600 positions | 1 | 35 % | 60 | 3 |
| 3 | Beginner 4 | 1,000 positions | 2 | 31 % | 50 | 4 |
| 4 | Casual 1 | 1,000 positions | 2 | 27 % | 42 | 4 |
| 5 | Casual 2 | 1,000 positions | 2 | 23 % | 36 | 5 |
| 6 | Casual 3 | 900 positions | 3 | 20 % | 30 | 6 |
| 7 | Casual 4 | 1,400 positions | 3 | 17 % | 26 | 6 |
| 8 | Casual 5 | 2,000 positions | 3 | 14 % | 22 | 8 |
| 9 | Club 1 | 3,000 positions | 4 | 12 % | 18 | 8 |
| 10 | Club 2 | 4,500 positions | 4 | 9 % | 14 | 10 |
| 11 | Club 3 | 6,500 positions | 5 | 7 % | 11 | 10 |
| 12 | Club 4 | 10,000 positions | 5 | 5 % | 8 | 12 |
| 13 | Club 5 | 15,000 positions | 6 | 4 % | 6 | 12 |
| 14 | Strong 1 | 22,000 positions | 7 | 2 % | 4 | 14 |
| 15 | Strong 2 | 32,000 positions | 8 | 1 % | none | 16 |
| 16 | Strong 3 | 50,000 positions | 9 | no | none | 18 |
| 17 | Strong 4 | 75,000 positions | 10 | no | none | 20 |
| 18 | Strong 5 | 120,000 positions | 12 | no | none | 24 |
| 19 | Strong 6 | 200,000 positions | 14 | no | none | 30 |
| 20 | Full strength | no limit | no limit | no | none | all |

`simon_setting(i)->choices` holds the names. They are names, not titles: no level has
been measured against people, and none stands for a rating.

## What makes a level weak

Not random moves. An engine that plays like a master and then gives its queen away is
an unpleasant opponent. A person of modest strength looks only a little ahead and
does not notice some moves on the board, the opponent's replies above all. A level
therefore has

- **a short view:** a cap on positions and on half-moves ahead;
- **oversights:** in each search a certain share of moves is not seen. The same move in
  the same position stays unseen through the whole search, so the mistake is
  consistent, as a person's is. Two things are never overlooked: taking back on the
  square of the last capture, and that the own king is in check;
- **a margin:** all moves whose value lies within so many hundredths of a pawn of the
  best count as equally good, and one of them is played by lot;
- **a little of the opening book:** the last column.

Weak levels also avoid repeating positions, which would otherwise make many of their
games drawn.

Captures and checks at the end of a line are looked at beyond the half-moves in the
table, as long as the cap on positions allows.

## The preset

Level 8 (Casual 5) is a guess at what suits an ordinary person. It will be corrected
when people have played it.

## Time and levels

Up to level 19 a cap ends the search, usually before the time does. On the ESP32 the
caps of the higher levels may take longer than the time allowed; the level then plays
as well as the time permits. With `level` 20 only the limits of the move count.

At a fixed `seed`, with the same positions and without time limits, a level plays the
same moves every time.

## What has been measured, and what not

In first matches between neighbours each level from 1 to 9 beat the one below it, and
level 20 beat level 10 clearly.

**The distances between the levels are provisional.** They are uneven. A table with
more even steps, and the measured distance of each, will follow. Distances measured
between levels of one engine come out larger than they would against other opponents.
