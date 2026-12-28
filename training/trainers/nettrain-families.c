/*
 * nettrain-families.c -- a trainer with three kinds of rows: positions of games, positions that a search asked its evaluation about, and families.
 *
 *   cc -O3 -march=native -ffast-math -std=gnu99 -DH=64 -DSQUARE -DMIX=0.8f ... -o nettrain-families nettrain-families.c -lm
 *   FAM=FAMILIES.bin OWN=OWN.bin nettrain-families RECORDS SEED OUT.net EPOCHS START RATE PULLED [TEST...]
 *
 * As nettrain8.c, with three things more.
 *   Rows of a search (last byte of the record 2) carry a score and no result. A constant that shifts all their scores is found at the start and taken out.
 *   Families (FAM): the positions after all the moves of one parent. A search needs their order, not their values, so the error of a family is
 *             the mean square of each child's error less the family's mean error.
 *   Means held (OWN): positions of the engine's own games in four groups by material. The mean change against START is pulled to 0 in each, so that the new rows
 *             do not move the evaluation as a whole.
 * START and OUT.net: the weights as 32-bit floats in the order of Net, with the bytes' offsets as text in START.off.
 * With GRADIENT set in the environment it only compares the families' gradient with difference quotients and stops.
 * In games none of the networks from families was shown to be stronger than its start (networks/willi/README.md); the program is here because the idea is
 * worth another try.
 * SPDX-License-Identifier: MIT
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef H                               /* -DH=24, -DH=32: a wider layer; -DMIRROR: the board mirrored by the own king's half */
#define H 16
#endif
#define BATCH 16384
#ifndef MIX                             /* -DMIX=0.9f: the score's part of the target, the game's result has the rest */
#define MIX 0.7f
#endif
#ifndef Q
#define Q 48
#endif
#ifndef SOUT
#define SOUT 140.4f                     /* the output is written in units in which this stands for S: networks taught by different scores share one scale of centipawns */
#endif
#define LIMIT_IN (64.0f / 48)         /* no weight throws a sum over its active range and most of the way back; the output's bound is 127 of 32 a centipawn */
#define SHIFT 5
#ifndef PULL
#define PULL 0.3f
#endif
#define OFFSET 96                       /* a byte holds sum + offset; bytecheck/window8.c finds each sum its own place afterwards */
#ifdef SQUARE                           /* the clipped value counts squared; on the 68000 only the table's contents change */
#define VALUE(x) ((x) * (x))
#define SLOPE(x) (2 * (x))
#else
#define VALUE(x) (x)
#define SLOPE(x) 1
#endif
#ifndef ZONES                           /* own rows for a king on its first two ranks and for one further up */
#define ZONES 1
#endif
#ifndef SETS                            /* own output weights for more than 16 men and for fewer */
#define SETS 1
#endif
#define NI (768 * ZONES)
#ifndef EDGE
#define EDGE 24.0f
#endif                                  /* the pull begins this far inside the window */
#define NP (NI * H + H + SETS * 2 * H + 1)

/* One position, 32 bytes: a bit for each occupied square, then the men on them in the order of the squares, four bits each (own P N B R Q K = 0 to 5
 * for White, 6 to 11 for Black); the score in centipawns and the result (0, 1, 2 = loss, draw, win), both for the side to move;
 * side: 0 White, 1 Black; share: the last digit of the game's number, which keeps whole games together. */
typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Record;

typedef struct { float in[NI][H], bias[H], out[SETS * 2 * H], out_bias; } Net;

static Record *data;
static unsigned *train, *valid;
static long n_train, n_valid;
static Net fixed_net;                   /* net with its input weights and biases rounded to units of 1/Q */
static Net net, best, grad, m1, m2;
static float S;

static unsigned long long state;
static unsigned rnd(unsigned n)
{
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return (unsigned)((state >> 32) % n);
}

static void round_net(void)
{
    const float *p = (const float *)&net;
    float *r = (float *)&fixed_net;
    int i;
    for (i = 0; i < NP; i++)
        r[i] = i < (NI + 1) * H ? floorf(p[i] * Q + 0.5f) / Q : p[i];
}

static int offset[H];                   /* of each sum: OFFSET, or as in the START file */
static long wrapped;                    /* positions with a sum outside the byte's window, in the last error_of() */

/* The kind of a position, for the weights and the tests: 1: a queen on the board, 11 or more units of pieces (minor 1, rook 2, queen 4) and a king
 * with two or more squares around it attacked by the enemy; 2: the same without the attack, but a king with at most one own pawn on the six
 * squares before it (its file and the next ones, two ranks); 0: neither. Either king counts. */
#ifndef WEIGHT
#define WEIGHT 1.0f                     /* of a position of kind 1 in the training and in the validation */
#endif
static int kind_of(const Record *r)
{
    static const signed char kn[8][2] = {{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2}}, kg[8][2] = {{1,0},{0,1},{-1,0},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}};
    static const char value[6] = {0, 1, 1, 2, 4, 0};
    signed char b[64];
    unsigned long long hit[2] = {0, 0};
    int i, j, n = 0, units = 0, queens = 0, king[2] = {0, 0}, c, kind = 0;
    for (i = 0; i < 64; i++) {
        b[i] = -1;
        if (r->occupied[i >> 3] >> (i & 7) & 1) {
            b[i] = r->pieces[n >> 1] >> (n & 1 ? 4 : 0) & 15;
            n++;
            units += value[b[i] % 6];
            queens += b[i] % 6 == 4;
            if (b[i] % 6 == 5)
                king[b[i] / 6] = i;
        }
    }
    if (!queens || units < 11)
        return 0;
    for (i = 0; i < 64; i++) {
        int t, x = i & 7, y = i >> 3;
        if (b[i] < 0)
            continue;
        c = b[i] / 6, t = b[i] % 6;
#define MARK(X, Y) ((X) >= 0 && (X) < 8 && (Y) >= 0 && (Y) < 8 ? (hit[c] |= 1ull << ((Y) * 8 + (X)), 1) : 0)
        if (t == 0) {
            MARK(x - 1, y + (c ? -1 : 1));
            MARK(x + 1, y + (c ? -1 : 1));
        } else if (t == 1 || t == 5)
            for (j = 0; j < 8; j++)
                MARK(x + (t == 1 ? kn : kg)[j][0], y + (t == 1 ? kn : kg)[j][1]);
        else
            for (j = t == 2 ? 4 : 0; j < (t == 3 ? 4 : 8); j++) {
                int u = x + kg[j][0], v = y + kg[j][1];
                while (MARK(u, v) && b[v * 8 + u] < 0)
                    u += kg[j][0], v += kg[j][1];
            }
    }
    for (c = 0; c < 2; c++) {
        int x = king[c] & 7, y = king[c] >> 3, near = 0, shield = 0, u, v;
        for (j = 0; j < 8; j++) {
            u = x + kg[j][0], v = y + kg[j][1];
            near += u >= 0 && u < 8 && v >= 0 && v < 8 && (hit[c ^ 1] >> (v * 8 + u) & 1);
        }
        for (u = x - 1; u <= x + 1; u++)
            for (j = 1; j <= 2; j++) {
                v = y + (c ? -j : j);
                shield += u >= 0 && u < 8 && v >= 0 && v < 8 && b[v * 8 + u] == 6 * c;
            }
        if (near >= 2)
            return 1;
        if (shield <= 1)
            kind = 2;
    }
    return kind;
}
static unsigned char *kind;

static float logistic(float x) { return 1 / (1 + expf(-x)); }

/* The inputs that are on, White's view and Black's: the own side's pieces first, the board turned upside down for Black. */
static int inputs(const Record *r, int *w, int *b)
{
    int n = 0, i;
    for (i = 0; i < 64; i++)
        if (r->occupied[i >> 3] >> (i & 7) & 1) {
            int p = r->pieces[n >> 1] >> (n & 1 ? 4 : 0) & 15;
            w[n] = p * 64 + i;
            b[n] = (p < 6 ? p + 6 : p - 6) * 64 + (i ^ 56);
            n++;
        }
#ifdef MIRROR
    {
        int k, wk = 0, bk = 0;
        for (k = 0; k < n; k++) {
            if (w[k] >> 6 == 5)
                wk = w[k] & 4 ? 7 : 0;
            if (b[k] >> 6 == 5)
                bk = b[k] & 4 ? 7 : 0;
        }
        for (k = 0; k < n; k++)
            w[k] ^= wk, b[k] ^= bk;
    }
#endif
#if ZONES > 1
    {
        int k, wz = 0, bz = 0;
        for (k = 0; k < n; k++) {
            if (w[k] >> 6 == 5)
                wz = (w[k] & 63) >= 16;
            if (b[k] >> 6 == 5)
                bz = (b[k] & 63) >= 16;
        }
        for (k = 0; k < n; k++)
            w[k] += 768 * wz, b[k] += 768 * bz;
    }
#endif
    return n;
}
#define SET(n) (SETS > 1 && (n) <= 16 ? 2 * H : 0)

static float forward(const Net *t, const Record *r, int f[2][32], int *n, float c[2 * H], float raw[2 * H])
{
    int v, i, k;
    float y = t->out_bias;
    *n = inputs(r, f[r->side], f[r->side ^ 1]);
    for (v = 0; v < 2; v++) {
        float a[H];
        memcpy(a, t->bias, sizeof a);
        for (k = 0; k < *n; k++)
            for (i = 0; i < H; i++)
                a[i] += t->in[f[v][k]][i];
        for (i = 0; i < H; i++)
            raw[v * H + i] = a[i], c[v * H + i] = a[i] < 0 ? 0 : a[i] > 1 ? 1 : VALUE(a[i]);
    }
    for (i = 0; i < 2 * H; i++)
        y += t->out[SET(*n) + i] * c[i];
    return y;
}

/* A row with spare[2] = 2 comes out of a search (positions the search asked the network about, scored with captures forbidden at the root). It has no game's
 * result, so its score is the whole target; and such scores lie to one side of the network's by a constant that says nothing about positions: shift_of[],
 * found with the START network for more than 16 men and for fewer, is taken out of them. Of every batch the part PS is drawn from these rows. */
#ifndef PS
#define PS 0.5f
#endif
#ifndef ROUND
#define ROUND 244                       /* batches between two looks at the validation */
#endif
static float shift_of[2];
static int few(const Record *r)
{
    int n = 0, i;
    for (i = 0; i < 8; i++)
        n += __builtin_popcount(r->occupied[i]);
    return n <= 16;
}
static float target(const Record *r)
{
    if (r->spare[2] == 2)
        return logistic(r->score / S - shift_of[few(r)]);
    return MIX * logistic(r->score / S) + (1 - MIX) * 0.5f * r->result;
}
/* The means held (argv[7] is then followed by OWN): on positions of our own games, in four groups by units of pieces (19 and more, 11 to 18, 5 to 10, 1 to 4), the mean
 * of the network minus the START network is pulled to 0: LEVEL times its square is added to the error, from HELD positions of each group a batch. */
#ifndef LEVEL
#define LEVEL 2.0f
#endif
#define HELD 512
static Record *own[4];
static float *own_was[4];
static long n_own[4];
static int group(const Record *r)
{
    static const char value[6] = {0, 1, 1, 2, 4, 0};
    int i, n = 0, u = 0;
    for (i = 0; i < 8; i++)
        n += __builtin_popcount(r->occupied[i]);
    for (i = 0; i < n; i++)
        u += value[(r->pieces[i >> 1] >> (i & 1 ? 4 : 0) & 15) % 6];
    return u >= 19 ? 0 : u >= 11 ? 1 : u >= 5 ? 2 : u ? 3 : -1;
}
static unsigned *asked, *asked_valid;
static long n_asked, n_asked_valid;

static double error_of(const Net *t, const unsigned *set, long n)
{
    double sum = 0, all = 0;
    long k;
    wrapped = 0;
    for (k = 0; k < n; k++) {
        int f[2][32], c;
        float v[2 * H], a[2 * H], y = forward(t, &data[set[k]], f, &c, v, a), e;
        int i, out = 0;
        for (i = 0; i < 2 * H; i++) {   /* what a byte makes of the sum */
            int x = (int)lrintf(a[i] * Q), at = offset[i % H], z = ((x + at) & 255) - at, o = x < 0 ? 0 : x > Q ? Q : x, p = z < 0 ? 0 : z > Q ? Q : z;
            out |= x != z;
            y += t->out[SET(c) + i] * (VALUE((float)p / Q) - VALUE((float)o / Q));
        }
        wrapped += out;
        e = logistic(y) - target(&data[set[k]]);
        { double w = kind[set[k]] == 1 ? WEIGHT : 1; sum += w * e * e; all += w; }
    }
    return sum / all;
}

static double fit_error(float s)
{
    double sum = 0;
    long k, n = 0;
    for (k = 0; k < n_train; k += 7, n++) {
        const Record *r = &data[train[k]];
        double e = logistic(r->score / s) - 0.5 * r->result;
        sum += e * e;
    }
    return sum / n;
}

static float clamp(float x, float l) { return x > l ? l : x < -l ? -l : x; }

static int fixed(double x) { return (int)floor(x + 0.5); }

static void write_net(const char *path, unsigned long seed)
{
    FILE *f = fopen(path, "w");
    double o = SOUT * (1 << SHIFT) * 256.0 / Q;
    int i, j;
    if (!f) {
        perror(path);
        exit(1);
    }
    /* the bias carries half a unit of the shift, so that the output is rounded and not cut off */
    fprintf(f, "/* Written by nettrain-families.c, seed %lu. */\n#define NET_H %d\n#define NET_Q %d            /* a sum's clip; NET_OUT in 1/256 of the output's unit, for the table of products */\n#define NET_SHIFT %d\n#define NET_OUT_BIAS %d\n", seed, H, Q, SHIFT,
            fixed(best.out_bias * SOUT * (1 << SHIFT)) + (1 << (SHIFT - 1)));
#ifdef SQUARE
    fprintf(f, "#define NET_SQUARE\n");
#endif
#ifdef MIRROR
    fprintf(f, "#define NET_MIRROR\n");
#endif
    fprintf(f, "#define NET_BIAS(X)");
    for (i = 0; i < H; i += 2)
        fprintf(f, " X(%d,%d)", fixed(best.bias[i] * Q), fixed(best.bias[i + 1] * Q));
    for (j = 0; j < 2; j++) {
        fprintf(f, "\n#define NET_OUT%d(X)", j);
        for (i = 0; i < H; i += 2)
            fprintf(f, " X(%d,%d,%d)", 2 * i, fixed(best.out[j * H + i] * o), fixed(best.out[j * H + i + 1] * o));
    }
    fprintf(f, "\n#ifdef NET_ROWS\n");
    for (i = 0; i < 768; i++) {
        for (j = 0; j < H; j += 2)
            fprintf(f, "%sP(%d,%d)", j ? "," : "{", fixed(best.in[i][j] * Q), fixed(best.in[i][j + 1] * Q));
        fprintf(f, "},\n");
    }
    fprintf(f, "#endif\n");
    if (fclose(f) != 0)
        exit(1);
}

/* A pull towards the window for a sum of a, in units of the clip. */
static float outside(float a, int i)
{
    float high = (255 - offset[i] - EDGE) / Q, low = (EDGE - offset[i]) / Q;
    return a > high ? PULL * (a - high) / BATCH : a < low ? PULL * (a - low) / BATCH : 0;
}

/* The search sees what no game record holds: one view's sums once two pawns are gone and two queens stand somewhere, or with
 * three men gone. Only the pull works on them. */
static void robbed(const int *f, int n, const float *raw)
{
    int out[3], i, k, q, any = 0;
    float a[H], d[H];
    memcpy(a, raw, sizeof a);
    for (q = 0; q < 3; q++) {
        out[q] = (int)rnd((unsigned)n);
        if (f[out[q]] / 64 % 6 == 5 || (q && out[q] == out[0]) || (q > 1 && out[q] == out[1]))
            return;                     /* kings stay; an unlucky draw is left out */
        for (i = 0; i < H; i++)
            a[i] -= fixed_net.in[f[out[q]]][i];
    }
    for (i = 0; i < H; i++)
        any |= (d[i] = outside(a[i], i)) != 0;
    if (!any)
        return;
    for (i = 0; i < H; i++)
        grad.bias[i] += d[i];
    for (k = 0; k < n; k++)
        if (k != out[0] && k != out[1] && k != out[2])
            for (i = 0; i < H; i++)
                grad.in[f[k]][i] += d[i];
}

static void crowned(const int *f, int n, const float *raw)
{
    int pawn[32], pawns = 0, g[2], i, k, q, times;
    float a[H], d[H];
    int any = 0;
    for (k = 0; k < n; k++)
        if (f[k] % 768 < 64 || f[k] % 768 / 64 == 6)
            pawn[pawns++] = k;
    if (!pawns)
        return;
    times = pawns > 1 ? 2 : 1;
    i = (int)rnd((unsigned)pawns);
    k = pawn[0], pawn[0] = pawn[i], pawn[i] = k;
    memcpy(a, raw, sizeof a);
    for (q = 0; q < times; q++) {
        int p = f[pawn[q]];
        g[q] = p / 64 * 64 + 256 + (int)rnd(64);
        for (i = 0; i < H; i++)
            a[i] += fixed_net.in[g[q]][i] - fixed_net.in[p][i];
    }
    for (i = 0; i < H; i++)
        any |= (d[i] = outside(a[i], i)) != 0;
    if (!any)
        return;
    for (i = 0; i < H; i++)
        grad.bias[i] += d[i];
    for (k = 0; k < n; k++)
        if (k != pawn[0] && (times < 2 || k != pawn[1]))
            for (i = 0; i < H; i++)
                grad.in[f[k]][i] += d[i];
    for (q = 0; q < times; q++)
        for (i = 0; i < H; i++)
            grad.in[g[q]][i] += d[i];
}

static Record *searched;
static long n_searched;

/* The pull on positions of a search, one for sixteen of the batch. */
static void hold_searched(void)
{
    int j, v, i, k, n, f[2][32];
    if (!n_searched)
        return;
    for (j = 0; j < BATCH / 16; j++) {
        float c[2 * H], raw[2 * H], d[H];
        forward(&fixed_net, &searched[rnd((unsigned)n_searched)], f, &n, c, raw);
        for (v = 0; v < 2; v++) {
            int any = 0;
            for (i = 0; i < H; i++)
                any |= (d[i] = outside(raw[v * H + i], i)) != 0;
            for (i = 0; any && i < H; i++)
                grad.bias[i] += d[i];
            for (k = 0; any && k < n; k++)
                for (i = 0; i < H; i++)
                    grad.in[f[v][k]][i] += d[i];
        }
    }
}

/* Families: the positions after the moves of one parent. The search needs their order, not their values, so the error of a family is the mean square of
 * (e_i - mean of e), e_i = the network's expectation less the label's: what all children share, and so any constant, costs nothing.
 * File FAM (environment): records as elsewhere, the children of a family one after the other; spare[2] = 3 on the first child of each family and 4 on the
 * others; share is the family's (8 stops, 9 is not used here). The record is the board at which the child's quiescence line ends, where the network is asked;
 * result = 1 if the parent's side is to move there, 0 if the other: brothers may differ in that. score = the child's label from the PARENT's side. PF: the part of the weight that families have. */
#ifndef PF
#define PF 0.5f
#endif
#define FAMILIES 1024                   /* a batch */
#define CHILDREN 48                     /* of a longer family this many, drawn at random for the batch */
static Record *child;
static long *first_of, *family, *family_valid, n_child, n_family, n_family_valid;

static void read_families(void)
{
    const char *path = getenv("FAM");
    FILE *f = path ? fopen(path, "rb") : 0;
    long k, m = 0;
    if (!f)
        return;
    fseek(f, 0, SEEK_END);
    n_child = ftell(f) / (long)sizeof(Record);
    rewind(f);
    child = malloc(n_child * sizeof *child);
    first_of = malloc((n_child + 1) * sizeof *first_of);
    family = malloc(n_child * sizeof *family);
    family_valid = malloc(n_child * sizeof *family_valid);
    if (fread(child, sizeof *child, n_child, f) != (size_t)n_child)
        exit(1);
    fclose(f);
    for (k = 0; k < n_child; k++)
        if (child[k].spare[2] == 3)
            first_of[m++] = k;
        else if (child[k].spare[2] != 4 || !m)
            exit(5);
    first_of[m] = n_child;
    for (k = 0; k < m; k++)
        if (first_of[k + 1] - first_of[k] < 2)
            continue;
        else if (child[first_of[k]].share < 8)
            family[n_family++] = k;
        else if (child[first_of[k]].share == 8)
            family_valid[n_family_valid++] = k;
    printf("families: %ld with %ld children; training %ld, validation %ld; part of the weight %.2f\n", m, n_child, n_family, n_family_valid, (double)PF);
}

static double sum_tt, sum_yy, sum_ty;    /* inside families: squares of the label's and the network's differences, and their product */

/* The error of one family, and with learn its gradient at the given weight. */
static double one_family(const Net *t, long k, float weight, int learn)
{
    static int f[CHILDREN][2][32], n[CHILDREN];
    static float c[CHILDREN][2 * H], raw[CHILDREN][2 * H];
    float e[CHILDREN], y[CHILDREN], sign[CHILDREN], mean = 0;
    int count = (int)(first_of[k + 1] - first_of[k]), m = count < CHILDREN ? count : CHILDREN, i, j, v, q, from = 0;
    double sum = 0;
    if (count > m && learn)
        from = (int)rnd((unsigned)count);
    for (j = 0; j < m; j++) {
        const Record *r = &child[first_of[k] + (from + j) % count];
        sign[j] = r->result ? 1.0f : -1.0f;
        y[j] = logistic(sign[j] * forward(t, r, f[j], &n[j], c[j], raw[j]));
        e[j] = y[j] - logistic(r->score / S);
        mean += e[j] / m;
    }
    if (!learn) {                       /* what of the true differences between brothers the network explains */
        double my = 0, mt = 0;
        for (j = 0; j < m; j++)
            my += y[j] / m, mt += (y[j] - e[j]) / m;
        for (j = 0; j < m; j++)
            sum_yy += (y[j] - my) * (y[j] - my), sum_tt += (y[j] - e[j] - mt) * (y[j] - e[j] - mt), sum_ty += (y[j] - my) * (y[j] - e[j] - mt);
    }
    for (j = 0; j < m; j++) {
        float d = 2 * (e[j] - mean) * y[j] * (1 - y[j]) * weight / m * sign[j];
        sum += (e[j] - mean) * (e[j] - mean) / m;
        if (!learn)
            continue;
        grad.out_bias += d;
        for (v = 0; v < 2; v++) {
            float da[H];
            for (i = 0; i < H; i++) {
                float a = raw[j][v * H + i];
                grad.out[v * H + i] += d * c[j][v * H + i];
                da[i] = (a > 0 && a < 1 ? d * net.out[v * H + i] * SLOPE(a) : 0) + outside(a, i);
                grad.bias[i] += da[i];
            }
            for (q = 0; q < n[j]; q++)
                for (i = 0; i < H; i++)
                    grad.in[f[j][v][q]][i] += da[i];
        }
    }
    return sum;
}
static double family_error(const Net *t)
{
    double sum = 0;
    long k;
    sum_tt = sum_yy = sum_ty = 0;
    for (k = 0; k < n_family_valid; k++)
        sum += one_family(t, family_valid[k], 0, 0);
    return n_family_valid ? sum / n_family_valid : 0;
}

static void hold_means(void)
{
    static int f[HELD][2][32], n[HELD];
    static float c[HELD][2 * H], raw[HELD][2 * H];
    int g, j, v, i, k;
    for (g = 0; g < 4; g++) {
        float mean = 0, d;
        const Record *who[HELD];
        for (j = 0; j < HELD; j++) {
            unsigned at = rnd((unsigned)n_own[g]);
            who[j] = &own[g][at];
            mean += forward(&fixed_net, who[j], f[j], &n[j], c[j], raw[j]) - own_was[g][at];
        }
        d = LEVEL * 2 * mean / HELD / HELD;
        for (j = 0; j < HELD; j++) {
            grad.out_bias += d;
            for (v = 0; v < 2; v++)
                for (i = 0; i < H; i++) {
                    float a = raw[j][v * H + i], da = a > 0 && a < 1 ? d * net.out[v * H + i] * SLOPE(a) : 0;
                    grad.out[v * H + i] += d * c[j][v * H + i];
                    if (da != 0) {
                        grad.bias[i] += da;
                        for (k = 0; k < n[j]; k++)
                            grad.in[f[j][v][k]][i] += da;
                    }
                }
        }
    }
}
/* The means of the four groups, in centipawns, over every fourth position. */
static void show_means(const Net *t)
{
    int g;
    printf("  own games, new minus start:");
    for (g = 0; g < 4; g++) {
        double sum = 0;
        long k, m = 0;
        for (k = 0; k < n_own[g]; k += 4, m++) {
            int f[2][32], n;
            float c[2 * H], raw[2 * H];
            sum += forward(t, &own[g][k], f, &n, c, raw) - own_was[g][k];
        }
        printf(" %+.2f", sum / m * SOUT);
    }
    printf("\n");
}

int main(int argc, char **argv)
{
    FILE *f;
    long n, k, step = 0;
    int epoch, epochs = 60, since = 0, since_cut = 0, i;
    char offs[500];
    unsigned long seed;
    float rate = 0.001f, a, b;
    double lowest = 1e9;
    if (argc < 4 || !(f = fopen(argv[1], "rb")))
        return 2;
    seed = strtoul(argv[2], 0, 10);
    if (argc > 4)
        epochs = atoi(argv[4]);
    fseek(f, 0, SEEK_END);
    n = ftell(f) / (long)sizeof(Record);
    rewind(f);
    data = malloc(n * sizeof *data);
    train = malloc(n * sizeof *train);
    valid = malloc(n * sizeof *valid);
    asked = malloc(n * sizeof *asked);
    asked_valid = malloc(n * sizeof *asked_valid);
    if (!data || !train || !valid || fread(data, sizeof *data, n, f) != (size_t)n)
        return 1;
    fclose(f);
    kind = malloc(n);
    {
        long c[3] = {0, 0, 0};
        for (k = 0; k < n; k++)
            c[kind[k] = (unsigned char)kind_of(&data[k])]++;
        printf("weight %.1f; kinds: attacked king %ld, open king %ld, neither %ld\n", (double)WEIGHT, c[1], c[2], c[0]);
    }
    for (k = 0; k < n; k++)
        if (data[k].spare[2] == 2) {
            if (data[k].share < 8)
                asked[n_asked++] = (unsigned)k;
            else if (data[k].share == 8)
                asked_valid[n_asked_valid++] = (unsigned)k;
        } else if (data[k].share < 8)
            train[n_train++] = (unsigned)k;
        else if (data[k].share == 8)
            valid[n_valid++] = (unsigned)k;
    a = 50;
    b = 1000;
    while (b - a > 0.5f) {              /* the error has one minimum in between */
        float p = a + (b - a) / 3, q = b - (b - a) / 3;
        if (fit_error(p) < fit_error(q))
            b = q;
        else
            a = p;
    }
    S = (a + b) / 2;
#ifdef SFIX
    S = SFIX;                           /* the scale of the network that goes on */
#endif
    printf("out of searches: training %ld, validation %ld, part of a batch %.2f\n", n_asked, n_asked_valid, (double)PS);
    if (!n_asked || !n_asked_valid || !n_train)
        return 1;
    printf("records %ld, training %ld, validation %ld, S %.1f\n", n, n_train, n_valid, S);
    fflush(stdout);
    state = (seed + 1) * 0x9E3779B97F4A7C15ull;
    for (i = 0; i < NI * H; i++)       /* a few dozen inputs are on: small weights around 0, sums around the middle */
        ((float *)&net)[i] = ((int)rnd(2001) - 1000) * 0.0001f;
    for (i = 0; i < H; i++)
        net.bias[i] = 0.5f;
    for (i = 0; i < SETS * 2 * H; i++)
        net.out[i] = ((int)rnd(2001) - 1000) * 0.0005f;
    for (i = 0; i < H; i++)
        offset[i] = OFFSET;
    if (argc > 7) {
        if (!(f = fopen(argv[7], "rb")))
            return 2;
        fseek(f, 0, SEEK_END);
        n_searched = ftell(f) / (long)sizeof(Record);
        rewind(f);
        searched = malloc(n_searched * sizeof *searched);
        if (!searched || fread(searched, sizeof *searched, n_searched, f) != (size_t)n_searched)
            return 1;
        fclose(f);
    }
    if (argc > 6)
        rate = (float)atof(argv[6]);
    if (argc > 5 && strcmp(argv[5], "-")) {
        f = fopen(argv[5], "rb");           /* the floats this trainer writes, with their windows in START.off */
        if (!f || fread(&net, sizeof net, 1, f) != 1)
            return 1;
        fclose(f);
        sprintf(offs, "%s.off", argv[5]);
        f = fopen(offs, "r");
        for (i = 0; 0 && i < NP; i++) {      /* inputs, biases, outputs, the output's bias, as in Net */
            long whole;
            if (!f || fscanf(f, "%ld", &whole) != 1)
                return 1;
            ((float *)&net)[i] = whole / (i < (NI + 1) * H ? (float)Q : i < NP - 1 ? SOUT * (1 << SHIFT) * 256.0f / Q : SOUT * (1 << SHIFT));
        }
        for (i = 0; i < H; i++)
            if (!f || fscanf(f, "%d", &offset[i]) != 1)
                return 1;
        fclose(f);
        round_net();
        /* only shown: the start may owe its low error to sums that do not fit their bytes */
        for (i = 0; i < 2; i++) {       /* the constant that serves the start best on these rows, by half intervals */
            float lo = -1, hi = 1;
            while (hi - lo > 0.002f) {
                float p = lo + (hi - lo) / 3, q = hi - (hi - lo) / 3;
                double ep = 0, eq = 0;
                for (k = 0; k < n_asked; k += 3) {
                    const Record *r = &data[asked[k]];
                    int fe[2][32], c;
                    float v[2 * H], w[2 * H], y;
                    if (few(r) != i)
                        continue;
                    y = forward(&fixed_net, r, fe, &c, v, w);
                    ep += pow(logistic(y + p) - logistic(r->score / S), 2);
                    eq += pow(logistic(y + q) - logistic(r->score / S), 2);
                }
                if (ep < eq)
                    hi = q;
                else
                    lo = p;
            }
            shift_of[i] = (lo + hi) / 2;
        }
        printf("shift taken out of the scores of searched rows, in centipawns: more than 16 men %+.1f, fewer %+.1f\n", (double)shift_of[0] * SOUT, (double)shift_of[1] * SOUT);
        printf("start on searched rows, validation %.6f\n", error_of(&fixed_net, asked_valid, n_asked_valid));
        printf("start %s validation %.6f wrapped %ld\n", argv[5], error_of(&fixed_net, valid, n_valid), wrapped);
    }
    if (!(f = fopen(getenv("OWN") ? getenv("OWN") : "own.bin", "rb")))
        return 2;
    {
        Record r;
        int g;
        for (g = 0; g < 4; g++) {
            own[g] = malloc(1000000 * sizeof(Record));
            own_was[g] = malloc(1000000 * sizeof(float));
        }
        while (fread(&r, sizeof r, 1, f) == 1)
            if (r.share < 8 && (g = group(&r)) >= 0 && n_own[g] < 1000000) {
                int fe[2][32], c;
                float v[2 * H], w[2 * H];
                own_was[g][n_own[g]] = forward(&fixed_net, &r, fe, &c, v, w);
                own[g][n_own[g]++] = r;
            }
        fclose(f);
        printf("own games: %ld, %ld, %ld, %ld positions with 19 units and more, 11 to 18, 5 to 10, 1 to 4\n", n_own[0], n_own[1], n_own[2], n_own[3]);
    }
    read_families();
    if (getenv("GRADIENT") && n_family) {       /* the gradient beside the difference quotient, for a few weights of the first ten families */
        int j, q;
        for (j = 0; j < 12; j++) {
            float *p = (float *)&fixed_net, *g = (float *)&grad, was, h = j % 3 == 2 ? 0.002f : 0.004f;
            double up = 0, down = 0;
            int at = j % 3 == 0 ? NP - 1 - (int)rnd(2 * H) : j % 3 == 1 ? NI * H + (int)rnd(H) : 0;
            memset(&grad, 0, sizeof grad);
            for (q = 0; q < 10; q++)
                one_family(&fixed_net, family[q], 1, 1);
            for (i = 0; j % 3 == 2 && i < NI * H; i++)
                if (fabsf(g[i]) > fabsf(g[at]) && rnd(4))
                    at = i;
            was = p[at];
            p[at] = was + h;
            for (q = 0; q < 10; q++)
                up += one_family(&fixed_net, family[q], 0, 0);
            p[at] = was - h;
            for (q = 0; q < 10; q++)
                down += one_family(&fixed_net, family[q], 0, 0);
            p[at] = was;
            printf("weight %d: gradient %.6f, difference quotient %.6f\n", at, g[at], (up - down) / (2 * h));
        }
        return 0;
    }
    if (n_family)
        printf("start on families, validation %.6f", family_error(&fixed_net)), printf("; explains %.1f %% of the differences (r squared)\n", 100 * sum_ty * sum_ty / (sum_tt * sum_yy));
    for (epoch = 1; epoch <= epochs; epoch++) {
        double seen = 0, v, va, vo, vf;
        long outs;
        float lim = 127.0f * 127 / (SOUT * (1 << SHIFT));    /* as with 16 bits */
        for (k = 0; k < (long)ROUND * BATCH; k += BATCH) {
            float *p = (float *)&net, *g = (float *)&grad, *u = (float *)&m1, *w = (float *)&m2, c1, c2;
            int j;
            memset(&grad, 0, sizeof grad);
            round_net();
            for (j = 0; j < BATCH; j++) {
                unsigned at = j < (int)(PS * BATCH) ? asked[rnd((unsigned)n_asked)] : train[rnd((unsigned)n_train)];
                const Record *r = &data[at];
                int fe[2][32], cnt, v2, q;
                float c[2 * H], raw[2 * H], y, e, d;
                y = logistic(forward(&fixed_net, r, fe, &cnt, c, raw));
                e = y - target(r);
                seen += e * e;
                d = 2 * (n_family ? 1 - PF : 1) * e * y * (1 - y) / BATCH * (kind[at] == 1 ? WEIGHT : 1);
                grad.out_bias += d;
                for (v2 = 0; v2 < 2; v2++) {
                    float da[H];
                    for (i = 0; i < H; i++) {
                        float x = c[v2 * H + i];
                        grad.out[SET(cnt) + v2 * H + i] += d * x;
                        float a = raw[v2 * H + i];
                        da[i] = a > 0 && a < 1 ? d * net.out[SET(cnt) + v2 * H + i] * SLOPE(a) : 0;
                        da[i] += outside(a, i);
                        grad.bias[i] += da[i];
                    }
                    if ((j & 3) == 0)
                        crowned(fe[v2], cnt, raw + v2 * H);
                    else if ((j & 3) == 1)
                        robbed(fe[v2], cnt, raw + v2 * H);
                    for (q = 0; q < cnt; q++)
                        for (i = 0; i < H; i++)
                            grad.in[fe[v2][q]][i] += da[i];
                }
            }
            hold_searched();
            hold_means();
            for (j = 0; n_family && j < FAMILIES; j++)
                one_family(&fixed_net, family[rnd((unsigned)n_family)], PF / FAMILIES, 1);
#ifdef OUTPUT_ALONE
            memset(grad.in, 0, sizeof grad.in);     /* sums stay as they are, only the output's weights and its constant move */
            memset(grad.bias, 0, sizeof grad.bias);
#endif
            step++;
            c1 = 1 - powf(0.9f, (float)step);
            c2 = 1 - powf(0.999f, (float)step);
            for (i = 0; i < NP; i++) {
                u[i] = 0.9f * u[i] + 0.1f * g[i];
                w[i] = 0.999f * w[i] + 0.001f * g[i] * g[i];
                p[i] -= rate * (u[i] / c1) / (sqrtf(w[i] / c2) + 1e-8f);
            }
            for (i = 0; i < NI * H; i++)
                p[i] = clamp(p[i], LIMIT_IN);
            for (i = 0; i < H; i++)
                net.bias[i] = clamp(net.bias[i], 6.0f);
            for (i = 0; i < SETS * 2 * H; i++)
                net.out[i] = clamp(net.out[i], lim);
        }
        round_net();
        va = error_of(&fixed_net, asked_valid, n_asked_valid), outs = wrapped;
        vo = error_of(&fixed_net, valid, n_valid);
        vf = family_error(&fixed_net);
        v = (n_family ? 1 - PF : 1) * (PS * va + (1 - PS) * vo) + (n_family ? PF * vf : 0);        /* the mixture decides when to stop, as it is what is trained */
        since++;
        since_cut++;
        if (v < lowest) {
            lowest = v;
            best = fixed_net;
            since = since_cut = 0;
        }
        printf("epoch %d rate %.2g training %.6f searched %.6f games %.6f families %.6f explained %.1f %% wrapped %ld%s\n", epoch, rate, seen / (k ? k : 1), va, vo, vf, n_family ? 100 * sum_ty * sum_ty / (sum_tt * sum_yy) : 0.0, wrapped + outs, since ? "" : " *");
        if (epoch % 4 == 1 || since >= 6)
            show_means(&fixed_net);
        fflush(stdout);
        if (since >= 6 || rate < 1e-6f)
            break;
        if (since_cut >= 2) {
            rate *= 0.3f;
            since_cut = 0;
        }
    }
    show_means(&best);
    printf("seed %lu lowest validation error %.6f\n", seed, lowest);
    /* the integers of the best epoch on other records, all shares: against the score and against the result */
    for (i = 8; i < argc; i++) {
        Record r; double e[3] = {0, 0, 0}, g[3] = {0, 0, 0}; long m[3] = {0, 0, 0}; int z;
        f = fopen(argv[i], "rb");
        while (f && fread(&r, sizeof r, 1, f) == 1) {
            int fe[2][32], c; float v[2 * H], w[2 * H], y = logistic(forward(&best, &r, fe, &c, v, w)), p = y - logistic(r.score / S), q = y - 0.5f * r.result;
            z = kind_of(&r); e[z] += p * p; g[z] += q * q; m[z]++;
        }
        if (f) fclose(f);
        printf("TEST %s: %ld, score %.6f, result %.6f; attacked %ld %.6f, open %ld %.6f, neither %ld %.6f\n", strrchr(argv[i], '/') ? strrchr(argv[i], '/') + 1 : argv[i], m[0] + m[1] + m[2], (e[0] + e[1] + e[2]) / (m[0] + m[1] + m[2]),
            (g[0] + g[1] + g[2]) / (m[0] + m[1] + m[2]), m[1], e[1] / m[1], m[2], e[2] / m[2], m[0], e[0] / m[0]);
    }
    f = fopen(argv[3], "wb"); fwrite(&best, sizeof best, 1, f); fclose(f); (void)write_net;
    return 0;
}
