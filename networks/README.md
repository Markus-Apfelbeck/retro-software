# The neural networks of CalcSim Chess

Neural networks trained for the chess engines of this repository up to 27 December 2026, among them those that failed. **519 files, which come from 412 trainings.** The others are the same networks in another form, for
instance as a machine reads them, with the zero moved, means of several networks, or output weights fitted by games. The collection is not complete: short trial runs, trainings that ended after it was closed, and some of the fits by games are not in it.

| Engine | For | Files | Trainings | taught with Rebel 17* | with Stockfish 19, without Rebel | own search only | Released in |
|---|---|---:|---:|---:|---:|---:|---|
| [Willi](willi/README.md) | 68000: Commodore Amiga 500 | 180 | 158 | 41 | 90 | 27 | Amiga 500 2026.10, 2026.11 |
| [LEO](leo/README.md) | 6502: Commodore 64 and 128 | 58 | 45 | 45 | 0 | 0 | C64 2026.8 to 2026.9.1, C128 2026.3 |
| [Xaver](xaver/README.md) | Z80: ZX Spectrum, MSX | 234 | 165 | 148 | 16 | 1 | ZX Spectrum 128K 2026.6 |
| [Karl](karl/README.md) | Pentium Pro: Windows NT | 23 | 23 | 0 | 0 | 23 | Windows NT 2026.1 |
| [Simon](simon/README.md) | small present-day processors | 24 | 21 | 0 | 0 | 21 | Simon 0.5, 0.6 |
| Together | | 519 | 412 | 234 | 106 | 72 | |

\* Alone, as the mean with Stockfish 19, or beside it. The results of games were part of the target in most trainings.

## Where the files are

The networks that released programs play with are in this folder. All networks, these included, are attached to the repository's release as one archive an engine family, `networks-willi.tar.gz` and so on.
`SHA256SUMS` holds the checksum of every single file and `SHA256SUMS-archives` those of the archives. The files are unchanged since the training.

## How to read the tables

What the words mean, and what the figures can and cannot say, is told in [the article on small networks](../training/article/README.md).

- **A lower error is not strength.** Eight networks of the Z80 with a lower error than the released one were not shown to be stronger in 8,000 games.
- **Most networks never played.** 68 matches are listed on the pages. **17 of them are too short to say anything:** the 95 % interval holds 0 and is wider than 20 Elo. They are marked.
- **The best of many looks better than it is.** One network of the eight had +23.7 Elo in the match that chose it, and +3.8 [-5.7, +13.4] on new lines.
- **The Elo figures are from matches between versions of our own engines.** They are no rating, and figures of different engines, levels and conditions cannot be added.
- **Sums in a byte:** "yes, on the rows" says only that no sum left its byte on the training's own check rows. On boards with several queens some of these networks still fail, among them that of Amiga 500 2026.11 ([figures](willi/README.md#first)); `training/bytecheck/` tests that.
- **The openings.** Karl's first 200,000 training games began from openings that Stockfish 19 had judged as balanced. No score of it is in Karl's rows.

## File forms

| Ending | Content |
|---|---|
| `.h` | whole numbers as a C header, for the engine or `training/bytecheck/` |
| `.net`, `.raw` | Willi and Xaver: 32-bit floats in the trainer's order; LEO: bytes as `training/trainers/nettrain-small.c` writes them; the forms made for the machine carry two bytes a sum more |
| `.net.off` | the offsets of the bytes, as text; where it is missing, none is kept beside the network |
| `.start` | the same network as whole numbers, a line each |
| `.zn` | the form of the Spectrum's tapes |
| `.json` | the first MSX networks: whole numbers with their tables, as `nettrain-wide.py` writes them |

## Licence

The networks and these texts stand under [CC BY 4.0](LICENSE). Credits: [CREDITS.md](CREDITS.md). The training programs are in `training/` under the MIT licence.
