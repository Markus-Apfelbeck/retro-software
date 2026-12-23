/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * fen_main.c -- the desktop test program of the contract: a FEN a line on stdin, a move a line
 * on stdout. It uses nothing but openphantom_engine.h, so it is also the smallest example of
 * an engine call.
 *
 *   simon-fen [-t MILLIS] [-d DEPTH] [-l SKILL] < positions.fen
 *
 * A position without a legal move answers "none", one that is no position "error".
 */
#include "openphantom_engine.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* The working memory of the target, so that a desktop plays as the board does. */
static unsigned char arena[108 * 1024] __attribute__((aligned(16)));

int main(int argc, char **argv)
{
    op_engine_limits_t lim = { 0, 0, 20 };
    char line[256];
    int c;

    while ((c = getopt(argc, argv, "t:d:l:")) != -1) switch (c) {
        case 't': lim.max_millis = (uint32_t)strtoul(optarg, 0, 10); break;
        case 'd': lim.max_depth = (uint16_t)atoi(optarg); break;
        case 'l': lim.skill = (uint8_t)atoi(optarg); break;
        default: fprintf(stderr, "usage: %s [-t millis] [-d depth] [-l skill 0..20]\n", argv[0]); return 2;
    }
    if (!lim.max_millis && !lim.max_depth) lim.max_depth = 6;
    if (op_engine_init(arena, sizeof arena) < 0) { fprintf(stderr, "%s: arena refused\n", op_engine_name()); return 1; }

    while (fgets(line, sizeof line, stdin)) {
        op_move_t m;
        memset(&m, 0, sizeof m);
        line[strcspn(line, "\r\n")] = 0;
        if (!line[0] || line[0] == '#') continue;
        op_engine_new_game();
        int r = op_engine_set_position_fen(line);
        if (r >= 0) r = op_engine_bestmove(&lim, &m);
        if (r == 1) { printf("%s%s", m.from, m.to); if (m.promo) putchar(m.promo); putchar('\n'); }
        else puts(r ? "error" : "none");
        fflush(stdout);
    }
    return 0;
}
