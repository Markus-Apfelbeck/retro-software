/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * positions.c -- takes from played games the positions the evaluation is fitted to.
 *
 *   positions [-k PER_GAME] [-s SEED] < games.jsonl > positions.tsv
 *
 * A line of output is GAME, FEN and the result for White (1, 0.5, 0). The static evaluation
 * can only be right about positions in which nothing is hanging, so a position is taken only
 * if the side to move is not in check and its move was neither a capture nor a promotion.
 * Positions of one game share one result and are therefore worth less than their number;
 * at most PER_GAME (default 8) are drawn from each.
 */
#include "../tools/rules.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static uint32_t state = 2026;
static uint32_t lot(uint32_t n)
{
    state ^= state << 13; state ^= state >> 17; state ^= state << 5;
    return (uint32_t)((uint64_t)state * n >> 32);
}

/* The value after "name": in a record written by match.c. */
static char *field(char *line, const char *name)
{
    char *t = strstr(line, name);
    return t ? t + strlen(name) : 0;
}

int main(int argc, char **argv)
{
    static char line[65536], kept[64][96];
    int per_game = 8, c;
    long games = 0, taken = 0;
    while ((c = getopt(argc, argv, "k:s:")) != -1) {
        if (c == 'k') per_game = atoi(optarg);
        if (c == 's') state = (uint32_t)strtoul(optarg, 0, 10) | 1;
    }
    if (per_game < 1 || per_game > 64) return 2;
    while (fgets(line, sizeof line, stdin)) {
        char *moves = field(line, "\"moves\":\""), *score = field(line, "\"score\":"), *book = field(line, "\"book\":");
        char *cp = field(line, "\"cp\":["), *black = field(line, "\"a\":\"black");
        if (!moves || !score || !book || !cp || strstr(line, "\"illegal\"")) continue;
        double result = atof(score);
        int first = atoi(book) + 2, seen = 0, ply = 0, from = atoi(book);
        if (black) result = 1 - result;
        moves[strcspn(moves, "\"")] = 0;
        r_pos p;
        r_parse(&p, R_START);
        for (char *t = strtok(moves, " "); t; t = strtok(0, " "), ply++) {
            r_move m;
            if (!r_from_uci(&p, t, &m)) { fprintf(stderr, "positions: illegal %s\n", t); return 1; }
            long value = 0;
            if (ply >= from) { value = strtol(cp, &cp, 10); cp++; }
            /* A decided position teaches nothing about the size of small advantages. */
            if (ply >= first && labs(value) < 1200 && !m.promo && !p.sq[(int)m.to] && m.to != p.ep && !r_in_check(&p)) {
                int slot = seen < per_game ? seen : (int)lot((uint32_t)seen + 1);   /* reservoir sampling */
                if (slot < per_game) r_fen(&p, kept[slot]);
                seen++;
            }
            r_play(&p, m);
        }
        for (int i = 0; i < seen && i < per_game; i++, taken++) printf("%ld\t%s\t%g\n", games, kept[i], result);
        games++;
    }
    fprintf(stderr, "positions: %ld from %ld games\n", taken, games);
    return 0;
}
