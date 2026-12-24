/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * openings.c -- starting lines for matches and for the games the evaluation is fitted to.
 *
 *   openings JUDGE COUNT [SEED [BOUND]]
 *
 * Eight or nine moves by lot from the starting position, kept if the judge (a player as in
 * player.h) sees neither side ahead by more than BOUND hundredths of a pawn (default 80).
 * Such positions are nobody's theory: no side has prepared for them, they need no source, and
 * there are as many as one likes. No two lines end in the same position.
 */
#include "../tools/player.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint32_t state;
static uint32_t lot(uint32_t n)
{
    state ^= state << 13; state ^= state >> 17; state ^= state << 5;
    return (uint32_t)((uint64_t)state * n >> 32);
}

/* Remembers positions by a 64-bit hash of their FEN; returns 1 for a new one. */
static uint64_t *seen;
static size_t    size;
static int is_new(const char *fen)
{
    uint64_t h = 14695981039346656037u;
    for (const char *c = fen; *c; c++) h = (h ^ (unsigned char)*c) * 1099511628211u;
    h |= 1;
    size_t i = h % size;
    while (seen[i] && seen[i] != h) i = (i + 1) % size;
    if (seen[i]) return 0;
    seen[i] = h;
    return 1;
}

int main(int argc, char **argv)
{
    long count = argc > 2 ? atol(argv[2]) : 0;
    player *judge = count > 0 ? player_open(argv[1]) : 0;
    int bound = argc > 4 ? atoi(argv[4]) : 80;
    if (!judge) { fprintf(stderr, "usage: openings JUDGE COUNT [SEED [BOUND]]\n"); return 2; }
    state = argc > 3 ? (uint32_t)strtoul(argv[3], 0, 10) * 2654435761u | 1 : 1;
    size = (size_t)count * 4 + 7;
    if (!(seen = calloc(size, sizeof *seen))) return 2;
    while (count) {
        char line[128] = "", fen[96];
        int plies = 8 + (int)lot(2), n = 1;
        r_pos p;
        r_move m[R_MAXMOVES];
        answer a;
        r_parse(&p, R_START);
        for (int i = 0; i < plies && (n = r_legal(&p, m)); i++) {
            r_move x = m[lot((uint32_t)n)];
            size_t used = strlen(line);
            line[used] = ' ';
            r_to_uci(x, line + used + (used > 0));
            r_play(&p, x);
        }
        if (!r_legal(&p, m)) continue;
        r_fen(&p, fen);
        fen[strcspn(fen, " ") + 2] = 0;             /* board and side to move */
        if (!is_new(fen)) continue;
        judge->new_game(judge, 1);
        judge->think(judge, line, &p, &a);
        if (abs(a.score) > bound) continue;
        puts(line);
        count--;
    }
    return 0;
}
