/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * simon_eval.c - what a position is worth without looking further.
 *
 * Material and squares are kept up to date by make(); here come the terms that
 * depend on how the pieces stand to each other.  Integers only.
 */
#include "simon_internal.h"

#define ADD(sum, pair)     ((sum) += PACK((pair)[0], (pair)[1]))
#define ADD_N(sum, pair, n) ((sum) += PACK((pair)[0], (pair)[1]) * (n))

SIMON_HOT_DATA static const int8_t steps[8] =
    { 17, 15, -15, -17, 16, 1, -1, -16 };
SIMON_HOT_DATA static const int8_t jumps[8] =
    { 33, 31, 18, 14, -14, -18, -31, -33 };

/* Ranks beyond `rank` as the pawn sees it; pawns[][] has one bit a rank. */
static inline int ahead(int rank, int colour)
{
    return colour ? (1 << rank) - 1 : 0xfe << rank & 0xff;
}

static int32_t pawn_terms(const state_t *s, int sq, int us)
{
    const simon_weights_t *w = &s->weights;
    const uint8_t *mine = s->pawns[us] + FILE_OF(sq) + 1;
    const uint8_t *theirs = s->pawns[us ^ 1] + FILE_OF(sq) + 1;
    int rank = RANK_OF(sq), front = ahead(rank, us);
    int32_t sum = 0;

    if (!(mine[-1] | mine[1])) {
        ADD(sum, w->pawn_isolated);
    } else {
        int beside = 1 << rank | (us ? 2 << rank : 1 << rank >> 1);
        if ((mine[-1] | mine[1]) & beside) ADD(sum, w->pawn_connected);
    }
    if (mine[0] & front) {
        ADD(sum, w->pawn_doubled);
    } else if (!((theirs[-1] | theirs[0] | theirs[1]) & front)) {
        ADD(sum, w->pawn_passed[OWN_RANK(sq, us)]);
        if (s->board[sq + FORWARD(us)]) ADD(sum, w->passed_blocked);
    }
    return sum;
}

/* Squares a piece reaches, and how many of them touch the enemy king. */
static int32_t piece_terms(const state_t *s, int sq, int type, int us)
{
    const simon_weights_t *w = &s->weights;
    const uint8_t *board = s->board;
    const uint8_t *ring = s->reach + 0x77 - s->list[us ^ 1][0];
    int free = 0, near = 0;
    int32_t sum = 0;

    if (type == KNIGHT) {
        for (int i = 0; i < 8; i++) {
            int to = sq + jumps[i];
            if (OFF_BOARD(to)) continue;
            near += ring[to] >> 5;
            if (!board[to] || COLOUR(board[to]) != us) free++;
        }
    } else {
        const int8_t *step = steps + (type == ROOK ? 4 : 0);
        const int8_t *last = steps + (type == BISHOP ? 4 : 8);
        do {
            int to = sq + *step;
            while (!OFF_BOARD(to)) {
                near += ring[to] >> 5;               /* R_KING is bit 5 */
                if (board[to]) {
                    free += COLOUR(board[to]) != us;
                    break;
                }
                free++;
                to += *step;
            }
        } while (++step != last);
    }
    ADD_N(sum, w->mobility[type - KNIGHT], free);
    if (near) ADD_N(sum, w->king_ring[type - KNIGHT], near);
    if (type == ROOK && !s->pawns[us][FILE_OF(sq) + 1]) {
        if (s->pawns[us ^ 1][FILE_OF(sq) + 1]) ADD(sum, w->rook_half_open);
        else                                   ADD(sum, w->rook_open);
    }
    return sum;
}

static int32_t king_terms(const state_t *s, int sq, int us)
{
    const simon_weights_t *w = &s->weights;
    int near = us ? 0x60 : 0x06;                  /* second and third rank */
    int file = FILE_OF(sq);
    int32_t sum = 0;

    if (file == 0) file = 1;
    if (file == 7) file = 6;
    for (int i = file; i <= file + 2; i++) {      /* pawns[] counts from 1 */
        int pawns = s->pawns[us][i];
        if (!pawns)              ADD(sum, w->shelter_missing);
        else if (!(pawns & near)) ADD(sum, w->shelter_far);
    }
    return sum;
}

static inline int distance(int a, int b)
{
    int files = FILE_OF(a) - FILE_OF(b), ranks = RANK_OF(a) - RANK_OF(b);

    if (files < 0) files = -files;
    if (ranks < 0) ranks = -ranks;
    return files > ranks ? files : ranks;
}

/* Winning against a bare king: drive it to the edge and bring the own king
 * near.  With bishop and knight only the corners of the bishop's colour do. */
static int drive(const state_t *s, int winner)
{
    int king = s->list[winner][0], prey = s->list[winner ^ 1][0];
    int file = FILE_OF(prey), rank = RANK_OF(prey);
    int edge = (file < 4 ? 3 - file : file - 4) + (rank < 4 ? 3 - rank : rank - 4);
    int value = 10 * edge + 6 * (7 - distance(king, prey));

    if (s->count[winner] == 3 && s->number[PIECE(BISHOP, winner)] == 1
        && s->number[PIECE(KNIGHT, winner)] == 1) {
        int bishop = s->list[winner][1];
        int a, b;
        if (TYPE(s->board[bishop]) != BISHOP) bishop = s->list[winner][2];
        /* a1 and h8 are dark: file + rank is even there */
        if ((FILE_OF(bishop) + RANK_OF(bishop)) & 1) file = 7 - file;
        a = file + rank;                  /* steps to a1 or its mirror      */
        b = 14 - a;                       /* steps to the opposite corner   */
        value += 20 * (7 - (a < b ? a : b));
    }
    return value;
}

int simon_evaluate(const state_t *s)
{
    int32_t sum = s->psq, side_sum[2];
    int score, share, ahead_side;

    for (int us = 0; us < 2; us++) {
        const uint8_t *p = s->list[us], *end = p + s->count[us];
        int32_t part = king_terms(s, *p, us);

        while (++p != end) {
            int type = TYPE(s->board[*p]);
            part += type == PAWN ? pawn_terms(s, *p, us)
                                 : piece_terms(s, *p, type, us);
        }
        if (s->number[PIECE(BISHOP, us)] > 1) ADD(part, s->weights.bishop_pair);
        side_sum[us] = part;
    }
    side_sum[s->side] += PACK(s->weights.tempo[0], s->weights.tempo[1]);
    sum += side_sum[0] - side_sum[1];

    /* phase 24 is a full board; share runs from 0 to 256 */
    share = (s->phase < 24 ? s->phase : 24) * 171 >> 4;
    score = (MG(sum) * share + EG(sum) * (256 - share)) >> 8;

    ahead_side = score < 0;
    if (!s->number[PIECE(PAWN, ahead_side)]) {
        if (s->count[ahead_side ^ 1] == 1)
            score += ahead_side ? -drive(s, BLACK) : drive(s, WHITE);
        /* Without pawns a lead of less than a rook rarely wins, and two
         * knights alone never do. */
        if ((score < 400 && score > -400)
            || (s->count[ahead_side] == 3 && s->number[PIECE(KNIGHT, ahead_side)] == 2))
            score /= 8;
    }
    return s->side ? -score : score;
}

