# Playing strength

The setting `level` goes from 0 to 20. A firmware can show the number, the name, or
only the groups.

| Level | Name | Looks at most at | Half-moves ahead | Overlooks a move | Margin | Book, half-moves |
|---|---|---|---|---|---|---|
| 0 | Beginner 1 | 600 positions | 1 | 55 % | 100 | 2 |
| 1 | Beginner 2 | 600 positions | 1 | 46 % | 84 | 2 |
| 2 | Beginner 3 | 600 positions | 1 | 35 % | 62 | 3 |
| 3 | Beginner 4 | 900 positions | 2 | 34 % | 55 | 4 |
| 4 | Casual 1 | 1,000 positions | 2 | 28 % | 44 | 4 |
| 5 | Casual 2 | 1,200 positions | 3 | 23 % | 36 | 6 |
| 6 | Casual 3 | 1,800 positions | 3 | 21 % | 31 | 6 |
| 7 | Casual 4 | 2,200 positions | 3 | 16 % | 25 | 7 |
| 8 | Casual 5 | 3,000 positions | 3 | 14 % | 21 | 8 |
| 9 | Club 1 | 4,100 positions | 4 | 12 % | 18 | 9 |
| 10 | Club 2 | 6,000 positions | 5 | 9 % | 13 | 10 |
| 11 | Club 3 | 7,400 positions | 5 | 7 % | 11 | 11 |
| 12 | Club 4 | 9,500 positions | 6 | 5 % | 8 | 12 |
| 13 | Club 5 | 11,900 positions | 6 | 4 % | 5 | 13 |
| 14 | Strong 1 | 14,600 positions | 6 | 3 % | 2 | 15 |
| 15 | Strong 2 | 18,000 positions | 7 | 2 % | none | 16 |
| 16 | Strong 3 | 22,200 positions | 8 | 1 % | none | 18 |
| 17 | Strong 4 | 26,200 positions | no limit | 0.4 % | none | 19 |
| 18 | Strong 5 | 33,200 positions | no limit | no | none | 21 |
| 19 | Strong 6 | 53,300 positions | no limit | no | none | 27 |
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

## How far apart

| Level | Above the level below | Above level 0 |
|---|---|---|
| 0 | | 0 |
| 1 | 72 ± 26 | 72 |
| 2 | 131 ± 25 | 203 |
| 3 | 117 ± 24 | 320 |
| 4 | 130 ± 24 | 450 |
| 5 | 138 ± 26 | 588 |
| 6 | 113 ± 24 | 702 |
| 7 | 114 ± 24 | 816 |
| 8 | 94 ± 24 | 910 |
| 9 | 102 ± 24 | 1012 |
| 10 | 160 ± 26 | 1172 |
| 11 | 90 ± 26 | 1262 |
| 12 | 147 ± 26 | 1409 |
| 13 | 101 ± 24 | 1510 |
| 14 | 67 ± 24 | 1577 |
| 15 | 189 ± 26 | 1766 |
| 16 | 112 ± 24 | 1877 |
| 17 | 134 ± 23 | 2011 |
| 18 | 105 ± 21 | 2117 |
| 19 | 97 ± 21 | 2213 |
| 20 | 113 ± 23 | 2327 |

The figures are Elo points between levels of Simon, with 95 % intervals. Together level 20 is
2,327 ± 79 above level 0, 116 a step on average. The steps are not quite even: the smallest
is 67, the largest 189, and the differences are larger than chance explains. Each level beat
the one below it and the one below that, and none of the intervals reaches zero.

**These are not ratings.** Distances measured between levels of one engine come out larger
than they would against other opponents, and no level has been measured against people.

How it was measured: 39 pairings, each level against its neighbour and against the next but
one, 400 games each, 15,600 in all. Every opening is eight or nine legal moves by lot, kept if
Simon itself sees neither side ahead by more than 0.8 pawns, and is played twice with colours
changed. Such openings leave the opening book at once, so it plays no part here. The steps
are the least-squares solution of all 39 results. Level 20 had 90,000 positions a move, an
estimate of what an ESP32 looks at in three seconds of the middle game; with more time, or on a
faster processor, the last step is different. No clock was running, so the
engine's rules for its time played no part. `tune/ladder.py` plays and evaluates such a
ladder.

## Which mistakes

The first 60 games of each pairing of neighbours were judged move by move by Simon at full
strength with 40,000 positions a move. A mistake is a move that costs a pawn and a half or
more; moves in games already decided by seven pawns are left out. Mistakes are counted in 40
moves, "given away" is in hundredths of a pawn, and "capture seen" is the share of good captures
on the board that were played.

| Level | Moves judged | Given away per move | Capture seen | Mate missed | Walks into mate | Capture missed | Leaves hanging | Other |
|---|---|---|---|---|---|---|---|---|
| 0 | 1,135 | 133 | 50 % | 0.3 | 0.1 | 1.5 | 4.0 | 4.0 |
| 1 | 2,386 | 138 | 56 % | 0.3 | 0.2 | 1.3 | 4.2 | 4.0 |
| 2 | 2,422 | 116 | 63 % | 0.3 | 0.2 | 1.1 | 3.5 | 3.7 |
| 3 | 2,480 | 104 | 62 % | 0.1 | 0.1 | 1.2 | 3.7 | 2.7 |
| 4 | 2,594 | 88 | 65 % | 0.1 | 0.1 | 1.1 | 3.5 | 2.0 |
| 5 | 2,648 | 77 | 70 % | 0.1 | 0.1 | 0.8 | 3.0 | 1.6 |
| 6 | 2,651 | 71 | 71 % | 0.1 | 0.1 | 0.7 | 2.7 | 1.6 |
| 7 | 2,860 | 62 | 74 % | 0.0 | 0.1 | 0.5 | 2.3 | 1.6 |
| 8 | 2,911 | 60 | 75 % | 0.0 | 0.2 | 0.5 | 2.2 | 1.5 |
| 9 | 3,034 | 48 | 77 % | 0.0 | 0.1 | 0.5 | 1.8 | 1.0 |
| 10 | 3,443 | 38 | 78 % | 0.1 | 0.1 | 0.3 | 1.2 | 1.0 |
| 11 | 3,811 | 37 | 76 % | 0.0 | 0.1 | 0.4 | 1.2 | 0.9 |
| 12 | 3,810 | 28 | 79 % | 0.0 | 0.1 | 0.3 | 0.9 | 0.6 |
| 13 | 4,058 | 24 | 80 % | 0.0 | 0.0 | 0.2 | 0.7 | 0.6 |
| 14 | 4,852 | 20 | 79 % | 0.0 | 0.0 | 0.2 | 0.5 | 0.5 |
| 15 | 5,181 | 13 | 86 % | 0.0 | 0.1 | 0.1 | 0.2 | 0.3 |
| 16 | 5,692 | 12 | 87 % | 0.0 | 0.0 | 0.1 | 0.2 | 0.4 |
| 17 | 5,981 | 6 | 90 % | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| 18 | 6,094 | 4 | 90 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 19 | 6,473 | 3 | 91 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 20 | 3,200 | 2 | 89 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |

Beginners mostly leave pieces hanging, and the mistakes become fewer from level to level.
Levels 0 and 1 do not differ here beyond chance. At the top the table says little, because the
judge is hardly stronger than the player.

A game of level 5 (White) against level 6, with the judge's remarks. The first eight half-moves
were drawn by lot:

```
1. Nf3 Nf6 2. d3 Rg8 3. Be3 b6 4. Kd2 d6 5. Kc1 Nc6 6. Nc3 Nb4 7. Kb1 Rb8 8. a3 Ng4?
{leaves hanging; Nbd5 was better} 9. axb4 Nxe3 10. fxe3 Bb7 11. Rxa7 Qd7 12. Ne4 Qg4
13. Nfd2 g6 14. h3 Qf5 15. g3 e6? {other; d5 was better} 16. Qe1 d5 17. Nc3 Bxb4 18.
Bg2 Qe5 19. Nf3 Qxe3 20. Nxd5 Bxd5 21. Qxb4 Qxe2?? {walks into mate; Rc8 was better}
22. Rf1?? {mate missed; Rxc7 was better} 22... Qxg2 23. Ng5?? {walks into mate; Nd2
was better} 23... Qxf1+ 24. Qe1 Qxe1# 0-1
```
