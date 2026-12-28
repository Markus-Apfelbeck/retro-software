/*
 * nettrain-tables.c -- the trainer for the Z80 networks, whose output layer is a few tables of bytes.
 *
 *   cc -O3 -march=native -ffast-math -std=gnu99 -DH=10 -DSQUARE -DODD -DMATERIAL -DTABLES=1 ... -o nettrain-tables nettrain-tables.c -lm
 *   nettrain-tables RECORDS SEED OUT.net [EPOCHS [START [RATE [PULLED [TEST...]]]]]
 *   nettrain-tables - eval NET - - - - TEST...          a finished network on test files
 *
 * As nettrain8.c, with these switches, each of them apart so that it can be left out and its effect measured:
 *   TEACH     0: the score in the record; 1: a second teacher's score in its first two spare bytes; 2: the mean of both forecasts, each on its own scale.
 *   ODD       the other side's sum counts with the opposite weight of the own side's. The value is then exactly 0 for a position that is the same for
 *             both sides, and does not depend on who is to move. What the move is worth is learned apart, in the output's constant, which only
 *             the training uses. TEMPO: for a network without ODD, that worth as a fixed number of logistic units.
 *   DECIDED   the weight of a position in which one side is more than EVEN centipawns of material ahead. The material decides and not the teacher's
 *             score, because a choice by small scores flatters a network that always says little.
 *   PAIRS     the weight of a second term: for two positions of RECORDS.pairs that came from one position by different moves, the squared error of the
 *             difference of the forecasts; a quarter as many pairs as positions in every batch.
 *   CORR      the network corrects the engine's own value (RECORDS.own, two bytes a record, side to move) and does not replace it.
 *             LIMIT: the largest correction in the engine's centipawns, held by the weights themselves (needs ODD).
 *   MATERIAL  the men's worth is counted apart, in five learned numbers, and the sums hold only what is left. An engine keeps it up at captures.
 *   HALVES    knight, bishop, rook and queen have one row for a square and its mirror image on the other wing: 512 rows in place of 768.
 *   MIRROR    the board is mirrored so that the own king stands on the files a to d. ZONES=2: other rows once the king has left its first two ranks.
 *   TABLES    1 or 2 or 4: the sums share this many tables of products, two thirds of a table's sums for and one third against.
 *
 * OUT.net: the rounded weights as 32-bit floats in the order of Net, and for each test file OUT.net.0, .1, ... with the outputs as played.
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
#ifndef STEST                           /* the scales of the two teachers' scores in the test files */
#define STEST 224.0f
#endif
#ifndef STEST2
#define STEST2 454.0f
#endif
#ifndef MIX                             /* -DMIX=0.9f: the score's part of the target, the game's result has the rest */
#define MIX 0.7f
#endif
#ifndef Q
#define Q 48
#endif
#ifndef SOUT
#define SOUT 140.4f                     /* the output is written in units in which this stands for S: networks taught by different scores share one scale of centipawns */
#endif
#ifndef UNIT                            /* the Z80's tables hold one product a byte, -127..127 of this many centipawns */
#define UNIT 2
#endif
#define LIMIT_IN (64.0f / 48)         /* no weight throws a sum over its active range and most of the way back */
#define SHIFT 5
#ifndef HOLD                            /* a batch takes a HOLDth as many of the positions that only the pull sees */
#define HOLD 16
#endif
#ifndef PULL
#define PULL 0.3f
#endif
#ifndef OFFSET
#define OFFSET 96                       /* a byte holds sum + offset */
#endif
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
#define EDGE 24.0f                      /* the pull begins this far inside the window */
#ifndef SHARES                          /* of the eight tenths of the openings that teach, so many: a learning curve */
#define SHARES 8
#endif
#ifndef TABLES
#define TABLES 0
#endif
#define NP (NI * H + H + SETS * 2 * H + 1 + 5)

/* One position, 32 bytes: a bit for each occupied square, then the men on them in the order of the squares, four bits each (own P N B R Q K = 0 to 5
 * for White, 6 to 11 for Black); the score in centipawns and the result (0, 1, 2 = loss, draw, win), both for the side to move;
 * side: 0 White, 1 Black; share: the last digit of the game's number, which keeps whole games together. */
typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Record;

typedef struct { float in[NI][H], bias[H], out[SETS * 2 * H], out_bias, worth[5]; } Net;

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

static float logistic(float x) { return 1 / (1 + expf(-x)); }

/* The row's square for a man of kind p on square i. */
static int square(int p, int i)
{
#ifdef HALVES
    if (p % 6 > 0 && p % 6 < 5 && i & 4)
        i ^= 7;
#endif
    (void)p;
    return i;
}

/* The inputs that are on, White's view and Black's: the own side's pieces first, the board turned upside down for Black. */
static int inputs(const Record *r, int *w, int *b)
{
    int n = 0, i;
    for (i = 0; i < 64; i++)
        if (r->occupied[i >> 3] >> (i & 7) & 1) {
            int p = r->pieces[n >> 1] >> (n & 1 ? 4 : 0) & 15;
            int at = square(p, i);
            w[n] = p * 64 + at;
            b[n] = (p < 6 ? p + 6 : p - 6) * 64 + (at ^ 56);
            n++;
        }
#ifdef MIRROR
#ifdef HALVES
#error "not with these rows"
#endif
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
#ifdef MATERIAL
    for (k = 0; k < *n; k++)            /* the side to move's men, then the other's */
        if ((i = (f[0][k] >> 6) % 12) % 6 < 5)     /* the zones of a king share the worth */
            y += i < 6 ? t->worth[i] : -t->worth[i - 6];
#endif
    return y;
}

/* Two teachers: the first one's score in score, the second one's in spare[0..1]. TEACH 0: the first alone, 1: the second alone, 2: the mean of
 * their forecasts, each on its own scale. result 3: a position no game was played from; the score alone then. */
#ifndef TEACH
#define TEACH 0
#endif
static float S2 = 1;
#ifndef EVEN
#define EVEN 150
#endif
#ifndef DECIDED
#define DECIDED 1.0f
#endif
#ifndef PAIRS
#define PAIRS 0.0f
#endif
#ifndef TEMPO
#define TEMPO 0.0f
#endif
#ifndef LIMIT
#define LIMIT 100.0f
#endif
static float S_own = 1;                 /* the engine's centipawns a logistic unit */
static short *own;
static unsigned (*pair)[2];
static long n_pair;
static short *beside(const char *path, long n)          /* the engine's own values, in a file beside the records; 7FFFh: it has none */
{
#ifdef CORR
    char name[4096];
    FILE *f;
    long k;
    short *v = malloc(n * 2);
    snprintf(name, sizeof name, "%s.own", path);
    if (!(f = fopen(name, "rb")) || fread(v, 2, n, f) != (size_t)n)
        fprintf(stderr, "%s: too short or not there\n", name), exit(1);
    fclose(f);
    for (k = 0; k < n; k++)
        if (v[k] == 0x7fff)
            v[k] = 0;
    return v;
#else
    (void)path, (void)n;
    return 0;
#endif
}
static short second(const Record *r) { short x; memcpy(&x, r->spare + 0, 2); return x; }
static float taught(const Record *r, int by)
{
    float a = by != 1 ? logistic(r->score / S) : 0, b = by != 0 ? logistic(second(r) / S2) : 0;
    return by == 2 ? (a + b) / 2 : a + b;
}
/* The material of White less Black's, in centipawns. */
static int balance(const Record *r)
{
    static const int worth[16] = { 100, 300, 320, 500, 950, 0, -100, -300, -320, -500, -950, 0 };
    int k, men = 0, sum = 0;
    for (k = 0; k < 8; k++)
        men += __builtin_popcount(r->occupied[k]);
    for (k = 0; k < men; k++)
        sum += worth[r->pieces[k >> 1] >> (4 * (k & 1)) & 15];
    return sum;
}
/* EARLY: the weight of the positions made with a man missing early in the game (bit 3 of the last byte), uneven by design. */
#ifndef EARLY
#define EARLY 1.0f
#endif
static float weight(const Record *r)
{
    if (r->spare[2] & 8)
        return EARLY;
    return DECIDED != 1 && abs(balance(r)) > EVEN ? DECIDED : 1;
}
static float target(const Record *r) { float p = taught(r, TEACH); return r->result == 3 ? p : MIX * p + (1 - MIX) * 0.5f * r->result; }

/* The output's part that is not the network's: the engine's own value and the worth of the move. */
static float given(long k) { return (own ? own[k] / S_own : 0) + TEMPO; }

static double error_of(const Net *t, const unsigned *set, long n)
{
    double sum = 0, all = 0;
    long k;
    wrapped = 0;
    for (k = 0; k < n; k++) {
        int f[2][32], c;
        float v[2 * H], a[2 * H], y = given(set[k]) + forward(t, &data[set[k]], f, &c, v, a), e, w = weight(&data[set[k]]);
        int i, out = 0;
        for (i = 0; i < 2 * H; i++) {   /* what a byte makes of the sum */
            int x = (int)lrintf(a[i] * Q), at = offset[i % H], z = ((x + at) & 255) - at, o = x < 0 ? 0 : x > Q ? Q : x, p = z < 0 ? 0 : z > Q ? Q : z;
            out |= x != z;
            y += t->out[SET(c) + i] * (VALUE((float)p / Q) - VALUE((float)o / Q));
        }
        wrapped += out;
        e = logistic(y) - target(&data[set[k]]);
        sum += w * e * e, all += w;
    }
    return sum / all;
}

static double pair_error(const Net *t)  /* on every 20th pair, of the training ones: only to see that the term works */
{
    double sum = 0;
    long k, n = 0;
    for (k = 0; k < n_pair; k += 20, n++) {
        int f[2][32], c, j;
        float v[2 * H], a[2 * H], e = 0;
        for (j = 0; j < 2; j++) {
            unsigned i = pair[k][j];
            e += (j ? -1 : 1) * (logistic(given(i) + forward(t, &data[i], f, &c, v, a)) - taught(&data[i], TEACH));
        }
        sum += e * e;
    }
    return n ? sum / n : 0;
}

static double own_error(float s)
{
    double sum = 0;
    long k, n = 0;
    for (k = 0; k < n_train; k += 7, n++) {
        double e = logistic(own[train[k]] / s) - taught(&data[train[k]], TEACH);
        sum += e * e;
    }
    return sum / n;
}

static int fit_second;
static double fit_error(float s)
{
    double sum = 0;
    long k, n = 0;
    for (k = 0; k < n_train; k += 7, n++) {
        const Record *r = &data[train[k]];
        double e = logistic((fit_second ? second(r) : r->score) / s) - 0.5 * r->result;
        if (r->result == 3)
            continue;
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
    fprintf(f, "/* Written by nettrain-tables.c, seed %lu. */\n#define NET_H %d\n#define NET_Q %d            /* a sum's clip; NET_OUT in 1/256 of the output's unit, for the table of products */\n#define NET_SHIFT %d\n#define NET_OUT_BIAS %d\n", seed, H, Q, SHIFT,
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
        g[q] = p / 64 * 64 + 256 + square(4, (int)rnd(64));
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

/* The gradient of one position: d is the error's by the output. */
static void backward(int fe[2][32], int cnt, const float *c, const float *raw, float d)
{
    int v, i, q;
    grad.out_bias += d;
#ifdef MATERIAL
    for (q = 0; q < cnt; q++)
        if ((i = (fe[0][q] >> 6) % 12) % 6 < 5)
            grad.worth[i % 6] += i < 6 ? d : -d;
#endif
    for (v = 0; v < 2; v++) {
        float da[H];
        for (i = 0; i < H; i++) {
            float a = raw[v * H + i];
            grad.out[SET(cnt) + v * H + i] += d * c[v * H + i];
            da[i] = a > 0 && a < 1 ? d * net.out[SET(cnt) + v * H + i] * SLOPE(a) : 0;
            da[i] += outside(a, i);
            grad.bias[i] += da[i];
        }
        for (q = 0; q < cnt; q++)
            for (i = 0; i < H; i++)
                grad.in[fe[v][q]][i] += da[i];
    }
}

/* ODD: the two sides' output weights stay each other's opposite, in the weights and in every step (SETS 1). */
static void odd(float *out, float half)
{
#ifdef ODD
    int i;
    for (i = 0; i < H; i++) {
        float x = (out[i] - out[H + i]) * half;
        out[i] = x, out[H + i] = -x;
    }
#if TABLES
    {                                   /* sum i belongs to table i % TABLES; every third of a table's sums counts the other way round */
        int t;
        for (t = 0; t < TABLES; t++) {
            float all = 0;
            int m = 0;
            for (i = t; i < H; i += TABLES, m++)
                all += m % 3 == 2 ? -out[i] : out[i];
            if (half != 1)
                all /= m;
            for (i = t, m = 0; i < H; i += TABLES, m++)
                out[i] = m % 3 == 2 ? -all : all, out[H + i] = -out[i];
        }
    }
#endif
#else
    (void)out, (void)half;
#endif
}

static Record *searched;
static long n_searched;

/* The pull on positions of a search, one for sixteen of the batch. */
static void hold_searched(void)
{
    int j, v, i, k, n, f[2][32];
    if (!n_searched)
        return;
    for (j = 0; j < BATCH / HOLD; j++) {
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

/* -DSKIP: bits of the kinds of rows, by the last byte of the record, that are left out of the training;
 * -DCOUNT: that many of the rest at random, so that mixtures are compared at equal size. */
#ifndef SKIP
#define SKIP 0
#endif
#ifndef COUNT
#define COUNT 0
#endif
static void tests(int argc, char **argv)
{
    FILE *f; int i;
    /* the integers of the best epoch on other records, all shares: against the score and against the result */
    for (i = 8; i < argc; i++) {
        Record r; double e = 0, g = 0, h = 0; long m = 0; short *mine = 0; float move = TEMPO;
#ifdef ODD
        move += best.out_bias;
#endif
        f = fopen(argv[i], "rb");
        char o[4096]; FILE *u; snprintf(o, sizeof o, "%s.%d", argv[3], i - 8); u = fopen(o, "wb");       /* the outputs as played, without the worth of the move, a float each */
        if (f) fseek(f, 0, SEEK_END), mine = beside(argv[i], ftell(f) / (long)sizeof r), rewind(f);
        while (f && u && fread(&r, sizeof r, 1, f) == 1) {
            int fe[2][32], c; float v[2 * H], w[2 * H], o = forward(&best, &r, fe, &c, v, w) + TEMPO + (mine ? mine[m] / S_own : 0), play = o - move, y = logistic(o), p = y - logistic(r.score / STEST), q = y - 0.5f * r.result, z = y - logistic(second(&r) / STEST2);
            e += p * p; g += q * q; h += z * z; m++; fwrite(&play, 4, 1, u);
        }
        if (f) fclose(f);
        if (u) fclose(u);
        printf("TEST %s: %ld, first teacher %.6f, second %.6f, result %.6f\n", strrchr(argv[i], '/') ? strrchr(argv[i], '/') + 1 : argv[i], m, e / m, h / m, g / m);
    }
}
static void show(void)
{
    int i;
    printf("worth in centipawns of 240 a unit:");
    for (i = 0; i < 5; i++) printf(" %.0f", best.worth[i] * 240);
    printf("; output weights:");
    for (i = 0; i < H; i++) printf(" %.0f", best.out[i] * 240);
    printf("\n");
}
int main(int argc, char **argv)
{
    FILE *f;
    long n, k, step = 0;
    int epoch, epochs = 60, since = 0, since_cut = 0, i;
    unsigned long seed;
    float rate = 0.001f, a, b;
    double lowest = 1e9;
    if (argc > 8 && !strcmp(argv[2], "eval")) {        /* - eval NET - - - - FILES: a finished network on measuring files */
        if (!(f = fopen(argv[3], "rb")) || fread(&best, sizeof best, 1, f) != 1) return 2;
        tests(argc, argv); return 0;
    }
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
        if ((data[k].share ? data[k].share : k % 8) < SHARES) {     /* tenth 0 holds the rows without an opening too: every eighth of them stands for a tenth */
            if (!(SKIP >> data[k].spare[2] & 1)) train[n_train++] = (unsigned)k;
        }
        else if (data[k].share == 8)
            valid[n_valid++] = (unsigned)k;
  for (fit_second = TEACH != 0; fit_second >= 0; fit_second--) {
    a = 50;
    b = 1000;
    while (b - a > 0.5f) {              /* the error has one minimum in between */
        float p = a + (b - a) / 3, q = b - (b - a) / 3;
        if (fit_error(p) < fit_error(q))
            b = q;
        else
            a = p;
    }
    if (fit_second) S2 = (a + b) / 2; else S = (a + b) / 2;
  }
    own = beside(argv[1], n);
    if (own) {
        for (a = 50, b = 1500; b - a > 0.5f; ) {
            float p = a + (b - a) / 3, q = b - (b - a) / 3;
            if (own_error(p) < own_error(q)) b = q; else a = p;
        }
        S_own = (a + b) / 2;
        printf("own values: S %.1f, error %.6f; the correction at most %.0f\n", S_own, own_error(S_own), LIMIT);
    }
    if (PAIRS > 0) {
        char name[4096];
        snprintf(name, sizeof name, "%s.pairs", argv[1]);
        if (!(f = fopen(name, "rb")))
            return 1;
        fseek(f, 0, SEEK_END), n_pair = ftell(f) / 8, rewind(f), pair = malloc(n_pair * 8);
        if (fread(pair, 8, n_pair, f) != (size_t)n_pair)
            return 1;
        fclose(f);
        printf("pairs %ld\n", n_pair);
    }
    printf("H %d, tables %d, rows %d\n", H, TABLES,
#ifdef HALVES
           512
#else
           768
#endif
          );
    printf("records %ld, training %ld, validation %ld, S %.1f, second %.1f\n", n, n_train, n_valid, S, S2);
    fflush(stdout);
    state = (seed + 1) * 0x9E3779B97F4A7C15ull;
    if (COUNT && n_train > COUNT) {
        for (k = 0; k < COUNT; k++) { long j = k + (long)(((unsigned long long)rnd(1u << 31) << 31 | rnd(1u << 31)) % (unsigned long long)(n_train - k)); unsigned u = train[k]; train[k] = train[j]; train[j] = u; }
        n_train = COUNT; printf("cut to %ld\n", n_train);
    }
    for (i = 0; i < NI * H; i++)       /* a few dozen inputs are on: small weights around 0, sums around the middle */
        ((float *)&net)[i] = ((int)rnd(2001) - 1000) * 0.0001f;
    for (i = 0; i < H; i++)
        net.bias[i] = 0.5f;
    for (i = 0; i < SETS * 2 * H; i++)
        net.out[i] = ((int)rnd(2001) - 1000) * 0.0005f;
#if TABLES
    for (i = 0; i < H; i++)             /* one weight has to serve many sums: begin on the side where it can grow */
        net.out[i] = i / TABLES % 3 == 2 ? -0.3f : 0.3f, net.out[H + i] = -net.out[i];
#endif
    odd(net.out, 0.5f);
#ifdef MATERIAL
    {
        static const float worth[5] = { 100, 300, 320, 500, 950 };
        for (i = 0; i < 5; i++)
            net.worth[i] = worth[i] / 240;
    }
#endif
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
        fseek(f, 0, SEEK_END);
        if (ftell(f) == (long)sizeof net) { rewind(f); if (fread(&net, sizeof net, 1, f) != 1) return 1; }   /* floats of an earlier run */
        else { rewind(f);
        for (i = 0; i < NP; i++) {      /* inputs, biases, outputs, the output's bias, as in Net */
            long whole;
            if (!f || fscanf(f, "%ld", &whole) != 1)
                return 1;
            ((float *)&net)[i] = whole / (i < (NI + 1) * H ? (float)Q : i < NP - 1 ? SOUT * (1 << SHIFT) * 256.0f / Q : SOUT * (1 << SHIFT));
        }
        for (i = 0; i < H; i++)
            if (fscanf(f, "%d", &offset[i]) != 1)
                offset[i] = OFFSET;
        }
        fclose(f);
        round_net();
        /* only shown: the start may owe its low error to sums that do not fit their bytes */
        best = fixed_net;
        printf("start %s validation %.6f wrapped %ld\n", argv[5], error_of(&fixed_net, valid, n_valid), wrapped);
    }
    for (epoch = 1; epoch <= epochs; epoch++) {
        double seen = 0, v;
        float lim = 126.5f * UNIT / SOUT;       /* the largest product still rounds into its byte */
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
                int fe[2][32], cnt, v2;
                float c[2 * H], raw[2 * H], y, e, d;
                if (j + 8 < BATCH)
                    __builtin_prefetch(&data[train[k + j + 8]]);
                y = logistic(given(train[k + j]) + forward(&fixed_net, r, fe, &cnt, c, raw));
                e = y - target(r);
                seen += e * e;
                d = weight(r) * 2 * e * y * (1 - y) / BATCH;
                backward(fe, cnt, c, raw, d);
                for (v2 = 0; v2 < 2 && (j & 3) < 2; v2++)
                    (j & 3 ? robbed : crowned)(fe[v2], cnt, raw + v2 * H);
            }
            for (j = 0; PAIRS > 0 && j < BATCH / 4; j++) {
                const unsigned *q = pair[((unsigned long long)rnd(1u << 31) << 31 | rnd(1u << 31)) % (unsigned long long)n_pair];
                int fe[2][2][32], cnt[2], a;
                float c[2][2 * H], raw[2][2 * H], y[2], e = 0;
                for (a = 0; a < 2; a++) {
                    y[a] = logistic(given(q[a]) + forward(&fixed_net, &data[q[a]], fe[a], &cnt[a], c[a], raw[a]));
                    e += (a ? -1 : 1) * (y[a] - taught(&data[q[a]], TEACH));
                }
                for (a = 0; a < 2; a++)
                    backward(fe[a], cnt[a], c[a], raw[a], (a ? -1 : 1) * PAIRS * 2 * e * y[a] * (1 - y[a]) / (BATCH / 4));
            }
            hold_searched();
            odd(grad.out, 1);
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
#ifdef CORR
            {                           /* each sum's two clipped values differ by 1 at most, so the weights' sum bounds the correction */
                float all = 0;
                for (i = 0; i < H; i++)
                    all += fabsf(net.out[i]);
                for (i = 0; all > LIMIT / S_own && i < 2 * H; i++)
                    net.out[i] *= LIMIT / S_own / all;
            }
#endif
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
        printf("epoch %d rate %.2g training %.6f validation %.6f pairs %.6f move %.1f cp wrapped %ld%s\n", epoch, rate, seen / (k ? k : 1), v, pair_error(&fixed_net), (net.out_bias + TEMPO) * SOUT, wrapped, since ? "" : " *");
        fflush(stdout);
        if (since >= 6)
            break;
        if (since_cut >= 2) {
            rate *= 0.3f;
            since_cut = 0;
        }
    }
    printf("seed %lu lowest validation error %.6f\n", seed, lowest);
    show(); tests(argc, argv);
    f = fopen(argv[3], "wb"); fwrite(&best, sizeof best, 1, f); fclose(f); (void)write_net;
    return 0;
}
