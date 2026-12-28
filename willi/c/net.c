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
 * Black's view of a piece is White's view of the other colour's piece on the square turned upside down, so one set of rows
 * serves both. The pieces stand in it from the black king to the black pawn and on from the white pawn to the white king: with
 * the rows' places counted from the middle, the other view's place has all bits above the file's inverted, OTHER_VIEW.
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
 * 96 sums a view (a net_weights.h with NET_H 96). The 68000 finds a product by an address with 128 columns of words in a row, 64 sums
 * of both views; the last 32 have a second table, net_more[]. Only half of its 256 bytes a row hold products, and the last 32
 * weights of the network's rows lie between them: a row's place, counted from the middle, is then the same number in net_in and in net_more. The place in the ring holds
 * White's sums 0 to 63, Black's, Black's 64 to 95 and White's, which spares the 68000 a turn of the view. Without NET_H 96 nothing of this is there.
 *
 * Our own code, MIT licence.
 */
#include "config.h"
#if !WILLI_NET                      /* a build without the network: what the evaluation routine still names */
#include <stdlib.h>
int eval_net = 0, eval_bare_pawns = 0;
void net_eval_68k_r(void);
void net_eval_68k_r(void) { abort(); }
void net_hand_68k_r(void);
void net_hand_68k_r(void) { abort(); }
#else
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "net.h"

#define NET_KNOWS_PARTS             /* one with NET_PARTS asks for this, for the same reason */
#define NET_KNOWS_TAILS             /* a net_weights.h with NET_LEAKS and NET_TOPS asks for it: an older net.c would leave them out without a word */
#define NET_KNOWS_MORE              /* and one with NET_H 96, whose rows stand in two parts, for this */
#include "net_weights.h"
#if NET_H == 96
#define FIRST_H 64                  /* the sums of the first table */
#else
#define FIRST_H NET_H
#endif
#define NET_ROWS
const u32 net_in[768][FIRST_H / 4] = {      /* by piece and square: its row in White's view; m68k/68000/net.s reads it too */
#include "net_weights.h"
};
#if NET_H == 96
#ifdef WILLI_AMIGA
__attribute__((section(".netmore")))        /* a hunk of its own (amiga/link.ld) */
#endif
NetMore net_more[1024] = {          /* net.h: the row of net_in[r] goes on in net_more[128 + r] */
#define NONE_4 { { 0 }, { 0 } }, { { 0 }, { 0 } }, { { 0 }, { 0 } }, { { 0 }, { 0 } }
#define NONE_32 NONE_4, NONE_4, NONE_4, NONE_4, NONE_4, NONE_4, NONE_4, NONE_4
    NONE_32, NONE_32, NONE_32, NONE_32,
#undef NET_ROWS
#define NET_MORE
#include "net_weights.h"
};
#endif
static const u32 net_start[NET_H / 4] = { NET_START };
static const unsigned char net_offset[NET_H] = { NET_OFFSET };
/* What net_init() makes the curves from, read once at the start: 24 and 16 bits a number, for in a small program they stay in its memory to
 * the end. A number that does not fit is an error here, and m68k/gen/net000.py refuses it too. */
#ifdef __GNUC__
typedef struct { int n : 24; } __attribute__((packed)) Packed;
#pragma GCC diagnostic push
#ifdef __clang__
#pragma GCC diagnostic error "-Wconstant-conversion"
#pragma GCC diagnostic error "-Wbitfield-constant-conversion"
#else
#pragma GCC diagnostic error "-Woverflow"
#endif
#pragma GCC diagnostic ignored "-Wmissing-braces"
#else
typedef struct { int n; } Packed;
#endif
static const Packed net_weight[2][NET_H] = { NET_OUT };
#ifdef NET_SLOPES
static const Packed net_slope[2][NET_H] = { NET_SLOPES };  /* w * x * x + slope * x: the output's curves need not be pure squares */
#define SLOPE(v, i) net_slope[v][i].n
#else
#define SLOPE(v, i) 0
#endif
/* The curves' tails: a sum x below 0 adds leak * x (at x = 0 every curve is 0), and one above NET_Q adds top * (x * x - NET_Q * NET_Q), up to x = NET_TOP.
 * Without them a sum below 0 counts as 0 and one above NET_Q as NET_Q. A unit that the 68000 does not ask when it is silent (NET_QUIET) has no leak. */
#define NET_TOP 80
#ifdef NET_LEAKS
static const Packed net_leak[2][NET_H] = { NET_LEAKS };
static const short net_top[2][NET_H] = { NET_TOPS };
#define LEAK(v, i) net_leak[v][i].n
#define TOP(v, i) net_top[v][i]
#else
#define LEAK(v, i) 0
#define TOP(v, i) 0
#endif
#ifdef __GNUC__
#pragma GCC diagnostic pop
#endif

#define RING 64                     /* a power of two. A place names its position, so a path longer than the ring costs counts, not errors */
#define NET_LONGS (NET_H / 2)       /* the long words of both views */
#define FAR_BACK 12                 /* the longest way back; a step that is made serves every later position below it */

/* A ply's place: 64 bytes for 16 sums a view, 128 for 32, 256 for 48 to 96, so that its address is a shift. */
#define PLACE_LONGS (NET_H == 16 ? 16 : NET_H == 32 ? 32 : 64)
typedef struct {
    u32 key[2];                     /* the position whose sums it holds; 0, 0: none */
    u32 sum[NET_LONGS];             /* White's view, then Black's */
    u32 free[PLACE_LONGS - 2 - NET_LONGS];
} NetPlace;
/* The blocks that a place's sums stand in: a view each, or with 96 sums White's first 64, Black's, Black's last 32, White's. */
#if NET_H == 96
#define NET_BLOCKS 4
#define BLOCK_LONGS(k) ((k) < 2 ? 16 : 8)
#define BLOCK_AT(k) ((k) < 2 ? (k) * 16 : (k) * 8 + 16)
#define START_OF(i) ((i) < 32 ? (i) & 15 : 16 + ((i) & 7))          /* a place's long word i begins as this one of net_start */
#define LONG_OF(v, i) ((i) < 16 ? (v) * 16 + (i) : 24 - (v) * 8 + (i))  /* where long word i of view v stands */
#else
#define NET_BLOCKS 2
#define BLOCK_LONGS(k) (NET_H / 4)
#define BLOCK_AT(k) ((k) * (NET_H / 4))
#define START_OF(i) ((i) % (NET_H / 4))
#define LONG_OF(v, i) ((v) * (NET_H / 4) + (i))
#endif

/* The ring, and the tables made from the weights once; not static: m68k/68000/net.s works on them. */
NetPlace net_ring[RING];
int net_rows[16];                   /* by piece: its row on a1, in bytes from the middle of net_in */
int net_square[128];                /* by 0x88 square: how many bytes further the square's row is */
/* The products and their total are counted in parts of a centipawn: 8 to one, or 4: every net_weights.h says which (NET_PARTS). The total is a word: with
 * eighths it goes to 4,096 centipawns, with quarters to 8,192, and the rounding of the 128 products is twice as coarse. */
#ifndef NET_PARTS
#error "net_weights.h does not say in what parts of a centipawn it counts: #define NET_PARTS 8, as every network up to 27 December 2026, or 4"
#endif
#if NET_PARTS != 8 && NET_PARTS != 4
#error "NET_PARTS is 8 or 4: m68k/gen/net000.py and net020.py shift the total by 3 or 2"
#endif
#define PARTS_SHIFT (NET_PARTS == 8 ? 3 : 2)
#if NET_H == 96                         /* m68k/gen/net020.py knows 64 sums at the most: with 96 the 68020 and its successors do it in C */
#undef ASM68K_NET
#endif
#ifdef ASM68K                           /* the routines have the shift written in: they must be of the same unit as net_weights.h */
#include "m68k/layout.h"
#if ASM_NET_PARTS != NET_PARTS
#error "net_weights.h and the files of m68k/ count the products in different units (NET_PARTS): run m68k/gen/gen_asm68k.py"
#endif
#if (NET_H == 96) != defined(ASM_NET_MORE)
#error "net_weights.h and the files of m68k/ are of different widths (NET_H 96 or not): run m68k/gen/gen_asm68k.py"
#endif
#endif
/* By a sum's byte and the sum: the clipped value times its weight, in such parts. The rows stand in the order of the
 * byte as a signed number, so that the byte in the upper half of a word is the row's offset from the middle. */
short net_product[256][128];         /* 64 KB: product_run() counts on it */
#define NET_ROW(k) ((k) ^ 128)
/* A product's place, k the sum's byte, c its column: the sums of the side to move's view, then those of the other. */
#if NET_H == 96
#define IN_MORE(c) ((c) % 96 >= 64)
#define MORE_AT(c) ((c) / 96 * 128 + 32 + ((c) % 96 - 64) / 16 * 64 + (c) % 16 * 2)    /* the side to move's two groups of 16, then the other's */
#define PRODUCT(k, c) (*(short *)(IN_MORE(c) ? (char *)net_more + NET_ROW(k) * 256 + MORE_AT(c) : (char *)&net_product[NET_ROW(k)][(c) / 96 * 64 + (c) % 96]))
#else
#define PRODUCT(k, c) net_product[NET_ROW(k)][c]
#endif
short net_out_bias = NET_OUT_BIAS >> (5 - PARTS_SHIFT);   /* the file has it in 1/32 centipawn */

/* The values of positions evaluated not long ago. One evaluation in six in the middle game and one in four in the end game is of
 * a position the program has evaluated before: a node that ends on its static evaluation leaves nothing in the transposition
 * table. A value depends on the position alone, so the search is the same with it. Index: bits 3 to 13 of the lower key, which
 * are the offset of a place; the check: the upper key. It is kept from move to move. m68k/68000/net.s reads and writes it, and
 * there it also holds the hand-set values of the positions that net_applies() leaves out. */
NetMemo net_memo[NET_MEMO];

int eval_net = 0, eval_bare_pawns = 0;

/* One sum's column of net_product. A clipped sum x gives x times its weight w (in a squared
 * network x * x * w / NET_Q), in parts of a centipawn, rounded; the weights are in 1/256 of 1/32 centipawn. In eighths that is
 * the floor of (w * x * x + UNIT / 2) / UNIT, and from one x to the next it goes on by a step, which itself goes on by the same amount
 * each time. Value and step are each kept as whole UNITs and what is left over, so that an entry takes four additions and two
 * comparisons, on a 68000 a fraction of a multiplication or of a division (which took an Amiga 500 nine seconds at every start). */
#define UNIT ((NET_SQUARE ? 1024L * NET_Q : 1024L) * (8 / NET_PARTS))
static short run_value;             /* where the last run ended */
static long run_rest;

/* The whole UNITs in *v, rounded down; the rest stays. */
static short whole_units(long *v)
{
    short n = 0;
    while (*v >= UNIT)
        *v -= UNIT, n++;
    while (*v < 0)
        *v += UNIT, n--;
    return n;
}

/* The n entries from byte k on, upwards (way 1) or downwards (-1): each is the one before and a step, and the step grows by growth. */
static void product_run(int column, int k, int way, int n, long step, long growth)
{
    short steps = whole_units(&step), grows = whole_units(&growth), value = run_value;
    long rest = run_rest;
    /* the row of byte k is NET_ROW(k): as a place in the table it goes on by a row and comes round in 16 bits */
#if NET_H == 96
    char *table = IN_MORE(column) ? (char *)net_more : (char *)net_product;
    unsigned short at = (unsigned short)(NET_ROW(k & 255) * 256 + (IN_MORE(column) ? MORE_AT(column) : 2 * (column / 96 * 64 + column % 96)));
    unsigned short row = (unsigned short)(way * 256);
#else
#define table ((char *)net_product)
    unsigned short at = (unsigned short)(NET_ROW(k & 255) * 256 + 2 * column), row = (unsigned short)(way * 256);
#endif
    for (; n > 0; n--, at += row) {
        value += steps;
        rest += step;
        if (rest >= UNIT)
            rest -= UNIT, value++;
        *(short *)(table + at) = value;
        steps += grows;
        step += growth;
        if (step >= UNIT)
            step -= UNIT, steps++;
    }
    run_value = value;
    run_rest = rest;
#undef table
}

static void product_column(int column, long w, long slope, long leak, long top, int offset)
{
    int above = 255 - offset, tail = above - NET_Q, flat = above - NET_TOP;     /* the bytes above x = 0, above NET_Q, above NET_TOP */
    run_value = 0;
    run_rest = UNIT / 2;
    product_run(column, offset, -1, 1, 0, 0);                                   /* x = 0 */
    product_run(column, offset - 1, -1, offset, -leak, 0);
    run_value = 0;
    run_rest = UNIT / 2;
    product_run(column, offset + 1, 1, above < NET_Q ? above : NET_Q, w + slope, NET_SQUARE ? 2 * w : 0);       /* x * x grows by 2 x - 1 */
    product_run(column, offset + NET_Q + 1, 1, tail < NET_TOP - NET_Q ? tail : NET_TOP - NET_Q, (2 * NET_Q + 1) * top, 2 * top);
    product_run(column, offset + NET_TOP + 1, 1, flat, 0, 0);
}

void net_init(void)
{
    int v, p, s, i;
    for (p = 0; p < 16; p++)
        if (KIND(p) >= PAWN && KIND(p) <= KING)
            net_rows[p] = (COLOUR(p) == WHITE ? KIND(p) - 1 : -KIND(p)) * 64 * (int)sizeof net_in[0];
    for (s = 0; s < 128; s++)
        if (!(s & 0x88))
            net_square[s] = ((s + (s & 7)) >> 1) * (int)sizeof net_in[0];
    for (v = 0; v < 2; v++)
        for (i = 0; i < NET_H; i++)
            product_column(v * NET_H + i, net_weight[v][i].n, SLOPE(v, i), LEAK(v, i), TOP(v, i), net_offset[i]);
    for (i = 0; i < RING; i++)
        net_ring[i].key[0] = net_ring[i].key[1] = 0;
    for (i = 0; i < NET_MEMO; i++)
        net_memo[i].key = 0;
}

#ifdef NET_COUNT                    /* how much work a search gives the network (tests only) */
unsigned long net_outs, net_steps, net_takes, net_passes, net_counts;
#define TALLY(x) (x)++
#else
#define TALLY(x) ((void)0)
#endif

/* The row of piece p on 0x88 square s in White's view (v 0) or Black's (v 1). */
#define OTHER_VIEW (-8 * (int)sizeof net_in[0])
#if NET_H != 96 || defined(NET_CHECK) || defined(NET_UNITS)
static const u32 *row(int p, int s, int v)
{
    int at = net_rows[p] + net_square[s];
    return (const u32 *)((const char *)net_in[384] + (v ? at ^ OTHER_VIEW : at));
}
#endif

/* The part of that row for block k of a place. */
#if NET_H == 96
static const u32 *block(int p, int s, int k)
{
    int at = net_rows[p] + net_square[s];
    if (k == 1 || k == 2)
        at ^= OTHER_VIEW;
    return (const u32 *)((k < 2 ? (const char *)net_in[384] : (const char *)&net_more[512]) + at);
}
#else
#define block row
#endif

/* The row's words onto the sums t, or off them. */
static void put_on(u32 *t, int p, int s)
{
    int v, i;
    for (v = 0; v < NET_BLOCKS; v++) {
        const u32 *on = block(p, s, v);
        for (i = 0; i < BLOCK_LONGS(v); i++)
            *t++ += on[i];
    }
}

static void take_off(u32 *t, int p, int s)
{
    int v, i;
    for (v = 0; v < NET_BLOCKS; v++) {
        const u32 *off = block(p, s, v);
        for (i = 0; i < BLOCK_LONGS(v); i++)
            *t++ -= off[i];
    }
}

static void count(const Board *b, u32 *t)
{
    int c, i, k;
    TALLY(net_counts);
    for (i = 0; i < NET_LONGS; i++)
        t[i] = net_start[START_OF(i)];
    for (c = 0; c < 2; c++)
        for (k = 0; k < b->pcount[c]; k++) {
            int s = b->plist[c][k];
            put_on(t, SQUARES(b)[s], s);
        }
}

/* The rook's part of a castling move. */
static void castle(u32 *t, u32 m)
{
    int from = M_FROM(m), to = M_TO(m), rook = MAKE_PIECE(RANK_OF(to) ? BLACK : WHITE, ROOK);
    put_on(t, rook, to > from ? to - 1 : to + 1);
    take_off(t, rook, to > from ? to + 1 : to - 2);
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
    int from = M_FROM(m), to = M_TO(m), fl = M_FLAGS(m), v, i;
    if (!m) {
        TALLY(net_passes);
        for (i = 0; i < NET_LONGS; i++)
            t[i] = f[i];
        return;
    }
    TALLY(net_steps);
    for (v = 0; v < NET_BLOCKS; v++) {
        const u32 *on = block(p, to, v), *off = block(M_PROMO(m) ? MAKE_PIECE(COLOUR(p), PAWN) : p, from, v);
        for (i = 0; i < BLOCK_LONGS(v); i++)
            t[BLOCK_AT(v) + i] = f[BLOCK_AT(v) + i] + on[i] - off[i];
    }
    if (u->captured != EMPTY) {
        TALLY(net_takes);
        take_off(t, u->captured, (fl & F_EP) ? (from & 0x70) | (to & 7) : to);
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
#if WILLI_LATE_SUMS
    int i;
#endif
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
#if WILLI_LATE_SUMS                 /* Lnt_nameless in m68k/68000-late/net.s */
                for (i = p + 1; i < ply && b->phase <= 4 * (ply - p - 1); i++)
                    if (M_PROMO(b->hist[i].move))
                        t->key[0] = t->key[1] = 0;
#endif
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
static void unpack(int p, int s, int v, int *to, int sign)
{
    int i, k;
    for (i = 0; i < NET_H / 4; i++) {
        u32 w = i < FIRST_H / 4 ? row(p, s, v)[i] : block(p, s, 3 - v)[i - FIRST_H / 4];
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
                unpack(SQUARES(b)[s], s, v, sum, 1);
            }
        for (i = 0; i < NET_H; i++)
            out |= sum[i] < 0 || sum[i] > 255;
    }
    net_wrapped += out;
}
#endif

/* Before a search: the root's sums, so that no position in it is far from a place that holds.
 *
 * The network has learnt from games, and its sums are bytes. With one side 27 pawns or more ahead some leave the byte, and the value is
 * rubbish. The whole search from a root with a lead of NET_LEAD pawns or more therefore takes the hand-set evaluation, which is
 * enough to win there: eval_net is then -1. The rule is asked once a search and costs the evaluation nothing. */
#define NET_LEAD 18
void net_prepare(const Board *b)
{
    int lead = 0, side, was = eval_net, i;
    if (!eval_net)
        return;
    for (side = 0; side < 2; side++)
        lead = b->count[MAKE_PIECE(side, PAWN)] + 3 * (b->count[MAKE_PIECE(side, KNIGHT)] + b->count[MAKE_PIECE(side, BISHOP)])
            + 5 * b->count[MAKE_PIECE(side, ROOK)] + 9 * b->count[MAKE_PIECE(side, QUEEN)] - lead;
    eval_net = lead >= NET_LEAD || lead <= -NET_LEAD ? -1 : 1;
    if (eval_net != was) {          /* m68k/68000-late/net.s keeps the hand-set values of such a search in net_memo[], too */
        for (i = 0; i < NET_MEMO; i++)
            net_memo[i].key = 0;
        for (i = 0; i < RING; i++)
            net_ring[i].key[0] = net_ring[i].key[1] = 0;
    }
#if WILLI_LATE_SUMS
    /* That routine asks no more after a quiet move from a place that holds: so a place names only what the network judges. */
    if (eval_net < 0 || !net_applies(b))
        return;
#endif
    net_sums(b);
}

int net_applies(const Board *b)
{
    return b->phase != 0 && b->pcount[WHITE] != 1 && b->pcount[BLACK] != 1;
}

/* A pawn about to promote is worth more to the hand-set evaluation than the queen it becomes, so against a king alone the
 * promotion waited, now and then until the fifty-move rule. With kings and pawns only, and one king alone, the
 * value is halved: the order of such positions stays as it is, and every queen is above them. */
int bare_pawns(const Board *b, int v)
{
    if (eval_bare_pawns && b->phase == 0 && (b->pcount[WHITE] == 1 || b->pcount[BLACK] == 1))
        return v / 2;
    return v;
}

#ifdef ASM68K_NET                   /* m68k/68020-030/net.s, m68k/68020-040/net.s; the 68000's net.s does it all */
/*
 * The last step and the output in one pass: the new sums t from the old ones f, and from each new sum its product, while it is in
 * a register. rows holds for each view, White's first, the rows of the piece on its new square, on its old one, and of the piece
 * taken (0: none); black: Black is to move. The sums are those of step(), the result is that of evaluate_net()'s loop.
 */
int net_pass_68k(u32 *t, const u32 *f, const u32 *const rows[6], int black);

/* The network's value of the board. The usual case is a move from a position whose sums are known. */
static int net_value(const Board *b)
{
    int ply = b->ply, v;
    NetPlace *t = &net_ring[ply & (RING - 1)];
    const NetPlace *f = &net_ring[(ply - 1) & (RING - 1)];
    const Undo *u = ply ? &b->hist[ply - 1] : 0;
    const u32 *rows[6], *sums;
    if (u && u->move && !(M_FLAGS(u->move) & F_CASTLE) && f->key[0] == u->key_lo && f->key[1] == u->key_hi
        && (t->key[0] != b->key_lo || t->key[1] != b->key_hi)) {
        u32 m = u->move;
        int piece = SQUARES(b)[M_TO(m)];
        for (v = 0; v < 2; v++) {
            rows[3 * v] = row(piece, M_TO(m), v);
            rows[3 * v + 1] = row(M_PROMO(m) ? MAKE_PIECE(COLOUR(piece), PAWN) : piece, M_FROM(m), v);
            rows[3 * v + 2] = u->captured == EMPTY ? 0
                : row(u->captured, (M_FLAGS(m) & F_EP) ? (M_FROM(m) & 0x70) | (M_TO(m) & 7) : M_TO(m), v);
        }
        t->key[0] = b->key_lo;
        t->key[1] = b->key_hi;
        TALLY(net_steps);
        v = net_pass_68k(t->sum, f->sum, rows, b->side == BLACK);
#ifdef ASM68K_CHECK
        {
            u32 c[NET_LONGS];
            step(c, f->sum, u, piece);
            if (memcmp(c, t->sum, sizeof c) != 0)
                abort();
        }
#endif
        return v;
    }
    sums = net_sums(b);
    rows[0] = rows[1] = rows[3] = rows[4] = net_in[0];      /* the output alone: a row put on and taken off again */
    rows[2] = rows[5] = 0;
    return net_pass_68k((u32 *)sums, sums, rows, b->side == BLACK);
}
#endif

/* The total is a word, as in the assembly: the output's bias and products, in parts of a centipawn, stay below 32,768. A shift of a
 * negative number: every compiler this builds with keeps the sign, as the 68000's ASR does. */
#ifdef NET_UNITS
void net_units(const Board *b, const u32 *t);
#endif
/* The total of the products of the sums t, side to move, in parts of a centipawn. The 68000 adds in 16 bits, enough for every board of a
 * game; a made-up board with a dozen queens could pass them. So a total beyond the word stays at its end, here and there. */
static int net_total(const u32 *t, int side)
{
    int sum = net_out_bias, i, k;
    for (i = 0; i < NET_LONGS; i++) {           /* the places of PRODUCT(), four to a long word */
        const char *at = (const char *)net_product + ((i >> 4) ^ side) * 128 + (i & 15) * 8;
        u32 x = t[i];
#if NET_H == 96
        if (i >= 32)                            /* LONG_OF(): here Black's eight stand first */
            at = (const char *)net_more + (((i >> 3) & 1) == side) * 128 + 32 + (i & 4) * 16 + (i & 3) * 8;
#endif
        for (k = 0; k < 4; k++, x <<= 8, at += 2)
            sum += *(const short *)(at + NET_ROW(x >> 24 & 255) * 256);
    }
    return sum > 32767 ? 32767 : sum < -32768 ? -32768 : sum;
}

#ifdef ASM68K_SET68000
/* From net.s, when its 16-bit total is 16,384 or more either way: right as it stands, or wrapped round. A total that has left the
 * word shows itself there, or halfway (m68k/gen/net000.py, split(), which proves it for the network at every build). key: the
 * upper key of the position, b's own or, from net_peek_68k_r, that of the next ply, whose move has not been made. */
void *net_back;         /* net.s: where it returns to after a total that was seen halfway */
int net_large(const Board *b, u32 key)
{
    int next = key != b->key_hi;
    return net_total(net_ring[(b->ply + next) & (RING - 1)].sum, b->side ^ next) >> PARTS_SHIFT;
}
#endif

int evaluate_net(const Board *b)
{
#if !defined(ASM68K_NET) || defined(ASM68K_CHECK)
    const u32 *t;
#endif
#ifdef ASM68K_NET
    int v;
#endif
    int sum;
#ifndef ASM68K_CHECK                /* the check wants the C's own value */
    NetMemo *m = &net_memo[b->key_lo >> 3 & (NET_MEMO - 1)];
    if (m->key == b->key_hi)
        return m->value;
#endif
    TALLY(net_outs);
#ifdef ASM68K_NET
    v = net_value(b);
    if (v >= 16384 >> PARTS_SHIFT || v < -(16384 >> PARTS_SHIFT))       /* its total may have left the word */
#ifdef ASM68K_SET68000
        v = net_large(b, b->key_hi);
#else
        v = net_total(net_sums(b), b->side) >> PARTS_SHIFT;
#endif
#endif
#if !defined(ASM68K_NET) || defined(ASM68K_CHECK)
    t = net_sums(b);
#ifdef NET_CHECK
    check(b, t);
#endif
#ifdef NET_UNITS                    /* tools/net_order.py counts */
    net_units(b, t);
#endif
    sum = net_total(t, b->side);
    sum = (short)sum >> PARTS_SHIFT;
#endif
#ifdef ASM68K_NET
#ifdef ASM68K_CHECK
    if (v != sum)
        abort();
#endif
    sum = v;
#endif
#ifndef ASM68K_CHECK
    m->key = b->key_hi;
    m->value = (short)sum;
#endif
    return sum;
}
#endif
