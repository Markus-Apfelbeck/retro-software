/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * speed.c -- positions a second of one or more players, and whether they keep to their limit.
 *
 *   speed OPENINGS PLAYER [PLAYER ...]
 *
 * Every player thinks once about the end of each of the first 200 lines, in three rounds with
 * the players taking turns, so that a change in the load of the machine meets all of them. The
 * best round counts. Desktop figures: they compare versions, they do not foretell the board.
 */
#include "player.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { LINES = 200, ROUNDS = 3, PLAYERS = 32 };

static double now(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (double)t.tv_sec + (double)t.tv_nsec / 1e9;
}

int main(int argc, char **argv)
{
    static char  line[LINES][256];
    static r_pos end[LINES];
    player  *p[PLAYERS];
    double   best[PLAYERS] = {0};
    uint64_t nodes[PLAYERS] = {0}, most[PLAYERS] = {0};
    int      lines = 0, players = argc - 2;
    FILE    *f = argc > 2 ? fopen(argv[1], "r") : 0;

    if (!f || players > PLAYERS) { fprintf(stderr, "usage: speed OPENINGS PLAYER ...\n"); return 2; }
    while (lines < LINES && fgets(line[lines], sizeof line[0], f)) {
        char copy[256];
        r_move m;
        line[lines][strcspn(line[lines], "\t\r\n")] = 0;
        strcpy(copy, line[lines]);
        r_parse(&end[lines], R_START);
        for (char *t = strtok(copy, " "); t; t = strtok(0, " ")) {
            if (!r_from_uci(&end[lines], t, &m)) { fprintf(stderr, "speed: illegal %s\n", t); return 2; }
            r_play(&end[lines], m);
        }
        lines++;
    }
    fclose(f);
    for (int i = 0; i < players; i++) if (!(p[i] = player_open(argv[2 + i]))) return 2;
    for (int round = 0; round < ROUNDS; round++) for (int i = 0; i < players; i++) {
        uint64_t sum = 0;
        double begun = now(), rate;
        for (int k = 0; k < lines; k++) {
            answer a;
            p[i]->new_game(p[i], 1);
            p[i]->think(p[i], line[k], &end[k], &a);
            sum += a.nodes;
            if (a.nodes > most[i]) most[i] = a.nodes;
        }
        rate = (double)sum / (now() - begun);
        if (rate > best[i]) best[i] = rate;
        nodes[i] = sum;
    }
    for (int i = 0; i < players; i++)
        printf("%8.0f thousand a second  %5.1f %% of the first  %llu positions, at most %llu a move  %s\n", best[i] / 1000,
               100 * best[i] / best[0], (unsigned long long)nodes[i], (unsigned long long)most[i], argv[2 + i]);
    return 0;
}
