# Willi: networks for the 68000: Commodore Amiga 500

180 files, 158 trainings. Teachers besides the results of games: 41 Rebel 17 together with or beside Stockfish 19, 90 Stockfish 19 alone, 27 the engine family's own search.

Networks with a link are here. All others are in the archive `networks-willi.tar.gz` of the release, under the folder names of this page. `-` stands for what is not known. "Error" is the lowest error on rows the training did not learn from; errors of different groups use different rows and scales and cannot be compared. "Trainer" names the program in `training/trainers/`; *variant, not included*: the network was made with another version of these programs, which is not published yet.

## Games

Elo of the first network against the second, with the 95 % interval by pairs of games. *Too short*: the interval holds 0 and is wider than 20 Elo, so the match says nothing.

**How to read this table.** Most rows are screens of 2,000 games in which the engine plays itself. They were run to choose what goes on, so a single figure here is not a measured gain in strength, and the networks that were kept tend to look better than they are. (Corrected on 29 December 2026: 19 of these matches, won and lost, were missing before, and one row had no number of games.)

| Network | Against | Games | Elo | Played at | |
|---|---|---:|---|---|---|
| held-32q32-1 (32 sums) | held-16q32-3 (16 sums) | 2,000 | +88.2 [+74.2, +102.5] | equal 68000 time |  |
| 8bit-16-3 (16 sums) | the evaluation set by hand | 2,000 | +120.9 [+106.7, +135.4] | equal 68000 time |  |
| Karl's 16 sums, seed 1 (sums of 16 bits) | the evaluation set by hand | 2,500 | +116.5 [+103.8, +129.4] | charged 10 % more clocks a node, before the 68000 routine was written |  |
| held-16q32-3, output 15 % larger | itself | 2,000 | -0.3 [-13.8, +13.1] | equal nodes | too short |
| sf-32q32-1-0.7 | held-32q32-1 | 2,000 | +10.6 [-2.6, +23.9] | equal nodes | too short |
| sf-32q32-1-0.9 | held-32q32-1 | 2,000 | -1.6 [-15.0, +11.9] | equal nodes | too short |
| sq-32q48-2 (squared sums) | held-32q32-1 | 2,000 | +20.5 [+7.4, +33.7] | equal 68000 time |  |
| sf-16q32-3-0.9 | its own start | 2,000 | +20.2 [+6.4, +34.0] | equal 68000 time |  |
| sf-sq-32q48-2-0.9 | held-32q32-1 | 2,000 | +40.0 [+26.4, +53.7] | equal 68000 time; squared sums and scores by Stockfish 19 together |  |
| sf-sq-32q48-2-0.5 | sf-sq-32q48-2-0.9 | 2,000 | +13.7 [+0.5, +27.0] | equal nodes |  |
| sf-sq-32q48-2-0.7 | sf-sq-32q48-2-0.9 | 2,000 | -0.2 [-13.6, +13.3] | equal nodes | too short |
| wide-64q48s-1 (64 sums) | sq-32q48-2 (32 sums) | 2,000 | +24.4 [+11.0, +37.8] | equal 68000 time |  |
| sf-wide-64q48s-1-0.7 (64 sums) | sf-sq-32q48-2-0.9 (32 sums) | 2,000 | +50.4 [+37.5, +63.4] | equal 68000 time |  |
| sf-wide-64q48s-1-0.3 | 1-0.7 | 2,000 | -24.9 [-37.9, -11.9] | equal 68000 time |  |
| sf-wide-64q48s-1-0.5 | 1-0.7 | 2,000 | -10.9 [-23.9, +2.0] | equal 68000 time | too short |
| sf-wide-64q48s-1-0.7b | 1-0.7 | 2,000 | +17.0 [+3.8, +30.4] | equal 68000 time |  |
| sf-wide-64q48s-2-0.7b | 1-0.7 | 2,000 | +7.8 [-5.0, +20.7] | equal 68000 time | too short |
| sf-wide-64q48s-1-0.8b (release 2026.10) | 1-0.7b | 2,000 | +17.0 [+4.1, +30.1] | equal 68000 time |  |
| sf-wide-64q48s-2-0.8b | 1-0.8b | 2,000 | -10.4 [-23.4, +2.5] | equal 68000 time | too short |
| sf-wide-64q48s-1-0.9b | 1-0.8b | 2,000 | -9.0 [-21.9, +3.8] | equal 68000 time | too short |
| sf-wide-64q48s-1-0.8c | 1-0.8b | 2,000 | +8.7 [-3.8, +21.2] | equal 68000 time | too short |
| sf-wide-64q48s-2-0.8c (release 2026.11) | 1-0.8b | 2,000; 2,000; 8,000 | +20.7 [+7.7, +33.8]; +11.5 [-1.6, +24.6]; +13.9 [+7.5, +20.4] | first, confirmation, equal nodes |  |
| the program 2026.11 | the program 2026.10 | 5,000 | +23.0 [+14.7, +31.2] | by the clock; new pruning constants too, not the network alone |  |
| sf-wide-64q48s-1-0.8d | 1-0.8b | 2,000 | -5.7 [-18.3, +6.8] | equal 68000 time | too short |
| sf-wide-64q48s-2-0.8d | 1-0.8b | 2,000 | -5.9 [-18.9, +7.1] | equal 68000 time | too short |
| sf-wide-64q48s-1-0.8e | 1-0.8b | 2,000 | +1.4 [-11.3, +14.1] | equal 68000 time | too short |
| sf-wide-64q48s-2-0.8e | 1-0.8b | 2,000; 2,000 | +20.2 [+7.0, +33.4]; +1.9 [-10.9, +14.8] | first, confirmation |  |
| m-k48-sf-1 (48 sums, mirrored, two king zones) | 1-0.8b | 4,000 | +2.6 [-6.8, +12.0] | equal nodes; a node of it takes about 3 % fewer clocks, not in the figure |  |
| d64-mix-2 of two-teachers-2, its finished file | 1-0.8b | 4,000 | +1.6 [-7.2, +10.4] | equal nodes |  |
| m64-s1 (64 sums, mirrored) | 2-0.8c | 8,000 | -8.4 [-15.0, -1.9] | equal 68000 time; see the note |  |
| z48-s1 (48 sums, mirrored, two king zones) | 2-0.8c | 8,000 | -26.2 [-32.8, -19.6] | equal 68000 time; see the note |  |
| k-a10 | network of 26 December | 8,000 | -32.1 [-38.4, -25.9] | modelled clocks |  |
| m-e5 | the same | 8,000 | -4.2 [-10.4, +2.1] | modelled clocks |  |
| c-3z | the same | 8,000 | -2.4 [-8.8, +3.9] | modelled clocks |  |
| c-4z | the same | 8,000 | -0.1 [-6.4, +6.2] | modelled clocks |  |
| z-6 | the same | 8,000 | -5.5 [-11.8, +0.8] | modelled clocks |  |
| z-3t | the same | 8,000 | +2.3 [-3.9, +8.6] | modelled clocks |  |
| j-4 | the same | 8,000 | -18.8 [-25.1, -12.5] | modelled clocks |  |
| N1-r2 | the same | 8,000; 16,000 | +5.1 [-1.1, +11.4]; +1.9 [-2.5, +6.3] as N1-r2m | screen, final |  |
| Q1-r2s | the same | 8,000 | -9.9 [-16.1, -3.8] | modelled clocks |  |
| Q3-r2s | the same | 8,000 | -12.4 [-18.5, -6.3] | modelled clocks |  |
| Nmean7 | the same | 8,000 | -0.3 [-6.5, +5.9] | modelled clocks |  |
| NmeanAll | the same | 8,000 | 0.0 [-6.2, +6.2] | modelled clocks |  |
| tb-8 (constant 8 lower) | the same | 16,000 | +3.8 [-0.6, +8.2] | final |  |

**Note on m64-s1 and z48-s1.** These two matches do not measure the shape alone. Both networks were trained by another recipe than 2-0.8c, one seed each, and the plain network of their own recipe, p64-s1, did not play them. m64-s1 was charged 5.1 % fewer clocks for the whole game, the price of its end game; in the middle game a node cost it 2.4 % more. z48-s1 was charged 5.0 % fewer in the same way, though its middle game was 4.4 % cheaper. Both had a smaller error than p64-s1 (0.013889 and 0.013901 against 0.014285).

## first

Trained on 23 and 24 December from games of the project's own engines. `held`, `sq`, `wide`, `8bit`, `try`: own search and results; with `sf`: Stockfish 19's scores and results. In a name 16q32: 16 sums, a clip of 32 units; the number after it is the seed, for sf-wide the first step's; 0.8: the score's part of the target; the last letter: another set of rows.

**Known fault: with several queens on the board a sum can leave its byte.** Each hidden sum of a side is one byte. With extra queens a sum can pass its end and wrap round, and the network's value is then wrong. Counted for `sf-wide-64q48s-2-0.8c.h`, the network of 2026.11, on 5,000 made-up boards of each kind: a sum leaves its byte with two queens on one side in 5.6 %, with three in 14.5 %, with two on each side in 2.4 %, with five on one side in 84.2 %. Boards on which one side leads by so much that the program does not ask the network are counted here too.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| 8bit-16-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| 8bit-16-4.h | training | 16 sums | own search + results | own games | nettrain8 | 4 | - | - | - | - |
| 8bit-32-1.h | training | 32 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| 8bit-32-2.h | training | 32 sums | own search + results | own games | nettrain8 | 2 | - | - | - | - |
| 8bit-32-3.h | training | 32 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| held-16q24-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| held-16q32-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| held-16q48-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| held-32q32-1.h | training | 32 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| held-32q48-1.h | training | 32 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| held-32q48-2.h | training | 32 sums | own search + results | own games | nettrain8 | 2 | - | - | - | - |
| sf-16q32-3-0.7.h | training | 16 sums | Stockfish 19 + results | own games | nettrain8 | 3 | - | - | - | - |
| sf-16q32-3-0.9.h | training | 16 sums | Stockfish 19 + results | own games | nettrain8 | 3 | - | - | - | - |
| sf-16q32-3-1.0.h | training | 16 sums | Stockfish 19 + results | own games | nettrain8 | 3 | - | - | - | - |
| sf-32q32-1-0.7.h | training | 32 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 24 | 0.020304 | yes, on the rows | - |
| sf-32q32-1-0.9.h | training | 32 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 21 | 0.014032 | yes, on the rows | - |
| sf-32q32-1-1.0.h | training | 32 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 25 | 0.013499 | yes, on the rows | - |
| sf-sq-32q48-2-0.5.h | training | 32 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 38 | 0.033150 | yes, on the rows | - |
| sf-sq-32q48-2-0.7.h | training | 32 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 21 | 0.019908 | yes, on the rows | - |
| sf-sq-32q48-2-0.9.h | training | 32 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 27 | 0.013622 | yes, on the rows | - |
| sf-wide-48q48s-1-0.7.h | training | 48 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 21 | 0.019007 | yes, on the rows | - |
| sf-wide-64q48s-1-0.3.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 20 | 0.052632 | yes, on the rows | - |
| sf-wide-64q48s-1-0.5.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.032175 | yes, on the rows | - |
| sf-wide-64q48s-1-0.7.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.018688 | yes, on the rows | - |
| sf-wide-64q48s-1-0.7b.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.017692 | yes, on the rows | - |
| sf-wide-64q48s-1-0.7r1.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.017689 | yes, on the rows | - |
| sf-wide-64q48s-1-0.7r2.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.017661 | yes, on the rows | - |
| [sf-wide-64q48s-1-0.8b.h](first/sf-wide-64q48s-1-0.8b.h) | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.013449 | yes, on the rows | amiga500 2026.10 |
| sf-wide-64q48s-1-0.8c.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 19 | 0.014187 | yes, on the rows | - |
| sf-wide-64q48s-1-0.8d.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 30 | 0.013239 | yes, on the rows | - |
| sf-wide-64q48s-1-0.8e.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 30 | 0.013831 | yes, on the rows | - |
| sf-wide-64q48s-1-0.9.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.012238 | yes, on the rows | - |
| sf-wide-64q48s-1-0.9b.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 30 | 0.011081 | yes, on the rows | - |
| sf-wide-64q48s-2-0.5.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 14 | 0.032261 | yes, on the rows | - |
| sf-wide-64q48s-2-0.7.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 31 | 0.018752 | yes, on the rows | - |
| sf-wide-64q48s-2-0.7b.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 23 | 0.017834 | yes, on the rows | - |
| sf-wide-64q48s-2-0.8b.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 33 | 0.013508 | yes, on the rows | - |
| [sf-wide-64q48s-2-0.8c.h](first/sf-wide-64q48s-2-0.8c.h) | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.014043 | yes, on the rows | amiga500 2026.11 |
| sf-wide-64q48s-2-0.8d.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 40 | 0.013211 | yes, on the rows | - |
| sf-wide-64q48s-2-0.8e.h | training | 64 sums | Stockfish 19 + results | own games | nettrain8 | 1 | 30 | 0.013781 | yes, on the rows | - |
| sq-16q32-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| sq-16q48-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | - | - | - | - |
| sq-16q48-4.h | training | 16 sums | own search + results | own games | nettrain8 | 4 | - | - | - | - |
| sq-32q32-1.h | training | 32 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| sq-32q48-1.h | training | 32 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| sq-32q48-2.h | training | 32 sums | own search + results | own games | nettrain8 | 2 | - | - | - | - |
| try-16.h | training | 16 sums | own search + results | own games | nettrain8 | - | - | - | - | - |
| try-32.h | training | 32 sums | own search + results | own games | nettrain8 | - | - | - | - | - |
| tuned-16-3.h | training | 16 sums | own search + results | own games | nettrain8 | 3 | 8 | 0.015275 | yes, on the rows | - |
| tuned-32-1.h | training | 32 sums | own search + results | own games | nettrain8 | 1 | 8 | 0.014396 | yes, on the rows | - |
| wide-48q32-1.h | training | 48 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| wide-48q48s-1.h | training | 48 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| wide-64q32-1.h | training | 64 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| wide-64q32-2.h | training | 64 sums | own search + results | own games | nettrain8 | 2 | - | - | - | - |
| wide-64q48s-1.h | training | 64 sums | own search + results | own games | nettrain8 | 1 | - | - | - | - |
| wide-64q48s-2.h | training | 64 sums | own search + results | own games | nettrain8 | 2 | - | - | - | - |

## shapes-1

Shapes on the rows of the released network: w64: 64 sums; m: mirrored by the own king's half; z: two king zones; s: two sets of output weights; s2: seed 2. f0, f10, f40: `sf-wide-64q48s-1-0.8b` taught on, with 4,883,299 rows of own games (623,479 more only checked the training); f10 and f40 also with 41,621 rows from games against other programs, each of them 10 and 40 times (7.9 and 25.4 per cent of the rows they learned from). (Corrected on 29 December 2026: before, this text said 10 and 40 per cent, and the table gave "own games, 14.0 M" for all three.)

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| f0.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 5.5 M | variant, not included | 1 | 9 | 0.013446 | yes, on the rows | - |
| f10.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 5.5 M; games against other programs, 41,621 rows, 10 times each | variant, not included | 1 | 7 | 0.013419 | yes, on the rows | - |
| f40.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 5.5 M; games against other programs, 41,621 rows, 40 times each | variant, not included | 1 | 7 | 0.013582 | yes, on the rows | - |
| s2w48mz.net | training | 48 sums, 2 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 2 | 25 | 0.014257 | yes, on the rows | - |
| s2w64.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 2 | 25 | 0.014300 | yes, on the rows | - |
| w32mz.net | training | 32 sums, 2 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014762 | yes, on the rows | - |
| w48.net | training | 48 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014964 | yes, on the rows | - |
| w48m.net | training | 48 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014582 | yes, on the rows | - |
| w48mz.net | training | 48 sums, 2 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014141 | yes, on the rows | - |
| w48mzs.net | training | 48 sums, 2 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014252 | yes, on the rows | - |
| w48s.net | training | 48 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014686 | yes, on the rows | - |
| w64.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014456 | yes, on the rows | - |
| w64m.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014114 | yes, on the rows | - |
| w64mz.net | training | 64 sums, 2 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.013932 | yes, on the rows | - |
| w64s.net | training | 64 sums, 1 tables | Stockfish 19 + results | own games, 14.0 M | variant, not included | 1 | 25 | 0.014302 | yes, on the rows | - |

## shapes-2

Continued trainings: rows out of a search (ask), rows weighted by attacked kings (k64), mirrored (m64), two king zones (z48), nothing new (p64) and others.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| ask-r50.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 22 | 0.018994 | yes, on the rows | - |
| ask-r50h-z.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| ask-r50h.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 39 | 0.018935 | yes, on the rows | - |
| ask-r80.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 22 | 0.021701 | yes, on the rows | - |
| ask-z50h-z.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| ask-z50h.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 17 | 0.019194 | yes, on the rows | - |
| ask-z80-z.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| ask-z80.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 33 | 0.022134 | yes, on the rows | - |
| cl-weighted.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 18 | 0.014233 | yes, on the rows | - |
| fake50.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 3 | 0.014539 | yes, on the rows | - |
| k64-w3.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 9 | 0.016342 | yes, on the rows | - |
| k64-w5.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 18 | 0.017591 | yes, on the rows | - |
| m64-s1.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 43 | 0.013889 | yes, on the rows | - |
| m64-s2.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 2 | 48 | 0.013925 | yes, on the rows | - |
| mw64-s1.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 25 | 0.013899 | yes, on the rows | - |
| p64-s1.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 40 | 0.014285 | yes, on the rows | - |
| p64-s2.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 2 | 38 | 0.014218 | yes, on the rows | - |
| sets64.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| sh-one.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 9 | 0.014386 | yes, on the rows | - |
| sh-sets.net | training | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 17 | 0.014378 | yes, on the rows | - |
| today-k.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | 1 | 0.014406 | yes, on the rows | - |
| today-x.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| today64.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| warm64.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| wide96.net | form | 96 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| x-sh-one.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| x-today64.net | form | 64 sums, 1 tables | Stockfish 19 + results | own and ranking games | variant, not included | - | - | - | - | - |
| z48-s1.net | training | 48 sums, 2 tables | Stockfish 19 + results | own and ranking games | variant, not included | 1 | 49 | 0.013901 | yes, on the rows | - |
| z48-s2.net | training | 48 sums, 2 tables | Stockfish 19 + results | own and ranking games | variant, not included | 2 | 36 | 0.014145 | yes, on the rows | - |

## two-teachers-1

sf: Stockfish 19; re: Rebel 17; mix: the mean of both forecasts. d64: 64 sums; k48: 48 sums with two king zones.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| d64-mix-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | sets 0-1, 2.87 M | variant, not included | 1 | 7 | 0.013561 | yes, on the rows | - |
| d64-mix-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | sets 0-1, 2.87 M | variant, not included | 2 | 7 | 0.013525 | yes, on the rows | - |
| d64-re-1.net | training | 64 sums, 1 tables | Rebel 17 | sets 0-1, 2.87 M | variant, not included | 1 | 7 | 0.013359 | yes, on the rows | - |
| d64-re-2.net | training | 64 sums, 1 tables | Rebel 17 | sets 0-1, 2.87 M | variant, not included | 2 | 7 | 0.013360 | yes, on the rows | - |
| d64-sf-1.net | training | 64 sums, 1 tables | Stockfish 19 | sets 0-1, 2.87 M | variant, not included | 1 | 7 | 0.014479 | yes, on the rows | - |
| d64-sf-2.net | training | 64 sums, 1 tables | Stockfish 19 | sets 0-1, 2.87 M | variant, not included | 2 | 7 | 0.014453 | yes, on the rows | - |
| k48-mix-1.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-1, 2.87 M | variant, not included | 1 | 11 | 0.013366 | yes, on the rows | - |
| k48-mix-2.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-1, 2.87 M | variant, not included | 2 | 13 | 0.013485 | yes, on the rows | - |
| k48-re-1.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-1, 2.87 M | variant, not included | 1 | 15 | 0.013169 | yes, on the rows | - |
| k48-re-2.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-1, 2.87 M | variant, not included | 2 | 8 | 0.013302 | yes, on the rows | - |
| k48-sf-1.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-1, 2.87 M | variant, not included | 1 | 7 | 0.014277 | yes, on the rows | - |
| k48-sf-2.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-1, 2.87 M | variant, not included | 2 | 8 | 0.014423 | yes, on the rows | - |

## two-teachers-2

The same with twice as many rows.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| d64-mix-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | sets 0-3, 5.9 M | variant, not included | 1 | 15 | 0.013257 | yes, on the rows | - |
| d64-mix-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | sets 0-3, 5.9 M | variant, not included | 2 | 15 | 0.013246 | yes, on the rows | - |
| d64-re-1.net | training | 64 sums, 1 tables | Rebel 17 | sets 0-3, 5.9 M | variant, not included | 1 | 15 | 0.013048 | yes, on the rows | - |
| d64-re-2.net | training | 64 sums, 1 tables | Rebel 17 | sets 0-3, 5.9 M | variant, not included | 2 | 15 | 0.013077 | yes, on the rows | - |
| d64-sf-1.net | training | 64 sums, 1 tables | Stockfish 19 | sets 0-3, 5.9 M | variant, not included | 1 | 7 | 0.014197 | yes, on the rows | - |
| d64-sf-2.net | training | 64 sums, 1 tables | Stockfish 19 | sets 0-3, 5.9 M | variant, not included | 2 | 11 | 0.014202 | yes, on the rows | - |
| k48-mix-1.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-3, 5.9 M | variant, not included | 1 | 15 | 0.013125 | yes, on the rows | - |
| k48-mix-2.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-3, 5.9 M | variant, not included | 2 | 15 | 0.013265 | yes, on the rows | - |
| k48-re-1.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-3, 5.9 M | variant, not included | 1 | 15 | 0.012953 | yes, on the rows | - |
| k48-re-2.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-3, 5.9 M | variant, not included | 2 | 15 | 0.013066 | yes, on the rows | - |
| k48-sf-1.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-3, 5.9 M | variant, not included | 1 | 15 | 0.014022 | yes, on the rows | - |
| k48-sf-2.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-3, 5.9 M | variant, not included | 2 | 10 | 0.014141 | yes, on the rows | - |

## two-teachers-3

The same from random starts. cut: one kind of rows left out.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| cut-all-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.017123 | yes, on the rows | - |
| cut-all-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 39 | 0.017191 | yes, on the rows | - |
| cut-nobranch-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.016903 | yes, on the rows | - |
| cut-nobranch-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.017726 | yes, on the rows | - |
| cut-noforeign-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.016545 | yes, on the rows | - |
| cut-noforeign-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.016820 | yes, on the rows | - |
| cut-willi-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.016459 | yes, on the rows | - |
| cut-willi-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.017504 | yes, on the rows | - |
| k48-mix-1.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.014839 | yes, on the rows | - |
| k48-mix-2.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.014812 | yes, on the rows | - |
| k48-mix-3.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | sets 0-1, from nothing | variant, not included | 3 | 40 | 0.014818 | yes, on the rows | - |
| k48-re-1.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.014575 | yes, on the rows | - |
| k48-re-2.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-1, from nothing | variant, not included | 2 | 33 | 0.014664 | yes, on the rows | - |
| k48-re-3.net | training | 48 sums, 2 tables | Rebel 17 | sets 0-1, from nothing | variant, not included | 3 | 40 | 0.014603 | yes, on the rows | - |
| k48-sf-1.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-1, from nothing | variant, not included | 1 | 32 | 0.016025 | yes, on the rows | - |
| k48-sf-2.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.015812 | yes, on the rows | - |
| k48-sf-3.net | training | 48 sums, 2 tables | Stockfish 19 | sets 0-1, from nothing | variant, not included | 3 | 40 | 0.015737 | yes, on the rows | - |
| w64-mix-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 39 | 0.015185 | yes, on the rows | - |
| w64-mix-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.014780 | yes, on the rows | - |
| w64-mix-3.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 3 | 40 | 0.014957 | yes, on the rows | - |
| w64-re-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.014688 | yes, on the rows | - |
| w64-re-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 40 | 0.014643 | yes, on the rows | - |
| w64-re-3.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 3 | 40 | 0.014849 | yes, on the rows | - |
| w64-sf-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 1 | 40 | 0.015814 | yes, on the rows | - |
| w64-sf-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 2 | 31 | 0.016015 | yes, on the rows | - |
| w64-sf-3.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 (check) | sets 0-1, from nothing | variant, not included | 3 | 40 | 0.016056 | yes, on the rows | - |
| [disk.net](two-teachers-3/disk.net) | form | 64 sums, 1 tables | Stockfish 19 + results | the released 1-0.8b as floats | variant, not included | - | - | - | - | amiga500 2026.10 |

## two-teachers-2-continued

Three networks of two-teachers-2, taught on for three epochs with a stronger pull, so that every sum fits its byte.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| m-k48-mix-1.net | training | 48 sums, 2 tables | Stockfish 19 + Rebel 17 | as two-teachers-2, three epochs more with a stronger pull into the byte | variant, not included | 1 | - | - | - | - |
| m-k48-re-1.net | training | 48 sums, 2 tables | Rebel 17 | as two-teachers-2, three epochs more with a stronger pull into the byte | variant, not included | 1 | - | - | - | - |
| m-k48-sf-1.net | training | 48 sums, 2 tables | Stockfish 19 | as two-teachers-2, three epochs more with a stronger pull into the byte | variant, not included | 1 | - | - | - | - |

## search-rows

Two million old rows and 500,000 positions a search had asked about.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| c-3.h | training | 64 sums | Stockfish 19 | 2 M old + 500,000 search rows | variant, not included | 1 | 21 | 0.017821 | yes, on the rows | - |
| c-4.h | training | 64 sums | Stockfish 19 | 2 M old + 500,000 search rows | variant, not included | 1 | 15 | 0.017807 | yes, on the rows | - |

## played-26-december

Networks of 26 December that played. `.start` is the same network as whole numbers in the trainer's order. N…mean: means of several trainings. `base.h` is `sf-wide-64q48s-2-0.8c.h` of the group "first", packed again: trained on 24 December, on own games only. (Corrected on 29 December 2026: before, its entry gave the rows of 26 December.)

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| N1-r2.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | nettrain-families | 2 | 3 | 0.569249 | yes, on the rows | - |
| N1-r2m.h | mean | 64 sums | Stockfish 19 | families, search and own rows of 26 December | - | - | - | - | - | - |
| Nmean7.h | mean | 64 sums | Stockfish 19 | families, search and own rows of 26 December | - | - | - | - | - | - |
| NmeanAll.h | mean | 64 sums | Stockfish 19 | families, search and own rows of 26 December | - | - | - | - | - | - |
| Q1-r2s.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | nettrain-families | 2 | 4 | 0.456779 | yes, on the rows | - |
| Q3-r2s.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | nettrain-families | 2 | 4 | 0.454972 | yes, on the rows | - |
| [base.h](played-26-december/base.h) | form | 64 sums | Stockfish 19 + results | own games | nettrain8 | - | - | - | - | amiga500 2026.11 |
| j-4.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | nettrain-families | 2 | 20 | - | yes, on the rows | - |
| k-a10.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | variant, not included | 1 | 15 | 0.017877 | yes, on the rows | - |
| m-e5.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | variant, not included | 1 | 12 | 0.015471 | yes, on the rows | - |
| z-3t.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | variant, not included | 1 | 17 | 0.017845 | yes, on the rows | - |
| z-6.h | training | 64 sums | Stockfish 19 | families, search and own rows of 26 December | variant, not included | 1 | 40 | 0.019456 | yes, on the rows | - |

## teacher-trial-s

Six seeds of one recipe on 5,474,999 rows with the byte cure (tt-S), and the same with the zero put right (tt-Sz).

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| tt-S-1.h | training | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 1 | 36 | 0.019644 | yes, on the rows | - |
| tt-S-2.h | training | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 2 | 36 | 0.019663 | yes, on the rows | - |
| tt-S-3.h | training | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 3 | 36 | 0.019663 | yes, on the rows | - |
| tt-S-4.h | training | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 4 | 36 | 0.019629 | yes, on the rows | - |
| tt-S-5.h | training | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 5 | 36 | 0.019612 | yes, on the rows | - |
| tt-S-6.h | training | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 6 | 36 | 0.019640 | yes, on the rows | - |
| tt-Sz-1.h | form | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 1 | - | - | - | - |
| tt-Sz-2.h | form | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 2 | - | - | - | - |
| tt-Sz-3.h | form | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 3 | - | - | - | - |
| tt-Sz-4.h | form | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 4 | - | - | - | - |
| tt-Sz-5.h | form | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 5 | - | - | - | - |
| tt-Sz-6.h | form | 64 sums | Stockfish 19 + results | teacher-b, 5,474,999 | variant, not included | 6 | - | - | - | - |
