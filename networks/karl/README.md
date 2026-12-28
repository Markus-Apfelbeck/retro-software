# Karl: networks for the Pentium Pro: Windows NT

23 files, 23 trainings. Teachers besides the results of games: 23 the engine family's own search.

Networks with a link are here. All others are in the archive `networks-karl.tar.gz` of the release, under the folder names of this page. `-` stands for what is not known. "Error" is the lowest error on rows the training did not learn from; errors of different groups use different rows and scales and cannot be compared. "Trainer" names the program in `training/trainers/`; *variant, not included*: the network was made with another version of these programs, which is not published yet.

## Games

Elo of the first network against the second, with the 95 % interval by pairs of games. *Too short*: the interval holds 0 and is wider than 20 Elo, so the match says nothing.

| Network | Against | Games | Elo | Played at | |
|---|---|---:|---|---|---|
| net-1 (release Windows NT 2026.1) | Karl's hand-made evaluation | 5,200 | +195.9 [+186.9, +205.1] | modelled P6 clocks |  |

## first

16 sums, three seeds, 10.4 million rows.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| [net-1.h](first/net-1.h) | training | 16 sums | own search + results | own games, 10.4 M | nettrain | 1 | 60 | 0.013753 | 16-bit sums | windowsnt 2026.1 |
| net-2.h | training | 16 sums | own search + results | own games, 10.4 M | nettrain | 2 | 52 | 0.013824 | 16-bit sums | - |
| net-3.h | training | 16 sums | own search + results | own games, 10.4 M | nettrain | 3 | 60 | 0.013770 | 16-bit sums | - |

## second

16, 24 and 32 sums, plain and mirrored (m), three seeds each, 40,234,104 rows. No match played yet.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| net-16-1.h | training | 16 sums | own search + results | own games, 40,234,104 | nettrain | 1 | 58 | 0.015011 | 16-bit sums | - |
| net-16-2.h | training | 16 sums | own search + results | own games, 40,234,104 | nettrain | 2 | 54 | 0.015017 | 16-bit sums | - |
| net-16-3.h | training | 16 sums | own search + results | own games, 40,234,104 | nettrain | 3 | 44 | 0.014931 | 16-bit sums | - |
| net-16m-1.h | training | 16 sums | own search + results | own games, 40,234,104 | nettrain | 1 | 54 | 0.015253 | 16-bit sums | - |
| net-16m-2.h | training | 16 sums | own search + results | own games, 40,234,104 | nettrain | 2 | 60 | 0.015114 | 16-bit sums | - |
| net-16m-3.h | training | 16 sums | own search + results | own games, 40,234,104 | nettrain | 3 | 58 | 0.015167 | 16-bit sums | - |
| net-24-1.h | training | 24 sums | own search + results | own games, 40,234,104 | nettrain | 1 | 53 | 0.014528 | 16-bit sums | - |
| net-24-2.h | training | 24 sums | own search + results | own games, 40,234,104 | nettrain | 2 | 56 | 0.014593 | 16-bit sums | - |
| net-24-3.h | training | 24 sums | own search + results | own games, 40,234,104 | nettrain | 3 | 50 | 0.014618 | 16-bit sums | - |
| net-24m-1.h | training | 24 sums | own search + results | own games, 40,234,104 | nettrain | 1 | 60 | 0.014704 | 16-bit sums | - |
| net-24m-2.h | training | 24 sums | own search + results | own games, 40,234,104 | nettrain | 2 | 60 | 0.014635 | 16-bit sums | - |
| net-24m-3.h | training | 24 sums | own search + results | own games, 40,234,104 | nettrain | 3 | 54 | 0.014663 | 16-bit sums | - |
| net-32-1.h | training | 32 sums | own search + results | own games, 40,234,104 | nettrain | 1 | 57 | 0.014336 | 16-bit sums | - |
| net-32-2.h | training | 32 sums | own search + results | own games, 40,234,104 | nettrain | 2 | 60 | 0.014339 | 16-bit sums | - |
| net-32-3.h | training | 32 sums | own search + results | own games, 40,234,104 | nettrain | 3 | 60 | 0.014363 | 16-bit sums | - |
| net-32m-1.h | training | 32 sums | own search + results | own games, 40,234,104 | nettrain | 1 | 60 | 0.014380 | 16-bit sums | - |
| net-32m-2.h | training | 32 sums | own search + results | own games, 40,234,104 | nettrain | 2 | 49 | 0.014453 | 16-bit sums | - |
| net-32m-3.h | training | 32 sums | own search + results | own games, 40,234,104 | nettrain | 3 | 56 | 0.014444 | 16-bit sums | - |

## second-old-program

Two trainings of an earlier program version. Not used.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| net-16-1.h | training | 16 sums | own search + results | own games, 40,234,104 | variant, not included | 1 | 54 | 0.015016 | 16-bit sums | - |
| net-16m-1.h | training | 16 sums | own search + results | own games, 40,234,104 | variant, not included | 1 | 44 | 0.015220 | 16-bit sums | - |
