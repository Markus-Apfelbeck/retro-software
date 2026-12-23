# Playing strength

The setting `level` goes from 0 to 20. A firmware can show the number, the name, or
only the groups.

| Level | Name | Looks at most at | Half-moves ahead | Overlooks a move | Margin | Book, half-moves |
|---|---|---|---|---|---|---|
| 0 | Beginner 1 | 600 positions | 1 | 55 % | 100 | 2 |
| 1 | Beginner 2 | 600 positions | 1 | 42 % | 77 | 2 |
| 2 | Beginner 3 | 700 positions | 1 | 35 % | 60 | 3 |
| 3 | Beginner 4 | 900 positions | 2 | 33 % | 53 | 4 |
| 4 | Casual 1 | 1,000 positions | 2 | 28 % | 43 | 4 |
| 5 | Casual 2 | 1,200 positions | 3 | 24 % | 36 | 6 |
| 6 | Casual 3 | 1,800 positions | 3 | 21 % | 31 | 6 |
| 7 | Casual 4 | 2,200 positions | 3 | 16 % | 25 | 7 |
| 8 | Casual 5 | 3,200 positions | 3 | 14 % | 20 | 8 |
| 9 | Club 1 | 4,500 positions | 4 | 11 % | 17 | 9 |
| 10 | Club 2 | 5,900 positions | 5 | 9 % | 13 | 10 |
| 11 | Club 3 | 7,600 positions | 5 | 7 % | 11 | 11 |
| 12 | Club 4 | 9,300 positions | 6 | 5 % | 8 | 12 |
| 13 | Club 5 | 12,000 positions | 6 | 4 % | 5 | 13 |
| 14 | Strong 1 | 15,500 positions | 6 | 3 % | 1 | 15 |
| 15 | Strong 2 | 17,600 positions | 7 | 2 % | none | 16 |
| 16 | Strong 3 | 21,500 positions | 8 | 1 % | none | 18 |
| 17 | Strong 4 | 25,100 positions | no limit | 1 % | none | 19 |
| 18 | Strong 5 | 31,600 positions | no limit | no | none | 21 |
| 19 | Strong 6 | 52,500 positions | no limit | no | none | 27 |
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
| 1 | 141 ± 27 | 141 |
| 2 | 99 ± 26 | 240 |
| 3 | 154 ± 25 | 395 |
| 4 | 107 ± 25 | 501 |
| 5 | 124 ± 25 | 626 |
| 6 | 106 ± 24 | 731 |
| 7 | 106 ± 24 | 837 |
| 8 | 136 ± 25 | 973 |
| 9 | 112 ± 25 | 1085 |
| 10 | 110 ± 25 | 1195 |
| 11 | 122 ± 26 | 1317 |
| 12 | 117 ± 25 | 1434 |
| 13 | 117 ± 25 | 1552 |
| 14 | 87 ± 24 | 1639 |
| 15 | 137 ± 25 | 1775 |
| 16 | 142 ± 24 | 1918 |
| 17 | 122 ± 22 | 2040 |
| 18 | 145 ± 22 | 2185 |
| 19 | 105 ± 21 | 2290 |
| 20 | 119 ± 23 | 2409 |

The figures are Elo points between levels of Simon, with 95 % intervals. Together level 20 is
2,409 ± 79 above level 0, 120 a step on average. The steps are not quite even: the smallest
is 87, the largest 154, a little more than chance alone would make of even ones. Each level beat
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
| 0 | 1,174 | 124 | 47 % | 0.2 | 0.2 | 1.6 | 3.4 | 3.7 |
| 1 | 2,015 | 120 | 54 % | 0.2 | 0.2 | 1.3 | 3.7 | 3.6 |
| 2 | 1,998 | 124 | 61 % | 0.4 | 0.4 | 1.2 | 4.2 | 3.4 |
| 3 | 2,374 | 97 | 63 % | 0.2 | 0.1 | 1.2 | 3.2 | 2.8 |
| 4 | 2,361 | 94 | 66 % | 0.1 | 0.1 | 1.1 | 3.3 | 2.2 |
| 5 | 2,513 | 80 | 67 % | 0.1 | 0.1 | 1.1 | 2.9 | 2.0 |
| 6 | 2,710 | 73 | 67 % | 0.1 | 0.1 | 0.9 | 2.5 | 1.9 |
| 7 | 2,815 | 64 | 71 % | 0.1 | 0.1 | 0.6 | 2.2 | 1.7 |
| 8 | 2,859 | 58 | 72 % | 0.1 | 0.2 | 0.6 | 2.0 | 1.3 |
| 9 | 2,967 | 49 | 78 % | 0.0 | 0.1 | 0.4 | 1.9 | 1.2 |
| 10 | 3,226 | 43 | 77 % | 0.1 | 0.1 | 0.4 | 1.5 | 0.9 |
| 11 | 3,347 | 41 | 76 % | 0.0 | 0.1 | 0.4 | 1.1 | 1.1 |
| 12 | 3,662 | 28 | 77 % | 0.0 | 0.0 | 0.3 | 0.9 | 0.7 |
| 13 | 4,266 | 24 | 78 % | 0.1 | 0.1 | 0.2 | 0.5 | 0.6 |
| 14 | 4,525 | 23 | 78 % | 0.0 | 0.1 | 0.2 | 0.6 | 0.6 |
| 15 | 5,312 | 18 | 84 % | 0.0 | 0.1 | 0.1 | 0.3 | 0.5 |
| 16 | 6,536 | 12 | 85 % | 0.0 | 0.0 | 0.1 | 0.2 | 0.3 |
| 17 | 6,763 | 8 | 86 % | 0.0 | 0.0 | 0.0 | 0.1 | 0.2 |
| 18 | 6,986 | 6 | 91 % | 0.0 | 0.0 | 0.0 | 0.1 | 0.1 |
| 19 | 6,901 | 4 | 90 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |
| 20 | 3,256 | 3 | 89 % | 0.0 | 0.0 | 0.0 | 0.0 | 0.1 |

Beginners mostly leave pieces hanging, and the mistakes become fewer from level to level.
Levels 0 to 2 do not differ here beyond chance. At the top the table says little, because the
judge is hardly stronger than the player.

A game of level 5 (White) against level 6, with the judge's remarks. The first eight half-moves
were drawn by lot:

```
1. b3 g5 2. a4 h6 3. f3 g4 4. h4 h5 5. Kf2 Nc6 6. e4 Nd4 7. fxg4 Nf6 8. Nf3 Nxg4+ 9.
Kg1 Rg8? {leaves hanging; Bg7 was better} 10. Nxd4 Bg7 11. Bb2? {other; c3 was better}
11... d6? {other; c5 was better} 12. b4? {other; Bc3 was better} 12... c5 13. bxc5
dxc5 14. Bb5+ Bd7 15. Ne2?? {leaves hanging; Ne6 was better} 15... Bxb2 16. Bxd7+ Qxd7
17. Nec3?? {walks into mate; Nbc3 was better} 17... Qd4+ 18. Kf1 Qf2# 0-1
```

## A level that follows the person

With the setting `adapt` on, the firmware reports each result with `simon_game_over`. The level
goes up by one after a win and down by one after a defeat, and by two from the third equal
result in a row on. A draw changes nothing.

`tune/adapt.py` simulates this with even steps of a chosen size. With 120 points a step, a person
six levels away from the preset is met within 1.5 levels on average after five games and within
1.0 after ten. That is a calculation with players of constant strength, not an experiment with
people.
