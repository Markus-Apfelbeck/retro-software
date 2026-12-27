/*
 * nettrain8.c -- the trainer for networks whose sums must fit into bytes, as on the 68000, the 6502 and the Z80.
 *
 *   cc -O3 -march=native -ffast-math -std=gnu99 [-DH=64] [-DSQUARE] [-DMIX=0.8f] ... -o nettrain8 nettrain8.c -lm
 *   nettrain8 RECORDS SEED OUT.h [EPOCHS [START [RATE [PULLED]]]]
 *
 * RECORDS: positions with score and result, 32 bytes each (Record below; rows/README.md).
 * OUT.h: the network as integers, in the form of a C header; the NET_OFFSET line comes from bytecheck/window8.c.
 * START: the integers of an earlier network to go on from ("-" for none): 768 rows of H, H starts of the sums, 2 H output weights, the output's constant,
 * then the H offsets of the bytes. RATE is then taken lower than the 0.001 of a training from nothing.
 * PULLED: records without a value (rows/fen2rec.py), for instance positions from inside a search. Only the pull into the byte sees them.
 *
 * One layer of H sums over the men on the board, computed for White's view and for Black's with the same weights and clipped to 0..1 (Q units);
 * the 2 H clipped values, the side to move's first, have one weight each. The output divided by S goes through the logistic function and is
 * compared with MIX logistic(score / S) + (1 - MIX) result by the squared error. S is the scale with which the scores of the
 * training games predict their results best.
 *
 * The forward pass sees the rounded weights and the gradient goes to the unrounded ones, so that the network that is judged is the one that
 * plays. A sum that comes near the ends of its byte is pulled back: outside it would wrap round and turn a large value into a small one.
 *
 * Optimiser: Adam (D. P. Kingma and J. Ba, "Adam: A Method for Stochastic Optimization", ICLR 2015, algorithm 1).
 * Shares 0 to 7 train, 8 decides when to stop, 9 is never looked at here: it is for a test at the very end.
 * With -ffast-math two computers may give networks that differ in the last bits; trainers/README.md says how to avoid that.
 *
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
#define EDGE 24.0f                      /* the pull begins this far inside the window */
#define NP (768 * H + H + 2 * H + 1)

/* One position, 32 bytes: a bit for each occupied square, then the men on them in the order of the squares, four bits each (own P N B R Q K = 0 to 5
 * for White, 6 to 11 for Black); the score in centipawns and the result (0, 1, 2 = loss, draw, win), both for the side to move;
 * side: 0 White, 1 Black; share: the last digit of the game's number, which keeps whole games together. */
typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Record;

typedef struct { float in[768][H], bias[H], out[2 * H], out_bias; } Net;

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
        r[i] = i < 769 * H ? floorf(p[i] * Q + 0.5f) / Q : p[i];
}

static int offset[H];                   /* of each sum: OFFSET, or as in the START file */
static long wrapped;                    /* positions with a sum outside the byte's window, in the last error_of() */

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
    return n;
}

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
        y += t->out[i] * c[i];
    return y;
}

static float target(const Record *r) { return MIX * logistic(r->score / S) + (1 - MIX) * 0.5f * r->result; }

static double error_of(const Net *t, const unsigned *set, long n)
{
    double sum = 0;
    long k;
    wrapped = 0;
    for (k = 0; k < n; k++) {
        int f[2][32], c;
        float v[2 * H], a[2 * H], y = forward(t, &data[set[k]], f, &c, v, a), e;
        int i, out = 0;
        for (i = 0; i < 2 * H; i++) {   /* what a byte makes of the sum */
            int x = (int)lrintf(a[i] * Q), at = offset[i % H], z = ((x + at) & 255) - at, o = x < 0 ? 0 : x > Q ? Q : x, p = z < 0 ? 0 : z > Q ? Q : z;
            out |= x != z;
            y += t->out[i] * (VALUE((float)p / Q) - VALUE((float)o / Q));
        }
        wrapped += out;
        e = logistic(y) - target(&data[set[k]]);
        sum += e * e;
    }
    return sum / n;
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
    fprintf(f, "/* Written by nettrain8.c, seed %lu. */\n#define NET_H %d\n#define NET_Q %d            /* a sum's clip; NET_OUT in 1/256 of the output's unit, for the table of products */\n#define NET_SHIFT %d\n#define NET_OUT_BIAS %d\n", seed, H, Q, SHIFT,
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
        if (f[k] < 64 || f[k] / 64 == 6)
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

int main(int argc, char **argv)
{
    FILE *f;
    long n, k, step = 0;
    int epoch, epochs = 60, since = 0, since_cut = 0, i;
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
    if (!data || !train || !valid || fread(data, sizeof *data, n, f) != (size_t)n)
        return 1;
    fclose(f);
    for (k = 0; k < n; k++)
        if (data[k].share < 8)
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
    printf("records %ld, training %ld, validation %ld, S %.1f\n", n, n_train, n_valid, S);
    fflush(stdout);
    state = (seed + 1) * 0x9E3779B97F4A7C15ull;
    for (i = 0; i < 768 * H; i++)       /* a few dozen inputs are on: small weights around 0, sums around the middle */
        ((float *)&net)[i] = ((int)rnd(2001) - 1000) * 0.0001f;
    for (i = 0; i < H; i++)
        net.bias[i] = 0.5f;
    for (i = 0; i < 2 * H; i++)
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
        f = fopen(argv[5], "r");
        for (i = 0; i < NP; i++) {      /* inputs, biases, outputs, the output's bias, as in Net */
            long whole;
            if (!f || fscanf(f, "%ld", &whole) != 1)
                return 1;
            ((float *)&net)[i] = whole / (i < 769 * H ? (float)Q : i < NP - 1 ? SOUT * (1 << SHIFT) * 256.0f / Q : SOUT * (1 << SHIFT));
        }
        for (i = 0; i < H; i++)
            if (fscanf(f, "%d", &offset[i]) != 1)
                offset[i] = OFFSET;
        fclose(f);
        round_net();
        /* only shown: the start may owe its low error to sums that do not fit their bytes */
        printf("start %s validation %.6f wrapped %ld\n", argv[5], error_of(&fixed_net, valid, n_valid), wrapped);
    }
    for (epoch = 1; epoch <= epochs; epoch++) {
        double seen = 0, v;
        float lim = 127.0f * 127 / (SOUT * (1 << SHIFT));    /* the output weights fit 16 bits as integers */
        for (k = n_train - 1; k > 0; k--) {     /* Fisher and Yates' shuffle */
            long j = (long)((((unsigned long long)rnd(1u << 31) << 31) | rnd(1u << 31)) % (unsigned long long)(k + 1));
            unsigned t = train[k];
            train[k] = train[j];
            train[j] = t;
        }
        for (k = 0; k + BATCH <= n_train; k += BATCH) {
            float *p = (float *)&net, *g = (float *)&grad, *u = (float *)&m1, *w = (float *)&m2, c1, c2;
            int j;
            memset(&grad, 0, sizeof grad);
            round_net();
            for (j = 0; j < BATCH; j++) {
                const Record *r = &data[train[k + j]];
                int fe[2][32], cnt, v2, q;
                float c[2 * H], raw[2 * H], y, e, d;
                if (j + 8 < BATCH)
                    __builtin_prefetch(&data[train[k + j + 8]]);
                y = logistic(forward(&fixed_net, r, fe, &cnt, c, raw));
                e = y - target(r);
                seen += e * e;
                d = 2 * e * y * (1 - y) / BATCH;
                grad.out_bias += d;
                for (v2 = 0; v2 < 2; v2++) {
                    float da[H];
                    for (i = 0; i < H; i++) {
                        float x = c[v2 * H + i];
                        grad.out[v2 * H + i] += d * x;
                        float a = raw[v2 * H + i];
                        da[i] = a > 0 && a < 1 ? d * net.out[v2 * H + i] * SLOPE(a) : 0;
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
            step++;
            c1 = 1 - powf(0.9f, (float)step);
            c2 = 1 - powf(0.999f, (float)step);
            for (i = 0; i < NP; i++) {
                u[i] = 0.9f * u[i] + 0.1f * g[i];
                w[i] = 0.999f * w[i] + 0.001f * g[i] * g[i];
                p[i] -= rate * (u[i] / c1) / (sqrtf(w[i] / c2) + 1e-8f);
            }
            for (i = 0; i < 768 * H; i++)
                p[i] = clamp(p[i], LIMIT_IN);
            for (i = 0; i < H; i++)
                net.bias[i] = clamp(net.bias[i], 6.0f);
            for (i = 0; i < 2 * H; i++)
                net.out[i] = clamp(net.out[i], lim);
        }
        round_net();
        v = error_of(&fixed_net, valid, n_valid);
        since++;
        since_cut++;
        if (v < lowest) {
            lowest = v;
            best = fixed_net;
            since = since_cut = 0;
        }
        printf("epoch %d rate %.2g training %.6f validation %.6f wrapped %ld%s\n", epoch, rate, seen / (k ? k : 1), v, wrapped, since ? "" : " *");
        fflush(stdout);
        if (since >= 6)
            break;
        if (since_cut >= 2) {
            rate *= 0.3f;
            since_cut = 0;
        }
    }
    printf("seed %lu lowest validation error %.6f\n", seed, lowest);
    write_net(argv[3], seed);
    return 0;
}
