/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * nettrain.c - trains the network of src/simon_net.c on the positions that
 * netdata.c has collected, and writes its integers.
 *
 *   nettrain POSITIONS SEED OUT.h [EPOCHS [CHECKPOINT]]
 *
 * One layer of H sums over the pieces, computed for White's view and for Black's
 * with the same weights, clipped to 0..1; the 2 H clipped values, the side to
 * move's first, have one weight each.  The output divided by S goes through the
 * logistic function and is compared with 0.7 logistic(score / S) + 0.3 result by
 * the squared error.  S is the scale with which the scores of the training games
 * predict their results best.  Optimiser: Adam (Kingma and Ba, ICLR 2015,
 * algorithm 1).  Games 0 to 7 of every ten train, 8 decides when to stop, 9 is
 * not looked at here.
 *
 * With a CHECKPOINT the state is written to that file after every epoch, and a later
 * start with the same arguments goes on from it.  The weights are then the same, bit
 * for bit, as without the interruption.  EPOCHS is 60 if not given; 0 means 60.
 *
 * The integers are the floats times 127 (inputs) and S * 32 / 127 (outputs),
 * rounded.  The engine adds two sums in one 32-bit word, which makes the upper
 * one read one less when the lower is negative; the training does not know that.
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef H                               /* -DH=8, -DH=24, -DH=32 */
#define H 16
#endif
#define BATCH 16384
#define LIMIT_IN (100.0f / 127)         /* the integers' bounds: 100 of 127, and 127 of 32 a centipawn */
#define SHIFT 5
#define NP (768 * H + H + 2 * H + 1)

typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Record;

typedef struct { float in[768][H], bias[H], out[2 * H], out_bias; } Net;

static Record *data;
static unsigned *train, *valid;
static long n_train, n_valid;
static Net net, best, grad, m1, m2;
static float S;

/* All that an epoch leaves behind, except the order of the positions: that follows from the seed. */
static struct {
    long hidden, records, step;
    unsigned long seed;
    double lowest;
    float rate;
    int epoch, since, since_cut;        /* epochs done, epochs since the lowest error, and since then or the last cut of the rate */
} at;

static unsigned long long state;
static unsigned rnd(unsigned n)
{
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return (unsigned)((state >> 32) % n);
}

static void shuffle(void)               /* Fisher and Yates */
{
    long k;
    for (k = n_train - 1; k > 0; k--) {
        long j = (long)((((unsigned long long)rnd(1u << 31) << 31) | rnd(1u << 31)) % (unsigned long long)(k + 1));
        unsigned t = train[k];
        train[k] = train[j];
        train[j] = t;
    }
}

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
    return n;
}

static float forward(const Net *t, const Record *r, int f[2][32], int *n, float c[2 * H])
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
            c[v * H + i] = a[i] < 0 ? 0 : a[i] > 1 ? 1 : a[i];
    }
    for (i = 0; i < 2 * H; i++)
        y += t->out[i] * c[i];
    return y;
}

static float target(const Record *r) { return 0.7f * logistic(r->score / S) + 0.3f * 0.5f * r->result; }

static double error_of(const Net *t, const unsigned *set, long n)
{
    double sum = 0;
    long k;
    for (k = 0; k < n; k++) {
        int f[2][32], c;
        float v[2 * H], e = logistic(forward(t, &data[set[k]], f, &c, v)) - target(&data[set[k]]);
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
    double o = S * (1 << SHIFT) / 127;
    int i, j;
    if (!f) {
        perror(path);
        exit(1);
    }
    /* the bias carries half a unit of the shift, so that the output is rounded and not cut off */
    fprintf(f, "/* Written by tune/nettrain.c, seed %lu. */\n#define NET_H %d\n#define NET_SHIFT %d\n#define NET_OUT_BIAS %d\n", seed, H, SHIFT,
            fixed(best.out_bias * S * (1 << SHIFT)) + (1 << (SHIFT - 1)));
    fprintf(f, "#define NET_BIAS(X)");
    for (i = 0; i < H; i += 2)
        fprintf(f, " X(%d,%d)", fixed(best.bias[i] * 127), fixed(best.bias[i + 1] * 127));
    for (j = 0; j < 2; j++) {
        fprintf(f, "\n#define NET_OUT%d(X)", j);
        for (i = 0; i < H; i += 2)
            fprintf(f, " X(%d,%d,%d)", 2 * i, fixed(best.out[j * H + i] * o), fixed(best.out[j * H + i + 1] * o));
    }
    fprintf(f, "\n#ifdef NET_ROWS\n");
    for (i = 0; i < 768; i++) {
        for (j = 0; j < H; j += 4)
            fprintf(f, "%sFOUR(%d,%d,%d,%d)", j ? "," : "{", fixed(best.in[i][j] * 127), fixed(best.in[i][j + 1] * 127),
                    fixed(best.in[i][j + 2] * 127), fixed(best.in[i][j + 3] * 127));
        fprintf(f, "},\n");
    }
    fprintf(f, "#endif\n");
    if (fclose(f) != 0)
        exit(1);
}

/* Written beside the old one and then renamed, so that a stop at any moment leaves a whole file. */
static void save(const char *path)
{
    char beside[1024];
    FILE *f;
    if (snprintf(beside, sizeof beside, "%s.new", path) >= (int)sizeof beside || !(f = fopen(beside, "wb"))
        || fwrite(&at, sizeof at, 1, f) != 1 || fwrite(&net, sizeof net, 1, f) != 1 || fwrite(&best, sizeof best, 1, f) != 1
        || fwrite(&m1, sizeof m1, 1, f) != 1 || fwrite(&m2, sizeof m2, 1, f) != 1 || fclose(f) != 0 || rename(beside, path) != 0) {
        perror(path);
        exit(1);
    }
}

/* Goes on from a checkpoint, if there is one: the state as it was, and the shuffles done until then once more. */
static void resume(const char *path, unsigned long seed, long records)
{
    FILE *f = fopen(path, "rb");
    int i;
    if (!f)
        return;
    if (fread(&at, sizeof at, 1, f) != 1 || fread(&net, sizeof net, 1, f) != 1 || fread(&best, sizeof best, 1, f) != 1
        || fread(&m1, sizeof m1, 1, f) != 1 || fread(&m2, sizeof m2, 1, f) != 1
        || at.hidden != H || at.records != records || at.seed != seed) {
        fprintf(stderr, "%s: not a checkpoint of this training\n", path);
        exit(1);
    }
    fclose(f);
    for (i = 0; i < at.epoch; i++)
        shuffle();
    printf("goes on after epoch %d\n", at.epoch);
    fflush(stdout);
}

int main(int argc, char **argv)
{
    FILE *f;
    long n, k;
    int epochs = 60, i;
    unsigned long seed;
    float a, b;
    const char *checkpoint = argc > 5 ? argv[5] : 0;
    if (argc < 4 || !(f = fopen(argv[1], "rb")))
        return 2;
    seed = strtoul(argv[2], 0, 10);
    if (argc > 4 && atoi(argv[4]) > 0)
        epochs = atoi(argv[4]);
    fseek(f, 0, SEEK_END);
    n = ftell(f) / (long)sizeof(Record);
    rewind(f);
    data = malloc(n * sizeof *data);
    train = malloc(n * sizeof *train);
    valid = malloc(n * sizeof *valid);
    if (!data || !train || !valid)
        return 1;
    for (k = 0; k < n; k += i) {        /* in pieces: some systems do not read 2 GB at once */
        i = n - k < 1 << 20 ? (int)(n - k) : 1 << 20;
        if (fread(data + k, sizeof *data, i, f) != (size_t)i)
            return 1;
    }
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
    at.hidden = H;
    at.records = n;
    at.seed = seed;
    at.rate = 0.001f;
    at.lowest = 1e9;
    if (checkpoint)
        resume(checkpoint, seed, n);
    while (at.epoch < epochs && at.since < 6) {
        double seen = 0, v;
        float lim = 127.0f * 127 / (S * (1 << SHIFT));
        shuffle();
        for (k = 0; k + BATCH <= n_train; k += BATCH) {
            float *p = (float *)&net, *g = (float *)&grad, *u = (float *)&m1, *w = (float *)&m2, c1, c2;
            int j;
            memset(&grad, 0, sizeof grad);
            for (j = 0; j < BATCH; j++) {
                const Record *r = &data[train[k + j]];
                int fe[2][32], cnt, v2, q;
                float c[2 * H], y, e, d;
                if (j + 8 < BATCH)
                    __builtin_prefetch(&data[train[k + j + 8]]);
                y = logistic(forward(&net, r, fe, &cnt, c));
                e = y - target(r);
                seen += e * e;
                d = 2 * e * y * (1 - y) / BATCH;
                grad.out_bias += d;
                for (v2 = 0; v2 < 2; v2++) {
                    float da[H];
                    for (i = 0; i < H; i++) {
                        float x = c[v2 * H + i];
                        grad.out[v2 * H + i] += d * x;
                        da[i] = x > 0 && x < 1 ? d * net.out[v2 * H + i] : 0;
                        grad.bias[i] += da[i];
                    }
                    for (q = 0; q < cnt; q++)
                        for (i = 0; i < H; i++)
                            grad.in[fe[v2][q]][i] += da[i];
                }
            }
            at.step++;
            c1 = 1 - powf(0.9f, (float)at.step);
            c2 = 1 - powf(0.999f, (float)at.step);
            for (i = 0; i < NP; i++) {
                u[i] = 0.9f * u[i] + 0.1f * g[i];
                w[i] = 0.999f * w[i] + 0.001f * g[i] * g[i];
                p[i] -= at.rate * (u[i] / c1) / (sqrtf(w[i] / c2) + 1e-8f);
            }
            for (i = 0; i < 768 * H; i++)
                p[i] = clamp(p[i], LIMIT_IN);
            for (i = 0; i < H; i++)
                net.bias[i] = clamp(net.bias[i], 6.0f);
            for (i = 0; i < 2 * H; i++)
                net.out[i] = clamp(net.out[i], lim);
        }
        v = error_of(&net, valid, n_valid);
        at.epoch++;
        at.since++;
        at.since_cut++;
        if (v < at.lowest) {
            at.lowest = v;
            best = net;
            at.since = at.since_cut = 0;
        }
        printf("epoch %d rate %.2g training %.6f validation %.6f%s\n", at.epoch, at.rate, seen / (k ? k : 1), v, at.since ? "" : " *");
        fflush(stdout);
        if (at.since_cut >= 2) {
            at.rate *= 0.3f;
            at.since_cut = 0;
        }
        if (checkpoint)
            save(checkpoint);
    }
    printf("seed %lu lowest validation error %.6f\n", seed, at.lowest);
    write_net(argv[3], seed);
    return 0;
}
