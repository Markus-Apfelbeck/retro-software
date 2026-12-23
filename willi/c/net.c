/*
 * net.c -- Willi's evaluation by a small integer network (option Net), for the 68000.
 *
 * The network is that of the project's own engine Karl (karl/net): 768 inputs, one for each kind of
 * piece on each square, seen from White's side and, with the colours exchanged and the board turned
 * upside down, from Black's; NET_H sums a view; the output clips each sum to 0..127 and adds the
 * clipped values of both views, the side to move's first, each times a weight. The weights were
 * trained on Karl's games against itself with Karl's own scores (PROVENANCE).
 *
 * Two sums of 16 bits share a long word, lo + hi * 65536 as one number, so that one ADD.L adds both
 * exactly. Reading hi as the upper word rounds a negative lo down into it: hi is then smaller by 1.
 * That rounding belongs to the definition.
 *
 * The sums are made only where a position is evaluated. A place in the ring belongs to a ply and
 * carries the Zobrist key of the position its sums are for; net_sums() walks back along the undo
 * records to the last ply whose place carries the right key and steps forward from there, or counts
 * the board anew when that ply is too far away. make_move() and unmake_move() know nothing of it.
 * Sums are integers, so the way to them does not change them.
 *
 * Positions with kings and pawns only, or with a side that has its king alone, keep the hand-set
 * evaluation, which knows how these end games are won.
 *
 * Our own code, MIT licence.
 */
#include <stddef.h>
#include <stdlib.h>
#include "board.h"
#include "net.h"

#define P(lo, hi) ((u32)((lo) + (hi) * 65536))
#define NET_ROWS
static const u32 net_in[768][8] = {
#include "net_weights.h"
};
#define BIAS(lo, hi) P(lo, hi),
#define OUT(at, lo, hi) lo, hi,
static const u32 net_bias[NET_H / 2] = { NET_BIAS(BIAS) };
static const short net_weight[2][NET_H] = { { NET_OUT0(OUT) }, { NET_OUT1(OUT) } };

#define RING 128                    /* a power of two, at least the longest search path */
#define FAR_BACK 6                  /* steps that cost more than counting the pieces anew */

typedef struct {
    u32 key_lo, key_hi;             /* the position; 0, 0: none */
    u32 sum[2][NET_H / 2];          /* by view: White's, Black's */
} NetSums;
static NetSums ring[RING];

int eval_net = 0;

#ifdef NET_COUNT                    /* how much work a search gives the network (tests only) */
unsigned long net_outs, net_steps, net_takes, net_passes, net_counts;
#define TALLY(x) (x)++
#else
#define TALLY(x) ((void)0)
#endif

/* The row of piece p on 0x88 square s in a view. */
static const u32 *row(int view, int p, int s)
{
    int own = COLOUR(p) == view, sq64 = ((s + (s & 7)) >> 1) ^ (view ? 56 : 0);
    return net_in[(KIND(p) - 1 + (own ? 0 : 6)) * 64 + sq64];
}

static void count(const Board *b, NetSums *t)
{
    int v, c, i, k;
    TALLY(net_counts);
    for (v = 0; v < 2; v++) {
        for (i = 0; i < NET_H / 2; i++)
            t->sum[v][i] = net_bias[i];
        for (c = 0; c < 2; c++)
            for (k = 0; k < b->pcount[c]; k++) {
                int s = b->plist[c][k];
                const u32 *on = row(v, SQUARES(b)[s], s);
                for (i = 0; i < NET_H / 2; i++)
                    t->sum[v][i] += on[i];
            }
    }
}

/* The sums t after a move from the sums f before it; p is the piece on the target square after it. */
static void step(NetSums *t, const NetSums *f, const Undo *u, int p)
{
    u32 m = u->move;
    int from = M_FROM(m), to = M_TO(m), fl = M_FLAGS(m), v, i;
    if (!m)
        TALLY(net_passes);
    else {
        TALLY(net_steps);
        if (u->captured != EMPTY)
            TALLY(net_takes);
    }
    for (v = 0; v < 2; v++) {
        const u32 *on, *off;
        if (!m) {
            for (i = 0; i < NET_H / 2; i++)
                t->sum[v][i] = f->sum[v][i];
            continue;
        }
        on = row(v, p, to);
        off = row(v, M_PROMO(m) ? MAKE_PIECE(COLOUR(p), PAWN) : p, from);
        for (i = 0; i < NET_H / 2; i++)
            t->sum[v][i] = f->sum[v][i] + on[i] - off[i];
        if (u->captured != EMPTY) {
            off = row(v, u->captured, (fl & F_EP) ? (from & 0x70) | (to & 7) : to);
            for (i = 0; i < NET_H / 2; i++)
                t->sum[v][i] -= off[i];
        }
        if (fl & F_CASTLE) {
            int rook = MAKE_PIECE(COLOUR(p), ROOK);
            on = row(v, rook, to > from ? to - 1 : to + 1);
            off = row(v, rook, to > from ? to + 1 : to - 2);
            for (i = 0; i < NET_H / 2; i++)
                t->sum[v][i] += on[i] - off[i];
        }
    }
}

/* The piece that stood on square s after the move before record u[1], where only the records u[1] .. u[n] followed. */
static int piece_then(const Board *b, const Undo *u, int n, int s)
{
    int i;
    for (i = 1; i <= n; i++) {
        u32 m = u[i].move;
        if (!m)
            continue;
        if (M_FROM(m) == s) {           /* it left with this move: follow it to where it went */
            if (M_PROMO(m))
                return MAKE_PIECE(RANK_OF(M_TO(m)) == 7 ? WHITE : BLACK, PAWN);
            s = M_TO(m);
        } else if (M_TO(m) == s || ((M_FLAGS(m) & F_EP) && ((M_FROM(m) & 0x70) | (M_TO(m) & 7)) == s))
            return u[i].captured;       /* it was taken here */
    }
    return SQUARES(b)[s];
}

static const NetSums *net_sums(const Board *b)
{
    int ply = b->ply, p;
    NetSums *t = &ring[ply & (RING - 1)];
    if (t->key_lo == b->key_lo && t->key_hi == b->key_hi)
        return t;
    t->key_lo = b->key_lo;
    t->key_hi = b->key_hi;
    for (p = ply - 1; p >= 0 && ply - p <= FAR_BACK; p--) {
        const Undo *u = &b->hist[p];
        const NetSums *f = &ring[p & (RING - 1)];
        if (f->key_lo == u->key_lo && f->key_hi == u->key_hi) {
            for (; p < ply; p++) {
                u = &b->hist[p];
                t = &ring[(p + 1) & (RING - 1)];
                step(t, &ring[p & (RING - 1)], u, u->move ? piece_then(b, u, ply - 1 - p, M_TO(u->move)) : EMPTY);
                t->key_lo = p + 1 < ply ? u[1].key_lo : b->key_lo;
                t->key_hi = p + 1 < ply ? u[1].key_hi : b->key_hi;
            }
            return t;
        }
    }
    count(b, t);
    return t;
}

int net_applies(const Board *b)
{
    return b->phase != 0 && b->pcount[WHITE] != 1 && b->pcount[BLACK] != 1;
}

/* A shift of a negative number: every compiler this builds with keeps the sign, as the 68000's ASR does. */
int evaluate_net(const Board *b)
{
    const NetSums *t = net_sums(b);
    int side, i, sum = NET_OUT_BIAS;
    TALLY(net_outs);
#ifdef NET_CHECK
    {
        NetSums c;
        int v;
        count(b, &c);
        for (v = 0; v < 2; v++)
            for (i = 0; i < NET_H / 2; i++)
                if (c.sum[v][i] != t->sum[v][i])
                    abort();
    }
#endif
    for (side = 0; side < 2; side++) {
        const u32 *a = t->sum[b->side ^ side];
        const short *w = net_weight[side];
        for (i = 0; i < NET_H / 2; i++) {
            int lo = (short)(a[i] & 0xffff), hi = (short)(a[i] >> 16);
            sum += (lo < 0 ? 0 : lo > 127 ? 127 : lo) * w[2 * i] + (hi < 0 ? 0 : hi > 127 ? 127 : hi) * w[2 * i + 1];
        }
    }
    return sum >> NET_SHIFT;
}
