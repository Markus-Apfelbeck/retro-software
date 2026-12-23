/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * stats_test.c -- does the sequential test err as rarely as it promises? Matches are drawn by
 * lot with a known true difference and judged pair by pair, as match.c does it. With alpha and
 * beta at 5 % the wrong verdict may come in about one match of twenty, not more.
 */
#include "stats.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>

static uint64_t state = 20261223;
static double lot(void)                 /* splitmix64 */
{
    uint64_t z = state += 0x9e3779b97f4a7c15u;
    z = (z ^ z >> 30) * 0xbf58476d1ce4e5b9u;
    z = (z ^ z >> 27) * 0x94d049bb133111ebu;
    return (double)((z ^ z >> 31) >> 11) / 9007199254740992.0;
}

/* Half points of a game with a given expected score and share of draws. */
static int game(double score, double draws)
{
    double x = lot();
    return x < draws ? 1 : x < draws + score - draws / 2 ? 2 : 0;
}

static double passed(double elo, double elo0, double elo1, double draws, int matches, double *pairs_needed)
{
    double upper = log(0.95 / 0.05);
    long total = 0;
    int pass = 0;
    for (int i = 0; i < matches; i++) {
        pairs p = {{0}};
        double llr;
        /* An opening favours one side by up to 100 Elo; the pair evens that out. */
        do {
            double tilt = 200 * (lot() - 0.5);
            p.count[game(score_of(elo + tilt), draws) + game(score_of(elo - tilt), draws)]++;
            llr = llr_of(&p, elo0, elo1);
            total++;
        } while (fabs(llr) < upper);
        pass += llr > 0;
    }
    *pairs_needed = (double)total / matches;
    return (double)pass / matches;
}

int main(void)
{
    static const struct { double elo, elo0, elo1, least, most; } CASE[] = {
        { 0, 0, 10, 0, 0.065 }, { 10, 0, 10, 0.935, 1 }, { 0, 0, 40, 0, 0.065 }, { 40, 0, 40, 0.935, 1 },
        { -20, 0, 10, 0, 0.01 }, { 30, 0, 10, 0.99, 1 },
    };
    int failed = 0;
    for (unsigned i = 0; i < sizeof CASE / sizeof *CASE; i++) {
        double need, share = passed(CASE[i].elo, CASE[i].elo0, CASE[i].elo1, 0.3, 2000, &need);
        int ok = share >= CASE[i].least && share <= CASE[i].most;
        printf("true %+4g, test [%g, %g]: %5.1f %% pass, %6.0f pairs on average  %s\n",
               CASE[i].elo, CASE[i].elo0, CASE[i].elo1, 100 * share, need, ok ? "ok" : "FAILED");
        failed += !ok;
    }
    return failed != 0;
}
