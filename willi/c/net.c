/*
 * net.c -- Willi's evaluation by a small integer network (option Net), for the 68000.
 *
 * 768 inputs, one for each kind of piece on each square, seen from White's side and, with the colours
 * exchanged and the board turned upside down, from Black's; NET_H sums a view; the output clips each sum
 * to 0..NET_Q and adds the clipped values of both views, the side to move's first, each times a weight.
 * Where the weights come from: PROVENANCE.
 *
 * Four sums of 8 bits share a long word, sum 0 in the highest byte, where MOVE.B (An)+ meets it first.
 * A byte holds its sum plus the sum's own offset, so that ADD.L and SUB.L of whole rows add four sums
 * exactly as long as each stays within -offset .. 255 - offset. The offsets place that window where the
 * sums of real positions lie. A sum outside it wraps and moves its neighbour by one, in C and assembly
 * alike: the NET_CHECK build counts such positions, and each new network's rate is to be reported.
 * Clip, weight and rounding are one table, a row of 256 bytes for each value of a sum's byte.
 *
 * The sums are made only where a position is evaluated. A place in the ring belongs to a ply and
 * carries the Zobrist key of the position its sums are for; net_sums() walks back along the undo
 * records to the last ply whose place carries the right key and steps forward from there, or counts
 * the board anew when there is none; net_prepare() gives a search the root's. make_move() and
 * unmake_move() know nothing of it.
 * Sums are integers, so the way to them does not change them.
 *
 * Positions with kings and pawns only, or with a side that has its king alone, keep the hand-set
 * evaluation, which knows how these end games are won.
 *
 * Our own code, MIT licence.
 */
#include "config.h"
#if !WILLI_NET                      /* a build without the network: what the evaluation routine still names */
#include <stdlib.h>
int eval_net = 0;
void net_eval_68k_r(void);
void net_eval_68k_r(void) { abort(); }
#else
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "net.h"

#include "net_weights.h"
#define NET_ROWS
static const u32 net_in[768][2][NET_H / 4] = {        /* by piece and square: its row in White's view, then in Black's */
#include "net_weights.h"
};
static const u32 net_start[NET_H / 4] = { NET_START };
static const int net_weight[2][NET_H] = { NET_OUT };
static const unsigned char net_offset[NET_H] = { NET_OFFSET };

#define RING 128                    /* a power of two, at least the longest search path */
#define NET_LONGS (NET_H / 2)       /* the long words of both views */
#define FAR_BACK 12                 /* the longest way back; a step that is made serves every later position below it */

/* A ply's place: 64 bytes for 16 sums a view, 128 for 32, 256 for 48 and 64, so that its address is a shift. */
#define PLACE_LONGS (NET_H == 16 ? 16 : NET_H == 32 ? 32 : 64)
typedef struct {
    u32 key[2];                     /* the position whose sums it holds; 0, 0: none */
    u32 sum[NET_LONGS];             /* White's view, then Black's */
    u32 free[PLACE_LONGS - 2 - NET_LONGS];
} NetPlace;

/* The ring, and the tables made from the weights once; not static: m68k/68000/net.s works on them. */
NetPlace net_ring[RING];
const u32 *net_rows[16];            /* by piece: its rows on a1 */
u32 net_square[128];                /* by 0x88 square: how many bytes further the square's rows are */
/* By a sum's byte and the sum: the clipped value times its weight, in 1/8 centipawn. The rows stand in the order of the
 * byte as a signed number, so that the byte in the upper half of a word is the row's offset from the middle. */
short net_product[256][128];
#define NET_ROW(k) ((k) ^ 128)
short net_out_bias = NET_OUT_BIAS >> 2;

int eval_net = 0;

/* One sum's column of net_product, for the bytes k in their order. A clipped sum x gives x times its weight w (in a squared
 * network x * x * w / NET_Q), in 1/8 centipawn, rounded; the weights are in 1/256 of 1/32 centipawn. That is
 * the floor of (w * x * x + unit / 2) / unit, and from one x to the next it goes on by a step: `rest` keeps what is
 * left over. The divisions that
 * this saves took an Amiga 500 nine seconds at every start. */
static void product_column(int column, int w, int offset)
{
    const long unit = NET_SQUARE ? 1024L * NET_Q : 1024;
    long rest = unit / 2, step = w;
    short value = 0;
    int k;
    for (k = offset < 0 ? offset : 0; k < 256; k++) {
        if (k > offset && k - offset <= NET_Q) {
            rest += step;
            if (NET_SQUARE)
                step += 2 * (long)w;        /* x * x grows by 2 x - 1 */
            while (rest >= unit) {
                rest -= unit;
                value++;
            }
            while (rest < 0) {
                rest += unit;
                value--;
            }
        }
        if (k >= 0)
            net_product[NET_ROW(k)][column] = value;
    }
}

void net_init(void)
{
    int v, p, s, i;
    for (p = 0; p < 16; p++)
        if (KIND(p) >= PAWN && KIND(p) <= KING)
            net_rows[p] = net_in[(KIND(p) - 1 + (COLOUR(p) == WHITE ? 0 : 6)) * 64][0];
    for (s = 0; s < 128; s++)
        if (!(s & 0x88))
            net_square[s] = (u32)(((s + (s & 7)) >> 1) * (int)sizeof net_in[0]);
    for (v = 0; v < 2; v++)
        for (i = 0; i < NET_H; i++)
            product_column(v * NET_H + i, net_weight[v][i], net_offset[i]);
    for (i = 0; i < RING; i++)
        net_ring[i].key[0] = net_ring[i].key[1] = 0;
}

#ifdef NET_COUNT                    /* how much work a search gives the network (tests only) */
unsigned long net_outs, net_steps, net_takes, net_passes, net_counts;
#define TALLY(x) (x)++
#else
#define TALLY(x) ((void)0)
#endif

/* The rows of piece p on 0x88 square s, both views' in one. */
#define ROW(p, s) ((const u32 *)((const char *)net_rows[p] + net_square[s]))

static void count(const Board *b, u32 *t)
{
    int c, i, k;
    TALLY(net_counts);
    for (i = 0; i < NET_LONGS; i++)
        t[i] = net_start[i % (NET_H / 4)];
    for (c = 0; c < 2; c++)
        for (k = 0; k < b->pcount[c]; k++) {
            int s = b->plist[c][k];
            const u32 *on = ROW(SQUARES(b)[s], s);
            for (i = 0; i < NET_LONGS; i++)
                t[i] += on[i];
        }
}

/* The rook's part of a castling move. */
static void castle(u32 *t, u32 m)
{
    int from = M_FROM(m), to = M_TO(m), rook = MAKE_PIECE(RANK_OF(to) ? BLACK : WHITE, ROOK), i;
    const u32 *on = ROW(rook, to > from ? to - 1 : to + 1), *off = ROW(rook, to > from ? to + 1 : to - 2);
    for (i = 0; i < NET_LONGS; i++)
        t[i] += on[i] - off[i];
}

/* The same for m68k/68000/net.s: the sums stand in the place of ply. */
void net_castle(int ply, u32 m)
{
    castle(net_ring[ply & (RING - 1)].sum, m);
}

/* The sums t after a move from the sums f before it; p is the piece on the target square after it. */
static void step(u32 *t, const u32 *f, const Undo *u, int p)
{
    u32 m = u->move;
    int from = M_FROM(m), to = M_TO(m), fl = M_FLAGS(m), i;
    const u32 *on, *off;
    if (!m) {
        TALLY(net_passes);
        for (i = 0; i < NET_LONGS; i++)
            t[i] = f[i];
        return;
    }
    TALLY(net_steps);
    on = ROW(p, to);
    off = ROW(M_PROMO(m) ? MAKE_PIECE(COLOUR(p), PAWN) : p, from);
    for (i = 0; i < NET_LONGS; i++)
        t[i] = f[i] + on[i] - off[i];
    if (u->captured != EMPTY) {
        TALLY(net_takes);
        off = ROW(u->captured, (fl & F_EP) ? (from & 0x70) | (to & 7) : to);
        for (i = 0; i < NET_LONGS; i++)
            t[i] -= off[i];
    }
    if (fl & F_CASTLE)
        castle(t, m);
}

/* The piece that stood on square s after the move before record u[1], where only the records u[1] .. u[n] followed. */
int net_piece_then(const Board *b, const Undo *u, int n, int s)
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

/* The board's sums counted anew into its ply's place. */
void net_recount(const Board *b)
{
    NetPlace *t = &net_ring[b->ply & (RING - 1)];
    t->key[0] = b->key_lo;
    t->key[1] = b->key_hi;
    count(b, t->sum);
}

/* The sums of the board's position. */
static const u32 *net_sums(const Board *b)
{
    int ply = b->ply, p;
    NetPlace *f = &net_ring[ply & (RING - 1)], *t;
    if (f->key[0] == b->key_lo && f->key[1] == b->key_hi)
        return f->sum;
    for (p = ply - 1; p >= 0 && ply - p <= FAR_BACK; p--) {
        const Undo *u = &b->hist[p];
        f = &net_ring[p & (RING - 1)];
        if (f->key[0] == u->key_lo && f->key[1] == u->key_hi) {
            for (; p < ply; p++, f = t) {
                u = &b->hist[p];
                t = &net_ring[(p + 1) & (RING - 1)];
                step(t->sum, f->sum, u, u->move ? net_piece_then(b, u, ply - 1 - p, M_TO(u->move)) : EMPTY);
                t->key[0] = p + 1 < ply ? u[1].key_lo : b->key_lo;
                t->key[1] = p + 1 < ply ? u[1].key_hi : b->key_hi;
            }
            return f->sum;
        }
    }
    net_recount(b);
    return net_ring[ply & (RING - 1)].sum;
}

#ifdef NET_CHECK                    /* tests only */
#include <stdio.h>
static unsigned long net_seen, net_wrapped;

static void report(void)
{
    fprintf(stderr, "net: %lu evaluations, %lu with a sum outside its window\n", net_seen, net_wrapped);
}

/* A row's weights as they were before the packing: a negative one has borrowed from the byte above it. */
static void unpack(const u32 *row, int *to, int sign)
{
    int i, k;
    for (i = 0; i < NET_H / 4; i++) {
        u32 w = row[i];
        for (k = 3; k >= 0; k--) {
            int x = (int)((w & 255) ^ 128) - 128;
            to[4 * i + k] += sign * x;
            w = (w - (u32)x) >> 8;
        }
    }
}

/* The sums t are those of a count anew, and that count in ints stays within the window. */
static void check(const Board *b, const u32 *t)
{
    u32 c[NET_LONGS];
    int sum[NET_H], v, i, k, side, out = 0;
    count(b, c);
    if (memcmp(c, t, sizeof c) != 0)
        abort();
    if (net_seen++ == 0)
        atexit(report);
    for (v = 0; v < 2; v++) {
        for (i = 0; i < NET_H; i++)         /* the start words hold bytes, all of them positive */
            sum[i] = (int)(net_start[i >> 2] >> (24 - 8 * (i & 3)) & 255);
        for (side = 0; side < 2; side++)
            for (k = 0; k < b->pcount[side]; k++) {
                int s = b->plist[side][k];
                unpack(ROW(SQUARES(b)[s], s) + v * (NET_H / 4), sum, 1);
            }
        for (i = 0; i < NET_H; i++)
            out |= sum[i] < 0 || sum[i] > 255;
    }
    net_wrapped += out;
}
#endif

/* Before a search: the root's sums, so that no position in it is far from a place that holds. */
void net_prepare(const Board *b)
{
    if (eval_net)
        net_sums(b);
}

int net_applies(const Board *b)
{
    return b->phase != 0 && b->pcount[WHITE] != 1 && b->pcount[BLACK] != 1;
}

/* The total is a word, as in the assembly: the output's bias and products, in 1/8 centipawn, stay below 32,768. A shift of a
 * negative number: every compiler this builds with keeps the sign, as the 68000's ASR does. */
int evaluate_net(const Board *b)
{
    const u32 *t = net_sums(b);
    int side, i, sum = net_out_bias;
#ifdef NET_CHECK
    check(b, t);
#endif
    TALLY(net_outs);
    for (side = 0; side < 2; side++)
        for (i = 0; i < NET_H; i++)
            sum += net_product[NET_ROW(t[(b->side ^ side) * (NET_H / 4) + (i >> 2)] >> (24 - 8 * (i & 3)) & 255)][side * NET_H + i];
    return (short)sum >> 3;
}
#endif
