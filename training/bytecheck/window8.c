/*
 * window8.c -- finds for each sum of a trained network the place of its byte.
 *
 *   cc -O2 -DNET='"network.h"' -o window8 window8.c
 *   window8 RECORDS [N] >> network.h
 *
 * A byte holds a sum plus an offset, and each sum may have an offset of its own. This program counts the sums over training records and over strained copies
 * of them, as a search meets them: pawns turned into queens, men gone. It prints the offsets as the line "#define NET_OFFSET(X) ...".
 * The offset with the fewest sums outside the byte wins, counted first on the records, then on the copies; among equals the one with the
 * widest margin. What still falls outside is told on the error output. check_bytes.py then tests the finished network on boards not used here.
 *
 * Records of share 9 are kept for the last test and are passed over.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include NET                                    /* the network's shape and its starts; the rows come below */
#define NET_ROWS
#define P(a, b) a, b
static const signed char weight[768][NET_H] = {
#include NET
};
#define PAIR(a, b) a, b,
static const short start[NET_H] = { NET_BIAS(PAIR) };

typedef struct {                                /* rows/README.md */
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Record;

#define MID 2048                                /* no sum of 32 men with weights of a signed byte is farther from 0 in practice */
static long seen[2][NET_H][2 * MID];            /* how often each value of each sum came up: records, strained copies */

static unsigned long long state = 88172645463325252ull;
static int rnd(int n)
{
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return (int)((state >> 32) % (unsigned)n);
}

/* Both views' sums of a board: man[square], -1 for none. */
static void count(int kind, const signed char *man)
{
    int sum[2][NET_H], i, j;
    for (j = 0; j < NET_H; j++)
        sum[0][j] = sum[1][j] = start[j];
    for (i = 0; i < 64; i++)
        if (man[i] >= 0)
            for (j = 0; j < NET_H; j++) {
                sum[0][j] += weight[man[i] * 64 + i][j];
                sum[1][j] += weight[(man[i] + 6) % 12 * 64 + (i ^ 56)][j];
            }
    for (j = 0; j < NET_H; j++) {
        seen[kind][j][sum[0][j] + MID]++;
        seen[kind][j][sum[1][j] + MID]++;
    }
}

/* So many pawns of a side leave the board and come back as queens anywhere. */
static void crown(signed char *man, int side, int times)
{
    while (times--) {
        int at[64], n = 0, i;
        for (i = 0; i < 64; i++)
            if (man[i] == 6 * side)
                at[n++] = i;
        if (!n)
            return;
        man[at[rnd(n)]] = -1;
        do
            i = rnd(64);
        while (man[i] >= 0);
        man[i] = (signed char)(6 * side + 4);
    }
}

static void place(int j, long *outside)
{
    long best[2] = { 0, 0 };
    int low[2], high[2], offset = -1, room = 0, o, k, i;
    for (k = 0; k < 2; k++) {
        for (i = 0; !seen[k][j][i]; i++)
            ;
        low[k] = i - MID;
        for (i = 2 * MID - 1; !seen[k][j][i]; i--)
            ;
        high[k] = i - MID;
    }
    for (o = 0; o < 256; o++) {
        long out[2] = { 0, 0 };
        int below = low[1] + o, above = 255 - o - high[1], margin = below < above ? below : above;
        for (k = 0; k < 2; k++)
            for (i = low[k]; i <= high[k]; i++)
                if (i < -o || i > 255 - o)
                    out[k] += seen[k][j][i + MID];
        if (offset < 0 || out[0] < best[0] || (out[0] == best[0] && (out[1] < best[1] || (out[1] == best[1] && margin > room)))) {
            best[0] = out[0];
            best[1] = out[1];
            offset = o;
            room = margin;
        }
    }
    printf(j & 1 ? "%d)" : " X(%d,", offset);
    outside[0] += best[0];
    outside[1] += best[1];
    fprintf(stderr, "sum %2d: records %d..%d, strained %d..%d, offset %d, outside %ld and %ld\n", j, low[0], high[0], low[1], high[1], offset, best[0], best[1]);
}

int main(int argc, char **argv)
{
    FILE *f = argc > 1 ? fopen(argv[1], "rb") : 0;
    Record r;
    long n = 0, most = argc > 2 ? atol(argv[2]) : -1, outside[2] = { 0, 0 };
    int i, k;
    if (!f) {
        fprintf(stderr, "window8 RECORDS [N]\n");
        return 2;
    }
    while (n != most && fread(&r, sizeof r, 1, f) == 1) {
        signed char man[64], copy[64];
        int m = 0;
        if (r.share == 9)
            continue;
        n++;
        for (i = 0; i < 64; i++) {
            man[i] = -1;
            if (r.occupied[i >> 3] >> (i & 7) & 1) {
                man[i] = r.pieces[m >> 1] >> (m & 1 ? 4 : 0) & 15;
                m++;
            }
        }
        count(0, man);
        memcpy(copy, man, 64);                  /* a queen more for each side */
        crown(copy, 0, 1);
        crown(copy, 1, 1);
        count(1, copy);
        memcpy(copy, man, 64);                  /* two for one side */
        crown(copy, rnd(2), 2);
        count(1, copy);
        memcpy(copy, man, 64);                  /* up to three men gone, but no king */
        for (k = 0; k < 3; k++) {
            i = rnd(64);
            if (copy[i] >= 0 && copy[i] % 6 != 5)
                copy[i] = -1;
        }
        count(1, copy);
    }
    fclose(f);
    if (!n)
        return 1;
    printf("#define NET_OFFSET(X)");
    for (i = 0; i < NET_H; i++)
        place(i, outside);
    printf("\n");
    fprintf(stderr, "%ld records: %ld sums outside their bytes, in the strained copies %ld of %ld\n", n, outside[0], outside[1], n * 6 * NET_H);
    return 0;
}
