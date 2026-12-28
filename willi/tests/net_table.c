/*
 * net_table.c -- the table that net_init() (c/net.c) fills by differences, beside the formula of the output's curves in whole numbers: every entry of the
 * network's own table, then of random columns, small numbers and large ones, with every offset. net.c is included: its functions are static.
 *
 *   net_table COLUMNS
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include "net.c"

static unsigned long rng = 2463534242UL;

/* A number between -n and n (Marsaglia's xorshift, 32 bits). */
static long number(long n)
{
    rng ^= (rng << 13) & 0xffffffffUL;
    rng ^= rng >> 17;
    rng ^= (rng << 5) & 0xffffffffUL;
    return (long)(rng % (unsigned long)(2 * n + 1)) - n;
}

/* The entry of byte k: the floor of the curve plus one half, in 64 bits. */
static short by_formula(int k, long w, long slope, long leak, long top, int offset)
{
    long long x = k - offset, y = x < 0 ? 0 : x > NET_Q ? NET_Q : x, v = (NET_SQUARE ? w * y * y : w * y) + slope * y, u = (NET_SQUARE ? 1024LL * NET_Q : 1024) * 8 / NET_PARTS;
    if (x < 0)
        v += leak * x;
    if (x > NET_Q)
        v += top * ((x < NET_TOP ? x * x : (long long)NET_TOP * NET_TOP) - (long long)NET_Q * NET_Q);
    v += u / 2;
    return (short)(v >= 0 ? v / u : -((-v + u - 1) / u));
}

static long column(int c, long w, long slope, long leak, long top, int offset)
{
    long bad = 0;
    int k;
    for (k = 0; k < 256; k++)
        if (PRODUCT(k, c) != by_formula(k, w, slope, leak, top, offset) && bad++ == 0)
            printf("net_table: column %d, byte %d: %d, by the formula %d (weight %ld, slope %ld, leak %ld, top %ld, offset %d)\n", c, k, PRODUCT(k, c),
                   by_formula(k, w, slope, leak, top, offset), w, slope, leak, top, offset);
    return bad;
}

int main(int argc, char **argv)
{
    long bad = 0, n, columns = argc > 1 ? atol(argv[1]) : 1000;
    int v, i;
    init_tables();
    net_init();
    for (v = 0; v < 2; v++)
        for (i = 0; i < NET_H; i++)
            bad += column(v * NET_H + i, net_weight[v][i].n, SLOPE(v, i), LEAK(v, i), TOP(v, i), net_offset[i]);
    for (n = 0; n < columns; n++) {
        static const long size[4] = { 300, 20000, 200000, 8388607 };
        long s = size[n & 3], w = number(s), slope = number(s), leak = n & 4 ? 0 : number(s), top = n & 8 ? 0 : number(s < 32767 ? s : 32767);
        int c = (int)(n % (2 * NET_H)), offset = (int)(n % 256);
        product_column(c, w, slope, leak, top, offset);
        bad += column(c, w, slope, leak, top, offset);
    }
    printf("net_table: %d columns of the network and %ld of random numbers, %ld entries differ from the formula\n", 2 * NET_H, columns, bad);
    return bad != 0;
}
