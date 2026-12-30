# Training small networks for old processors

These programs made the neural networks of CalcSim Chess, from 8 sums for the 6502 of the Commodore 64 to 64 sums for the 68000 of the Amiga 500. All of
them are the project's own work under the MIT licence.

## Try it

    sh training/example/first-network.sh

needs a C compiler, `make` and a Unix shell. It plays 8,000 short games of Karl against itself, turns them into rows, trains a network and lets it play
its teacher: three to nine minutes on one core of a modern computer. It scored 47.0 % on one computer and 42.8 % on another, 200 games each; the compiler already changes the last digits of a training. By the first
figure neither is shown to be stronger, by the second the teacher is. It shows the way, not a strong network.

## The way of a network

How such a network works, how it is taught and how it is tested, from the first addition on: [a small neural network for an old computer](article/README.md).

| Step | Folder | Question |
|---|---|---|
| 1. Rows | `rows/` | Which positions, whose scores, which games are kept apart? |
| 2. Training | `trainers/` | Which shape, which recipe, how many seeds? |
| 3. Byte check | `bytecheck/` | Does every sum stay inside its byte, also with five queens? |
| 4. Gate | `gate/` | Does the network know what a man won early is worth? |
| 5. Match, as in [`METHOD.md`](../METHOD.md) | the match program of the engines' C models; follows with the first of them | Is it stronger at equal processor time? |
| 6. Forecast | `forecast/` | Could that have been known before? Not published yet. |

A network that is finished can be taught on: [`TEACHING-ON.md`](TEACHING-ON.md).

Equal processor time for the match comes from `clock/`, a model of the 68000's clocks.

**The byte check matters.** Several trained networks had sums that wrapped round on boards with many queens. The error on the rows did not show it. The check:

    for c in q2 q3 qq q5 heavy; do python3 bytecheck/make_positions.py $c 3000 1 > check/$c.fen; done
    python3 bytecheck/check_bytes.py --sums 64 check network.h

with positions of played games in `check/game.fen`.

**The gate** asks what a network says when a man is taken off the board early:

    sh training/gate/example.sh

runs it on Karl with a small example set of positions, drawn for this folder by `gate/draw_positions.py`. The project's own test positions are kept closed, so that
nobody trains on them by accident. The network of Karl 2026.1 does **not** pass; the gate was written after this network had been trained. The figures: at home a knight, a bishop and a rook count for 81 to 85 per cent of their worth in
played games, and the bar is 90. That is what the gate is for: it shows where the next training needs other rows. It does not say how strong a network is. The
example is small; for a decision, draw a larger set.

## Licences

The programs stand under the [MIT licence](LICENSE), these texts under CC BY 4.0.

## What is not here

- the programs of others: they are named with their address and run unchanged;
- their scores as raw data;
- lines that a test will still start from;
- **the training on a graphics card and the forecast of a network's strength.** Both are still being tested and follow later.

The trained networks are in `networks/`, under a licence of their own.
