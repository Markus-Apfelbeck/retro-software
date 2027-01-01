/*
 * net.c -- Karl's evaluation, a small integer network (KARL_NET, on unless the build says NET=).
 *
 * The network has 768 inputs, one for each kind of piece on each square, seen from White's side and, with the colours
 * exchanged and the board turned upside down, from Black's. A view has NET_H sums of its inputs' weights. They are kept for
 * every ply, and a move changes them by the rows of the pieces that it moves or takes. The output clips each sum to
 * 0..127 and adds the clipped values of both views, the side to move's first, each times a weight.
 *
 * On the Pentium Pro two sums of 16 bits share a word, lo + hi * 65536 as one number, and one ADD adds both exactly. Reading
 * hi by a shift rounds a negative lo down into it: hi is then smaller by 1. That rounding belongs to the definition, and
 * tools/nettrain.c's integers are judged with it. The clip is a table: no comparison that could be guessed wrongly. The
 * weights are at most 100 and the biases at most 762, so 32 pieces reach neither the table's end nor another sum.
 *
 * Three kinds of position keep Karl's own evaluation, which has exact knowledge or a purpose there: kings and pawns only,
 * a side with its king alone, and king and pawn against king. The board does not keep that evaluation's sums in this build;
 * they are made when such a position comes. Against a bare king some things are added to it (own_evaluation()).
 *
 * A network with NET_MIRROR sees a view whose own king stands on the files e to h in the mirror, with the files exchanged; a
 * king's step between the halves counts that view's sums anew. The C is the specification for net/net_p6.S. Our own code, MIT licence.
 */
#include <stddef.h>
#define KARL_BOARD_INSIDE       /* the board's make_move(), without the network's step */
#include "board.h"
#include "eval.h"
#include "net.h"
#include "weights.h"

#define NET_ROWS
#define P(lo, hi) ((u32)((lo) + (hi) * 65536))
#define BIAS(lo, hi) P(lo, hi),
#define OUT(at, lo, hi) lo, hi,

/* a cache line is 32 bytes (Intel 242816, section 2.1): a view of 16 sums fills one; one of 24 is kept as long as one of 32,
 * so that a row's place is a shift away */
#define LINE __attribute__((aligned(32)))
#define NET_WORDS (NET_H > 16 ? 16 : 8)
LINE const u32 net_in[768][NET_WORDS] = {
#include "weights.h"
};
static const u32 bias[NET_H / 2] = { NET_BIAS(BIAS) };
static const int out_weight[2 * NET_H] = { NET_OUT0(OUT) NET_OUT1(OUT) };

LINE u32 net_acc[MAX_HIST + 1][2][NET_WORDS];
LINE unsigned char net_clip[8192];              /* net_clip[4096 + x] is x clipped to 0..127 */
const u32 *net_rows[2][16];                     /* by view and piece: the row of the piece on the view's a1 */

#ifdef NET_MIRROR
#define TURN(b, view) ((b)->king[view] & 4 ? 7 : 0)
#else
#define TURN(b, view) ((void)(b), 0)
#endif

static const u32 *row(const Board *b, int view, int p, int s)
{
    return net_rows[view][p] + (size_t)(((s + (s & 7)) >> 1) ^ (view ? 56 : 0) ^ TURN(b, view)) * NET_WORDS;
}

static void init(void)
{
    int i, v, p;
    for (i = 0; i < 8192; i++)
        net_clip[i] = (unsigned char)(i < 4096 ? 0 : i - 4096 > 127 ? 127 : i - 4096);
    for (v = 0; v < 2; v++)
        for (p = 0; p < 16; p++)
            if (KIND(p) >= PAWN && KIND(p) <= KING)
                net_rows[v][p] = net_in[(KIND(p) - 1 + 6 * (COLOUR(p) ^ v)) * 64];
}

static void count(const Board *b, int v)
{
    u32 *a = net_acc[b->ply][v];
    int c, i, k;
    for (i = 0; i < NET_H / 2; i++)
        a[i] = bias[i];
    for (c = 0; c < 2; c++)
        for (k = 0; k < b->pcount[c]; k++) {
            int s = b->plist[c][k];
            const u32 *on = row(b, v, SQUARES(b)[s], s);
            for (i = 0; i < NET_H / 2; i++)
                a[i] += on[i];
        }
}

void net_refresh(const Board *b)
{
    if (net_rows[0][PAWN] == 0)
        init();
    count(b, 0);
    count(b, 1);
}

void KARL_P6CALL net_step_c(const Board *b)
{
    const Undo *u = &b->hist[b->ply - 1];
    u32 m = u->move;
    int from = M_FROM(m), to = M_TO(m), fl = M_FLAGS(m), v, i;
    for (v = 0; v < 2; v++) {
        const u32 *p = net_acc[b->ply - 1][v];
        u32 *a = net_acc[b->ply][v];
        const u32 *on, *off;
        if (!m) {                               /* a pass */
            for (i = 0; i < NET_H / 2; i++)
                a[i] = p[i];
            continue;
        }
#ifdef NET_MIRROR
        if (SQUARES(b)[to] == MAKE_PIECE(v, KING) && ((from ^ to) & 4)) {
            count(b, v);
            continue;
        }
#endif
        on = row(b, v, SQUARES(b)[to], to);
        off = row(b, v, M_PROMO(m) ? MAKE_PIECE(COLOUR(SQUARES(b)[to]), PAWN) : SQUARES(b)[to], from);
        for (i = 0; i < NET_H / 2; i++)
            a[i] = p[i] + on[i] - off[i];
        if (u->captured != EMPTY) {
            off = row(b, v, u->captured, (fl & F_EP) ? (from & 0x70) | (to & 7) : to);
            for (i = 0; i < NET_H / 2; i++)
                a[i] -= off[i];
        }
        if (fl & F_CASTLE) {
            int rf = to > from ? to + 1 : to - 2, rt = to > from ? to - 1 : to + 1;
            on = row(b, v, SQUARES(b)[rt], rt);
            off = row(b, v, SQUARES(b)[rt], rf);
            for (i = 0; i < NET_H / 2; i++)
                a[i] += on[i] - off[i];
        }
    }
}

/* A shift of a negative number: every compiler this builds with keeps the sign, as the processor's SAR does. */
int net_out_c(const Board *b)
{
    int side, i, sum = NET_OUT_BIAS;
    for (side = 0; side < 2; side++) {
        const u32 *a = net_acc[b->ply][b->side ^ side];
        const int *w = out_weight + side * NET_H;
        for (i = 0; i < NET_H / 2; i++) {
            int lo = (short)(a[i] & 0xffff), hi = (int)a[i] >> 16;
            sum += net_clip[4096 + lo] * w[2 * i] + net_clip[4096 + hi] * w[2 * i + 1];
        }
    }
    return sum >> NET_SHIFT;
}

/*
 * Against a bare king the evaluation has to show the way to the mate, which is further off than a short search sees. Karl's
 * earlier evaluation left two gaps, and tests/endings.py has the draws that came of them:
 *   - king and pawn: the terms for a won pawn add up to about 1,400 on the seventh rank, and the queen that it becomes is
 *     worth about 1,050. The search put the promotion off. Half of the sum keeps the order among pawn positions, and
 *     any queen is better;
 *   - with pieces, the winning king's way to the other one counted 4 a step, less than what the pieces gain and lose by moving
 *     about. NEAR more for each step.
 *   - bishop and knight give mate only in the two corners of the bishop's colour. Karl drove the king to any edge, where a good
 *     defender holds out for fifty moves. CORNER for each step towards a right corner: the way is counted from the diagonal
 *     that joins the two wrong ones (0) to the corners themselves (7). Of 20, 40 and 80, 80 won all of 40 trial positions.
 * Only these positions change; the earlier evaluation itself (make NET=) stays Willi III.3's.
 */
#define NEAR 12
#ifndef CORNER
#define CORNER 80
#endif

/* The step of that way on which the bare king stands, if the other side has bishop and knight alone; otherwise 0. */
static int corner_step(const Board *b, int strong)
{
    int i, f, r, d, bishop = -1, knight = -1;
    if (b->pcount[strong] != 3)
        return 0;
    for (i = 0; i < 3; i++) {
        int s = b->plist[strong][i], k = KIND(SQUARES(b)[s]);
        if (k == BISHOP)
            bishop = s;
        else if (k == KNIGHT)
            knight = s;
    }
    if (bishop < 0 || knight < 0)
        return 0;
    f = FILE_OF(b->king[!strong]), r = RANK_OF(b->king[!strong]);
    d = (FILE_OF(bishop) + RANK_OF(bishop)) & 1 ? f - r : f + r - 7;    /* light: a8 and h1; dark: a1 and h8 */
    return d < 0 ? -d : d;
}

int KARL_P6CALL own_evaluation(const Board *b)
{
    Board *w = (Board *)b;                      /* the sums are this function's alone in this build */
    int c, i, v;
    w->psq_mg = w->psq_eg = 0;
    w->pkey_lo = w->pkey_hi = 0;
    w->rook_files[0] = w->rook_files[1] = 0;
    for (c = 0; c < 2; c++)
        for (i = 0; i < b->pcount[c]; i++) {
            int s = b->plist[c][i], p = SQUARES(b)[s];
            w->psq_mg += piece_sq[p][s].mg;
            w->psq_eg += piece_sq[p][s].eg;
            if (KIND(p) == PAWN) {
                w->pkey_lo ^= piece_sq[p][s].lo;
                w->pkey_hi ^= piece_sq[p][s].hi;
            } else if (KIND(p) == ROOK)
                w->rook_files[c] += (u32)1 << (4 * FILE_OF(s));
        }
    v = evaluate_c(b);
    if (b->pcount[WHITE] == 1 || b->pcount[BLACK] == 1) {
        if (b->phase == 0)
            v /= 2;
        else {
            int f = FILE_OF(b->king[WHITE]) - FILE_OF(b->king[BLACK]), r = RANK_OF(b->king[WHITE]) - RANK_OF(b->king[BLACK]);
            int near = NEAR * (14 - (f < 0 ? -f : f) - (r < 0 ? -r : r));
            near += CORNER * corner_step(b, b->pcount[WHITE] == 1 ? BLACK : WHITE);
            v += b->pcount[b->side] == 1 ? -near : near;
        }
    }
    return v;
}

#if defined(KARL_ASM_NET) && defined(KARL_ASM_CHECK)
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Three ways to the same sums: the assembly's step, the C's, and a count from nothing. */
void net_step_check(const Board *b)
{
    u32 step[2][NET_WORDS], c[2][NET_WORDS];
    net_step_p6(b);
    memcpy(step, net_acc[b->ply], sizeof step);
    net_step_c(b);
    memcpy(c, net_acc[b->ply], sizeof c);
    net_refresh(b);
    if (memcmp(step, c, sizeof c) != 0 || memcmp(c, net_acc[b->ply], sizeof c) != 0) {
        fprintf(stderr, "net_step: the sums differ after move %lx\n", (unsigned long)b->hist[b->ply - 1].move);
        abort();
    }
}

static int net_out(const Board *b)
{
    int v = net_out_p6(b);
    if (v != net_out_c(b)) {
        fprintf(stderr, "net_out: %d, the C %d\n", v, net_out_c(b));
        abort();
    }
    return v;
}
#elif !defined(KARL_ASM_NET)
#define net_out net_out_c
#endif

#if !defined(KARL_ASM_NET) || defined(KARL_ASM_CHECK)
int evaluate_net(const Board *b)
{
    if (b->phase == 0 || b->pcount[WHITE] == 1 || b->pcount[BLACK] == 1)
        return own_evaluation(b);
    return net_out(b);
}
#endif
