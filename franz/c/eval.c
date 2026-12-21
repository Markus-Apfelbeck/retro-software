/*
 * eval.c: what a position is worth to the side to move, in centipawns.
 *
 * Material and squares are kept by make; this file blends their two halves by the game's phase and adds the terms of
 * the end game: passed pawns, pawn endings, driving a bare king to the edge, and the pressure to make progress
 * before the fifty-move rule ends the game.
 */
#include "engine.h"

#define PROGRESS_FROM 150       /* centipawns ahead from which the clock's pressure counts */

/* Passed pawns by the rank they stand on, White's view; ranks 2 to 7 are 1 to 6. */
static const u8 passer_value[8] = { 0, 0, 10, 15, 25, 40, 60, 0 };

static int distance(int a, int b)
{
    int files = (a & 7) - (b & 7), ranks = (a >> 4) - (b >> 4);

    if (files < 0)
        files = -files;
    if (ranks < 0)
        ranks = -ranks;
    return files > ranks ? files : ranks;
}

/* The arithmetic shift of the machine code, without relying on the compiler's >> of a negative number. */
static int shift_down(int v, int n)
{
    return v >= 0 ? v >> n : -((-v + (1 << n) - 1) >> n);
}

/*
 * One passed pawn: its rank's value; from its fifth rank on, the kings' distances to the square before it (the
 * defending king's counts twice), doubled with each rank. With only pawns on the board also the rule of the square:
 * 512 for a pawn that the defending king cannot catch.
 */
static int passer(int side, int square)
{
    int stop = side == WHITE ? square + 0x10 : square - 0x10;
    int rank = (side == WHITE ? square : square ^ 0x70) >> 4;
    int own_king = pos.square[FIRST_SLOT(side)], enemy_king = pos.square[FIRST_SLOT(side ^ BLACK)];
    int v = passer_value[rank], steps, queening_square;

    if (rank < 3)
        return v;
    if (pos.phase == 0) {
        steps = 7 - rank;
        queening_square = side == WHITE ? (stop & 7) | 0x70 : stop & 7;
        if (distance(enemy_king, queening_square) - steps - 1 + (side == pos.side) > 0)
            v += 512;
    }
    return v + (2 * distance(enemy_king, stop) - distance(own_king, stop)) * (1 << (rank - 2));
}

/* The terms of pawns in the end game, White's view. */
static int pawns(void)
{
    u8 ranks[2][10];            /* by side and file + 1: a bit for each rank with a pawn */
    int i, side, v = 0;

    if (!pos.count[PAWN] && !pos.count[PAWN | BLACK])
        return 0;
    if (pos.phase == 0)
        v = 64 * (pos.count[PAWN] - pos.count[PAWN | BLACK]);
    for (i = 0; i < 10; i++)
        ranks[0][i] = ranks[1][i] = 0;
    for (i = 0; i < SLOTS; i++) {
        int s = pos.square[i];

        if (s != GONE && KIND(pos.board[s]) == PAWN)
            ranks[i >> 4][(s & 7) + 1] |= (u8)(1 << (s >> 4));
    }
    for (i = 0; i < SLOTS; i++) {
        int s = pos.square[i], file, rank, against, ahead;

        if (s == GONE || KIND(pos.board[s]) != PAWN)
            continue;
        side = i < 16 ? WHITE : BLACK;
        file = (s & 7) + 1;
        rank = s >> 4;
        against = ranks[side == WHITE ? 1 : 0][file - 1] | ranks[side == WHITE ? 1 : 0][file]
                  | ranks[side == WHITE ? 1 : 0][file + 1];
        ahead = side == WHITE ? 0xFF & ~((2 << rank) - 1) : (1 << rank) - 1;
        if (!(against & ahead))
            v += side == WHITE ? passer(WHITE, s) : -passer(BLACK, s);
    }
    return v;
}

/* ---- the bare king ---- */

static int pieces_value(int side)
{
    return 3 * (pos.count[KNIGHT | side] + pos.count[BISHOP | side]) + 5 * pos.count[ROOK | side]
           + 9 * pos.count[QUEEN | side];
}

static int can_mate(int side)
{
    if (pos.count[ROOK | side] || pos.count[QUEEN | side] || pos.count[BISHOP | side] >= 2)
        return 1;
    return pos.count[BISHOP | side] && pos.count[KNIGHT | side];
}

static int drive_to_the_edge(int weak_king, int strong_king)
{
    static const u8 from_centre[8] = { 3, 2, 1, 0, 0, 1, 2, 3 };
    int files = (weak_king & 7) - (strong_king & 7), ranks = (weak_king >> 4) - (strong_king >> 4);

    if (files < 0)
        files = -files;
    if (ranks < 0)
        ranks = -ranks;
    return 16 * (from_centre[weak_king & 7] + from_centre[weak_king >> 4]) + 8 * (14 - files - ranks);
}

static int mop_up(void)
{
    int white, black;

    if (pos.count[PAWN] && pos.count[PAWN | BLACK])
        return 0;
    white = pieces_value(WHITE);
    black = pieces_value(BLACK);
    if (!pos.count[PAWN | BLACK] && can_mate(WHITE) && white - black >= 5)
        return drive_to_the_edge(pos.square[16], pos.square[0]);
    if (!pos.count[PAWN] && can_mate(BLACK) && black - white >= 5)
        return -drive_to_the_edge(pos.square[0], pos.square[16]);
    return 0;
}

/* ---- the whole ---- */

/*
 * eg * (24 - phase) / 24 as the HD6309 makes it: MULD, 16 by 16 bits signed, and the product's high word. The weight is
 * a fraction of 32768 and the difference is kept doubled, so that the high word is in centipawns, rounded down. A
 * phase above 24, after a promotion, counts as 24.
 */
static int blend_exactly(int eg, int phase)
{
    int weight = phase >= 24 ? 0 : 32768 * (24 - phase) / 24;

    if (weight == 0)
        return 0;
    if (weight == 32768)
        return eg;
    return shift_down(2 * eg * weight, 16);
}


/* King against king, with one minor piece, or two knights on one side: nobody can win. */
static int dead_material(void)
{
    if (pos.count[PAWN] || pos.count[PAWN | BLACK])
        return 0;
    return pos.phase < 2 || (pos.phase == 2 && (pos.count[KNIGHT] | pos.count[KNIGHT | BLACK]) >= 2);
}

int evaluate(void)
{
    int v = pos.mg, eighths = 8 - pos.phase / 3;

    if (pos.phase < 3) {
        if (pos.phase <= 2 && dead_material())
            return 0;
        v += pos.eg;
    } else if (options.exact_blend)
        v += blend_exactly(pos.eg, pos.phase);
    else if (pos.phase < 24)
        v += shift_down(pos.eg * eighths, 3);
    if (pos.endgame)
        v += pawns() + mop_up();
    if (v >= PROGRESS_FROM) {
        v -= 2 * pos.clock;
        if (v < PROGRESS_FROM)
            v = PROGRESS_FROM;
    } else if (v <= -PROGRESS_FROM) {
        v += 2 * pos.clock;
        if (v > -PROGRESS_FROM)
            v = -PROGRESS_FROM;
    }
    return pos.side == WHITE ? v : -v;
}
