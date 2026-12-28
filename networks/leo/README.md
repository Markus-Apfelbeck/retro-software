# LEO: networks for the 6502: Commodore 64 and 128

58 files, 45 trainings. Teachers besides the results of games: 45 Rebel 17 together with or beside Stockfish 19.

Networks with a link are here. All others are in the archive `networks-leo.tar.gz` of the release, under the folder names of this page. `-` stands for what is not known. "Error" is the lowest error on rows the training did not learn from; errors of different groups use different rows and scales and cannot be compared. "Trainer" names the program in `training/trainers/`; *variant, not included*: the network was made with another version of these programs, which is not published yet.

## Games

Elo of the first network against the second, with the 95 % interval by pairs of games. *Too short*: the interval holds 0 and is wider than 20 Elo, so the match says nothing.

| Network | Against | Games | Elo | Played at | |
|---|---|---:|---|---|---|
| n1-8 (8 sums, one view) | LEO's hand-made evaluation | 2,000 | -3.6 [-17.6, +10.3] | equal nodes | too short |
| r2-8-2 (2 x 8, correction) | the same | 2,000 | +51.6 [+37.8, +65.7] | equal nodes |  |
| r2-8-2t | the same | 2,000 | +59.3 [+45.0, +73.8] | equal nodes |  |
| r2-8-2u | the same | - | +63.0 (58.98 % [57.00, 60.95]) | equal nodes |  |
| u6-2c (2 x 6) | the same | 2,000 | +74.6 [+60.3, +89.1] | equal nodes |  |
| m8-1 (material + 8 sums, first attempt) | the same | - | +7.5 [-5.9, +20.8] | equal nodes | too short |
| m8-1c (releases C64 2026.8 to 2026.9.1, C128 2026.3) | the same | 2,000; 2,000 | +53.9 [+40.0, +68.0]; +20.3 [+6.4, +34.3] | equal nodes; by the clock |  |
| w3-1 | m8-1c | 2,000 | +3.0 [-10.6, +16.5] | equal nodes | too short |

## first

n: added to the hand-made evaluation, with one or two views; r: a bounded correction; s: odd by construction; u: one output size; m: added to the material alone. The number after the letter: sums. c: signs changed so that all sums share one middle, the same function.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| [m8-1c.net](first/m8-1c.net) | form | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 1 | - | - | - | c128 2026.3 c64 2026.8 c64 2026.8.1 c64 2026.9 c64 2026.9.1 |
| n1-4-1.net | training | 4 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small | 1 | 12 | 0.023147 | no | - |
| n1-4-2.net | training | 4 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small | 2 | 12 | 0.023245 | no | - |
| n1-8-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small | 1 | 12 | 0.021869 | no | - |
| n1-8-2.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small | 2 | 12 | 0.021737 | no | - |
| n2-8-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small | 1 | 12 | 0.018680 | no | - |
| n2-8-2.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small | 2 | 12 | 0.018563 | no | - |
| r1-4-1.net | training | 4 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 1 | - | - | - | - |
| r1-8-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 1 | - | - | - | - |
| r2-8-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 1 | - | - | - | - |
| r2-8-2.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 2 | - | - | - | - |
| r2-8-2c.net | form | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 2 | - | - | - | - |
| r2-8-2t.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 2 | - | - | - | - |
| r2-8-2u.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 2 | - | - | - | - |
| r2-8-2uc.net | form | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 2 | - | - | - | - |
| s4-1.net | training | 4 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 1 | 24 | - | - | - |
| s4-2.net | training | 4 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | variant, not included | 2 | 24 | - | - | - |
| u6-1.net | training | 6 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 1 | 24 | 0.019730 | no | - |
| u6-1c.net | form | 6 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 1 | - | - | - | - |
| u6-2.net | training | 6 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 2 | 24 | 0.019687 | no | - |
| u6-2c.net | form | 6 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 2 | - | - | - | - |
| u8-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 1 | 24 | 0.018886 | no | - |
| u8-2.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 2 | 24 | 0.018878 | no | - |
| m6-1.raw | training | 6 sums | Stockfish 19 + Rebel 17 | the same, unrounded | nettrain-small, TIED | 1 | 24 | 0.021422 | no | - |
| m8-1.raw | training | 8 sums | Stockfish 19 + Rebel 17 | the same, unrounded | nettrain-small, TIED | 1 | 24 | 0.020424 | no | - |
| r2-8-2s.raw | training | 8 sums | Stockfish 19 + Rebel 17 | the same, unrounded | variant, not included | 2 | - | - | - | - |
| r2-8-2u.raw | form | 8 sums | Stockfish 19 + Rebel 17 | the same, unrounded | variant, not included | 2 | - | - | - | - |
| s4-1.raw | form | 4 sums | Stockfish 19 + Rebel 17 | the same, unrounded | variant, not included | 1 | 24 | - | - | - |
| s4-2.raw | form | 4 sums | Stockfish 19 + Rebel 17 | the same, unrounded | variant, not included | 2 | 24 | - | - | - |
| u6-1.raw | form | 6 sums | Stockfish 19 + Rebel 17 | the same, unrounded | nettrain-small, TIED | 1 | 24 | 0.019730 | no | - |
| u6-2.raw | form | 6 sums | Stockfish 19 + Rebel 17 | the same, unrounded | nettrain-small, TIED | 2 | 24 | 0.019687 | no | - |
| u8-1.raw | form | 8 sums | Stockfish 19 + Rebel 17 | the same, unrounded | nettrain-small, TIED | 1 | 24 | 0.018886 | no | - |
| u8-2.raw | form | 8 sums | Stockfish 19 + Rebel 17 | the same, unrounded | nettrain-small, TIED | 2 | 24 | 0.018878 | no | - |
| m8-1k.net | training | 8 sums | Stockfish 19 + Rebel 17 | Willi's and ranking games, 2.7 M | nettrain-small, TIED | 1 | - | - | - | - |
| m8-1c-other.net | form | 16 sums | Stockfish 19 + Rebel 17 | - | nettrain-small, TIED | 1 | - | - | - | - |

## two-shapes

8 and 16 sums, three seeds each.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| h16-1.net | training | 16 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 1 | 4 | 0.022855 | - | - |
| h16-2.net | training | 16 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 2 | 4 | 0.022763 | - | - |
| h16-3.net | training | 16 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 3 | 4 | 0.022449 | - | - |
| h8-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 1 | 4 | 0.024242 | - | - |
| h8-2.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 2 | 4 | 0.024264 | - | - |
| h8-3.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 3 | 4 | 0.024063 | - | - |

## byte-cure

Continued with a pull on boards with many queens. In c8-1-20-40-8: seed 1, strength of the pull 20, its beginning 40 units inside the byte, and one such board for 8 rows. k8-1-p20: seed 1, strength 20.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| c8-1-20-40-4.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 4 | 12 | 0.021537 | - | - |
| c8-1-20-40-8.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 8 | 12 | 0.021547 | - | - |
| c8-1-5-40-8.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 8 | 12 | 0.021544 | - | - |
| c8-2-20-40-8.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 8 | 12 | 0.021541 | - | - |
| c8-2-5-40-8.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 8 | 12 | 0.021537 | - | - |
| c8-3-20-40-4.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 4 | 12 | 0.021534 | - | - |
| c8-3-20-40-8.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 8 | 12 | 0.021541 | - | - |
| c8-3-5-40-8.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 8 | 12 | 0.021537 | - | - |
| k8-1-p20.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 1 | 12 | 0.021524 | - | - |
| k8-1-p5.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 1 | 12 | 0.021471 | - | - |
| k8-1-p80.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 1 | 12 | 0.021504 | - | - |
| k8-2-80-40-4.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 4 | 12 | 0.021590 | - | - |
| k8-2-p20.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 2 | 12 | 0.021511 | - | - |
| k8-2-p5.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 2 | 12 | 0.021476 | no | - |
| k8-3-80-40-4.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 4 | 12 | 0.021597 | - | - |

## newer-rows

The released shape on newer rows.

| File | Kind | Shape | Teachers | Rows | Trainer | Seed | Epochs | Error | Sums in a byte | Released in |
|---|---|---|---|---|---|---:|---:|---:|---|---|
| w3-1.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 1 | 24 | 0.019198 | no | - |
| w3-2.net | training | 8 sums | Stockfish 19 + Rebel 17 | - | variant, not included | 2 | 24 | 0.019128 | no | - |
