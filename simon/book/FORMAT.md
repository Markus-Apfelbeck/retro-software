# The opening book: its bytes

The engine opens no file. The firmware hands it the bytes of a book, which may stay where they
are (flash, or a file read into memory), and the engine reads them in place.

All numbers are little-endian. The book is a header of 8 bytes, `count` entries of 8 bytes and,
if it has names, a section of names behind them.

## Moves

| Offset | Bytes | Meaning |
|---|---|---|
| 0 | 4 | the letters `SIB1` |
| 4 | 4 | `count` |
| 8 + 8 i | 4 | key of the position |
| 12 + 8 i | 2 | the move |
| 14 + 8 i | 1 | weight, 1..255: how often this move is chosen among those of the position |
| 15 + 8 i | 1 | ply of the position, counted from the start of the game |

The entries are sorted by key, then by falling weight, so a position is found by halving and its
moves lie side by side.

**Move.** Bits 0..5 the square of origin, 6..11 the target, both counted a1 = 0, b1 = 1, h8 = 63.
No book move promotes. Bits 12..15 say to which repertoires the move belongs: 12 classical,
13 sharp, 14 quiet, 15 off the beaten track. A reader without repertoires ignores them.

**Key.** 32-bit FNV-1a over 36 bytes: the 32 bytes of the board, two squares a byte with the
lower square in the lower half, then the side to move (0 White, 1 Black), the castling rights
(1 White short, 2 White long, 4 Black short, 8 Black long), the en passant square and a zero.
A square holds 0, or type × 2 + colour with pawn 1 .. king 6 and Black 1. The en passant square
is its number plus 1 if a pawn of the side to move stands ready to capture there, else 0. It is
the engine's own hash of nothing: the search key may change without spoiling a book.

A foreign position can share a key with one of the book, about once in a million positions
looked up. The engine therefore plays a book move only if it is legal.

## Names

Behind the last entry, at 8 + 8 `count`:

| Offset | Bytes | Meaning |
|---|---|---|
| 0 | 4 | the letters `NAM1` |
| 4 | 4 | `named`, the number of positions with a name |
| 8 | 4 | `text`, the length of the text |
| 12 + 6 i | 4 | key of the position, in rising order |
| 16 + 6 i | 2 | where its name begins in the text |
| 12 + 6 `named` | `text` | the names, plain ASCII, each ended by a zero byte |

A position is listed where the name of the opening changes, and always within the first three
moves, which can be played in many orders. A display therefore looks up the position after every
move and keeps the last name it found. One more rule: if the new name is the beginning of the one
shown ("Sicilian" after "Sicilian, Dragon"), the longer one stays; the game has come to a crossing
of two ways and its own way is known already.

`book_name` in `book_probe.c` is the look-up. A book without names ends after its entries.
