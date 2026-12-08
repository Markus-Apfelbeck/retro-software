# IBM 5100

The IBM 5100 Portable Computer (1975): the PALM processor, BASIC and APL in read-only storage, a 64 x 16 character
display and a built-in tape unit for IBM data cartridges. The programs here run on a stock machine with IBM's own
BASIC; the storage they need is given per program.

## Programs

| Program | Folder | On the cartridge | Needs |
|---|---|---|---|
| CHESS 5100: chess in 5100 BASIC (alpha-beta, legal chess, three levels) | `chess-basic/` | file 1 `CHESS 5100` | 32 KiB |
| CHESS 5100 TEST: the same engine plus position set-up and perft | `chess-basic/` | file 2 `CHESS 5100 TEST` | 64 KiB |
| CHESS 5100 PALM: the engine in PALM machine code, started through DCP1 | `chess-palm/` | file 3 (DCP1 storage dump) | 16 KiB |

The cartridge image is `images/CHESS5100.tape`, its SHA-256 in `images/SHA256SUMS`, its records listed in
`images/CHESS5100.records`. On the 5100, insert the cartridge, type `LOAD 1` and then `RUN` for the BASIC program.
For the machine-code program, follow `chess-palm/README.md` (DCP1, C CMD 8, Branch). `sh build.sh` rebuilds every
program and the cartridge from this repository and checks them byte for byte.

## Documents

- `docs/HISTORY.md`: a search for historical chess programs for the 5100, 5110 and 5120. None is documented.
- `docs/PALM-FEASIBILITY.md`: how a stock 5100 loads and runs machine code, by IBM's documented service functions
  (DCP1 Alter, Branch, storage dump to tape and back), verified on the emulator.

## The tape image

`IBM51XX-TAPE 1` is the tape container of the project's IBM 5100 emulator. It holds a text line, the SAFE flag, and
then each track's recorded cells: the format track and the data track, FM-recorded at 800 cells an inch, laid out from
the load point. The records follow IBM's format (5100 MIM SY31-0405-3, pp. 4-31 to 4-37): a header record, 512-byte
data records with a CRC, and the end-of-marked-tape header. `tools/mktape5100/mktape5100.py` writes them.
