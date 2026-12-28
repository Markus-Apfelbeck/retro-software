/*
 * nettrain-small.c -- the trainer for very small networks that the 6502 can afford: 4 to 16 sums of one byte, products from tables.
 *
 *   cc -O3 -march=native -ffast-math -std=gnu99 -o nettrain-small nettrain-small.c -lm
 *   nettrain-small ROWS VIEWS H SEED EPOCHS OUT.net
 *
 * The network is added to a value the engine has already: a hand-made evaluation, or the material alone. That value stands in each row.
 *
 *   sum[h] = start[h] + the weights of the men's squares, in 1/32, one byte each.
 *   VIEWS 1: one set of sums from White's side, the output for White.
 *   VIEWS 2: one set for each side, with the same weights but colours and ranks exchanged, the output for the side to move.
 *   A sum is clipped to 0..32 and its product read from its own table in units of 2 centipawns.
 *   -DTIED=100: every sum is worth +100 or -100 centipawns when full, by turns, for the side to move, and the opposite for the other side; there is no
 *   constant. One table then serves all sums, which is what the Commodore 64 has room for. The signs cannot be learned, for a clipped sum is never
 *   negative. Only with VIEWS 2.
 *
 * Error: (e(K value + network) - e(teacher))^2 with e(x) = 1 / (1 + 10^(-x / 400)); K is fitted once, for the value alone. The last 40 % of the
 * steps run with rounded weights, and the gradient passes straight through the rounding. With -DTIED the forecast is e(K (value + network)), as the
 * program adds the two, and the engine's own bonus for the side to move is taken out of the teacher.
 *
 * ROWS: struct Row, 36 numbers of 16 bits. Rows with share 1 train; shares 8 and above only test.
 * OUT.net: int32 VIEWS, H; int8 weight[768][H]; int16 start[H]; int8 table[VIEWS * H][33]; int16 constant (2 centipawns).
 * The test figures at the end are those of this integer form.
 * OUT.net.out: what each full sum is worth, then the constant, in centipawns before their rounding. scale-net.py needs it: a network that is to speak
 * larger or smaller centipawns gets its tables from these numbers, not from the rounded ones, so that it is rounded once.
 *
 * Optimiser: Adam (D. P. Kingma and J. Ba, ICLR 2015), its rate falling along half a cosine.
 * SPDX-License-Identifier: MIT
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define WIDEST 16
#define BATCH 256
#define EDGE 2.75f      /* outside 1 - EDGE .. EDGE (-56 .. 88 in 1/32) a sum is pulled back; the byte holds 256 steps */
#define PULL .02f
#ifdef TIED
#define FACTOR K        /* K stands before the sum of value and network */
#define BONUS 20        /* the engine's own bonus for the side to move, centipawns */
#else
#define FACTOR 1
#define BONUS 0
#endif

typedef struct {
    int16_t n;          /* men */
    int16_t man[32];    /* 64 kind + square; kinds 0 to 5 are White's P N B R Q K, 6 to 11 Black's; a1 = 0 */
    int16_t value;      /* what the engine says without the network, centipawns, White's view */
    int16_t teacher;    /* the same position by the teacher, White's view */
    int16_t flag;       /* 1: Black to move; 2: end game; share in the high byte */
} Row;

static Row *rows;
static long n_rows;
static int views, H, rounded;
static float K = 1;
static float weight[768][WIDEST], weight_r[768][WIDEST], start[WIDEST], out[2 * WIDEST], constant;     /* 1.0 = 32 of 32; the output in centipawns */
static float m_weight[768][WIDEST], v_weight[768][WIDEST], m_start[WIDEST], v_start[WIDEST], m_out[2 * WIDEST], v_out[2 * WIDEST], m_constant, v_constant;
static float g_weight[768][WIDEST], g_start[WIDEST], g_out[2 * WIDEST], g_constant;

static uint64_t state;
static uint64_t next(void)              /* G. Marsaglia, "Xorshift RNGs", Journal of Statistical Software 8 (2003), no. 14 */
{
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}
static double fraction(void) { return (next() >> 11) * 0x1p-53; }

static float expected(float x) { return 1 / (1 + expf(-x * 2.302585f / 400)); }

/* The same man as Black sees him: the other colour, the ranks turned round. */
static int turned(int x) { return (x >= 384 ? x - 384 : x + 384) ^ 56; }

/* One row, seen with colours exchanged if swap is 1. Adds its gradient if learn is set, and returns the squared error. */
static float one_row(const Row *r, int swap, int learn)
{
    float clipped[2][WIDEST], sum[2][WIDEST], (*w)[WIDEST] = rounded ? weight_r : weight;
    int v, h, i, black = r->flag & 1;
    int first = views == 2 ? black ^ swap : 0;      /* the side to move's sums come first */
    float sign = views == 2 ? (black ? -1 : 1) : (swap ? -1 : 1);
    float y = constant, p, d, g;
    for (v = 0; v < views; v++) {
        for (h = 0; h < H; h++)
            sum[v][h] = rounded ? roundf(start[h] * 32) / 32 : start[h];
        for (i = 0; i < r->n; i++) {
            const float *q = w[(v ^ swap) ? turned(r->man[i]) : r->man[i]];
            for (h = 0; h < H; h++)
                sum[v][h] += q[h];
        }
        for (h = 0; h < H; h++)
            clipped[v][h] = sum[v][h] < 0 ? 0 : sum[v][h] > 1 ? 1 : sum[v][h];
    }
    for (v = 0; v < views; v++)
        for (h = 0; h < H; h++)
            y += out[v * H + h] * clipped[v ^ first][h];
#ifdef TIED
    p = expected(K * (sign * r->value + y));
#else
    p = expected(K * sign * r->value + y);
#endif
    d = p - expected(sign * r->teacher - BONUS);
    if (!learn)
        return d * d;
    g = d * p * (1 - p) * FACTOR;
    g_constant += g;
    for (v = 0; v < views; v++) {
        float t[WIDEST];
        int x = v ^ first;
        for (h = 0; h < H; h++) {
            g_out[v * H + h] += g * clipped[x][h];
            t[h] = sum[x][h] > 0 && sum[x][h] < 1 ? g * out[v * H + h] : 0;
            if (sum[x][h] > EDGE)       /* keep the sums inside their byte */
                t[h] += PULL * (sum[x][h] - EDGE);
            if (sum[x][h] < 1 - EDGE)
                t[h] += PULL * (sum[x][h] - 1 + EDGE);
            g_start[h] += t[h];
        }
        for (i = 0; i < r->n; i++) {
            float *q = g_weight[(x ^ swap) ? turned(r->man[i]) : r->man[i]];
            for (h = 0; h < H; h++)
                q[h] += t[h];
        }
    }
    return d * d;
}

static float rate, c1, c2;
static void step_of(float *w, float *m, float *v, float g, float size)
{
    *m += .1f * (g - *m);
    *v += .001f * (g * g - *v);
    *w -= rate * size * (*m / c1) / (sqrtf(*v / c2) + 1e-9f);
}

static int8_t weight_i[768][WIDEST], table[2 * WIDEST][33];
static int16_t start_i[WIDEST], constant_i;
static int lowest, highest;             /* sums met by value_of() */

static int byte(float x) { return (int)fmaxf(-127, fminf(127, roundf(x))); }

static void make_integers(void)
{
    int i, h, x;
    for (i = 0; i < 768; i++)
        for (h = 0; h < H; h++)
            weight_i[i][h] = byte(weight[i][h] * 32);
    for (h = 0; h < H; h++)
        start_i[h] = (int)roundf(start[h] * 32);
    for (h = 0; h < views * H; h++)
        for (x = 0; x < 33; x++)
            table[h][x] = byte(out[h] * x / 64);
    constant_i = (int)roundf(constant / 2);
}

/* The network's value as the machine computes it, centipawns, White's view. */
static int value_of(const Row *r)
{
    int sum[2][WIDEST], y = constant_i, black = r->flag & 1, first = views == 2 ? black : 0, v, h, i;
    for (v = 0; v < views; v++) {
        for (h = 0; h < H; h++)
            sum[v][h] = start_i[h];
        for (i = 0; i < r->n; i++) {
            const int8_t *q = weight_i[v ? turned(r->man[i]) : r->man[i]];
            for (h = 0; h < H; h++)
                sum[v][h] += q[h];
        }
    }
    for (v = 0; v < views; v++)
        for (h = 0; h < H; h++) {
            int x = sum[v ^ first][h];
            if (x < lowest)
                lowest = x;
            if (x > highest)
                highest = x;
            y += table[v * H + h][x < 0 ? 0 : x > 32 ? 32 : x];
        }
    return views == 2 && black ? -2 * y : 2 * y;
}

static int by_size(const void *a, const void *b)
{
    double x = *(const double *)a, y = *(const double *)b;
    return x < y ? -1 : x > y;
}

/* The error on one test share, against the error without the network. Neighbouring rows come from one game, so the 95 % interval is found by drawing
 * blocks of 60 rows again (P. Hall, "Resampling a coverage pattern", Stochastic Processes and their Applications 20 (1985), pp. 231-246). */
static void test(int share, int end_game)
{
    long m = 0, blocks, i;
    double *before = calloc(n_rows / 60 + 2, sizeof(double)), *after = calloc(n_rows / 60 + 2, sizeof(double)), all_before = 0, all_after = 0, change[400];
    int t;
    if (!before || !after)
        exit(1);
    for (i = 0; i < n_rows; i++) {
        const Row *r = &rows[i];
        double aim, p, q;
        if (r->flag >> 8 != share || (r->flag >> 1 & 1) != end_game)
            continue;
        aim = expected(r->teacher);
        p = expected(K * r->value) - aim;
        q = expected(K * r->value + FACTOR * value_of(r)) - aim;
        before[m / 60] += p * p, all_before += p * p;
        after[m / 60] += q * q, all_after += q * q;
        m++;
    }
    if (m) {
        blocks = (m + 59) / 60;
        for (t = 0; t < 400; t++) {
            double p = 0, q = 0;
            for (i = 0; i < blocks; i++) {
                long j = fraction() * blocks;
                p += before[j], q += after[j];
            }
            change[t] = 100 * (q / p - 1);
        }
        qsort(change, 400, sizeof change[0], by_size);
        printf("share %2d %s %6ld rows, error %+.2f %% [%+.2f, %+.2f] against the value without the network\n", share, end_game ? "end game   " : "middle game",
               m, 100 * (all_after / all_before - 1), change[9], change[390]);
    }
    free(before);
    free(after);
}

int main(int argc, char **argv)
{
    char name[4096];
    FILE *f;
    long n = 0, *order, i, steps = 0, total, big = 0;
    int epochs, epoch, h, k;
    int32_t shape[2];
    double least = 1e9, size = 0;
    float s, best = 1;
    if (argc < 7 || !(f = fopen(argv[1], "rb"))) {
        fprintf(stderr, "nettrain-small ROWS VIEWS H SEED EPOCHS OUT.net\n");
        return 2;
    }
    views = atoi(argv[2]);
    H = atoi(argv[3]);
    state = 88172645463325252ull * (2 * atoi(argv[4]) + 1);
    epochs = atoi(argv[5]);
    if (H < 1 || H > WIDEST || views < 1 || views > 2)
        return 2;
#ifdef TIED
    if (views != 2)
        return 2;
#endif
    fseek(f, 0, SEEK_END);
    n_rows = ftell(f) / (long)sizeof(Row);
    rewind(f);
    rows = malloc(n_rows * sizeof *rows);
    order = malloc(n_rows * sizeof *order);
    if (!rows || !order || fread(rows, sizeof *rows, n_rows, f) != (size_t)n_rows)
        return 1;
    fclose(f);
    for (i = 0; i < n_rows; i++)
        if (rows[i].flag >> 8 == 1)
            order[n++] = i;
    for (s = .4f; s < 3; s += .02f) {
        double e = 0;
        for (i = 0; i < n; i += 7) {
            const Row *r = &rows[order[i]];
            double d = expected(s * r->value) - expected(r->teacher - (r->flag & 1 ? -BONUS : BONUS));
            e += d * d;
        }
        if (e < least)
            least = e, best = s;
    }
    K = best;
    for (i = 0; i < 768; i++)
        for (h = 0; h < H; h++)
            weight[i][h] = (fraction() - .5) * .16;
    for (h = 0; h < H; h++)
        start[h] = .5;
    for (h = 0; h < views * H; h++)
#ifdef TIED
        out[h] = (h % 2 ? -TIED : TIED) * (h < H ? 1 : -1);
#else
        out[h] = (fraction() - .5) * 60;
#endif
    total = n / BATCH * epochs;
    printf("rows %ld, %ld to train; factor of the value %.2f\n", n_rows, n, K);
    fflush(stdout);
    for (epoch = 1; epoch <= epochs; epoch++) {
        double seen = 0;
        long b;
        for (i = n - 1; i > 0; i--) {   /* Fisher and Yates' shuffle */
            long j = next() % (i + 1), t = order[i];
            order[i] = order[j];
            order[j] = t;
        }
        for (b = 0; b + BATCH <= n; b += BATCH) {
            memset(g_weight, 0, sizeof g_weight);
            memset(g_start, 0, sizeof g_start);
            memset(g_out, 0, sizeof g_out);
            g_constant = 0;
            rounded = steps > .6 * total;
            if (rounded)
                for (i = 0; i < 768; i++)
                    for (h = 0; h < H; h++)
                        weight_r[i][h] = roundf(weight[i][h] * 32) / 32;
            for (k = 0; k < BATCH; k++) /* with one view, half the rows are shown with colours exchanged */
                seen += one_row(&rows[order[b + k]], views == 1 ? next() >> 40 & 1 : 0, 1);
            steps++;
            c1 = 1 - powf(.9f, steps);
            c2 = 1 - powf(.999f, steps);
            rate = .5f * (1 + cosf(M_PI * steps / total));
            for (i = 0; i < 768; i++)
                for (h = 0; h < H; h++) {
                    step_of(&weight[i][h], &m_weight[i][h], &v_weight[i][h], g_weight[i][h], .002f);
                    if (weight[i][h] > 3.9f)
                        weight[i][h] = 3.9f;
                    if (weight[i][h] < -3.9f)
                        weight[i][h] = -3.9f;
                }
            for (h = 0; h < H; h++)
                step_of(&start[h], &m_start[h], &v_start[h], g_start[h], .002f);
#ifndef TIED
            for (h = 0; h < views * H; h++) {
                step_of(&out[h], &m_out[h], &v_out[h], g_out[h], .5f);
                out[h] = fmaxf(-250, fminf(250, out[h]));
            }
            step_of(&constant, &m_constant, &v_constant, g_constant, .5f);
#endif
        }
        printf("epoch %d error %.6f\n", epoch, seen / (n / BATCH * BATCH));
        fflush(stdout);
    }
    make_integers();
    for (k = 8; k < 128; k++)
        for (h = 0; h < 2; h++)
            test(k, h);
    for (i = 0; i < n_rows; i++) {
        int e = abs(value_of(&rows[i]));
        size += e;
        big += e > 100;
    }
    printf("sums %d..%d (%s); the network's part: mean size %.1f cp, above 100 cp in %.1f %%\n", lowest, highest,
           highest - lowest < 256 ? "fit a byte" : "DO NOT FIT A BYTE", size / n_rows, 100. * big / n_rows);
    if (!(f = fopen(argv[6], "wb")))
        return 1;
    shape[0] = views;
    shape[1] = H;
    fwrite(shape, 4, 2, f);
    for (i = 0; i < 768; i++)
        fwrite(weight_i[i], 1, H, f);
    fwrite(start_i, 2, H, f);
    for (h = 0; h < views * H; h++)
        fwrite(table[h], 1, 33, f);
    fwrite(&constant_i, 2, 1, f);
    if (fclose(f))
        return 1;
    /* the outputs before their rounding, for scale-net.py */
    snprintf(name, sizeof name, "%s.out", argv[6]);
    if (!(f = fopen(name, "w")))
        return 1;
    for (h = 0; h < views * H; h++)
        fprintf(f, "%.9g\n", out[h]);
    fprintf(f, "%.9g\n", constant);
    return fclose(f) != 0;
}
