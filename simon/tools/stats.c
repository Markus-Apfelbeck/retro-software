/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * stats.c -- score, Elo difference and likelihood ratio of a match. See stats.h.
 */
#include "stats.h"

#include <math.h>

double score_of(double elo) { return 1 / (1 + pow(10, -elo / 400)); }

double elo_of(double score)
{
    double s = fmin(fmax(score, 1e-4), 1 - 1e-4);   /* a clean sweep has no finite difference */
    return 400 * log10(s / (1 - s));
}

/* Mean and variance of a pair's score. Half a pseudo-pair each of a loss, a tie and a win in
 * the variance alone keeps a short run of equal pairs from claiming certainty. */
static void moments(const pairs *p, long *n, double *mean, double *var)
{
    double sum = 0, sq = 0;
    *n = 0;
    for (int i = 0; i < 5; i++) { *n += p->count[i]; sum += p->count[i] * i / 4.0; }
    *mean = *n ? sum / *n : 0.5;
    for (int i = 0; i < 5; i++) {
        double d = i / 4.0 - *mean;
        sq += (p->count[i] + (i % 2 ? 0 : 0.5)) * d * d;
    }
    *var = sq / (*n + 1.5);
}

estimate judge_pairs(const pairs *p)
{
    estimate e;
    double var;
    moments(p, &e.n, &e.score, &var);
    e.sigma = e.n ? sqrt(var / e.n) : 0.5;
    e.elo = elo_of(e.score);
    e.low = elo_of(e.score - 1.96 * e.sigma);
    e.high = elo_of(e.score + 1.96 * e.sigma);
    return e;
}

double llr_of(const pairs *p, double elo0, double elo1)
{
    long n;
    double mean, var, s0 = score_of(elo0), s1 = score_of(elo1);
    moments(p, &n, &mean, &var);
    return n * (s1 - s0) * (2 * mean - s0 - s1) / (2 * var);
}
