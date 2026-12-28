/*
 * nettrain-wide.c -- the training loop of nettrain-wide.py: 32-bit floats, one thread.
 *
 *   cc -O3 -march=native -ffast-math -shared -fPIC -o nettrain-wide.so nettrain-wide.c -lm
 *
 * The network corrects a hand-made evaluation:
 *
 *   sum[i] = start[i] + the men's weights (with king buckets: the shared weight of the man plus that of the bucket)
 *   n      = constant + SUM out[i] * clip(sum[i], 0, 1), held to -LIMIT .. LIMIT centipawns
 *   value  = hand-made evaluation + n
 *
 * The shared weights exist only in training: what is seen seldom in one bucket learns from the others. The engine keeps the finished sums of both, so
 * they cost nothing there.
 *
 * Loss: cross entropy of sigma(scale * value) against the target. Batches come from a fresh shuffle each epoch, the rate falls along half a cosine to a
 * twentieth, and every EVERY steps the validation rows decide whether these parameters are the best so far.
 *
 * Optimiser: Adam (D. P. Kingma and J. Ba, "Adam: A Method for Stochastic Optimization", ICLR 2015).
 * SPDX-License-Identifier: MIT
 */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define INPUTS 1024     /* 128 kind + 16 rank + file, + 8 for a Black man; kinds: pawn 1, knight 2, king 3, bishop 5, rook 6, queen 7 */
#define MEN 32
#define WIDEST 64

/* S. Vigna's splitmix64 (public domain, 2015), after G. Steele, D. Lea and C. Flood, "Fast splittable pseudorandom number generators", OOPSLA 2014. */
static uint64_t next(uint64_t *state)
{
    uint64_t z = (*state += 0x9E3779B97F4A7C15ull);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
    return z ^ (z >> 31);
}

static float normal(uint64_t *state)    /* G. E. P. Box and M. E. Muller, Annals of Mathematical Statistics 29 (1958), 610-611 */
{
    double u = ((next(state) >> 11) + 1) * 0x1p-53, v = (next(state) >> 11) * 0x1p-53;
    return (float)(sqrt(-2 * log(u)) * cos(2 * M_PI * v));
}

typedef struct {
    const int16_t *man;         /* n x 32 inputs, INPUTS where there is no man any more */
    const int8_t *bucket;       /* of each position; 0 without buckets */
    const float *side;          /* 1: White to move, -1: Black */
    const float *hand;          /* the hand-made evaluation for the side to move */
    const float *target;
    int H, buckets;
    float scale, limit;
} Rows;

/* Parameters in one array: weights (1 + buckets) * INPUTS * H, start[H], out[H], constant. */
static float forward(const Rows *d, const float *p, int row, float *restrict sum)
{
    const int H = d->H;
    const size_t weights = (size_t)(1 + d->buckets) * INPUTS * H;
    const float *out = p + weights + H, *own = d->buckets ? p + (size_t)(1 + d->bucket[row]) * INPUTS * H : NULL;
    const int16_t *man = d->man + (size_t)row * MEN;
    float n = out[H];
    int k, i;
    memcpy(sum, p + weights, H * sizeof *sum);
    for (k = 0; k < MEN && man[k] < INPUTS; k++) {
        const float *w = p + (size_t)man[k] * H;
        for (i = 0; i < H; i++)
            sum[i] += w[i];
        if (own) {
            w = own + (size_t)man[k] * H;
            for (i = 0; i < H; i++)
                sum[i] += w[i];
        }
    }
    for (i = 0; i < H; i++)
        n += out[i] * (sum[i] < 0 ? 0 : sum[i] > 1 ? 1 : sum[i]);
    return n;
}

static double loss(const Rows *d, const float *p, const int32_t *rows, int n)
{
    float sum[WIDEST];
    double all = 0;
    int j;
    for (j = 0; j < n; j++) {
        int r = rows[j];
        float m = forward(d, p, r, sum);
        double z;
        m = m > d->limit ? d->limit : m < -d->limit ? -d->limit : m;
        z = d->scale * (d->hand[r] + d->side[r] * m);
        all += (z > 0 ? z : 0) - z * d->target[r] + log1p(exp(-fabs(z)));       /* cross entropy, written so that no exponential overflows */
    }
    return all / n;
}

void predict(const int16_t *man, const int8_t *bucket, int H, int buckets, const float *p, int n, float *value)
{
    Rows d = { man, bucket, 0, 0, 0, H, buckets, 0, 0 };
    float sum[WIDEST];
    int r;
    for (r = 0; r < n; r++)
        value[r] = forward(&d, p, r, sum);
}

/* Trains one network; BEST receives the parameters with the least validation loss. Returns their step, or -1 without memory. */
int fit(const int16_t *man, const int8_t *bucket, const float *side, const float *hand, const float *target, int H, int buckets, float scale, float limit,
        const int32_t *train, int n_train, const int32_t *valid, int n_valid, int steps, int every, int batch, float rate_first, float decay, uint64_t seed,
        float *best)
{
    Rows d = { man, bucket, side, hand, target, H, buckets, scale, limit };
    const size_t weights = (size_t)(1 + buckets) * INPUTS * H, all = weights + 2 * H + 1;
    float *p = calloc(all, 4), *m = calloc(all, 4), *v = calloc(all, 4), *g = malloc(all * 4);
    int32_t *order = malloc(n_train * sizeof *order);
    uint64_t state = seed * 1000003u + 12345;
    double least = 1e9, power1 = 1, power2 = 1;
    int best_step = -1, at = n_train, step, i, j, k;
    size_t x;
    if (!p || !m || !v || !g || !order)
        return -1;
    for (x = 0; x < (size_t)INPUTS * H; x++)    /* the buckets' own weights begin at 0 */
        p[x] = 0.05f * normal(&state);
    for (i = 0; i < H; i++) {
        p[weights + i] = 0.5f;
        p[weights + H + i] = normal(&state);
    }
    memcpy(order, train, n_train * sizeof *order);
    for (step = 1; step <= steps; step++) {
        float rate, k1, k2;
        memset(g, 0, all * 4);
        for (j = 0; j < batch; j++) {
            const float *out = p + weights + H;
            const int16_t *row;
            float sum[WIDEST], back[WIDEST], n, y, gn;
            int r;
            if (at >= n_train) {        /* Fisher and Yates' shuffle */
                for (i = n_train - 1; i > 0; i--) {
                    int q = next(&state) % (i + 1), t = order[i];
                    order[i] = order[q];
                    order[q] = t;
                }
                at = 0;
            }
            r = order[at++];
            n = forward(&d, p, r, sum);
            if (fabsf(n) >= limit)      /* the correction is held there: no gradient */
                continue;
            y = scale * (hand[r] + side[r] * n);
            gn = (1 / (1 + expf(-y)) - target[r]) * scale * side[r] / batch;
            for (i = 0; i < H; i++) {
                float z = sum[i] < 0 ? 0 : sum[i] > 1 ? 1 : sum[i];
                g[weights + H + i] += gn * z;
                back[i] = sum[i] > 0 && sum[i] < 1 ? gn * out[i] : 0;
                g[weights + i] += back[i];
            }
            g[weights + 2 * H] += gn;
            row = man + (size_t)r * MEN;
            for (k = 0; k < MEN && row[k] < INPUTS; k++) {
                float *w = g + (size_t)row[k] * H;
                for (i = 0; i < H; i++)
                    w[i] += back[i];
                if (buckets) {
                    w = g + ((size_t)(1 + bucket[r]) * INPUTS + row[k]) * H;
                    for (i = 0; i < H; i++)
                        w[i] += back[i];
                }
            }
        }
        for (x = 0; x < weights; x++)
            g[x] += decay * p[x];
        power1 *= 0.9;
        power2 *= 0.999;
        rate = rate_first * (0.05f + 0.95f * 0.5f * (1 + cosf((float)M_PI * step / steps)));
        k1 = 1 / (1 - power1);
        k2 = 1 / (1 - power2);
        for (x = 0; x < all; x++) {     /* the output weights are centipawns and move in larger steps */
            float size = x < weights + H ? rate : 250 * rate;
            m[x] = 0.9f * m[x] + 0.1f * g[x];
            v[x] = 0.999f * v[x] + 0.001f * g[x] * g[x];
            p[x] -= size * m[x] * k1 / (sqrtf(v[x] * k2) + 1e-8f);
        }
        for (i = 0; i < H; i++) {
            float *q = p + weights + H + i;
            *q = *q > 127 ? 127 : *q < -127 ? -127 : *q;
        }
        if (step % every == 0) {
            double e = loss(&d, p, valid, n_valid);
            if (e < least) {
                least = e;
                best_step = step;
                memcpy(best, p, all * 4);
            }
        }
    }
    free(p);
    free(m);
    free(v);
    free(g);
    free(order);
    return best_step;
}
