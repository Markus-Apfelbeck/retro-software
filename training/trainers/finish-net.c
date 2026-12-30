/*
 * finish-net.c -- makes playable networks of whole numbers from what teach-on.c has learnt, at the lengths that games shall compare.
 *
 *   cc -O3 -march=native -ffast-math -std=gnu99 -DNET='"weights.h"' -o finish-net finish-net.c -lm
 *   finish-net OWN.bin OUT-PREFIX LENGTHS TAUGHT.raw [TAUGHT.raw ...]        LENGTHS: "8,12,16"
 *
 * OWN: positions from games of the engine itself, a few ten thousand; no score is read. The TAUGHT files are averaged: two seeds of the same teaching.
 *
 * One cannot go farther than was learnt: a LENGTH beyond the whole way is only stretched, and the program says so.
 *
 * LENGTH is how far a network moves its own value on these positions, root mean square, in centipawns. An error is no measure of it, and neither is a share
 * of the way. The best length cannot be seen beforehand: play several.
 *
 * Three things are done, in this order.
 *  1. The size is held. A teaching also makes all values larger or smaller. The margins of the search are fitted to the old size, so this pull is taken out,
 *     and with it any bonus for the side to move: by that change of the weights which moves the values least.
 *  2. The way is cut to the length.
 *  3. The weights are rounded so that the VALUES stay near, not each weight by itself. Steps of a third of a unit would vanish in rounding to the nearest. Each
 *     weight goes to the whole number below or above, chosen by simulated annealing (S. Kirkpatrick, C. D. Gelatt and M. P. Vecchi, Science 220, 1983) on the
 *     matrix that tells how the weights act together on the positions. It takes 4 x (769 x NET_H)^2 bytes: 600 MB for 16 sums.
 *
 * Printed for each: its real length after rounding, how much of the wanted change arrived, what lies beside it, its size, and the farthest sums.
 * net-check.c, the byte check and the match come after it.
 * SPDX-License-Identifier: MIT
 */
#include "net-form.h"
#define MAXN 40000
#define COND 2                          /* size, bonus for the mover */
#define NEARBY 600                      /* only positions below so many centipawns: beyond them nothing is decided by a few */

static int whole[FIRST], made[FIRST];
static float base[FIRST], way[FIRST];
static Row *r;
static int *at, *many;                  /* the inputs of each position */
static float *slope;
static double *own;
static long N;

static float moved(const float *x, long i)      /* what a change x of the weights does to position i, along the slope */
{
    float y = 0;
    int v, k, j;
    for (v = 0; v < 2; v++)
        for (k = 0; k < many[i]; k++) {
            const float *w = x + at[66 * i + 33 * v + k] * H, *s = slope + 2 * H * i + v * H;
            for (j = 0; j < H; j++)
                y += w[j] * s[j];
        }
    return y;
}

static void multiply(const float *G, const float *x, float *y)
{
    long i, j;
    for (i = 0; i < FIRST; i++) {
        const float *g = G + i * FIRST;
        float s = 0;
        for (j = 0; j < FIRST; j++)
            s += g[j] * x[j];
        y[i] = s;
    }
}

static double dot(const float *a, const float *b)
{
    double s = 0;
    long i;
    for (i = 0; i < FIRST; i++)
        s += (double)a[i] * b[i];
    return s;
}

/* G x = b by conjugate gradients */
static void solve(const float *G, const float *b, float *x)
{
    static float p[FIRST], q[FIRST], e[FIRST];
    double rr, z, a;
    int it;
    long i;
    memset(x, 0, FIRST * sizeof *x);
    memcpy(e, b, sizeof e);
    memcpy(p, b, sizeof p);
    rr = dot(e, e);
    for (it = 0; it < 200 && rr > 0; it++) {
        multiply(G, p, q);
        a = rr / dot(p, q);
        for (i = 0; i < FIRST; i++)
            x[i] += (float)a * p[i], e[i] -= (float)a * q[i];
        z = dot(e, e);
        if (z < 1e-12 * dot(b, b))
            break;
        for (i = 0; i < FIRST; i++)
            p[i] = e[i] + (float)(z / rr) * p[i];
        rr = z;
    }
}

/* d: whole less wanted. Its energy d'Gd is the mean square of what the rounding does to the values. */
static double anneal(const float *G, float *d, int sweeps, double t0, double t1)
{
    static float g[FIRST], keep[FIRST];
    double e, first;
    int s, k;
    long i, j;
    multiply(G, d, g);
    first = e = dot(d, g);
    memcpy(keep, d, sizeof keep);
    for (s = 0; s < sweeps; s++) {
        double t = s < sweeps - 20 ? t0 * pow(t1 / t0, (double)s / sweeps) : 0;
        int n = 0;
        for (k = 0; k < FIRST; k++) {
            float c;
            double de;
            i = rnd(FIRST);
            if (fabsf(d[i]) < 1e-6f || G[i * FIRST + i] <= 0)
                continue;
            c = d[i] > 0 ? -1.f : 1.f;  /* the other whole neighbour */
            de = 2.0 * c * g[i] + G[i * FIRST + i];
            if (de > 0 && (t <= 0 || rnd(1u << 30) / 1073741824.0 >= exp(-de / t)))
                continue;
            for (j = 0; j < FIRST; j++)
                g[j] += c * G[i * FIRST + j];
            d[i] += c;
            e += de;
            n++;
        }
        if (t <= 0 && !n)
            break;
    }
    if (e > first)
        memcpy(d, keep, sizeof keep);
    return e > first ? first : e;
}

int main(int argc, char **argv)
{
    static float c[COND][FIRST], x[COND][FIRST], d[FIRST], wish[FIRST];
    double t[COND], A[COND][COND], det, l0, l1, len = 0, vv = 0, mean = 0;
    float *G;
    long all, i, j;
    int a, k, v;
    char *want;
    if (argc < 5) {
        fprintf(stderr, "usage: finish-net OWN.bin OUT-PREFIX LENGTHS TAUGHT.raw [TAUGHT.raw ...]\n");
        return 2;
    }
    load_net(whole);
    for (i = 0; i < FIRST; i++)
        base[i] = (float)whole[i];
    for (a = 4; a < argc; a++) {
        FILE *f = fopen(argv[a], "rb");
        if (!f || fread(d, sizeof *d, FIRST, f) != FIRST) {
            fprintf(stderr, "finish-net: %s\n", argv[a]);
            return 2;
        }
        fclose(f);
        for (i = 0; i < FIRST; i++)
            way[i] += d[i] / (argc - 4);
    }
    r = load_rows(argv[1], &all);
    at = malloc(MAXN * 66 * sizeof *at);
    many = malloc(MAXN * sizeof *many);
    slope = malloc(MAXN * 2 * H * sizeof *slope);
    own = malloc(MAXN * sizeof *own);
    G = calloc((size_t)FIRST * FIRST, sizeof *G);
    if (!at || !many || !slope || !own || !G)
        return 1;
    for (i = 0; i < all && N < MAXN; i += all > 2 * MAXN ? all / (2 * MAXN) : 1) {
        int f[2][33], n = inputs(&r[i], f);
        float sum[2 * H], y = value(base, f, n, sum);
        if (fabsf(y) >= NEARBY)
            continue;
        memcpy(at + 66 * N, f, sizeof f);
        many[N] = n;
        slopes(sum, slope + 2 * H * N);
        own[N++] = y;
    }
    printf("%ld positions below %d centipawns\n", N, NEARBY);
    for (i = 0; i < N; i++) {           /* the matrix, from the few weights that act on each position */
        static int id[66 * H];
        static float w[66 * H];
        int n = 0, p, q;
        for (v = 0; v < 2; v++)
            for (k = 0; k < many[i]; k++)
                for (j = 0; j < H; j++) {
                    float s = slope[2 * H * i + v * H + j];
                    if (s != 0)
                        id[n] = at[66 * i + 33 * v + k] * H + (int)j, w[n++] = s;
                }
        for (p = 0; p < n; p++) {
            float *g = G + (size_t)id[p] * FIRST;
            for (q = 0; q < n; q++)
                g[id[q]] += w[p] * w[q] / N;
            c[0][id[p]] += (float)(w[p] * own[i]);
            c[1][id[p]] += w[p] / N;
        }
        vv += own[i] * own[i];
        mean += moved(way, i) / N;
        len += pow(moved(way, i), 2) / N;
    }
    for (i = 0; i < FIRST; i++)
        c[0][i] /= (float)vv;
    printf("the whole way moves the values by %.1f centipawns, their size by %+.2f %%, the side to move by %+.2f\n", sqrt(len), 100 * dot(c[0], way), mean);
    {
        double trace = 0;
        for (i = 0; i < FIRST; i++)
            trace += G[i * FIRST + i];
        for (i = 0; i < FIRST; i++)
            G[i * FIRST + i] += (float)(0.02 * trace / FIRST);          /* weights that no position shows stay where they are */
        for (a = 0; a < COND; a++) {
            t[a] = dot(c[a], way);
            solve(G, c[a], x[a]);
        }
        for (a = 0; a < COND; a++)
            for (k = 0; k < COND; k++)
                A[a][k] = dot(c[a], x[k]);
        det = A[0][0] * A[1][1] - A[0][1] * A[1][0];
        l0 = (t[0] * A[1][1] - t[1] * A[0][1]) / det;
        l1 = (t[1] * A[0][0] - t[0] * A[1][0]) / det;
        for (i = 0; i < FIRST; i++)
            way[i] -= (float)(l0 * x[0][i] + l1 * x[1][i]);
        for (len = 0, i = 0; i < N; i++)
            len += pow(moved(way, i), 2) / N;
        if (sqrt(len) < 0.05) {
            fprintf(stderr, "finish-net: nothing was learnt, there is nothing to finish\n");
            return 3;
        }
        printf("without size and bonus: %.1f centipawns, size %+.2f %%, bonus %+.2f\n", sqrt(len), 100 * dot(c[0], way), dot(c[1], way));
        for (want = strtok(argv[3], ","); want; want = strtok(0, ",")) {
            double share = atof(want) / sqrt(len), sq = 0, along = 0, beside = 0, vw = 0, md = trace / FIRST;
            int low = 9999, high = -9999, changed = 0;
            char path[1024], said[200];
            if (share > 1)
                printf("WARNING: %s centipawns are %.0f %% of the whole way; what lies beyond it was never learnt\n", want, 100 * share);
            state = 0x9E3779B97F4A7C15ull;
            for (i = 0; i < FIRST; i++) {
                wish[i] = way[i] * (float)share;
                d[i] = rintf(wish[i]) - wish[i];
            }
            anneal(G, d, 800, md * 0.3, md * 0.002);
            for (i = 0; i < FIRST; i++) {
                int most = i < 768 * H ? MOST_IN : MOST_START;
                made[i] = whole[i] + (int)rintf(wish[i] + d[i]);
                made[i] = made[i] > most ? most : made[i] < -most ? -most : made[i];
                changed += made[i] != whole[i];
                d[i] = (float)made[i];
            }
            for (i = 0; i < N; i++) {
                float sum[2 * H], y = value(d, (int(*)[33])(at + 66 * i), many[i], sum), q = y - (float)own[i], g = moved(way, i) * (float)share;
                sq += q * q / N, along += q * g, beside += pow(q - g, 2) / N, vw += y * own[i];
                for (j = 0; j < 2 * H; j++) {
                    low = sum[j] < low ? (int)sum[j] : low;
                    high = sum[j] > high ? (int)sum[j] : high;
                }
            }
            snprintf(path, sizeof path, "%s-%s.h", argv[2], want);
            snprintf(said, sizeof said, "Taught on and finished by finish-net.c, %s centipawns wanted.", want);
            if (write_net(path, made, said))
                return 1;
            printf("%s: lies %.1f centipawns from the start; %.0f %% of the wanted change arrived, %.1f lie beside it; size %.3f; %d of %d weights change; sums %d to %d\n", path, sqrt(sq), 100 * along / (N * atof(want) * atof(want)), sqrt(beside), vw / vv,
                   changed, FIRST, low, high);
            fflush(stdout);
        }
    }
    return 0;
}
