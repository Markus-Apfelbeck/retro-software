/*
 * book.c -- the opening book: moves that Karl has found in long searches from the starting position on.
 *
 * The table (book/moves.h, made by book/make.py) is sorted by the position's key. The key is the upper half
 * of the board's own, 32 bits: among ten thousand positions a strange one meets a false entry once in 400,000 looks, and then its move must
 * also be legal. An en-passant square counts only where a pawn stands ready to take, so that a position is the same by
 * whatever order of moves it is reached.
 *
 * Our own code, MIT licence.
 */
#include "board.h"
#include "movegen.h"
#include "book.h"

static const struct { u32 key; unsigned short move, weight; } book[] = {
#include "book/moves.h"
};

u32 book_key(const Board *b)
{
    u32 key = b->key_hi;
    if (b->ep != NO_SQ) {
        int pawn = MAKE_PIECE(b->side, PAWN), back = b->side == WHITE ? -16 : 16;
        if (SQUARES(b)[b->ep + back - 1] != pawn && SQUARES(b)[b->ep + back + 1] != pawn)
            key ^= z_ep_hi[FILE_OF(b->ep)];
    }
    return key;
}

u32 book_move(Board *b, u32 chance)
{
    u32 key = book_key(b), moves[MAX_MOVES];
    int low = 0, high = BOOK_MOVES, end, i, n;
    long sum = 0;
    while (low < high) {                /* the first entry whose key is not smaller */
        int middle = (low + high) / 2;
        if (book[middle].key < key)
            low = middle + 1;
        else
            high = middle;
    }
    for (end = low; end < BOOK_MOVES && book[end].key == key; end++)
        sum += book[end].weight;
    if (!sum)
        return 0;
    for (sum = (long)(chance % (u32)sum); sum >= (long)book[low].weight; low++)
        sum -= book[low].weight;
    n = gen_legal(b, moves);
    for (i = 0; i < n; i++) {
        int from = M_FROM(moves[i]), to = M_TO(moves[i]);
        if (((RANK_OF(from) << 3 | FILE_OF(from)) << 6 | RANK_OF(to) << 3 | FILE_OF(to)) == book[low].move && !M_PROMO(moves[i]))
            return moves[i];
    }
    return 0;
}
