# The opening data of the MZ-2500 book (M-011)

Copied unchanged from CHESS64-2026, for which they were built (9-10 Dec 2026):

- `sf-depth16.json.gz`: Stockfish 19 scores (depth 16; Threads 1, Hash 16, `ucinewgame` per position; side to move's
  view, centipawns; mates as +-(10000 - n)) of all 8,047 positions on the 3,863 named lines of the CC0 ECO list
  (lichess-org/chess-openings, commit 48a8c0e7, CC0-1.0), plus ten CC0 match openings.
- `policy.json.gz`: the negamax value of that tree ("val"), with CHESS64's exit loss at each line end, and its best
  move per position ("best", not used here).

Stockfish is used as a black-box scorer only (UCI); no Stockfish code or data is in the book. `tools/mzbook.py`
turns the data into `build/mzbook.bin` (the program's book) and `program/gen/bookkeys.inc` (its key tables).
