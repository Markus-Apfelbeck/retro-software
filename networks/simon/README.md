# Simon: networks for the small present-day processors

24 files, 21 trainings. Teachers besides the results of games: 21 the engine family's own search.

Networks with a link are here. All others are in the archive `networks-simon.tar.gz` of the release, under the folder names of this page. `-` stands for what is not known. "Error" is the lowest error on rows the training did not learn from; errors of different groups use different rows and scales and cannot be compared. "Trainer" names the program in `training/trainers/`; *variant, not included*: the network was made with another version of these programs, which is not published yet.

## first

8 to 32 sums, three seeds, 34 million rows.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| net-16-1.h | training | 16 sums | own search + results | own games, 34 M | nettrain | 1 | 60 | 0.015216 | 16-bit sums | - |
| net-16-2.h | training | 16 sums | own search + results | own games, 34 M | nettrain | 2 | 60 | 0.015188 | 16-bit sums | - |
| net-16-3.h | training | 16 sums | own search + results | own games, 34 M | nettrain | 3 | 58 | 0.015320 | 16-bit sums | - |
| net-24-1.h | training | 24 sums | own search + results | own games, 34 M | nettrain | 1 | 53 | 0.014828 | 16-bit sums | - |
| net-24-2.h | training | 24 sums | own search + results | own games, 34 M | nettrain | 2 | 52 | 0.014920 | 16-bit sums | - |
| net-24-3.h | training | 24 sums | own search + results | own games, 34 M | nettrain | 3 | 59 | 0.014773 | 16-bit sums | - |
| net-32-1.h | training | 32 sums | own search + results | own games, 34 M | nettrain | 1 | 58 | 0.014651 | 16-bit sums | - |
| net-32-2.h | training | 32 sums | own search + results | own games, 34 M | nettrain | 2 | 45 | 0.014734 | 16-bit sums | - |
| net-32-3.h | training | 32 sums | own search + results | own games, 34 M | nettrain | 3 | 60 | 0.014666 | 16-bit sums | - |
| net-8-1.h | training | 8 sums | own search + results | own games, 34 M | nettrain | 1 | 52 | 0.016239 | 16-bit sums | - |
| net-8-2.h | training | 8 sums | own search + results | own games, 34 M | nettrain | 2 | 49 | 0.016335 | 16-bit sums | - |
| net-8-3.h | training | 8 sums | own search + results | own games, 34 M | nettrain | 3 | 53 | 0.016271 | 16-bit sums | - |

## refitted

Output weights fitted anew.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| refit1.h | fit | 32 sums | own search + results | own games | - | - | - | - | 16-bit sums | - |
| refit4.h | fit | 32 sums | own search + results | own games | - | - | - | - | 16-bit sums | - |
| refit8.h | fit | 32 sums | own search + results | own games | - | - | - | - | 16-bit sums | - |

## second

24 and 32 sums on two generations of games, three seeds.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| both-24-1.h | training | 24 sums | own search + results | own games | nettrain | 1 | 50 | 0.014684 | 16-bit sums | - |
| both-24-2.h | training | 24 sums | own search + results | own games | nettrain | 2 | 60 | 0.014601 | 16-bit sums | - |
| both-24-3.h | training | 24 sums | own search + results | own games | nettrain | 3 | 44 | 0.014557 | 16-bit sums | - |
| second-24-1.h | training | 24 sums | own search + results | own games | nettrain | 1 | 54 | 0.014272 | 16-bit sums | - |
| second-24-2.h | training | 24 sums | own search + results | own games | nettrain | 2 | 60 | 0.014292 | 16-bit sums | - |
| second-24-3.h | training | 24 sums | own search + results | own games | nettrain | 3 | 59 | 0.014288 | 16-bit sums | - |
| second-32-1.h | training | 32 sums | own search + results | own games | nettrain | 1 | 54 | 0.014019 | 16-bit sums | - |
| second-32-2.h | training | 32 sums | own search + results | own games | nettrain | 2 | 60 | 0.014080 | 16-bit sums | - |
| [second-32-3.h](second/second-32-3.h) | training | 32 sums | own search + results | own games | nettrain | 3 | 60 | 0.014016 | 16-bit sums | simon-0.5 simon-0.6 |
