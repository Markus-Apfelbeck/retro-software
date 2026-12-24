# Playing strength

The setting `level` goes from 0 to 20. A firmware can show the number, the name, or
only the groups.

| Level | Name | Looks at most at | Half-moves ahead | Overlooks a move | Margin | Book, half-moves |
|---|---|---|---|---|---|---|
| 0 | Beginner 1 | 600 positions | 1 | 55 % | 100 | 2 |
| 1 | Beginner 2 | 600 positions | 1 | 46 % | 84 | 2 |
| 2 | Beginner 3 | 700 positions | 1 | 38 % | 66 | 3 |
| 3 | Beginner 4 | 900 positions | 2 | 35 % | 59 | 4 |
| 4 | Casual 1 | 1,000 positions | 2 | 29 % | 47 | 4 |
| 5 | Casual 2 | 1,200 positions | 3 | 26 % | 39 | 6 |
| 6 | Casual 3 | 1,600 positions | 3 | 23 % | 33 | 6 |
| 7 | Casual 4 | 2,000 positions | 3 | 19 % | 28 | 7 |
| 8 | Casual 5 | 2,700 positions | 3 | 15 % | 23 | 8 |
| 9 | Club 1 | 3,800 positions | 4 | 12 % | 19 | 9 |
| 10 | Club 2 | 5,600 positions | 5 | 10 % | 14 | 10 |
| 11 | Club 3 | 7,200 positions | 5 | 7 % | 11 | 11 |
| 12 | Club 4 | 8,900 positions | 6 | 6 % | 8 | 12 |
| 13 | Club 5 | 12,100 positions | 6 | 4 % | 4 | 13 |
| 14 | Strong 1 | 17,000 positions | 6 | 2 % | 1 | 15 |
| 15 | Strong 2 | 19,500 positions | 7 | 2 % | none | 17 |
| 16 | Strong 3 | 23,300 positions | 8 | 1 % | none | 18 |
| 17 | Strong 4 | 26,200 positions | no limit | 1 % | none | 19 |
| 18 | Strong 5 | 33,100 positions | no limit | no | none | 22 |
| 19 | Strong 6 | 58,800 positions | no limit | no | none | 39 |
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
| 1 | 121 ± 27 | 121 |
| 2 | 127 ± 25 | 248 |
| 3 | 171 ± 26 | 419 |
| 4 | 123 ± 25 | 542 |
| 5 | 144 ± 26 | 686 |
| 6 | 88 ± 24 | 774 |
| 7 | 123 ± 25 | 897 |
| 8 | 172 ± 28 | 1069 |
| 9 | 111 ± 26 | 1180 |
| 10 | 137 ± 26 | 1317 |
| 11 | 138 ± 25 | 1454 |
| 12 | 116 ± 26 | 1570 |
| 13 | 143 ± 25 | 1713 |
| 14 | 121 ± 25 | 1834 |
| 15 | 178 ± 27 | 2012 |
| 16 | 80 ± 23 | 2092 |
| 17 | 151 ± 23 | 2242 |
| 18 | 144 ± 22 | 2387 |
| 19 | 144 ± 21 | 2530 |
| 20 | 138 ± 23 | 2668 |

The figures are Elo points between levels of Simon, with 95 % intervals. Together level 20 is
2,668 ± 82 above level 0, 133 a step on average. The steps are not quite even: the smallest
is 80, the largest 178, clearly more than chance alone would make of even ones. Each level beat
the one below it and the one below that, and none of the intervals reaches zero.

The table holds for the engine with its network. Built with `-DSIMON_NET=0` the engine has the same
rows, but the distances were not measured for it.

**These are not ratings.** Distances measured between levels of one engine come out larger
than they would against other opponents, and no level has been measured against people.

How it was measured: 39 pairings, each level against its neighbour and against the next but
one, 400 games each, 15,600 in all. Every opening is eight or nine legal moves by lot, kept if
Simon itself sees neither side ahead by more than 0.8 pawns, and is played twice with colours
changed. Such openings leave the opening book at once, so it plays no part here. The steps
are the least-squares solution of all 39 results. Level 20 had 110,000 positions a move, an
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
| 0 | 1,168 | 154 | 32 % | 0.6 | 0.4 | 2.9 | 3.8 | 3.8 |
| 1 | 2,224 | 133 | 43 % | 0.3 | 0.3 | 2.0 | 3.6 | 3.5 |
| 2 | 2,136 | 115 | 45 % | 0.4 | 0.3 | 1.7 | 3.5 | 2.8 |
| 3 | 2,176 | 93 | 53 % | 0.2 | 0.1 | 1.3 | 3.1 | 2.3 |
| 4 | 2,332 | 82 | 63 % | 0.1 | 0.2 | 1.0 | 2.9 | 1.9 |
| 5 | 2,345 | 73 | 63 % | 0.0 | 0.1 | 1.1 | 2.7 | 1.4 |
| 6 | 2,380 | 71 | 66 % | 0.1 | 0.1 | 0.7 | 2.8 | 1.4 |
| 7 | 2,597 | 61 | 72 % | 0.1 | 0.1 | 0.6 | 2.3 | 1.3 |
| 8 | 2,775 | 51 | 71 % | 0.1 | 0.2 | 0.6 | 1.8 | 1.1 |
| 9 | 2,929 | 50 | 76 % | 0.1 | 0.2 | 0.7 | 1.5 | 1.0 |
| 10 | 2,898 | 42 | 74 % | 0.0 | 0.1 | 0.4 | 1.4 | 0.9 |
| 11 | 3,115 | 32 | 77 % | 0.0 | 0.1 | 0.3 | 0.9 | 0.7 |
| 12 | 3,315 | 29 | 78 % | 0.0 | 0.1 | 0.3 | 0.8 | 0.6 |
| 13 | 3,722 | 27 | 74 % | 0.0 | 0.1 | 0.4 | 0.6 | 0.5 |
| 14 | 4,550 | 22 | 80 % | 0.1 | 0.1 | 0.1 | 0.5 | 0.6 |
| 15 | 5,286 | 15 | 85 % | 0.0 | 0.0 | 0.1 | 0.3 | 0.3 |
| 16 | 5,685 | 13 | 82 % | 0.0 | 0.0 | 0.1 | 0.2 | 0.3 |
| 17 | 5,593 | 9 | 86 % | 0.0 | 0.1 | 0.0 | 0.1 | 0.2 |
| 18 | 6,129 | 7 | 87 % | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| 19 | 6,801 | 4 | 87 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 20 | 3,483 | 4 | 88 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |

Beginners mostly leave pieces hanging, and the mistakes become fewer from level to level.
At the top the table says little, because the
judge is hardly stronger than the player.

A game of level 5 (White) against level 6, with the judge's remarks. The first eight half-moves
were drawn by lot:

```
1. b4 Nh6 2. g4 a5 3. h4 f5 4. c4 Ra7 5. g5 Nf7 6. b5 e6 7. Bb2 d6 8. a3 Bd7 9. Qc2 f4
10. d4 b6 11. Nf3 Be7 12. Nc3 c6 13. Bh3 O-O 14. Rc1 Bc8 15. Nd1 d5 16. bxc6 Nxc6?
{leaves hanging; Rc7 was better} 17. cxd5 Rc7 18. dxc6 Bf6?? {leaves hanging; Qd6 was
better} 19. gxf6 Qd5 20. Qc3 Ba6 21. Rg1 Qb5? {leaves hanging; g6 was better} 22.
Rxg7+ Kh8 23. e4?? {walks into mate; Qc2 was better} 23... Qe2# 0-1
```

## A level that follows the person

With the setting `adapt` on, the firmware reports each result with `simon_game_over`. The level
goes up by one after a win and down by one after a defeat, and by two from the third equal
result in a row on. A draw changes nothing.

`tune/adapt.py` simulates this with even steps of a chosen size. With 133 points a step, a person
six levels away from the preset is met within 1.4 levels on average after five games and within
1.0 after ten. That is a calculation with players of constant strength, not an experiment with
people.
