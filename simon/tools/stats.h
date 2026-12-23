/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * stats.h -- what a number of played pairs says about the difference between two players.
 *
 * The unit is the pair: one opening played twice with colours changed. The two games share
 * their opening, so they are not independent, and an error bar that counts games instead of
 * pairs is wrong. A pair scores 0, 1/2, 1, 3/2 or 2 points; the five counts are all that is
 * kept.
 *
 * The sequential test is Wald's (Ann. Math. Statist. 16, 1945, 117-186): after each pair the
 * logarithm of the likelihood ratio of "elo1 better" against "elo0 better" is compared with
 * ln(beta / (1 - alpha)) and ln((1 - beta) / alpha). For a mean of independent pairs with an
 * estimated variance the ratio is n (s1 - s0) (2 m - s0 - s1) / (2 v), the normal case.
 */
#ifndef SIMON_STATS_H
#define SIMON_STATS_H

typedef struct { long count[5]; } pairs;

typedef struct {
    long   n;               /* pairs */
    double score;           /* 0..1 */
    double elo, low, high;  /* with the 95 % interval */
    double sigma;           /* standard error of the score */
} estimate;

double   elo_of(double score);
double   score_of(double elo);
estimate judge_pairs(const pairs *p);
double   llr_of(const pairs *p, double elo0, double elo1);

#endif
