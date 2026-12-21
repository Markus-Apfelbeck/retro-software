/*
 * roottab.c: the root's piece tables (LEO VII.4, leo/engine/rcbld.a).
 *
 * Pawns and kings change little during one search. So what they leave to the other pieces is worked out once, at the
 * root, and added to the pieces' tables: how many squares a piece reaches past the pawns, whether it bears on the
 * enemy king's surroundings, whether it stands on an outpost. A node pays nothing for it. Other pieces are ignored.
 *
 * The weights are in 1/256 centipawn, fitted by least squares on quiet middle-game positions of the project's own
 * games. Each colour is worked in its own view, Black's squares upside down.
 */
#include "engine.h"

enum { N, B, R, Q, PIECES };

static const int kind_of[PIECES] = { KNIGHT, BISHOP, ROOK, QUEEN };
static const int base[PIECES] = { -3957, -5164, -4413, 2074 };  /* keeps a table's mean where it was */

#define KNIGHT_SQUARE 1067
#define BISHOP_SQUARE 1291
#define ROOK_FILE_SQUARE 1294
#define ROOK_RANK_SQUARE 551
#define QUEEN_SQUARE 416
static const int near_king[PIECES][3] = {       /* by 0: far, 1: three squares away, 2: at most two */
    { 0, 0, 5702 }, { 0, 0, 3466 }, { 0, 4231, 8078 }, { 0, 3544, 10079 }
};
static const int outpost[PIECES] = { 8320, 6151, 0, 0 };

/* 1/256 centipawn to centipawns, to the nearest, halves up. */
static int rounded(int v)
{
    v += 128;
    return v >= 0 ? v >> 8 : -((-v + 255) >> 8);
}

/* A board with a margin, so that a knight's step may leave it. */
#define MARGIN 40
#define CELLS (MARGIN + 128 + MARGIN)

void root_table_terms(int side, int term[4][128])
{
    u8 counted_cells[CELLS], *counted = counted_cells + MARGIN;    /* 1: a square that counts when reached */
    u8 pawn[128], defended[128];
    int highest_enemy[10];      /* by file + 1: the rank of the enemy pawn furthest from us */
    int flip = side == WHITE ? 0 : 0x70, king = pos.square[FIRST_SLOT(side ^ BLACK)] ^ flip;
    int i, s, d, reach[8];

    for (i = 0; i < CELLS; i++)
        counted_cells[i] = 0;
    for (s = 0; s < 128; s++) {
        pawn[s] = defended[s] = 0;
        if (!OFF(s))
            counted[s] = 1;
    }
    for (i = 0; i < 10; i++)
        highest_enemy[i] = 0;
    for (i = 0; i < SLOTS; i++) {
        if (pos.square[i] == GONE || KIND(pos.board[pos.square[i]]) != PAWN)
            continue;
        s = pos.square[i] ^ flip;
        pawn[s] = 1;
        if (SIDE(pos.board[pos.square[i]]) == side) {
            counted[s] = 0;
            for (d = 0x0F; d <= 0x11; d += 2)
                if (!OFF(s + d))
                    defended[s + d] = 1;
        } else {
            for (d = 0x0F; d <= 0x11; d += 2)
                counted[s - d] = 0;
            if (s >> 4 > highest_enemy[(s & 7) + 1])
                highest_enemy[(s & 7) + 1] = s >> 4;
        }
    }
    for (s = 0; s < 128; s++) {
        int files = (s & 7) - (king & 7), ranks = (s >> 4) - (king >> 4), zone, post = 0, hops = 0;

        if (OFF(s))
            continue;
        for (d = 0; d < 8; d++) {
            int at = s;

            hops += counted[s + knight_step[d]];
            reach[d] = 0;
            do {
                at += step[d];
                if (OFF(at))
                    break;
                reach[d] += counted[at];
            } while (!pawn[at]);
        }
        files = files < 0 ? -files : files;
        ranks = ranks < 0 ? -ranks : ranks;
        zone = files > ranks ? files : ranks;
        zone = zone <= 2 ? 2 : zone == 3 ? 1 : 0;
        if (defended[s] && s >> 4 >= 3 && s >> 4 <= 5 && s >> 4 >= highest_enemy[s & 7]
            && s >> 4 >= highest_enemy[(s & 7) + 2])
            post = 1;
        /* step[] holds the rank's two directions, the file's two, the four diagonals. The machine rounds each addend
         * by itself, since it adds bytes from small tables. */
        d = reach[4] + reach[5] + reach[6] + reach[7];
        term[N][s ^ flip] = rounded(KNIGHT_SQUARE * hops + base[N]);
        term[B][s ^ flip] = rounded(BISHOP_SQUARE * d + base[B]);
        term[R][s ^ flip] = rounded(ROOK_FILE_SQUARE * (reach[2] + reach[3]) + base[R])
                            + rounded(ROOK_RANK_SQUARE * (reach[0] + reach[1]));
        term[Q][s ^ flip] = rounded(QUEEN_SQUARE * (d + reach[0] + reach[1] + reach[2] + reach[3]) + base[Q]);
        for (i = 0; i < PIECES; i++)
            term[i][s ^ flip] += rounded(near_king[i][zone]) + rounded(outpost[i] * post);
    }
}

int root_table_kind(int i)
{
    return kind_of[i];
}
