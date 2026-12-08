# IBM 5100

The IBM 5100 Portable Computer (1975): the PALM processor, BASIC and APL in read-only storage, a 64 x 16 character
display and a built-in tape unit for IBM data cartridges. The programs here run on a stock machine with IBM's own
BASIC, APL and service program DCP1; the storage they need is given per program.

## Programs

Four programs, three languages, one cartridge. Each folder's README has a **Run it** section (in the exhibit and on
a real 5100) and a **Build it** section (the tools, the command, each output's SHA-256).

| Program | Language | Needs | On the cartridge | Run it | Build it |
|---|---|---|---|---|---|
| CHESS 5100: legal chess, alpha-beta, three levels | BASIC | 32 KiB | file 1 | [chess-basic](chess-basic/README.md#run-it) | [chess-basic](chess-basic/README.md#build-it) |
| CHESS 5100 TEST: the same engine plus position set-up and perft | BASIC | 64 KiB | file 2 | [chess-basic](chess-basic/README.md#run-it) | [chess-basic](chess-basic/README.md#build-it) |
| CHESS 5100 PALM: the engine in PALM machine code, started through IBM's DCP1 | PALM | 16 KiB | file 3 | [chess-palm](chess-palm/README.md#run-it) | [chess-palm](chess-palm/README.md#build-it) |
| CHESS 5100 APL: a small chess as array programming, the slowest version | APL | 32 KiB | file 4 | [chess-apl](chess-apl/README.md#run-it) | [chess-apl](chess-apl/README.md#build-it) |

## The cartridge

`images/CHESS5100.tape` is ready to run: an IBM data cartridge (DC300) image with four files, then the
end-of-marked-tape header. `images/SHA256SUMS` holds the SHA-256 of the image and of its record listing
`images/CHESS5100.records` (one line a record: format record type, sequence number, data record type, the 512 bytes).

| File | Type | ID | Size | What it is | Start |
|---|---|---|---|---|---|
| 1 | 3, BASIC source | `CHESS 5100` | 14 KB | the play build of `chess-basic` (677 lines), as `SAVE 1,SOURCE` writes it | BASIC: `LOAD 1`, `RUN` |
| 2 | 3, BASIC source | `CHESS 5100 TEST` | 15 KB | the test build (731 lines: set-up and perft added) | BASIC, 64 KiB: `LOAD 2`, `RUN` |
| 3 | X'48', storage dump | (none) | 9 KB | `chess-palm`'s image X'1000'-X'31FF', as DCP1's C CMD 9 writes it | DCP1: C CMD 8 (1000, 0003, 0000), `BR 1000` |
| 4 | 7, APL workspace | `CHESSAPL` | 20 KB | `chess-apl`'s workspace, as `)SAVE 4 CHESSAPL` wrote it (it starts itself through `⎕LX`) | APL: `)LOAD 4 CHESSAPL` |

| Image | SHA-256 |
|---|---|
| `images/CHESS5100.tape` | `60d73ecc1848a4955917eda362546e33661ad69efc6767dcfb5124bc54337d50` |
| `images/CHESS5100.records` | `486b10e3f7addd8a5ca696caf11dc4aefcda1cdefa05426b81d128fd7fbfa9f0` |

`sh build.sh` rebuilds every program and the cartridge from this repository and checks them byte for byte: files 1
to 3 are generated from the sources; file 4, an APL workspace that only APL can write, is copied record for record
from the records the 5100 wrote (`chess-apl/build/CHESSAPL.rec`, checked record by record). The cartridge the 5100
emulator wrote and the one built here have the same 121 records, with the same CRCs.

## Documents

- `docs/HISTORY.md`: a search for historical chess programs for the 5100, 5110 and 5120. None is documented.
- `docs/PALM-FEASIBILITY.md`: how a stock 5100 loads and runs machine code, by IBM's documented service functions
  (DCP1 Alter, Branch, storage dump to tape and back), verified on the emulator.

## The tape image

`IBM51XX-TAPE 1` is the tape container of the project's IBM 5100 emulator. It holds a text line, the SAFE flag, and
then each track's recorded cells: the format track and the data track, FM-recorded at 800 cells an inch, laid out from
the load point. The records follow IBM's format (5100 MIM SY31-0405-3, pp. 4-31 to 4-37): a header record, 512-byte
data records with a CRC, and the end-of-marked-tape header. `tools/mktape5100/mktape5100.py` writes them.
