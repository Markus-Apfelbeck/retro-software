/*
 * gametest.c -- a whole game with the routines alone (gametest.py builds it, tests/m68k-run runs it): the program's own
 * searches, the searches on the reply it expects, and 40 searches of the last position, which are searches out of check
 * with the king on the edge. After each of them the board and its key must be what they were and the move must be legal.
 *
 * The check build of run.py cannot see what this test is for: there the C search calls the routines, with clean registers.
 * In this game the assembly search handed the evasions a data register whose upper half was not zero; a king's step off the
 * board was taken for a capture, and the board stayed damaged after the search.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "net.h"
#include "search.h"
#include "a500_options.h"

static const char *const game[] = {
    "d2d4", "d7d5", "e2e3", "g8f6", "f1d3", "b8c6", "g1f3", "e7e6", "e1g1", "a7a6", "c2c4", "f8d6", "c4c5", "d6e7",
    "h2h3", "e8g8", "a2a3", "f6e4", "b1d2", "f7f5", "b2b4", "e6e5", "d4e5", "a6a5", "c1b2", "a5b4", "a3b4", "a8a1",
    "b2a1", "c6b4", "d3c2", "b4c2", "d1c2", "e4c5", "a1d4", "c5e6", "f1a1", "c7c5", "d4c3", "b7b5", "c3a5", "d8e8",
    "a5b6", "c5c4", "f3d4", "e6d4", "b6d4", "b5b4", "a1a8", "e8c6", "a8b8", "c8e6", "b8b6", "c6d7", "f2f3", "f8c8",
    "b6a6", "b4b3", "c2c3", "e7f8", "f3f4", "c8b8", "c3b2", "d7c8", "a6a7", "f8c5", "d4c5", "c8c5", "b2d4", "c5d4",
    "e3d4", "c4c3", "d2b3", "b8b3", "a7c7", "h7h6", "g1f2", "b3b2", "f2f3", "c3c2", "f3e3", "g7g5", "e3d2", "g5f4",
    "c7c2", "b2b4", "d2d3", "b4b3", "c2c3", "b3b1", "c3c6", "g8f7", "c6c7", "f7e8", "c7h7", "h6h5", "h7h5", "e8f7",
    "h5h7", "f7g6", "h7e7", "b1b3", "d3e2", "e6g8", "e7e8", "g8f7", "e8a8", "f7e6", "a8a6", "g6f7", "a6a7", "f7g8",
    "a7e7", "e6f7", "e2f2", "f7h5", "e7c7", "b3b2", "f2f1", "h5f7", "c7c8",
};

static Board board, reply, before;
static int searches, in_checks;

static int is_legal(Board *b, u32 move)
{
    u32 list[MAX_MOVES];
    int i, n = gen_legal(b, list);

    for (i = 0; i < n; i++)
        if (list[i] == move)
            return 1;
    return 0;
}

static u32 search(Board *b, long nodes, int ply, SearchResult *r)
{
    SearchLimits limits;
    char was[100], now[100], move[8];
    int legal;

    memset(&limits, 0, sizeof limits);
    limits.quiet = 1;
    limits.max_nodes = nodes;
    memcpy(&before, b, sizeof before);
    get_fen(&before, was);
    in_checks += in_check(&before) != 0;
    think(b, &limits, r);
    searches++;
    get_fen(b, now);
    legal = is_legal(&before, r->best);
    if (strcmp(was, now) != 0 || b->key_lo != before.key_lo || b->key_hi != before.key_hi || !legal) {
        move_to_uci(r->best, move);
        printf("gametest: half move %d, %ld nodes: %s is %s\n  before %s\n  after  %s\n", ply, nodes, move, legal ? "legal" : "NOT legal", was, now);
        exit(1);
    }
    return r->ponder;
}

int main(void)
{
    int i, k, n = (int)(sizeof game / sizeof *game);
    SearchResult r;
    u32 move, expected = 0;

    init_tables();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    search_init();
    if (set_fen(&board, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1") < 0)
        return 2;
    search_clear();
    for (i = 0; i < n; i++) {
        if (i & 1)
            expected = search(&board, 1200 + i * 37 % 700, i, &r);
        move = parse_uci_move(&board, game[i]);
        if (!move)
            return 2;
        make_move(&board, move);
        if ((i & 1) && expected && is_legal(&board, expected)) {
            memcpy(&reply, &board, sizeof reply);
            make_move(&reply, expected);
            search(&reply, 900 + i * 53 % 900, i, &r);
        }
    }
    for (k = 0; k < 40; k++)
        search(&board, 64 + k * 61, n, &r);
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("gametest: %d searches of one game, %d of them out of check, board and move right after each\n", searches, in_checks);
    return 0;
}
