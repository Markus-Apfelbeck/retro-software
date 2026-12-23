/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * game.c - complete games of the engine against itself, through the public
 * interface only, with the search cut into slices.
 *
 *     game [nodes per move] [level of White] [level of Black] [seed]
 *
 * Without arguments: one game for each of several pairings, as a test.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "simon.h"

static _Alignas(8) unsigned char arena[131072];
static const char *const ending[] = { "unfinished", "checkmate", "stalemate",
    "draw by repetition", "draw by the fifty-move rule", "draw by material" };

static void die(const char *what) { printf("FAILED: %s\n", what); exit(1); }

/* Returns the number of half-moves. */
static int game(uint32_t nodes, int white, int black, int seed, int show)
{
    int level[2] = { white, black }, plies = 0, state, result;
    unsigned long total = 0, slices = 0;
    op_move_t move, legal[218];
    simon_info_t info;
    char fen[100];

    simon_set("seed", seed);
    op_engine_new_game();
    while ((state = simon_state()) == SIMON_ONGOING) {
        simon_limits_t lim = { .base = { .skill = (uint8_t)level[plies & 1] },
                               .max_nodes = nodes };
        int n = simon_legal_moves(NULL, legal, 218), i;
        if (n <= 0) die("no legal moves, yet the game goes on");
        if (simon_begin(&lim) != 1) die("begin");
        while ((result = op_engine_step(5000, &move)) == 0) slices++;
        if (result != 1) die("step");
        if (simon_info(&info) || !info.pv_length) die("info");
        if (info.nodes > nodes) die("more nodes than allowed");
        if (memcmp(&info.pv[0], &move, sizeof move)) die("line does not start with the move");
        for (i = 0; i < n; i++)
            if (!memcmp(&legal[i], &move, sizeof move)) break;
        if (i == n) die("illegal move");
        if (simon_make_move(&move)) die("move refused");
        total += info.nodes;
        if (show) {
            if (!(plies & 1)) printf("%d. ", plies / 2 + 1);
            printf("%s%s%.1s ", move.from, move.to, move.promo ? &move.promo : "");
        }
        if (++plies > 1000) die("game does not end");
    }
    if (state < 0) die("state");
    simon_get_fen(fen, sizeof fen);
    printf("%slevels %d-%d, %d half-moves, %lu positions, %lu slices: %s\n  %s\n",
           show ? "\n" : "", white, black, plies, total, slices, ending[state], fen);
    for (int i = 0; i < plies && i < 512; i++)
        if (simon_undo_move()) die("undo");
    if (simon_undo_move() != SIMON_E_MOVE) die("undo before the first move");
    if (plies <= 512) {
        simon_get_fen(fen, sizeof fen);
        if (strcmp(fen, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"))
            die("undo does not lead back to the start");
    }
    return plies;
}

int main(int argc, char **argv)
{
    if (op_engine_init(arena, sizeof arena)) die("init");
    if (argc > 1) {
        game((uint32_t)atoi(argv[1]), argc > 2 ? atoi(argv[2]) : 20,
             argc > 3 ? atoi(argv[3]) : 20, argc > 4 ? atoi(argv[4]) : 1, 1);
        return 0;
    }
    game(3000, 20, 20, 1, 0);
    game(3000, 20, 0, 2, 0);
    game(3000, 5, 10, 3, 0);
    game(3000, 0, 0, 4, 0);
    game(20, 20, 20, 5, 0);
    puts("games: all complete and legal");
    return 0;
}
