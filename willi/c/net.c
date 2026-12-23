/*
 * net.c -- Willi's evaluation by a small integer network (option Net), for the 68000.
 *
 * 768 inputs, one for each kind of piece on each square, seen from White's side and, with the colours
 * exchanged and the board turned upside down, from Black's; NET_H sums a view; the output clips each sum
 * to 0..NET_Q and adds the clipped values of both views, the side to move's first, each times a weight.
 * Where the weights come from: PROVENANCE.
 *
 * Four sums of 8 bits share a long word, sum 0 in the highest byte, where MOVE.B (An)+ meets it first.
 * A byte holds its sum plus 128 and is never negative, so that ADD.L and SUB.L of whole rows add four
 * sums exactly as long as each stays within -128..127, for which the training provides; one that does not
 * wraps, in C and assembly alike. Clip, weight and rounding are one table of 256 words a sum.
 *
 * The sums are made only where a position is evaluated. A place in the ring belongs to a ply and
 * carries the Zobrist key of the position its sums are for; net_sums() walks back along the undo
 * records to the last ply whose place carries the right key and steps forward from there, or counts
 * the board anew when there is none; net_prepare() gives a search the root's. make_move() and unmake_move() know nothing of it.
 * Sums are integers, so the way to them does not change them.
 *
 * Positions with kings and pawns only, or with a side that has its king alone, keep the hand-set
 * evaluation, which knows how these end games are won.
 *
 * Our own code, MIT licence.
 */
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "net.h"

#include "net_weights.h"
#define NET_ROWS
static const u32 net_in[768][NET_H / 4] = {
#include "net_weights.h"
};
static const u32 net_start[NET_H / 4] = { NET_START };
static const short net_weight[2][NET_H] = { NET_OUT };

#define RING 128                    /* a power of two, at least the longest search path */
#define FAR_BACK 12                 /* the longest way back; a step that is made serves every later position below it */

/* The ring, and the tables made from the weights once; not static: m68k/68000/net.s works on them. */
u32 net_key[RING][2];               /* the position whose sums a place holds; 0, 0: none */
u32 net_sum[RING][2][NET_H / 4];    /* by view: White's, Black's */
const u32 *net_rows[2][16];         /* by view and piece: the row of the piece on the view's first square */
short net_square[128][2];           /* by 0x88 square and view: how many bytes further the square's row is */
short net_product[2 * NET_H][256];  /* by sum and its byte: the clipped value times its weight, in 1/8 centipawn */
short net_out_bias = NET_OUT_BIAS >> 2;

int eval_net = 0;

void net_init(void)
{
    int v, p, s, i, k;
    for (v = 0; v < 2; v++) {
        for (p = 0; p < 16; p++)
            if (KIND(p) >= PAWN && KIND(p) <= KING)
                net_rows[v][p] = net_in[(KIND(p) - 1 + (COLOUR(p) == v ? 0 : 6)) * 64];
        for (s = 0; s < 128; s++)
            if (!(s & 0x88))
                net_square[s][v] = (short)((((s + (s & 7)) >> 1) ^ (v ? 56 : 0)) * (int)sizeof net_in[0]);
        for (i = 0; i < NET_H; i++)
            for (k = 0; k < 256; k++) {         /* the weights are in 1/256 of 1/32 centipawn */
                int x = k < 128 ? 0 : k > 128 + NET_Q ? NET_Q : k - 128;
                net_product[v * NET_H + i][k] = (short)(((int)net_weight[v][i] * x + 512) >> 10);
            }
    }
    for (i = 0; i < RING; i++)
        net_key[i][0] = net_key[i][1] = 0;
}

#ifdef NET_COUNT                    /* how much work a search gives the network (tests only) */
unsigned long net_outs, net_steps, net_takes, net_passes, net_counts;
#define TALLY(x) (x)++
#else
#define TALLY(x) ((void)0)
#endif

/* The row of piece p on 0x88 square s in a view. */
#define ROW(v, p, s) ((const u32 *)((const char *)net_rows[v][p] + net_square[s][v]))

static void count(const Board *b, u32 (*t)[NET_H / 4])
{
    int v, c, i, k;
    TALLY(net_counts);
    for (v = 0; v < 2; v++) {
        for (i = 0; i < NET_H / 4; i++)
            t[v][i] = net_start[i];
        for (c = 0; c < 2; c++)
            for (k = 0; k < b->pcount[c]; k++) {
                int s = b->plist[c][k];
                const u32 *on = ROW(v, SQUARES(b)[s], s);
                for (i = 0; i < NET_H / 4; i++)
                    t[v][i] += on[i];
            }
    }
}

/* The rook's part of a castling move. */
static void castle(u32 (*t)[NET_H / 4], u32 m)
{
    int from = M_FROM(m), to = M_TO(m), rook = MAKE_PIECE(RANK_OF(to) ? BLACK : WHITE, ROOK), v, i;
    for (v = 0; v < 2; v++) {
        const u32 *on = ROW(v, rook, to > from ? to - 1 : to + 1), *off = ROW(v, rook, to > from ? to + 1 : to - 2);
        for (i = 0; i < NET_H / 4; i++)
            t[v][i] += on[i] - off[i];
    }
}

/* The same for m68k/68000/net.s: the sums stand in the place of ply. */
void net_castle(int ply, u32 m)
{
    castle(net_sum[ply & (RING - 1)], m);
}

/* The sums t after a move from the sums f before it; p is the piece on the target square after it. */
static void step(u32 (*t)[NET_H / 4], u32 (*f)[NET_H / 4], const Undo *u, int p)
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
            for (i = 0; i < NET_H / 4; i++)
                t[v][i] = f[v][i];
            continue;
        }
        on = ROW(v, p, to);
        off = ROW(v, M_PROMO(m) ? MAKE_PIECE(COLOUR(p), PAWN) : p, from);
        for (i = 0; i < NET_H / 4; i++)
            t[v][i] = f[v][i] + on[i] - off[i];
        if (u->captured != EMPTY) {
            off = ROW(v, u->captured, (fl & F_EP) ? (from & 0x70) | (to & 7) : to);
            for (i = 0; i < NET_H / 4; i++)
                t[v][i] -= off[i];
        }
    }
    if (m && (fl & F_CASTLE))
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
    u32 *key = net_key[b->ply & (RING - 1)];
    key[0] = b->key_lo;
    key[1] = b->key_hi;
    count(b, net_sum[b->ply & (RING - 1)]);
}

/* The sums of the board's position, by view. */
static u32 (*net_sums(const Board *b))[NET_H / 4]
{
    int ply = b->ply, p, to;
    u32 *key = net_key[ply & (RING - 1)];
    if (key[0] == b->key_lo && key[1] == b->key_hi)
        return net_sum[ply & (RING - 1)];
    for (p = ply - 1; p >= 0 && ply - p <= FAR_BACK; p--) {
        const Undo *u = &b->hist[p];
        key = net_key[p & (RING - 1)];
        if (key[0] == u->key_lo && key[1] == u->key_hi) {
            for (; p < ply; p++) {
                u = &b->hist[p];
                to = (p + 1) & (RING - 1);
                step(net_sum[to], net_sum[p & (RING - 1)], u, u->move ? net_piece_then(b, u, ply - 1 - p, M_TO(u->move)) : EMPTY);
                net_key[to][0] = p + 1 < ply ? u[1].key_lo : b->key_lo;
                net_key[to][1] = p + 1 < ply ? u[1].key_hi : b->key_hi;
            }
            return net_sum[ply & (RING - 1)];
        }
    }
    net_recount(b);
    return net_sum[ply & (RING - 1)];
}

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

/* A shift of a negative number: every compiler this builds with keeps the sign, as the 68000's ASR does. */
int evaluate_net(const Board *b)
{
    u32 (*t)[NET_H / 4] = net_sums(b);
    int side, i, sum = net_out_bias;
#ifdef NET_CHECK
    {
        u32 c[2][NET_H / 4];
        count(b, c);
        if (memcmp(c, t, sizeof c) != 0)
            abort();
    }
#endif
    TALLY(net_outs);
    for (side = 0; side < 2; side++)
        for (i = 0; i < NET_H; i++)
            sum += net_product[side * NET_H + i][t[b->side ^ side][i >> 2] >> (24 - 8 * (i & 3)) & 255];
    return sum >> 3;
}
