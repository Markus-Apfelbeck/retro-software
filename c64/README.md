# Commodore 64

Programs for the Commodore 64 (PAL, 50 Hz; the chess program also NTSC), on a 1541 disk; the chess program also on tape.

| Program | Folder | Image | Run it | Build it |
|---|---|---|---|---|
| Messiah: a Christmas suite (Handel's *Messiah* on one SID, with light; Georg, 2026) | `messiah/` | `images/messiah-suite-2026-11-25c.d64` | [Run it](messiah/README.md#run-it), [online](https://exhibit.nullo.de/exhibit/c64?software=c64.software.messiah-christmas-suite-2026&do=start&view=play) | [Build it](messiah/README.md#build-it) |
| CalcSim Chess C64 – 2026.9 (chess for the stock C64; derived from MicroChess): the match form with engine LEO VIII.1 NN8 and its neural network, the exhibit with LEO VII.2, the bot form with LEO VIII.1 NN8 (2026.9.1), LEO VIII NN8 (2026.8.1) or LEO VII.5 (2026.7) | `calcsim-chess-c64/` | `images/calcsim-chess-c64-2026.9.d64`, `images/calcsim-chess-c64-2026.9.tap`, `images/calcsim-chess-c64-2026.9.prg` (LEO VIII.1), `images/calcsim-chess-c64-2026.8.d64`, `images/calcsim-chess-c64-2026.8.tap`, `images/calcsim-chess-c64-2026.8.prg` (LEO VIII), `images/calcsim-chess-c64-2026.9.1-bot.prg` (the bot form with LEO VIII.1), `images/calcsim-chess-c64-2026.8.1-bot.prg` (with LEO VIII), `images/calcsim-chess-c64-2026.5.d64`, `images/calcsim-chess-c64-2026.5.prg` (the play disk and the PRG, unchanged since 2026.5), `images/calcsim-chess-c64-2026.7-match.prg`, `images/calcsim-chess-c64-2026.7-bot.prg` (2026.6, the match and bot forms with LEO VII.4: `images/calcsim-chess-c64-2026.6-match.prg`, `images/calcsim-chess-c64-2026.6-bot.prg`; 2026.4, engine LEO VII.2 with the older disk code: `images/calcsim-chess-c64-2026.4.*`; 2026.3, engine LEO VII.1: `images/calcsim-chess-c64-2026.3.*`; 2026.2, engine LEO VII: `images/calcsim-chess-c64-2026.2.*`; 2026.1, engine LEO VI.1: `images/calcsim-chess-c64-2026.1.*`) | [Run it](calcsim-chess-c64/README.md#run-it), [online](https://exhibit.nullo.de/exhibit/c64-rust?software=c64.software.chess64-2026) | [Build it](calcsim-chess-c64/README.md#build-it) |

The images and their SHA-256 are in `images/SHA256SUMS` (`cd images && sha256sum -c SHA256SUMS`).
`sh messiah/build.sh` and `sh calcsim-chess-c64/build.sh` rebuild each program's images from this repository and
check them byte for byte; `sh build.sh` runs both.
