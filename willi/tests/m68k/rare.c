/*
 * rare.c -- searches from positions that no game brings, on a 680x0 model: rare_fens.h.
 *
 * The bench positions and the whole games leave some branches of the routines alone: a root so far ahead that the network
 * does not judge it, a king alone, three promotions at once, the last plies before the fifty-move rule. rare.py builds this
 * twice, in C alone and with the routines alone, and compares the lines: number, nodes, move and score of every position.
 * After the first pass, each search on cleared tables, comes a second one in another order that leaves the tables as they are, as a
 * game does: what one kind of search has remembered must not reach one of the other kind.
 *
 *   rare D          every position to depth D
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "net.h"

#include "a500_options.h"

static const char *const fens[] = {
#include "rare_fens.h"
    0
};
static Board board, before;

int main(int argc, char **argv)
{
    SearchLimits lim;
    SearchResult res;
    char fen[100];
    int i, k, n = 0;

    if (!asm68k_layout_ok() || !eval_asm_layout_ok())
        return 3;
    init_tables();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    search_init();
    memset(&lim, 0, sizeof lim);
    lim.max_depth = argc > 1 ? atoi(argv[1]) : 4;
    lim.quiet = 1;
    while (fens[n])
        n++;
    for (k = 0; k < 2 * n; k++) {
        i = k < n ? k : (k - n) * 37 % n;       /* 37 is prime and no divisor of n: every position once */
        if (set_fen(&board, fens[i]) != 0) {
            printf("rare: position %d is refused\n", i);
            return 1;
        }
        before = board;
        if (k <= n)
            search_clear();
        think(&board, &lim, &res);
        get_fen(&board, fen);
        printf("%d nodes %lu move %lx score %d%s\n", i, (unsigned long)res.nodes, (unsigned long)res.best, res.score,
               board.key_lo == before.key_lo && board.key_hi == before.key_hi && board.phase == before.phase
               && strncmp(fen, fens[i], strlen(fen) - 4) == 0 ? "" : ", the board is another one after the search");
    }
    /* The network's ring has 64 places (c/net.c): searches that begin at 56 to 71 and 120 to 135 half moves of a game go over its end. The games
     * are chosen by a sequence of numbers alone, from the start position. */
    for (k = 0; k < 32; k++) {
        u32 moves[MAX_MOVES], x = 88172645u + 7919u * (u32)k;
        int half = (k & 16 ? 120 : 56) + (k & 15), p, m;
        set_fen(&board, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
        for (p = 0; p < half && (m = gen_legal(&board, moves)) > 0; p++) {
            x ^= x << 13, x ^= x >> 17, x ^= x << 5;
            make_move(&board, moves[(x >> 8) % (u32)m]);
        }
        before = board;
        search_clear();
        think(&board, &lim, &res);
        printf("%d after %d half moves: nodes %lu move %lx score %d%s\n", 1000 + k, p, (unsigned long)res.nodes, (unsigned long)res.best, res.score,
               board.key_lo == before.key_lo && board.key_hi == before.key_hi && board.ply == before.ply ? "" : ", the board is another one after the search");
    }
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    return 0;
}
