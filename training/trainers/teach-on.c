/*
 * teach-on.c -- teaches the first layer of a FINISHED network on, and tells whether it learns or only remembers.
 *
 *   cc -O3 -march=native -ffast-math -std=gnu99 -DNET='"weights.h"' -o teach-on teach-on.c -lm
 *   teach-on OLD.bin NEW.bin|- SEED OUT.raw [STEPS [RATE [SHARE]]]
 *
 * OLD: the rows the network was made from. NEW: positions its own search asks about (rows/asked.c, rows/score-rows.c). SHARE of every batch is new, .5 unless
 * told otherwise. "-" in place of NEW is the TWIN: the old rows alone, everything else alike. It belongs beside every teaching, or its gain is put down to the
 * new positions when it came from the teaching alone.
 *
 * A finished network is not at rest. It was rounded, its size was changed, games have moved it. Some steps at a low rate bring back what that has cost. So the
 * effect of the old rows is no fault to be taken off: it stays in.
 *
 * What moves are the input weights and the starts; the output stays. They are used in sixteenths of a unit, for the network will be whole numbers again. The
 * target is MIX times the teacher's score and the rest the game's result, both through a logistic function; a row from a search (result 3) has the score alone.
 * The size at which the value is compared with the target is fitted once for the unchanged network. Adam (D. P. Kingma and J. Ba, ICLR 2015), rate along half a
 * cosine. RATE counts in clips, .0006 unless told otherwise.
 *
 * Before the first step the new scores are held against the network's own values, for White to move and for Black to move apart. A score written from White's
 * view, the likeliest mistake with another engine, is refused there; the errors at the end would not show it.
 *
 * Shares 0 to 7 teach, 8 is kept apart, 9 is not looked at. At the end the squared error against the unchanged network on taught and on kept-apart rows, each
 * kind for itself, and their ratio. More than 2 on the kind that was taught says: it learns these positions by heart. Then fewer steps or more positions.
 * How often each row was seen stands beside it. The mark of 2 is a rule of caution; no match has shown yet what it is worth.
 *
 * OUT.raw: float32 of 769 x NET_H, taught less start, 1.0 = one unit of the file. finish-net.c makes networks of it.
 * SPDX-License-Identifier: MIT
 */
#include "net-form.h"
#define BATCH 16384
#ifndef MIX
#define MIX 0.7f
#endif

static float net[FIRST], used[FIRST], grad[FIRST], m1[FIRST], m2[FIRST], base[FIRST];
static float S = 200, K;                /* scale of the scores; size of the value */
static float logistic(float x) { return 1 / (1 + expf(-x)); }
static float target(const Row *r) { return r->result == 3 ? logistic(r->score / S) : MIX * logistic(r->score / S) + (1 - MIX) * 0.5f * r->result; }

typedef struct { Row *r; unsigned *taught, *apart; long n, nt, na, at; } Set;

static Set load_set(const char *path)
{
    Set s;
    long i;
    memset(&s, 0, sizeof s);
    s.r = load_rows(path, &s.n);
    s.taught = malloc((size_t)(s.n + 1) * sizeof(unsigned));
    s.apart = malloc((size_t)(s.n + 1) * sizeof(unsigned));
    for (i = 0; i < s.n; i++)
        if (s.r[i].share < 8)
            s.taught[s.nt++] = (unsigned)i;
        else if (s.r[i].share == 8)
            s.apart[s.na++] = (unsigned)i;
    return s;
}

static void shuffle(Set *s)
{
    long k;
    for (k = s->nt - 1; k > 0; k--) {
        long j = (long)((((unsigned long long)rnd(1u << 31) << 31) | rnd(1u << 31)) % (unsigned long long)(k + 1));
        unsigned t = s->taught[k];
        s->taught[k] = s->taught[j];
        s->taught[j] = t;
    }
    s->at = 0;
}

static const Row *next(Set *s)
{
    if (s->at >= s->nt)
        shuffle(s);
    return &s->r[s->taught[s->at++]];
}

/* Squared error on at most 200,000 rows, evenly spread. */
static double error_of(const float *w, const Set *s, const unsigned *who, long n)
{
    long step = n > 200000 ? n / 200000 : 1, k, c = 0;
    double sum = 0;
    for (k = 0; k < n; k += step, c++) {
        int f[2][33], m = inputs(&s->r[who[k]], f);
        float a[2 * H], e = logistic(K * value(w, f, m, a)) - target(&s->r[who[k]]);
        sum += e * e;
    }
    return c ? sum / c : 0;
}

static double result_error(const Set *s, float scale)
{
    double sum = 0;
    long k;
    for (k = 0; k < s->nt; k += 7) {
        const Row *r = &s->r[s->taught[k]];
        double e = r->result == 3 ? 0 : logistic(r->score / scale) - 0.5 * r->result;
        sum += e * e;
    }
    return sum;
}

/* Do score and value agree in sign, for each side to move? For good rows the correlation lies above .5; .2 is a wide mark. */
static void same_side(const char *name, const Set *s)
{
    int side;
    for (side = 0; side < 2; side++) {
        double xy = 0, xx = 0, yy = 0, c;
        long k;
        for (k = 0; k < s->nt; k += s->nt > 100000 ? s->nt / 50000 : 1) {
            const Row *r = &s->r[s->taught[k]];
            int f[2][33], m = inputs(r, f);
            float a[2 * H], v = value(base, f, m, a);
            if (r->side == side && fabsf(v) < 1000)
                xy += v * r->score, xx += v * v, yy += (double)r->score * r->score;
        }
        c = xy / sqrt(xx * yy + 1e-9);
        if (c < 0.2) {
            fprintf(stderr, "teach-on: the scores of the %s rows with %s to move do not fit the network's values (%.2f). Are they for the side to move?\n", name,
                    side ? "Black" : "White", c);
            exit(3);
        }
    }
}

static void tell(const char *name, const Set *s)
{
    double t0 = error_of(base, s, s->taught, s->nt), t1 = error_of(used, s, s->taught, s->nt), a0 = error_of(base, s, s->apart, s->na),
           a1 = error_of(used, s, s->apart, s->na), t = 100 * (t1 / t0 - 1), a = 100 * (a1 / a0 - 1);
    printf("%s rows: error on taught ones %+.2f %%, on kept-apart ones %+.2f %%, ", name, t, a);
    if (t >= 0)
        printf("nothing learnt on them\n");
    if (t < 0 && a >= 0)
        printf("better only where it was taught: LEARNT BY HEART\n");
    else if (t < 0)
        printf("ratio %.2f%s\n", t / a, t / a > 2 ? ": LEARNT BY HEART" : "");
    if (a > 0.5)
        printf("WARNING: %s rows that were not taught get worse by %.1f %%; more than 0.5 was a reason not to play such a network\n", name, a);
}

int main(int argc, char **argv)
{
    Set old, new;
    int whole[FIRST], i, step, steps = argc > 5 ? atoi(argv[5]) : 2000;
    float rate = (argc > 6 ? (float)atof(argv[6]) : 0.0006f) * CLIP, share = argc > 7 ? (float)atof(argv[7]) : 0.5f, a, b;
    int twin, fresh;
    FILE *f;
    if (argc < 5) {
        fprintf(stderr, "usage: teach-on OLD.bin NEW.bin|- SEED OUT.raw [STEPS [RATE [SHARE]]]\n");
        return 2;
    }
    twin = strcmp(argv[2], "-") == 0;
    old = load_set(argv[1]);
    memset(&new, 0, sizeof new);
    if (!twin)
        new = load_set(argv[2]);
    if (old.nt < BATCH || !old.na || (!twin && (new.nt < 1000 || !new.na))) {
        fprintf(stderr, "teach-on: too few rows, or none of share 8 to tell learning from remembering\n");
        return 2;
    }
    fresh = twin ? 0 : (int)(BATCH * share + 0.5f);
    load_net(whole);
    for (i = 0; i < FIRST; i++)
        base[i] = net[i] = (float)whole[i];
    same_side("old", &old);
    if (!twin)
        same_side("new", &new);
    for (a = 50, b = 1000; b - a > 0.5f;) {     /* the scale with which the scores foretell the results best */
        float p = a + (b - a) / 3, q = b - (b - a) / 3;
        if (result_error(&old, p) < result_error(&old, q))
            b = q;
        else
            a = p;
    }
    S = (a + b) / 2;
    for (a = 0.3f / S, b = 3 / S; b - a > 0.002f / S;) {
        float p = a + (b - a) / 3, q = b - (b - a) / 3;
        double ep, eq;
        K = p, ep = error_of(base, &old, old.taught, old.nt);
        K = q, eq = error_of(base, &old, old.taught, old.nt);
        if (ep < eq)
            b = q;
        else
            a = p;
    }
    K = (a + b) / 2;
    printf("old rows %ld taught, %ld kept apart; new rows %ld and %ld; scale of the scores %.0f; the value counts %.2f of its size\n", old.nt, old.na, new.nt, new.na,
           S, K * S);
    state = (strtoull(argv[3], 0, 10) + 1) * 0x9E3779B97F4A7C15ull;
    shuffle(&old);
    if (!twin)
        shuffle(&new);
    for (step = 1; step <= steps; step++) {
        float now = rate * 0.5f * (1 + cosf(3.14159265f * (step - 1) / steps)), c1 = 1 - powf(0.9f, step), c2 = 1 - powf(0.999f, step);
        double seen = 0;
        int j;
        memset(grad, 0, sizeof grad);
        for (i = 0; i < FIRST; i++)
            used[i] = floorf(net[i] * 16 + 0.5f) / 16;
        for (j = 0; j < BATCH; j++) {
            const Row *r = j < fresh ? next(&new) : next(&old);
            int fe[2][33], n = inputs(r, fe), v, k;
            float sum[2 * H], s[2 * H], y = logistic(K * value(used, fe, n, sum)), e = y - target(r), d = 2 * e * y * (1 - y) * K / BATCH;
            seen += e * e;
            slopes(sum, s);
            for (v = 0; v < 2; v++)
                for (k = 0; k < n; k++) {
                    float *g = grad + fe[v][k] * H;
                    for (i = 0; i < H; i++)
                        g[i] += d * s[v * H + i];
                }
        }
        for (i = 0; i < FIRST; i++) {
            float most = i < 768 * H ? MOST_IN : MOST_START;
            m1[i] = 0.9f * m1[i] + 0.1f * grad[i];
            m2[i] = 0.999f * m2[i] + 0.001f * grad[i] * grad[i];
            net[i] -= now * (m1[i] / c1) / (sqrtf(m2[i] / c2) + 1e-8f);
            net[i] = net[i] > most ? most : net[i] < -most ? -most : net[i];
        }
        if (step % (steps > 9 ? steps / 10 : 1) == 0) {
            printf("step %d error %.6f\n", step, seen / BATCH);
            fflush(stdout);
        }
    }
    for (i = 0; i < FIRST; i++)
        used[i] = floorf(net[i] * 16 + 0.5f) / 16;
    if (!twin)
        printf("each old row was seen %.1f times, each new one %.1f times\n", (double)(BATCH - fresh) * steps / old.nt, (double)fresh * steps / new.nt);
    else
        printf("the twin: old rows alone, each seen %.1f times\n", (double)BATCH * steps / old.nt);
    tell("old", &old);
    if (!twin)
        tell("new", &new);
    if (!(f = fopen(argv[4], "wb")))
        return 1;
    for (i = 0; i < FIRST; i++)
        net[i] -= base[i];
    fwrite(net, sizeof *net, FIRST, f);
    return fclose(f) != 0;
}
