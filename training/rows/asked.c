/*
 * asked.c -- positions at which an engine's own search asks its network for a value.
 *
 *   asked OPENINGS FIRST N DEPTH ONE_IN OUT.bin
 *
 * Plays the lines FIRST .. FIRST + N - 1 of OPENINGS (karl/tools/netdata.c openings) against itself, DEPTH plies a move, and keeps one asked position in
 * ONE_IN, by lot, as a row of 32 bytes (rows/README.md) without a score: result 3, kind 1. score-rows.c gives the scores. A position is kept once.
 *
 * These are not the positions of the games. Most of them lie in the search for quiet, a few moves away from any game: men hang, one side is a rook up.
 * There the network is asked, and there it has to be right.
 *
 * The engine calls asked(b) wherever its network gives a value. For Karl this is one line in net/net.c, before "return net_out(b);":
 *     { extern void asked(const Board *); asked(b); }
 * example/teach-on.sh puts it into a copy. For another engine only the functions that touch Board have to be changed.
 *
 * Everything is decided by the arguments. The share of a row is the last digit of its game's number, so that games stay whole.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "search.h"

#define START "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
#define MAX_PLIES 400
#define SLOTS 40000003ul                /* a prime; 320 MB */

typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Row;

static Board b;
static FILE *out;
static u64 *seen, state = 0x9E3779B97F4A7C15ull;
static unsigned one_in, game, on;
static unsigned long all, kept;

void asked(const Board *p)
{
    Row r;
    unsigned long i;
    u64 key = ((u64)p->key_hi << 32) | p->key_lo;
    int s, n = 0;
    if (!on)
        return;
    all++;
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    if ((unsigned)(state >> 32) % one_in)
        return;
    for (i = (unsigned long)((key ? key : 1) % SLOTS); seen[i]; i = (i + 1) % SLOTS)
        if (seen[i] == (key ? key : 1))
            return;
    if (kept > SLOTS / 10 * 9) {
        fprintf(stderr, "asked: too many positions\n");
        exit(1);
    }
    seen[i] = key ? key : 1;
    memset(&r, 0, sizeof r);
    for (s = 0; s < 64; s++) {
        int q = SQUARES(p)[(s >> 3) * 16 + (s & 7)];
        if (q == EMPTY)
            continue;
        r.occupied[s >> 3] |= (unsigned char)(1 << (s & 7));
        r.pieces[n >> 1] |= (unsigned char)((KIND(q) - 1 + 6 * COLOUR(q)) << (n & 1 ? 4 : 0));
        n++;
    }
    r.side = (unsigned char)p->side;
    r.result = 3;
    r.share = (unsigned char)(game % 10);
    r.spare[2] = 1;
    if (fwrite(&r, sizeof r, 1, out) != 1)
        exit(1);
    kept++;
}

int main(int argc, char **argv)
{
    char line[256], *t;
    unsigned at, first, n;
    FILE *f;
    if (argc != 7 || !(f = fopen(argv[1], "r")) || !(out = fopen(argv[6], "wb")) || !(seen = calloc(SLOTS, sizeof *seen))) {
        fprintf(stderr, "usage: asked OPENINGS FIRST N DEPTH ONE_IN OUT.bin\n");
        return 2;
    }
    first = (unsigned)atol(argv[2]);
    n = (unsigned)atol(argv[3]);
    one_in = (unsigned)atol(argv[5]);
    init_tables();
    eval_init();
    search_init();
    for (at = 0; at < first + n && fgets(line, sizeof line, f); at++) {
        int ply;
        u32 moves[MAX_MOVES];
        if (at < first)
            continue;
        game = at;
        line[strcspn(line, "\t\r\n")] = 0;
        set_fen(&b, START);
        for (t = strtok(line, " "); t; t = strtok(0, " ")) {
            u32 m = parse_uci_move(&b, t);
            if (!m)
                return 3;
            make_move(&b, m);
        }
        search_clear();
        for (ply = 0; ply < MAX_PLIES && gen_legal(&b, moves) && b.fifty < 100 && !is_repetition(&b) && !insufficient_material(&b); ply++) {
            SearchLimits lim;
            SearchResult r;
            memset(&lim, 0, sizeof lim);
            lim.max_depth = atoi(argv[4]);
            lim.quiet = 1;
            on = 1;
            think(&b, &lim, &r);
            on = 0;
            make_move(&b, r.best);
        }
    }
    printf("asked %lu times, kept %lu positions\n", all, kept);
    if (!all)
        fprintf(stderr, "asked: the engine never called asked(): is the line in its evaluation, and was that file compiled again?\n");
    return fclose(out) != 0 || !kept;
}
