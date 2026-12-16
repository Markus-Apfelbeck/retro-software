# CalcSim Chess IBM 5100

Formerly: CHESS 5100, CHESS 5100 TEST, CHESS 5100 PALM and CHESS 5100 APL, the names under which the program was
published on 8 December 2026. The cartridge's file names, the programs' own screens and the file names below keep
them, since the published bytes do not change.

A chess program for the IBM 5100, written in December 2026 in the three languages a stock 5100 offers, and
published as one release, version **2026.1**, on one cartridge (`../images/CHESS5100.tape`). No chess program for
the 5100 is known from its time (`../docs/HISTORY.md`); this one is new, and nothing in it is derived from
third-party code.

| Edition | Formerly | Language | Needs | On the cartridge | Folder |
|---|---|---|---|---|---|
| BASIC: legal chess, alpha-beta, three levels | CHESS 5100 | IBM 5100 BASIC | 32 KiB | file 1 | [`basic/`](basic/README.md) |
| BASIC test build: the same engine plus position set-up and perft | CHESS 5100 TEST | IBM 5100 BASIC | 64 KiB | file 2 | [`basic/`](basic/README.md) |
| PALM: the BASIC edition's engine in machine code, started through IBM's DCP1 | CHESS 5100 PALM | PALM machine code | 16 KiB | file 3 | [`palm/`](palm/README.md) |
| APL: a small chess as array programming, the slowest edition | CHESS 5100 APL | IBM 5100 APL | 32 KiB | file 4 | [`apl/`](apl/README.md) |

| Version | Published | Image | Tag |
|---|---|---|---|
| 2026.1 | 8 Dec 2026 | `../images/CHESS5100.tape` (and its record listing `CHESS5100.records`) | `ibm5100-calcsim-chess-2026.1` |

Each edition's folder holds its own README (**Run it**, **Build it**), CHANGELOG, DESIGN, LICENSE, PROVENANCE,
sources, build and test logs. `sh ibm5100/build.sh` builds the three editions and the cartridge and checks every
product byte for byte; the cartridge is described in `../README.md`. The editions played a ten-game match against
CalcSim Chess Poly-88 (`../README.md`, "The match against the Poly-88").

## Licence

MIT (`basic/LICENSE`, and the same text in each edition's folder). The design notes and the documents in `../docs/`
are CC BY 4.0, the test logs CC0.
