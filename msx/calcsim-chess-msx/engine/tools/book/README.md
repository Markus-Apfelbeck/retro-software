# engine/tools/book: the opening book's tools

The engine reads its opening book from BOOK.BIN (`engine/data/book.bin`), a file of at most 4,096 bytes that the
program loads into the second bitbase segment at B000h (`engine/src/book.asm` describes the format and the walker).
These tools write, check and build that file. They were written for Xaver III's book study (18-19 Dec 2026); the
book in `engine/data/` is still the 2026.1 book, because neither of the two books built here played better (below).

| File | What it does |
|---|---|
| `fbk2.py` | reads and writes the format (front-coded lines from the start position, path-only moves marked); `fbk2.py dump BOOK.BIN` lists every line |
| `bookcheck.py` | the gates of a book file: format and size, every move legal, no position twice within a line, every line ending with a move the walker offers, one offered move a position; with `--walk`/`--booktree` it compares the engine's walker, run in the project's cycle-counting harness (`chessmsxh booktree`, THINK to ID1 at 19 clock values), with a model of it in Python |
| `mkbook.py` | builds a book within the 4,096 bytes from a strong engine used as a black box and the engine's own moves (the model and its constants are in the file's docstring; `--set DEEP_NODES=N` builds the "deep" variant) |

## The two books built, and how they played

Both books were built from the same inputs:

- Black box: Stockfish 19 (the official x86-64 release), Threads 1, Hash 16, `ucinewgame` before every position,
  MultiPV 4, 1,000,000 nodes in the engine's positions and 500,000 in the opponent's. At a fixed node count on one
  thread its answers depend on the position alone; rebuilding from the same analyses gives the same bytes.
- The engine's own move: Xaver II (core.bin, sha256 `b3163348...`) after the game's moves from the start, on the
  emulated Z80 (`chessmsxh xmove`), at 2,048 nodes (about 10 s a move on an MSX2).
- Reference lines: a 6,270-line sample of `8moves_v3.pgn` (official-stockfish/books, CC0-1.0) for the set starts'
  first four plies and the opponent's reply model; the sample shares no line with the test openings.

| Book | Choice at the engine's positions | Size | Lines W / B | Book move in games | Position after own move 8 (black box, median) | Equal time, Xaver II v Xaver II with the 2026.1 book |
|---|---|---|---|---|---|---|
| x3b-v1 (sha256 `e1f313aa...`) | the black box's (within 10 cp of its best, the engine's own move preferred among those) | 4,094 B | 178 / 144 | 50.5 % | +10 cp (2026.1 book: -21) | 2,000 games, 0.4948, **-3.6 [-12.3, +5.0] Elo** |
| x3b-v2 "deep" (`f5a4529c...`) | the engine's own move at 65,535 nodes, the black box only as a veto (50 cp) | 4,094 B | 192 / 153 | 53.4 % | -7 cp (2026.1 book: -12) | 2,000 games, 0.4820, **-12.5 [-22.3, -2.8] Elo** |

The matches: 10 s a move of emulated MSX2 Z80 time (128 KB), the same engine bytes on both sides, each side with its
book loaded as the program loads BOOK.BIN; openings: 1,000 lines of a balanced 8-move set cut to their first two
moves a side, each played with both colours (lines sharing a prefix give the same pair; the estimate is over the
set's prefix distribution); every game refereed move by move by python-chess; Elo with its 95 % interval; both
matches registered before their first game with the rule "kept only if the lower bound is above 0".

Reading: the black-box book reaches better positions by the black box's own measure (+31 cp at the median after
move 8) and does not score better for it; the engine's own deeper choices score worse. Against itself at this time
control the opening book is not where Xaver II gains. Neither book was adopted. Whether x3b-v1's better positions
matter against people is a question self-play cannot answer.

Costs measured for a 4,094-byte book against the 1,514-byte one: the walker runs once a move in the first 40 plies,
352,547 instead of 253,685 Z80 T a call (+28 ms a move on an MSX2) and 127,097 instead of 92,951 R800 cycles
(+4.8 ms); in openMSX on an FS-A1ST (used as a black box) the book is in place 12.63 s after power-on from the
cartridge (12.61 s with the 2026.1 book) and 19.83 s from the disk (19.51 s). The cartridge keeps the book in its
own 8 KB bank either way.

```sh
python3 mkbook.py --uci stockfish --xh chessmsxh --bin core.bin --sym core.sym --kpk KPKDIR \
    --ref REFERENCE.txt --cache CACHE.jsonl --out book.bin --report REPORT.json --jobs 5 [--set DEEP_NODES=65535]
python3 bookcheck.py book.bin --walk walk.txt
chessmsxh booktree book.bin walk.txt > bt.txt        # MSXBIN, MSXSYM: the engine; add r800 for the R800
python3 bookcheck.py book.bin --walk walk.txt --booktree bt.txt
```
