/* book.h -- the opening book of the A500 program (book.c). Our own code, MIT licence. */
#ifndef WILLI_BOOK_H
#define WILLI_BOOK_H

#include "board.h"

#define BOOK_FILE "s:willi.book"        /* on the program's disk (amiga/build.py) */

#define BOOK_BYTES 28672L               /* of the file at most: what the 1 MB machine can spare */

/* What came of book_open(). In every case but the first the program plays without a book. */
enum { BOOK_OPEN, BOOK_NONE, BOOK_BAD, BOOK_NO_ROOM };
int book_open(const char *path);
typedef struct { u32 a, b; } BookSum;   /* 0, 0 at the beginning */
u32 book_sum(const unsigned char *p, long bytes, BookSum *sum);        /* the last call gives what the header has at 14 */
void book_close(void);
int book_moves(void);                   /* moves in the open book, 0 without one */
void book_seed(u32 seed);               /* from here on the choices follow from the seed alone (tests, matches) */
u32 book_key(const Board *b);           /* a position's key in the book */
u32 book_move(const Board *b);          /* a legal move of the book, drawn by weight, or 0 */

#endif
