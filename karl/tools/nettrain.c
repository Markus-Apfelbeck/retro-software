/*
 * nettrain.c -- trains the network of net/net.c on the records of tools/netdata.c and writes its integers.
 *
 *   nettrain RECORDS SEED OUT.h [EPOCHS]
 *
 * One layer of H sums over the pieces, computed for White's view and for Black's with the same weights, clipped to 0..1;
 * the 2 H clipped values, the side to move's first, have one weight each. The output divided by S goes through the logistic
 * function and is compared with 0.7 logistic(score / S) + 0.3 result by the squared error. S is the scale with which the
 * scores of the training games predict their results best. Optimiser: Adam (Kingma and Ba, ICLR 2015, algorithm 1).
 * Shares 0 to 7 train, 8 decides when to stop, 9 is not looked at here. Own work, MIT licence.
 *
 * The same records and seed give the same file on every computer with IEEE 754 arithmetic: + - * / and the square root are exact to the
 * last bit there, and nothing else is used. So no exp() or pow() of a library, whose last bits differ, no -ffast-math, which adds
 * in another order, and no fused multiply-add, which rounds once instead of twice:
 *   cc -O3 -march=native -std=gnu99 -ffp-contract=off -fno-math-errno -fno-trapping-math [-DH=32] [-DMIRROR] -o nettrain nettrain.c -lm
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef H                               /* -DH=24, -DH=32: a wider layer; -DMIRROR: the board mirrored by the own king's half */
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

static unsigned long long state;
static unsigned rnd(unsigned n)
{
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return (unsigned)((state >> 32) % n);
}

/* e^x for |x| <= 87: x = n ln 2 + r with |r| <= ln 2 / 2, Taylor's series to r^7 (relative error below 1e-7), times 2^n. ln 2 in two
 * parts, the first with few digits, so that n times it is exact (Cody and Waite, Software Manual for the Elementary Functions, 1980). */
static float exponential(float x)
{
    union { float f; int i; } power;
    int n;
    float r;
    x = x > 87 ? 87 : x < -87 ? -87 : x;
    n = (int)(x * 1.44269504f + (x < 0 ? -0.5f : 0.5f));
    r = x - n * 0.693359375f;
    r = r + n * 2.12194440e-4f;
    power.i = (n + 127) << 23;
    return power.f * (1 + r * (1 + r * (1 / 2.0f + r * (1 / 6.0f + r * (1 / 24.0f + r * (1 / 120.0f + r * (1 / 720.0f + r / 5040)))))));
}

static float logistic(float x) { return 1 / (1 + exponential(-x)); }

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

static float forward(const Net *t, const Record *r, int f[2][32], int *n, float c[2 * H])
{
    int v, i, k;
    float y = t->out_bias, part[8] = { 0 };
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
    for (i = 0; i < 2 * H; i += 8)      /* eight sums side by side: an order that is fixed and still fills a vector */
        for (k = 0; k < 8; k++)
            part[k] += t->out[i + k] * c[i + k];
    for (k = 0; k < 8; k++)
        y += part[k];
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
    fprintf(f, "/* Written by tools/nettrain.c, seed %lu. */\n#define NET_H %d\n#define NET_SHIFT %d\n#define NET_OUT_BIAS %d\n", seed, H, SHIFT,
            fixed(best.out_bias * S * (1 << SHIFT)) + (1 << (SHIFT - 1)));
#ifdef MIRROR
    fprintf(f, "#define NET_MIRROR\n");
#endif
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
        for (j = 0; j < H; j += 2)
            fprintf(f, "%sP(%d,%d)", j ? "," : "{", fixed(best.in[i][j] * 127), fixed(best.in[i][j + 1] * 127));
        fprintf(f, "},\n");
    }
    fprintf(f, "#endif\n");
    if (fclose(f) != 0)
        exit(1);
}

int main(int argc, char **argv)
{
    FILE *f;
    long n, k;
    int epoch, epochs = 60, since = 0, since_cut = 0, i;
    unsigned long seed;
    float rate = 0.001f, a, b, power1 = 1, power2 = 1;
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
    for (epoch = 1; epoch <= epochs; epoch++) {
        double seen = 0, v;
        float lim = 127.0f * 127 / (S * (1 << SHIFT));
        for (k = n_train - 1; k > 0; k--) {     /* Fisher and Yates' shuffle */
            unsigned long long high = rnd(1u << 31), low = rnd(1u << 31);       /* C leaves the order within one expression open */
            long j = (long)((high << 31 | low) % (unsigned long long)(k + 1));
            unsigned t = train[k];
            train[k] = train[j];
            train[j] = t;
        }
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
            c1 = 1 - (power1 *= 0.9f);
            c2 = 1 - (power2 *= 0.999f);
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
        v = error_of(&net, valid, n_valid);
        since++;
        since_cut++;
        if (v < lowest) {
            lowest = v;
            best = net;
            since = since_cut = 0;
        }
        printf("epoch %d rate %.2g training %.6f validation %.6f%s\n", epoch, rate, seen / (k ? k : 1), v, since ? "" : " *");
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
