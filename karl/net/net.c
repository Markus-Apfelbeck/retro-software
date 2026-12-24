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
 * they are made when such a position comes. Against a bare king two things are added to it (own_evaluation()). The C is the specification for net/net_p6.S. Our own code, MIT licence.
 */
#include <stddef.h>
#define KARL_BOARD_INSIDE       /* the board's make_move(), without the network's step */
#include "board.h"
#include "eval.h"
#include "net.h"

#define NET_ROWS
#define P(lo, hi) ((u32)((lo) + (hi) * 65536))
#define BIAS(lo, hi) P(lo, hi),
#define OUT(at, lo, hi) lo, hi,

/* a cache line is 32 bytes (Intel 242816, section 2.1): a view of 16 sums fills one */
#define LINE __attribute__((aligned(32)))
#define NET_WORDS 8
LINE const u32 net_in[768][NET_WORDS] = {
#include "weights.h"
};
static const u32 bias[NET_H / 2] = { NET_BIAS(BIAS) };
static const int out_weight[2 * NET_H] = { NET_OUT0(OUT) NET_OUT1(OUT) };

LINE u32 net_acc[MAX_HIST + 1][2][NET_H / 2];
LINE unsigned char net_clip[8192];              /* net_clip[4096 + x] is x clipped to 0..127 */
const u32 *net_rows[2][16];                     /* by view and piece: the row of the piece on the view's a1 */

static const u32 *row(int view, int p, int s)
{
    return net_rows[view][p] + (size_t)(((s + (s & 7)) >> 1) ^ (view ? 56 : 0)) * (NET_H / 2);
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

void net_refresh(const Board *b)
{
    int v, i, s;
    if (net_rows[0][PAWN] == 0)
        init();
    for (v = 0; v < 2; v++) {
        u32 *a = net_acc[b->ply][v];
        for (i = 0; i < NET_H / 2; i++)
            a[i] = bias[i];
        for (s = 0; s < 128; s++)
            if (!OFFBOARD(s) && SQUARES(b)[s] != EMPTY)
                for (i = 0; i < NET_H / 2; i++)
                    a[i] += row(v, SQUARES(b)[s], s)[i];
    }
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
        on = row(v, SQUARES(b)[to], to);
        off = row(v, M_PROMO(m) ? MAKE_PIECE(COLOUR(SQUARES(b)[to]), PAWN) : SQUARES(b)[to], from);
        for (i = 0; i < NET_H / 2; i++)
            a[i] = p[i] + on[i] - off[i];
        if (u->captured != EMPTY) {
            off = row(v, u->captured, (fl & F_EP) ? (from & 0x70) | (to & 7) : to);
            for (i = 0; i < NET_H / 2; i++)
                a[i] -= off[i];
        }
        if (fl & F_CASTLE) {
            int rf = to > from ? to + 1 : to - 2, rt = to > from ? to - 1 : to + 1;
            on = row(v, SQUARES(b)[rt], rt);
            off = row(v, SQUARES(b)[rt], rf);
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
 * Only these positions change; the earlier evaluation itself (make NET=) stays Willi III.3's.
 */
#define NEAR 12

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
    u32 step[2][NET_H / 2], c[2][NET_H / 2];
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
