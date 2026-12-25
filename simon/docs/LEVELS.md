# Playing strength

The setting `level` goes from 0 to 20. A firmware can show the number, the name, or
only the groups.

| Level | Name | Looks at most at | Half-moves ahead | Overlooks a move | Margin | Book, half-moves |
|---|---|---|---|---|---|---|
| 0 | Beginner 1 | 600 positions | 1 | 55 % | 100 | 2 |
| 1 | Beginner 2 | 600 positions | 1 | 45 % | 81 | 2 |
| 2 | Beginner 3 | 700 positions | 1 | 38 % | 65 | 3 |
| 3 | Beginner 4 | 900 positions | 2 | 36 % | 61 | 4 |
| 4 | Casual 1 | 1,000 positions | 2 | 30 % | 48 | 4 |
| 5 | Casual 2 | 1,200 positions | 3 | 27 % | 41 | 6 |
| 6 | Casual 3 | 1,600 positions | 3 | 22 % | 32 | 6 |
| 7 | Casual 4 | 2,100 positions | 3 | 18 % | 27 | 7 |
| 8 | Casual 5 | 2,800 positions | 3 | 14 % | 23 | 8 |
| 9 | Club 1 | 4,000 positions | 4 | 12 % | 19 | 9 |
| 10 | Club 2 | 5,500 positions | 5 | 10 % | 15 | 10 |
| 11 | Club 3 | 7,400 positions | 5 | 7 % | 11 | 11 |
| 12 | Club 4 | 9,100 positions | 6 | 5 % | 8 | 12 |
| 13 | Club 5 | 12,300 positions | 6 | 4 % | 4 | 13 |
| 14 | Strong 1 | 15,400 positions | 7 | 3 % | 1 | 15 |
| 15 | Strong 2 | 17,900 positions | 8 | 2 % | none | 17 |
| 16 | Strong 3 | 20,600 positions | no limit | 2 % | none | 18 |
| 17 | Strong 4 | 27,600 positions | no limit | 1 % | none | 19 |
| 18 | Strong 5 | 35,000 positions | no limit | no | none | 22 |
| 19 | Strong 6 | 60,000 positions | no limit | no | none | 39 |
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
| 1 | 126 ± 15 | 126 |
| 2 | 112 ± 14 | 238 |
| 3 | 131 ± 14 | 370 |
| 4 | 142 ± 14 | 512 |
| 5 | 128 ± 15 | 640 |
| 6 | 147 ± 15 | 787 |
| 7 | 131 ± 15 | 918 |
| 8 | 123 ± 15 | 1041 |
| 9 | 133 ± 15 | 1174 |
| 10 | 129 ± 15 | 1303 |
| 11 | 131 ± 15 | 1434 |
| 12 | 133 ± 15 | 1567 |
| 13 | 114 ± 15 | 1681 |
| 14 | 124 ± 15 | 1805 |
| 15 | 141 ± 15 | 1946 |
| 16 | 128 ± 14 | 2074 |
| 17 | 123 ± 13 | 2198 |
| 18 | 137 ± 13 | 2335 |
| 19 | 128 ± 12 | 2463 |
| 20 | 130 ± 13 | 2593 |

The figures are Elo points between levels of Simon, with 95 % intervals. Together level 20 is
2,593 ± 46 above level 0, 130 a step on average. The smallest step is 112, the largest 147, a
difference of 35. Perfectly even steps measured in as many games would show 27 on average, by chance
alone, and 35 or more in one ladder out of ten; so little real unevenness is left, if any. Each level
beat the one below it and the one below that, and none of the intervals comes near zero.

The table holds for the engine with its network. Built with `-DSIMON_NET=0` the engine has the same
rows, but the distances were not measured for it.

**These are not ratings.** Distances measured between levels of one engine come out larger
than they would against other opponents, and no level has been measured against people.

How it was measured: 39 pairings, each level against its neighbour and against the next but
one, 1,200 games each, 46,800 in all. Every opening is eight or nine legal moves by lot, kept if
Simon itself sees neither side ahead by more than 0.8 pawns, and is played twice with colours
changed. Such openings leave the opening book at once, so it plays no part here. The steps
are the least-squares solution of all 39 results. Level 20 had 110,000 positions a move, an
estimate of what an ESP32 looks at in three seconds of the middle game; with more time, or on a
faster processor, the last step is different. No clock was running, so the
engine's rules for its time played no part. `tune/ladder.py` plays and evaluates such a
ladder.

The rows were set with the help of earlier ladders, about 130,000 games between levels in all,
and were fixed before this one began. It used openings that no earlier match had, and only its games
count here: a ladder that had also helped to set the rows would flatter them.

## Which mistakes

The first 60 games of each pairing of neighbours were judged move by move by Simon at full
strength with 40,000 positions a move. A mistake is a move that costs a pawn and a half or
more; moves in games already decided by seven pawns are left out. Mistakes are counted in 40
moves, "given away" is in hundredths of a pawn, and "capture seen" is the share of good captures
on the board that were played.

| Level | Moves judged | Given away per move | Capture seen | Mate missed | Walks into mate | Capture missed | Leaves hanging | Other |
|---|---|---|---|---|---|---|---|---|
| 0 | 1,352 | 124 | 45 % | 0.3 | 0.3 | 2.3 | 3.4 | 3.0 |
| 1 | 2,560 | 116 | 43 % | 0.6 | 0.2 | 1.4 | 3.5 | 2.8 |
| 2 | 2,487 | 109 | 55 % | 0.4 | 0.3 | 1.1 | 3.7 | 2.5 |
| 3 | 2,555 | 96 | 51 % | 0.1 | 0.3 | 1.3 | 2.9 | 2.3 |
| 4 | 2,525 | 86 | 60 % | 0.2 | 0.1 | 0.9 | 2.9 | 2.0 |
| 5 | 2,458 | 82 | 61 % | 0.1 | 0.1 | 1.0 | 2.8 | 2.0 |
| 6 | 2,560 | 68 | 66 % | 0.1 | 0.2 | 0.8 | 2.2 | 1.6 |
| 7 | 2,916 | 58 | 73 % | 0.2 | 0.1 | 0.6 | 2.1 | 1.5 |
| 8 | 2,933 | 52 | 74 % | 0.1 | 0.1 | 0.6 | 1.6 | 1.2 |
| 9 | 3,085 | 48 | 75 % | 0.1 | 0.1 | 0.5 | 1.6 | 1.1 |
| 10 | 3,458 | 40 | 72 % | 0.0 | 0.1 | 0.6 | 1.3 | 0.9 |
| 11 | 3,464 | 35 | 75 % | 0.1 | 0.1 | 0.4 | 1.1 | 0.7 |
| 12 | 3,620 | 29 | 77 % | 0.1 | 0.0 | 0.2 | 0.9 | 0.7 |
| 13 | 3,863 | 25 | 78 % | 0.0 | 0.1 | 0.2 | 0.7 | 0.6 |
| 14 | 4,491 | 21 | 81 % | 0.0 | 0.1 | 0.2 | 0.6 | 0.5 |
| 15 | 5,164 | 15 | 84 % | 0.0 | 0.0 | 0.1 | 0.4 | 0.3 |
| 16 | 5,922 | 12 | 84 % | 0.0 | 0.0 | 0.1 | 0.3 | 0.2 |
| 17 | 6,184 | 8 | 88 % | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| 18 | 6,470 | 6 | 85 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 19 | 6,921 | 4 | 90 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 20 | 3,419 | 3 | 90 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |

Beginners mostly leave pieces hanging, and the mistakes become fewer from level to level.
At the top the table says little, because the
judge is hardly stronger than the player.

A game of level 5 (White) against level 6, with the judge's remarks. The first nine half-moves
were drawn by lot:

```
1. c4 f5 2. b4 Kf7 3. e3 Nc6 4. Qh5+ Kf6 5. d4 Nxb4 6. Bd2? {other; Qd1 was better} 6...
Nc2+ 7. Ke2 Nxa1 8. Kd1 g6 9. Qe2 Kf7 10. Nf3 e6 11. d5 exd5 12. Ne5+ Kg7 13. Ba5 Qe7
14. Qb2 Nf6 15. Bxc7? {capture missed; Qxa1 was better} 15... d6 16. Nf3 Qxc7 17. Bd3
dxc4 18. Na3? {leaves hanging; Be2 was better} 18... cxd3 19. Qxa1 Bd7 20. Kd2 Rc8 21.
Rd1 Be7 22. Nb1 Rhe8 23. Nh4 Qc2+ 24. Ke1 Qe2# 0-1
```

## A level that follows the person

With the setting `adapt` on, the firmware reports each result with `simon_game_over`. The level
goes up by one after a win and down by one after a defeat, and by two from the third equal
result in a row on. A draw changes nothing.

`tune/adapt.py` simulates this with even steps of a chosen size. With 130 points a step, a person
six levels away from the preset is met within 1.4 levels on average after five games and within
1.0 after ten. That is a calculation with players of constant strength, not an experiment with
people.
