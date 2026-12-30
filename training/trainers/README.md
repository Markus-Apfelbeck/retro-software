# Trainers

Each is one file without other sources; `nettrain-wide.py` has its inner loop in C. They train on one processor core; 5 million rows take from some minutes to some hours, by the number of sums.

| Program | For | Networks |
|---|---|---|
| [`karl/tools/nettrain.c`](../../karl/tools/nettrain.c) | sums of 16 bits | Karl, Simon |
| `nettrain8.c` | sums of 8 bits, four to a long word | Willi on the 68000 |
| `nettrain-families.c` | the same, with rows out of a search and families of moves | Willi, trials only |
| `nettrain-tables.c` | sums of 8 bits, one or a few tables of products | Xaver on the Z80 |
| `nettrain-first.py` | 4 or 8 sums that correct a hand-made evaluation | Xaver's first networks, for the MSX |
| `nettrain-wide.py`, `nettrain-wide.c` | the same with up to 32 sums and king buckets | Xaver, three of them |
| `nettrain-small.c` | 4 to 16 sums on top of the material or of a hand-made evaluation; with `-DTIED=100` the form of the released C64 network | LEO on the 6502 |
| `teach-on.c`, `finish-net.c`, `net-check.c`, `net-form.h` | teach a finished network on, make whole-numbered networks of several lengths, compare them with the engine: [`TEACHING-ON.md`](../TEACHING-ON.md) | one shape, Karl's |
| `scale-net.py` | brings a network of `nettrain-small.c` to another size of centipawns; it rounds once, from the unrounded outputs that the trainer writes beside the network. Test: `python3 test_scale_net.py` | LEO on the 6502 |

- **What each switch means** stands at the head of the program. What is known of a network's recipe stands on its family's page in `networks/`.
- **Several seeds.** The same recipe with another random start gives networks that differ by about 10 Elo (standard deviation, measured for one family on
  the Z80). One network a recipe therefore says little about the recipe.
- **The error on the rows is not strength.** It serves to stop a training and to drop a clearly worse recipe. Games decide.
- **Comparing two trainers.** Give each side at least four seeds, on the same rows, and compare the means. Take the mark from the spread of the
  reference's own seeds and fix it before the first run of the new trainer. An example (64 sums, 12 million rows, constant rate, squared error on held-out
  rows after 7 passes): a mark of 0.0003 for every single seed had been set from the reference's seeds 1 and 2. Two seeds of the new trainer missed it,
  but so did the reference's seeds 3 and 4, already after 3 passes. The four seeds of the reference ended at 0.01545, 0.01550, 0.01571 and 0.01576, mean
  0.01561. Eight seeds of the new trainer had the mean 0.01561 when they began from the reference's start numbers, and 0.01570 when they drew their own;
  single seeds spread by 0.0001 to 0.00015 (standard deviation). The same program and seed,
  built with another compiler, already moved the held-out error of a single seed by about 0.0001; the probable cause is the order of adding under
  `-ffast-math`.
- **The same file on every computer:** `-ffast-math` lets the compiler add in another order. Without it, with `-ffp-contract=off` and without the C library's
  `expf`, the same rows and seed give the same bytes everywhere; `nettrain.c` of the next Karl is written that way.

The programs here are tidied copies of those that made the networks. On the same rows and seed they gave the same network files, byte for byte, as the originals
(180,000 to 250,000 rows, 2 or 3 epochs). `nettrain-first.py` and `nettrain-wide.py` were run in full: they made four of the networks in `networks/xaver/` again, byte for byte.

Some networks were made with other versions of these programs, for instance LEO's `s` networks and most of Willi's later ones. The pages in `networks/` mark
them *variant, not included*.
