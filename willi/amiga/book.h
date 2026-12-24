/* book.h -- the opening book of the A500 program (book.c). Our own code, MIT licence. */
#ifndef WILLI_BOOK_H
#define WILLI_BOOK_H

#include "board.h"

#define BOOK_FILE "s:willi.book"        /* on the program's disk (amiga/build.py) */

int book_open(const char *path);        /* the number of moves read, or 0: no book, the program plays without */
void book_close(void);
int book_moves(void);                   /* moves in the open book, 0 without one */
void book_seed(u32 seed);               /* from here on the choices follow from the seed alone (tests, matches) */
u32 book_key(const Board *b);           /* a position's key in the book */
u32 book_move(const Board *b);          /* a legal move of the book, drawn by weight, or 0 */

#endif
