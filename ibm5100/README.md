# IBM 5100

The IBM 5100 Portable Computer (1975): the PALM processor, BASIC and APL in read-only storage, a 64 x 16 character
display and a built-in tape unit for IBM data cartridges. The programs here run on a stock machine with IBM's own
BASIC, APL and service program DCP1; the storage they need is given per program.

## Programs

One chess program, CalcSim Chess IBM 5100 2026.1 ([`calcsim-chess-ibm5100/`](calcsim-chess-ibm5100/README.md)), in three
languages and four builds on one cartridge. Each folder's README has a **Run it** section (in the exhibit and on
a real 5100) and a **Build it** section (the tools, the command, each output's SHA-256).

| Program | Language | Needs | On the cartridge | Run it | Build it |
|---|---|---|---|---|---|
| CalcSim Chess IBM 5100 BASIC: legal chess, alpha-beta, three levels | BASIC | 32 KiB | file 1 | [basic](calcsim-chess-ibm5100/basic/README.md#run-it) | [basic](calcsim-chess-ibm5100/basic/README.md#build-it) |
| CalcSim Chess IBM 5100 BASIC, test build: the same engine plus position set-up and perft | BASIC | 64 KiB | file 2 | [basic](calcsim-chess-ibm5100/basic/README.md#run-it) | [basic](calcsim-chess-ibm5100/basic/README.md#build-it) |
| CalcSim Chess IBM 5100 PALM: the engine in PALM machine code, started through IBM's DCP1 | PALM | 16 KiB | file 3 | [palm](calcsim-chess-ibm5100/palm/README.md#run-it) | [palm](calcsim-chess-ibm5100/palm/README.md#build-it) |
| CalcSim Chess IBM 5100 APL: a small chess as array programming, the slowest edition | APL | 32 KiB | file 4 | [apl](calcsim-chess-ibm5100/apl/README.md#run-it) | [apl](calcsim-chess-ibm5100/apl/README.md#build-it) |

## The cartridge

`images/CHESS5100.tape` is ready to run: an IBM data cartridge (DC300) image with four files, then the
end-of-marked-tape header. `images/SHA256SUMS` holds the SHA-256 of the image and of its record listing
`images/CHESS5100.records` (one line a record: format record type, sequence number, data record type, the 512 bytes).

| File | Type | ID | Size | What it is | Start |
|---|---|---|---|---|---|
| 1 | 3, BASIC source | `CHESS 5100` | 14 KB | the play build of `calcsim-chess-ibm5100/basic` (677 lines), as `SAVE 1,SOURCE` writes it | BASIC: `LOAD 1`, `RUN` |
| 2 | 3, BASIC source | `CHESS 5100 TEST` | 15 KB | the test build (731 lines: set-up and perft added) | BASIC, 64 KiB: `LOAD 2`, `RUN` |
| 3 | X'48', storage dump | (none) | 9 KB | `calcsim-chess-ibm5100/palm`'s image X'1000'-X'31FF', as DCP1's C CMD 9 writes it | DCP1: C CMD 8 (1000, 0003, 0000), `BR 1000` |
| 4 | 7, APL workspace | `CHESSAPL` | 20 KB | `calcsim-chess-ibm5100/apl`'s workspace, as `)SAVE 4 CHESSAPL` wrote it (it starts itself through `⎕LX`) | APL: `)LOAD 4 CHESSAPL` |

| Image | SHA-256 |
|---|---|
| `images/CHESS5100.tape` | `bfa60cf5070f0f9053401cba04cb743687b0f6ee5f7fb49e098c4b4dd729f517` |
| `images/CHESS5100.records` | `8c26e7db0f38889f2f748e829b6fec19a85036c70794366cdf0deec8753093fe` |

`sh build.sh` rebuilds every program and the cartridge from this repository and checks them byte for byte: files 1
to 3 are generated from the sources; file 4, an APL workspace that only APL can write, is copied record for record
from the records the 5100 wrote (`calcsim-chess-ibm5100/apl/build/CHESSAPL.rec`, checked record by record). The
cartridge the 5100 emulator wrote and the one built here have the same 121 records, with the same CRCs.

## Documents

- `docs/HISTORY.md`: a search for historical chess programs for the 5100, 5110 and 5120. None is documented.
- `docs/PALM-FEASIBILITY.md`: how a stock 5100 loads and runs machine code, by IBM's documented service functions
  (DCP1 Alter, Branch, storage dump to tape and back), verified on the emulator.
- `docs/media/`: the match against the Poly-88 (see below): the twelve games in PGN and the video of game 10.

## The match against the Poly-88

CalcSim Chess IBM 5100 PALM (16 KiB, depth 4) played ten games against CalcSim Chess Poly-88 on a 16K Poly-88 (mode
N, 45 seconds a move; `../poly88/calcsim-chess-poly88/`), both machines emulated, each move typed from one machine
into the other: two games from the start position and four openings with both colours (Ruy Lopez, Sicilian open,
Queen's Gambit Declined, King's Indian). The Poly-88 won 6-4: three wins, one loss, six draws, every draw by
threefold repetition and every decisive game by checkmate. Two further games with CalcSim Chess IBM 5100 PALM at
depth 5, from the start position, were both drawn by repetition after about ten hours of the 5100's thinking each.

- `docs/media/chess5100-match.pgn`: all twelve games, rounds 11 and 12 at depth 5. Each move carries its think time
  as a comment, measured on the moving machine's own clock from RETURN or EXECUTE to the reply on its screen. Rounds
  3 to 10 start from the opening position given in their `FEN` tag.
- `docs/media/chess5100-battle.mp4` (1280 x 720, 66 seconds, H.264): game 10, the 5100's win as White in the King's
  Indian, time-lapsed. Both machines' own screens, each with its think clock in machine time; a red marker gives the
  speed-up, and the first and last moves run at real speed. `docs/media/chess5100-battle-poster.png` is a still
  from its end, after 39.R1d3#.

## The tape image

`IBM51XX-TAPE 1` is the tape container of the project's IBM 5100 emulator. It holds a text line, the SAFE flag, and
then each track's recorded cells: the format track and the data track, FM-recorded at 800 cells an inch, laid out from
the load point. The records follow IBM's format (5100 MIM SY31-0405-3, pp. 4-31 to 4-37): a header record, 512-byte
data records with a CRC, and the end-of-marked-tape header. `tools/mktape5100/mktape5100.py` writes them.
