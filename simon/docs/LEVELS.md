# Playing strength

The setting `level` goes from 0 to 20. A firmware can show the number, the name, or
only the groups.

| Level | Name | Looks at most at | Half-moves ahead | Overlooks a move | Margin | Book, half-moves |
|---|---|---|---|---|---|---|
| 0 | Beginner 1 | 600 positions | 1 | 55 % | 100 | 2 |
| 1 | Beginner 2 | 600 positions | 1 | 45 % | 81 | 2 |
| 2 | Beginner 3 | 700 positions | 1 | 36 % | 62 | 3 |
| 3 | Beginner 4 | 900 positions | 2 | 34 % | 56 | 4 |
| 4 | Casual 1 | 1,000 positions | 2 | 29 % | 45 | 4 |
| 5 | Casual 2 | 1,200 positions | 3 | 25 % | 38 | 6 |
| 6 | Casual 3 | 1,700 positions | 3 | 21 % | 31 | 6 |
| 7 | Casual 4 | 2,100 positions | 3 | 18 % | 27 | 7 |
| 8 | Casual 5 | 3,000 positions | 3 | 14 % | 21 | 8 |
| 9 | Club 1 | 4,200 positions | 4 | 12 % | 18 | 9 |
| 10 | Club 2 | 5,900 positions | 5 | 9 % | 13 | 10 |
| 11 | Club 3 | 7,600 positions | 5 | 7 % | 11 | 11 |
| 12 | Club 4 | 9,900 positions | 6 | 5 % | 7 | 12 |
| 13 | Club 5 | 13,100 positions | 6 | 4 % | 3 | 13 |
| 14 | Strong 1 | 16,800 positions | 6 | 2 % | 1 | 15 |
| 15 | Strong 2 | 19,600 positions | 7 | 2 % | none | 17 |
| 16 | Strong 3 | 22,800 positions | 8 | 1 % | none | 18 |
| 17 | Strong 4 | 26,400 positions | no limit | 1 % | none | 19 |
| 18 | Strong 5 | 35,900 positions | no limit | no | none | 23 |
| 19 | Strong 6 | 60,400 positions | no limit | no | none | 40 |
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
| 1 | 153 ± 29 | 153 |
| 2 | 130 ± 25 | 283 |
| 3 | 135 ± 24 | 417 |
| 4 | 122 ± 25 | 539 |
| 5 | 133 ± 24 | 672 |
| 6 | 103 ± 25 | 775 |
| 7 | 136 ± 26 | 912 |
| 8 | 133 ± 26 | 1045 |
| 9 | 133 ± 27 | 1178 |
| 10 | 161 ± 26 | 1339 |
| 11 | 115 ± 26 | 1454 |
| 12 | 153 ± 26 | 1607 |
| 13 | 109 ± 24 | 1716 |
| 14 | 90 ± 25 | 1807 |
| 15 | 130 ± 24 | 1936 |
| 16 | 123 ± 24 | 2060 |
| 17 | 143 ± 23 | 2203 |
| 18 | 152 ± 22 | 2355 |
| 19 | 117 ± 21 | 2471 |
| 20 | 125 ± 24 | 2596 |

The figures are Elo points between levels of Simon, with 95 % intervals. Together level 20 is
2,596 ± 82 above level 0, 130 a step on average. The steps are not quite even: the smallest
is 90, the largest 161, a little more than chance alone would make of even ones. Each level beat
the one below it and the one below that, and none of the intervals reaches zero.

The table holds for the engine with its network. Built with `-DSIMON_NET=0` the engine has the same
rows, but the distances were not measured for it.

**These are not ratings.** Distances measured between levels of one engine come out larger
than they would against other opponents, and no level has been measured against people.

How it was measured: 39 pairings, each level against its neighbour and against the next but
one, 400 games each, 15,600 in all. Every opening is eight or nine legal moves by lot, kept if
Simon itself sees neither side ahead by more than 0.8 pawns, and is played twice with colours
changed. Such openings leave the opening book at once, so it plays no part here. The steps
are the least-squares solution of all 39 results. Level 20 had 114,300 positions a move, an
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
| 0 | 1,253 | 135 | 36 % | 0.1 | 0.1 | 2.8 | 3.8 | 3.7 |
| 1 | 2,367 | 124 | 41 % | 0.5 | 0.2 | 2.0 | 3.6 | 3.2 |
| 2 | 2,348 | 114 | 50 % | 0.3 | 0.1 | 1.6 | 3.4 | 3.0 |
| 3 | 2,530 | 97 | 54 % | 0.1 | 0.2 | 1.3 | 3.0 | 2.7 |
| 4 | 2,609 | 86 | 62 % | 0.2 | 0.1 | 0.9 | 3.1 | 1.9 |
| 5 | 2,682 | 74 | 66 % | 0.1 | 0.1 | 0.8 | 2.6 | 1.9 |
| 6 | 2,624 | 76 | 69 % | 0.1 | 0.1 | 0.8 | 2.6 | 1.8 |
| 7 | 2,571 | 63 | 69 % | 0.1 | 0.2 | 0.7 | 2.2 | 1.7 |
| 8 | 2,828 | 51 | 74 % | 0.1 | 0.1 | 0.3 | 2.0 | 1.2 |
| 9 | 2,902 | 46 | 77 % | 0.0 | 0.1 | 0.7 | 1.4 | 0.9 |
| 10 | 3,050 | 39 | 73 % | 0.1 | 0.1 | 0.4 | 1.2 | 0.8 |
| 11 | 3,225 | 34 | 76 % | 0.0 | 0.1 | 0.3 | 1.1 | 0.6 |
| 12 | 3,928 | 28 | 77 % | 0.0 | 0.1 | 0.3 | 0.8 | 0.6 |
| 13 | 4,452 | 24 | 78 % | 0.0 | 0.1 | 0.2 | 0.7 | 0.5 |
| 14 | 4,617 | 19 | 78 % | 0.0 | 0.1 | 0.1 | 0.6 | 0.3 |
| 15 | 5,364 | 15 | 81 % | 0.0 | 0.1 | 0.1 | 0.3 | 0.3 |
| 16 | 5,976 | 12 | 86 % | 0.0 | 0.0 | 0.1 | 0.2 | 0.2 |
| 17 | 6,533 | 8 | 84 % | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| 18 | 6,560 | 5 | 86 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 19 | 6,641 | 4 | 89 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 20 | 3,526 | 2 | 88 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |

Beginners mostly leave pieces hanging, and the mistakes become fewer from level to level.
At the top the table says little, because the
judge is hardly stronger than the player.

A game of level 5 (White) against level 6, with the judge's remarks. The first eight half-moves
were drawn by lot:

```
1. e4 d6 2. h3 Nc6 3. Na3 e5 4. f3 Nb4 5. Bc4 Qh4+ 6. Kf1 Be7 7. Qe1 Qg5? {capture
missed; Qxe1+ was better} 8. d3 Qh5 9. Qxb4 Bf6 10. c3 b6 11. Nb5 Bh4? {leaves
hanging; Kd7 was better} 12. Nxc7+ Ke7 13. Nxa8 Be6 14. Nc7 Bd7 15. Nb5 Bxb5 16. Bxb5
Kf8? {walks into mate; Nf6 was better} 17. Qxd6+ Ne7 18. Qd8# 1-0
```

## A level that follows the person

With the setting `adapt` on, the firmware reports each result with `simon_game_over`. The level
goes up by one after a win and down by one after a defeat, and by two from the third equal
result in a row on. A draw changes nothing.

`tune/adapt.py` simulates this with even steps of a chosen size. With 130 points a step, a person
six levels away from the preset is met within 1.4 levels on average after five games and within
1.0 after ten. That is a calculation with players of constant strength, not an experiment with
people.
