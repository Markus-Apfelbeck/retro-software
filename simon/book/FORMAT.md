# The opening book: its bytes

The engine opens no file. The firmware hands it the bytes of a book, which may stay where they
are (flash, or a file read into memory), and the engine reads them in place.

All numbers are little-endian. The book is a header of 8 bytes and `count` entries of 8 bytes,
so with the header on a 4-byte boundary every word is aligned.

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
Bits 12..15 are zero: no book move promotes.

**Key.** 32-bit FNV-1a over 36 bytes: the 32 bytes of the board, two squares a byte with the
lower square in the lower half, then the side to move (0 White, 1 Black), the castling rights
(1 White short, 2 White long, 4 Black short, 8 Black long), the en passant square and a zero.
A square holds 0, or type × 2 + colour with pawn 1 .. king 6 and Black 1. The en passant square
is its number plus 1 if a pawn of the side to move stands ready to capture there, else 0. It is
the engine's own hash of nothing: the search key may change without spoiling a book.

A foreign position can share a key with one of the book, about once in a million positions
looked up. The engine therefore plays a book move only if it is legal.
