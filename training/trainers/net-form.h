/*
 * net-form.h -- the network that teach-on.c and finish-net.c work on, as karl/tools/nettrain.c writes it and karl/net/net.c computes it:
 * 768 inputs a view, NET_H sums, each clipped to 0..127, both views' clipped sums times one weight each, the side to move's view first.
 *
 *   cc ... -DNET='"weights.h"' ...            the network's file, read by the compiler
 *
 * Only the input weights and the starts ("first layer") are changed by the two programs. The output stays as it is, to the last bit. For a network of another
 * shape value(), slopes(), whole_value() and write_net() have to follow the engine's own evaluation; nothing else knows the shape.
 * SPDX-License-Identifier: MIT
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define P(a, b) { a, b }
#define NET_ROWS
static const int file_in[768][8][2] = {
#include NET
};
#define PAIR(a, b) a, b,
#define OUTS(at, a, b) a, b,
#define H NET_H
#define CLIP 127
#define FIRST (769 * H)                 /* 768 rows of weights, then the row of the starts */
#define MOST_IN 100                     /* what the engine's 16-bit pairs allow */
#define MOST_START 762
static const int file_start[H] = { NET_BIAS(PAIR) };
static const int file_out[2 * H] = { NET_OUT0(OUTS) NET_OUT1(OUTS) };

typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Row;

/* The rows of weights that are on: the mover's view and the other's. The start's row, 768, is always on. */
static int inputs(const Row *r, int f[2][33])
{
    int n = 0, i;
    int *w = f[r->side], *b = f[r->side ^ 1];
    for (i = 0; i < 64; i++)
        if (r->occupied[i >> 3] >> (i & 7) & 1) {
            int p = r->pieces[n >> 1] >> (n & 1 ? 4 : 0) & 15;
            w[n] = p * 64 + i;
            b[n] = (p < 6 ? p + 6 : p - 6) * 64 + (i ^ 56);
            n++;
        }
    w[n] = b[n] = 768;
    return n + 1;
}

/* The value in centipawns for the side to move, in fractions, and the sums. */
static float value(const float *net, int f[2][33], int n, float sum[2 * H])
{
    float y = NET_OUT_BIAS - (1 << (NET_SHIFT - 1));    /* the half unit in it rounds the shift */
    int v, k, i;
    for (v = 0; v < 2; v++) {
        float *a = sum + v * H;
        memset(a, 0, H * sizeof *a);
        for (k = 0; k < n; k++) {
            const float *w = net + f[v][k] * H;
            for (i = 0; i < H; i++)
                a[i] += w[i];
        }
    }
    for (i = 0; i < 2 * H; i++)
        y += (float)file_out[i] * (sum[i] < 0 ? 0 : sum[i] > CLIP ? CLIP : sum[i]);
    return y / (1 << NET_SHIFT);
}

/* What one unit more in a sum does to the value. */
static void slopes(const float sum[2 * H], float s[2 * H])
{
    int i;
    for (i = 0; i < 2 * H; i++)
        s[i] = sum[i] > 0 && sum[i] < CLIP ? (float)file_out[i] / (1 << NET_SHIFT) : 0;
}

/* The value as the engine has it: whole numbers, and a shift that rounds down. */
static int whole_value(const int *net, int f[2][33], int n)
{
    int y = NET_OUT_BIAS, v, k, i;
    for (v = 0; v < 2; v++)
        for (i = 0; i < H; i++) {
            int a = 0;
            for (k = 0; k < n; k++)
                a += net[f[v][k] * H + i];
            if (i % 2 == 1) {           /* reading the upper half of a pair rounds a negative lower half down into it (net.c) */
                int low = 0;
                for (k = 0; k < n; k++)
                    low += net[f[v][k] * H + i - 1];
                a -= low < 0;
            }
            y += file_out[v * H + i] * (a < 0 ? 0 : a > CLIP ? CLIP : a);
        }
    return y >> NET_SHIFT;
}

static void load_net(int *net)
{
    int i, j;
    for (i = 0; i < 768; i++)
        for (j = 0; j < H; j++)
            net[i * H + j] = file_in[i][j / 2][j & 1];
    for (j = 0; j < H; j++)
        net[768 * H + j] = file_start[j];
}

static int write_net(const char *path, const int *net, const char *said)
{
    FILE *f = fopen(path, "w");
    int i, j;
    if (!f)
        return 1;
    fprintf(f, "/* %s */\n#define NET_H %d\n#define NET_SHIFT %d\n#define NET_OUT_BIAS %d\n#define NET_BIAS(X)", said, H, NET_SHIFT, NET_OUT_BIAS);
    for (j = 0; j < H; j += 2)
        fprintf(f, " X(%d,%d)", net[768 * H + j], net[768 * H + j + 1]);
    for (i = 0; i < 2; i++) {
        fprintf(f, "\n#define NET_OUT%d(X)", i);
        for (j = 0; j < H; j += 2)
            fprintf(f, " X(%d,%d,%d)", 2 * j, file_out[i * H + j], file_out[i * H + j + 1]);
    }
    fprintf(f, "\n#ifdef NET_ROWS\n");
    for (i = 0; i < 768; i++) {
        for (j = 0; j < H; j += 2)
            fprintf(f, "%sP(%d,%d)", j ? "," : "{", net[i * H + j], net[i * H + j + 1]);
        fprintf(f, "},\n");
    }
    fprintf(f, "#endif\n");
    return fclose(f) != 0;
}

static Row *load_rows(const char *path, long *n)
{
    FILE *f = fopen(path, "rb");
    Row *r;
    if (!f) {
        perror(path);
        exit(2);
    }
    fseek(f, 0, SEEK_END);
    *n = ftell(f) / (long)sizeof *r;
    rewind(f);
    r = malloc((size_t)*n * sizeof *r + 1);
    if (!r || fread(r, sizeof *r, (size_t)*n, f) != (size_t)*n)
        exit(2);
    fclose(f);
    return r;
}

static unsigned long long state;
static unsigned rnd(unsigned n)
{
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return (unsigned)((state >> 32) % n);
}
