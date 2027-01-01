/* book.h -- the opening book (book.c). Our own code, MIT licence. */
#ifndef KARL_BOOK_H
#define KARL_BOOK_H
#include "board.h"

u32 book_key(const Board *b);           /* what the book knows a position by */
u32 book_move(Board *b, u32 chance);    /* a move of the book for this position, chosen by the number `chance`; 0: none */

#endif
