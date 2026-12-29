# Xaver: networks for the Z80: ZX Spectrum, MSX

234 files, 165 trainings. Teachers besides the results of games: 148 Rebel 17 together with or beside Stockfish 19, 16 Stockfish 19 alone, 1 the engine family's own search.

Networks with a link are here. All others are in the archive `networks-xaver.tar.gz` of the release, under the folder names of this page. `-` stands for what is not known. "Error" is the lowest error on rows the training did not learn from; errors of different groups use different rows and scales and cannot be compared. "Trainer" names the program in `training/trainers/`; *variant, not included*: the network was made with another version of these programs, which is not published yet.

## Games

Elo of the first network against the second, with the 95 % interval by pairs of games. *Too short*: the interval holds 0 and is wider than 20 Elo, so the match says nothing.

| Network | Against | Games | Elo | Played at | |
|---|---|---:|---|---|---|
| Willi's held-32q32-1 (32 sums) | Xaver's own evaluation | 400 pairs less 1 | +164 [+140, +189] | equal nodes |  |
| Willi's 16 sums | the same | 400 pairs less 2 | +92 [+67, +118] | equal nodes |  |
| p0-32-b-1 (release ZX 128K 2026.6; planned for the next MSX version) | the same | 800; 500 | +208.7 [+184.4, +234.9]; +108.3 [+78.5, +139.8] | equal nodes; by the clock v 2026.5 |  |
| p0-16-b-1 | the same | 800 | +140.0 [+117.2, +164.0] | equal nodes |  |
| e4-32-1 | p0-32-b-1 | 4,000 | -4.4 [-14.3, +5.5] | by the clock |  |
| n-1 to n-8 together | p0-32-b-1 | 8,000 | -5.8 [-12.4, +0.9] | equal nodes |  |
| n-1 | p0-32-b-1 | 1,000 | 0.0 [-18.6, +18.6] | equal nodes | too short |
| n-2 | p0-32-b-1 | 1,000 | -9.0 [-28.3, +10.2] | equal nodes | too short |
| n-3 | p0-32-b-1 | 1,000 | -13.9 [-33.4, +5.5] | equal nodes | too short |
| n-4 | p0-32-b-1 | 1,000 | -2.4 [-21.3, +16.5] | equal nodes | too short |
| n-5 | p0-32-b-1 | 1,000 | -23.0 [-42.7, -3.4] | equal nodes |  |
| n-6 | p0-32-b-1 | 1,000 | -13.6 [-33.2, +6.0] | equal nodes | too short |
| n-8 | p0-32-b-1 | 1,000 | -8.0 [-28.6, +12.5] | equal nodes | too short |
| n-7, best of the eight | p0-32-b-1 | 1,000 | +23.7 [+4.4, +43.1] | equal nodes, chosen from eight |  |
| n-7, second look on new lines | p0-32-b-1 | 4,000 | +3.8 [-5.7, +13.4] | equal nodes (3,000) |  |
| m10t1-2 (10 sums, mirrored) | 10 sums, not mirrored | 16,000 | +19.6 [+14.8, +24.5] | final by the clock model |  |
| m12t1-1 (12 sums, mirrored) | the same | 16,000 | +16.5 [+11.6, +21.4] | final by the clock model |  |
| z2k (32 sums, zones, cured) | p0-32-b-1 | 16,000 | +22.1 [+17.1, +27.0] | final by the clock model |  |
| z2 (the same, not cured) | p0-32-b-1 | 16,000 | +25.1 [+20.2, +30.1] | not counted: sums left their byte |  |
| n48z2 (48 sums) | z2k's base | 4,000 | -5.1 [-14.9, +4.7] | at its price |  |
| 64 sums | the same | - | -3.5 [-13.4, +6.4] | at its price |  |
| x, v, r (three ways of teaching won positions) | m10t1-2 | 4,000 each | -10.3 [-19.8, -0.7]; -16.0 [-25.7, -6.3]; -1.4 [-10.9, +8.2] | level starts |  |
| d2b-net8 | the evaluation without it | 2,000 | -52.7 [-67.2, -38.4] | equal nodes |  |
| d2b-net8, middle game only | the same | 2,000 | -6.4 [-20.6, +7.7] | equal nodes | too short |
| d2b-net8, middle game, at most 64 cp | the same | 2,000 | +3.0 [-10.6, +16.5] | equal nodes | too short |
| s1-h4-mg-c64-sf | the same | 2,000 | +11.6 [-2.0, +25.3] | equal nodes | too short |
| s2-h4-mg-c64-qs | the same | 2,000 | +14.1 [+0.4, +27.8] | equal nodes |  |
| b1-h4-mg-c64-qs | the same | 2,000 | +26.6 [+12.6, +40.7] | equal nodes |  |
| b1-h4-mg-c64-qs on new lines | the same | 2,000 | +18.8 [+4.7, +32.9] | equal nodes; the bar was +20 |  |
| b2-h8-mg-c64-qs | the same | 2,000 | +13.9 [+0.2, +27.7] | equal nodes |  |
| b3-h4-mg-c64-qs-b150 | the same | 1,998 | +20.0 [+6.7, +33.4] | equal nodes |  |
| stage-a-h4 | the same | 2,000 | +25.8 [+12.5, +39.1] | equal nodes |  |
| stage-a-h8k6 | the same | 2,000 | +32.1 [+18.4, +45.8] | equal nodes |  |
| stage-a-h16 | the same | 1,706 of 2,000, not finished | +36.8 [+21.7, +52.0] | equal nodes |  |

## 128k-first

h16, h32: 16 and 32 sums, taught with a second term for pairs of related positions; p0: without this term; r1: the first recipe, without the odd output and the weights by material. a and b: without and with positions of the games of the engine, Xaver, against itself. The number after the letter: sums; the last: seed. p0-32-b-1 is the released one.

**Rows of set b.** The network learned from 7,360,645 positions; 184,472 more only checked the training. They come from games of the project's engines against themselves and each other and from games in which another program played, most of them of the project's ranking. At least 473,361 of the positions it learned from (6.4 per cent) were taken from games in which another program played: at least 315,627 of these from games of Quirkafleeg, and at least 112,174 from games between two other programs, some of them with Quirkafleeg. A further 593,653 (8.1 per cent) lie one or two random moves beside a game position; from which game was not recorded. Set a is set b without the positions of Xaver's games against itself. (Corrected on 29 December 2026: before, the table called the rows of both sets "own positions".)

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| h16-a-1.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 6.1 M | nettrain-tables | 1 | 15 | 0.020869 | yes, on the rows | - |
| h16-a-2.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 6.1 M | nettrain-tables | 2 | 15 | 0.020858 | yes, on the rows | - |
| h16-b-1.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | 15 | 0.020393 | yes, on the rows | - |
| h16-b-2.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 2 | 15 | 0.020324 | yes, on the rows | - |
| h32-a-1.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 6.1 M | nettrain-tables | 1 | 15 | 0.020286 | yes, on the rows | - |
| h32-a-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 6.1 M | nettrain-tables | 2 | 15 | 0.020309 | yes, on the rows | - |
| h32-b-1.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | 15 | 0.019723 | yes, on the rows | - |
| h32-b-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 2 | 15 | 0.019883 | yes, on the rows | - |
| p0-16-b-1.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | 15 | 0.016583 | yes, on the rows | - |
| p0-16-b-2.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 2 | 15 | 0.016599 | yes, on the rows | - |
| [p0-32-b-1.net](128k-first/p0-32-b-1.net) | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | 15 | 0.015043 | yes, on the rows | zx128 2026.6 |
| p0-32-b-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 2 | 15 | 0.015227 | yes, on the rows | - |
| r1-16-b-1.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | 15 | 0.013462 | yes, on the rows | - |
| r1-16-b-2.net | training | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 2 | 15 | 0.013715 | yes, on the rows | - |
| h16-b-2-other.net | form | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 2 | - | - | - | - |
| h32-b-1-other.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | - | - | - | - |
| p0-16-b-1-other.net | form | 16 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | - | - | - | - |
| [p0-32-b-1-other.net](128k-first/p0-32-b-1-other.net) | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | own and ranking games, 7.5 M | nettrain-tables | 1 | - | - | - | zx128 2026.6 |

## 128k-second

32 sums. p: the recipe and rows of p0-32-b; n: with more rows, among them positions a search had asked about; without-K: n with the rows of source K left out, never played. The last number is the seed.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| n-1.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | - | - | - | - |
| n-2.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | - | - | - | - |
| n-3.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | - | - | - | - |
| n-4.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | - | - | - | - |
| n-5.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 5 | - | - | - | - |
| n-6.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 6 | - | - | - | - |
| n-7.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 7 | - | - | - | - |
| n-8.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 8 | - | - | - | - |
| p-2.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | - | - | - | - |
| p-3.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | - | - | - | - |
| p-4.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | - | - | - | - |
| p-5.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 5 | - | - | - | - |
| p-6.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 6 | - | - | - | - |
| p-7.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 7 | - | - | - | - |
| p-8.net | form | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 8 | - | - | - | - |
| n-1-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.015227 | yes, on the rows | - |
| n-2-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.015297 | yes, on the rows | - |
| n-3-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.015297 | yes, on the rows | - |
| n-4-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.015248 | yes, on the rows | - |
| n-5-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 5 | 15 | 0.015506 | yes, on the rows | - |
| n-6-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 6 | 15 | 0.015397 | yes, on the rows | - |
| n-7-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 7 | 15 | 0.015261 | yes, on the rows | - |
| n-8-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 8 | 15 | 0.015323 | yes, on the rows | - |
| p-3-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.015205 | yes, on the rows | - |
| p-4-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.015161 | yes, on the rows | - |
| p-5-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 5 | 15 | 0.015349 | yes, on the rows | - |
| p-6-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 6 | 15 | 0.015291 | yes, on the rows | - |
| p-7-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 7 | 15 | 0.015262 | yes, on the rows | - |
| p-8-other.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 8 | 15 | 0.015237 | yes, on the rows | - |
| without-1-1.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.015242 | yes, on the rows | - |
| without-1-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.015386 | yes, on the rows | - |
| without-1-3.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.015325 | yes, on the rows | - |
| without-1-4.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.015269 | yes, on the rows | - |
| without-2-1.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.015180 | yes, on the rows | - |
| without-2-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.015264 | yes, on the rows | - |
| without-2-3.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.015242 | yes, on the rows | - |
| without-2-4.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.015252 | yes, on the rows | - |
| without-35-1.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.015225 | yes, on the rows | - |
| without-35-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.015376 | yes, on the rows | - |
| without-35-3.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.015256 | yes, on the rows | - |
| without-35-4.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.015211 | yes, on the rows | - |
| without-4-1.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.015379 | yes, on the rows | - |
| without-4-2.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.015302 | yes, on the rows | - |
| without-4-3.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.015294 | yes, on the rows | - |
| without-4-4.net | training | 32 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.015243 | yes, on the rows | - |

## 128k-64-sums

64 sums.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| n-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.014390 | yes, on the rows | - |
| n-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.014516 | yes, on the rows | - |
| n-3.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.014459 | yes, on the rows | - |
| n-4.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.014199 | yes, on the rows | - |
| p-1.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 1 | 15 | 0.014339 | yes, on the rows | - |
| p-2.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 2 | 15 | 0.014399 | yes, on the rows | - |
| p-3.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 3 | 15 | 0.014376 | yes, on the rows | - |
| p-4.net | training | 64 sums, 1 tables | Stockfish 19 + Rebel 17 | - | nettrain-tables | 4 | 15 | 0.014348 | yes, on the rows | - |

## 48k-shapes

8 to 64 sums on 8,281,646 rows. m or n in front: mirrored; f: not mirrored; t1, t4: one or four tables of products (not a teacher's name); z2: two king zones; half: 512 rows of weights; k: the byte cure; w: rows with a man more count as much as level ones; v, x, r: three ways of giving won positions more weight; t at the end: taught on with a stronger pull into the byte; h, q2, q4: other settings, not noted beside the files.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| f32t1-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.015278 | yes, on the rows | - |
| f40t1-1.net | training | 40 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014966 | yes, on the rows | - |
| f48t1-1.net | training | 48 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014721 | yes, on the rows | - |
| full10t1-1.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.017496 | yes, on the rows | - |
| full10t1-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.017480 | yes, on the rows | - |
| full10t1-3.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.017559 | yes, on the rows | - |
| full11t1-1.net | training | 11 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.017301 | yes, on the rows | - |
| full12t1-1.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.017172 | yes, on the rows | - |
| full12t4-1.net | training | 12 sums, 4 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.017239 | yes, on the rows | - |
| full8t1-1.net | training | 8 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.018512 | yes, on the rows | - |
| full8t1-2.net | training | 8 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.018223 | yes, on the rows | - |
| half12t1-1.net | training | 12 sums, 1 tables, 512 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.018263 | yes, on the rows | - |
| half12t4-1.net | training | 12 sums, 4 tables, 512 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.018426 | yes, on the rows | - |
| half8t1-1.net | training | 8 sums, 1 tables, 512 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.019150 | yes, on the rows | - |
| long10t1-1.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 31 | 0.017438 | yes, on the rows | - |
| m10t1-1.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.017287 | yes, on the rows | - |
| m10t1-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.017382 | yes, on the rows | - |
| m10t1-3.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.017297 | yes, on the rows | - |
| m10t1-4.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.017482 | yes, on the rows | - |
| m10t1-5.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 5 | 15 | 0.017331 | yes, on the rows | - |
| m10t1-6.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 6 | 15 | 0.017360 | yes, on the rows | - |
| m10t1-7.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 7 | 15 | 0.017199 | yes, on the rows | - |
| m10t1h-1.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.015990 | yes, on the rows | - |
| m10t1h-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.016073 | yes, on the rows | - |
| m10t1h-3.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.016058 | yes, on the rows | - |
| m10t1h-4.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.016267 | yes, on the rows | - |
| m10t1r-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.022604 | yes, on the rows | - |
| m10t1t-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 6 | 0.017748 | yes, on the rows | - |
| m10t1v-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.020159 | yes, on the rows | - |
| m10t1w-1.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014245 | yes, on the rows | - |
| m10t1w-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.014289 | yes, on the rows | - |
| m10t1w-3.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.014239 | yes, on the rows | - |
| m10t1w-4.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.014604 | yes, on the rows | - |
| m10t1x-2.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.017295 | yes, on the rows | - |
| m11t1w-1.net | training | 11 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014374 | yes, on the rows | - |
| m11t1w-2.net | training | 11 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.014239 | yes, on the rows | - |
| m12t1-1.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.016961 | yes, on the rows | - |
| m12t1-2.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.017006 | yes, on the rows | - |
| m12t1-3.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.017000 | yes, on the rows | - |
| m12t1-4.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.017004 | yes, on the rows | - |
| m12t1-5.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 5 | 15 | 0.016860 | yes, on the rows | - |
| m12t1-6.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 6 | 15 | 0.016863 | yes, on the rows | - |
| m12t1-7.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 7 | 15 | 0.016928 | yes, on the rows | - |
| m12t1h-1.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.015767 | yes, on the rows | - |
| m12t1h-2.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.015786 | yes, on the rows | - |
| m12t1q2-1.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 35 | 0.017617 | yes, on the rows | - |
| m12t1q4-1.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 30 | 0.017376 | yes, on the rows | - |
| m12t1w-1.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014070 | yes, on the rows | - |
| m12t1w-2.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.013967 | yes, on the rows | - |
| m12t1w-3.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.014095 | yes, on the rows | - |
| m12t1w-4.net | training | 12 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.013917 | yes, on the rows | - |
| m32t1-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.015228 | yes, on the rows | - |
| m32z2-1.net | training | 32 sums, 2 tables | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | - | - | - | - |
| m40t1-1.net | training | 40 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014680 | yes, on the rows | - |
| m48t1-1.net | training | 48 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014444 | yes, on the rows | - |
| m64t1-1.net | training | 64 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014184 | yes, on the rows | - |
| m8z2-1.net | training | 8 sums, 2 tables | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | - | - | - | - |
| n10z2-1.net | training | 10 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.016599 | yes, on the rows | - |
| n32z2-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014437 | yes, on the rows | - |
| n32z2-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.014479 | yes, on the rows | - |
| n32z2-3.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.014491 | yes, on the rows | - |
| n32z2-4.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.014428 | yes, on the rows | - |
| n32z2-5.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 5 | 15 | 0.014381 | yes, on the rows | - |
| n32z2-6.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 6 | 15 | 0.014404 | yes, on the rows | - |
| n32z2-7.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 7 | 15 | 0.014583 | yes, on the rows | - |
| n32z2h-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.013435 | yes, on the rows | - |
| n32z2h-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.013517 | yes, on the rows | - |
| n32z2h-3.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.013456 | yes, on the rows | - |
| n32z2h-4.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.013416 | yes, on the rows | - |
| n32z2k-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 12 | 0.014346 | yes, on the rows | - |
| n32z2k-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 12 | 0.014491 | yes, on the rows | - |
| n32z2k-3.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 12 | 0.014388 | yes, on the rows | - |
| n32z2k-4.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 12 | 0.014278 | yes, on the rows | - |
| n32z2k-5.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 5 | 12 | 0.014276 | yes, on the rows | - |
| n32z2k-6.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 6 | 12 | 0.014370 | yes, on the rows | - |
| n32z2k-7.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 7 | 12 | 0.014497 | yes, on the rows | - |
| n32z2kh-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 12 | 0.013217 | yes, on the rows | - |
| n32z2kh-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 12 | 0.013299 | yes, on the rows | - |
| n32z2kh-3.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 12 | 0.013313 | yes, on the rows | - |
| n32z2kh-4.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 12 | 0.013260 | yes, on the rows | - |
| n32z2kw-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 12 | 0.011864 | yes, on the rows | - |
| n32z2kw-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 12 | 0.011978 | yes, on the rows | - |
| n32z2kw-3.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 12 | 0.011938 | yes, on the rows | - |
| n32z2kw-4.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 12 | 0.011823 | yes, on the rows | - |
| n32z2q2-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 40 | 0.016031 | yes, on the rows | - |
| n32z2q4-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 30 | 0.015006 | yes, on the rows | - |
| n32z2s-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.014521 | yes, on the rows | - |
| n32z2w-1.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.012005 | yes, on the rows | - |
| n32z2w-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.012021 | yes, on the rows | - |
| n32z2w-3.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 3 | 15 | 0.012061 | yes, on the rows | - |
| n32z2w-4.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 4 | 15 | 0.011985 | yes, on the rows | - |
| n32z2x3-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 5 | 0.014569 | yes, on the rows | - |
| n32z2x30-2.net | training | 32 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 5 | 0.014714 | yes, on the rows | - |
| n40z2-1.net | training | 40 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.014214 | yes, on the rows | - |
| n48z2-2.net | training | 48 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 2 | 15 | 0.013935 | yes, on the rows | - |
| n8z2-1.net | training | 8 sums, 1 tables, 768 inputs | Stockfish 19 + Rebel 17, results 0.1 | n.bin, 8,281,646 | nettrain-tables | 1 | 15 | 0.017329 | yes, on the rows | - |

## tape-forms

Networks in the form that stands on the test tapes: sums, tables and offsets as bytes.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| b4096.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| base.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| c-m11t1w-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| c-m11t1w-2.zn | form | - | as the .net it was made from | tape form | - | 2 | - | - | - | - |
| c-m12t1h-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| c-m12t1h-2.zn | form | - | as the .net it was made from | tape form | - | 2 | - | - | - | - |
| c-m12t1w-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| c-m12t1w-2.zn | form | - | as the .net it was made from | tape form | - | 2 | - | - | - | - |
| c-m12t1w-3.zn | form | - | as the .net it was made from | tape form | - | 3 | - | - | - | - |
| c-m12t1w-4.zn | form | - | as the .net it was made from | tape form | - | 4 | - | - | - | - |
| c-n32z2h-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| c-n32z2h-2.zn | form | - | as the .net it was made from | tape form | - | 2 | - | - | - | - |
| c-n32z2w-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| c-n32z2w-2.zn | form | - | as the .net it was made from | tape form | - | 2 | - | - | - | - |
| c-n32z2w-3.zn | form | - | as the .net it was made from | tape form | - | 3 | - | - | - | - |
| c-n32z2w-4.zn | form | - | as the .net it was made from | tape form | - | 4 | - | - | - | - |
| dec05.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| dec1.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| sf.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| ten.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| z1.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| [zx128-net32.zn](tape-forms/zx128-net32.zn) | form | - | as the .net it was made from | tape form | - | - | - | - | - | zx128 2026.6 |
| n10.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n12.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n8.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n8a.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| twelve.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| s2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| s3.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| f32t1-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| f48t1-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| m1.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| m10t1-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| m2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| m2c.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| m3.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| m32t1-1.zn | form | - | as the .net it was made from | tape form | - | 1 | - | - | - | - |
| m40t1.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| m48t1.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n10z2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n32z2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n40z2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| n8z2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| t1c.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| t2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| t3.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| z2.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| z2c.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| z2k.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |
| z3.zn | form | - | as the .net it was made from | tape form | - | - | - | - | - | - |

## msx-first

The first networks for the Z80, 18 to 20 December, for the MSX: 4 to 16 sums that correct the hand-made evaluation by at most 64 centipawns; the first two without a bound. In a name h4: 4 sums; mg: middle game only; sf, qs: which rows count as quiet; b150: only where the hand-made evaluation says 150 centipawns or less; lam: the teacher's share of the target, else 0.5. stage-a: three shapes on more rows, each the best of five seeds by its validation rows; the other seeds were not kept. Error: the share of the hand-made evaluation's error that is left. None of these networks was released.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| d2-net8.json | training | 8 sums | Stockfish 19 + results | own games, 41,264 | variant, not included | - | 60 | - | - | - |
| d2b-net8.json | training | 8 sums | Stockfish 19 | own games, 110,174 | variant, not included | - | 120 | 0.9662 | - | - |
| a1-h4-mg-c64-sf.json | training | 4 sums | Stockfish 19 + results | own games, 224,380 | nettrain-first | 20261219 | 12 | 0.9591 | - | - |
| a2-h8-mg-c64-sf.json | training | 8 sums | Stockfish 19 + results | own games, 224,380 | nettrain-first | 20261219 | 12 | 0.9555 | - | - |
| a3-h4-mg-c64-b150.json | training | 4 sums | Stockfish 19 + results | own games, 178,356 | nettrain-first | 20261219 | 12 | 0.9584 | - | - |
| a4-h4-mg-c64-lam1.json | training | 4 sums | Stockfish 19 | own games, 224,380 | nettrain-first | 20261219 | 12 | 0.8848 | - | - |
| b1-h4-mg-c64-qs.json | training | 4 sums | Stockfish 19 + results | own games, 200,240 | nettrain-first | 20261219 | 12 | 0.9635 | - | - |
| b2-h8-mg-c64-qs.json | training | 8 sums | Stockfish 19 + results | own games, 200,240 | nettrain-first | 20261219 | 12 | 0.9610 | - | - |
| b3-h4-mg-c64-qs-b150.json | training | 4 sums | Stockfish 19 + results | own games, 162,543 | nettrain-first | 20261219 | 12 | 0.9616 | - | - |
| s1-h4-mg-c64-sf.json | training | 4 sums | Stockfish 19 + results | own games, 129,585 | nettrain-first | 20261219 | 12 | 0.9588 | - | - |
| s2-h4-mg-c64-qs.json | training | 4 sums | Stockfish 19 + results | own games, 115,617 | nettrain-first | 20261219 | 12 | 0.9647 | - | - |
| s3-h8-mg-c64-sf.json | training | 8 sums | Stockfish 19 + results | own games, 129,585 | nettrain-first | 20261219 | 12 | 0.9577 | - | - |
| s4-h4-mg-c64-sf-lam0.json | training | 4 sums | results alone | own games, 129,585 | nettrain-first | 20261219 | 12 | 0.9918 | - | - |
| t00-h4-mg-c64.json | training | 4 sums | Stockfish 19 + results | own games, 19,017 | nettrain-first | 20261219 | 8 | 0.9753 | - | - |
| stage-a-h16.json | training | 16 sums | Stockfish 19 + results | own games, 863,463 | nettrain-wide | 5 | - | 0.9396 | - | - |
| stage-a-h4.json | training | 4 sums | Stockfish 19 + results | own games, 863,463 | nettrain-wide | 2 | - | 0.9523 | - | - |
| stage-a-h8k6.json | training | 8 sums, 6 king buckets | Stockfish 19 + results | own games, 863,463 | nettrain-wide | 1 | - | 0.9431 | - | - |
