/*
 * bare.c -- pawns against a king alone, on the 68000 (tests/m68k/bare.py): the positions for which c/net.c bare_pawns() halves the hand-set value.
 *
 * Games and the bench positions seldom come to them, so that a test may say nothing about them. Here they are made: kings and 1 to 8 pawns with one
 * king alone, either side, either to move, and, one in four, the same with one man more on either side, from which a capture leads there. Of each
 * the evaluation, twice (the second time from what is remembered), and a search to a small depth. bare.py compares the lines of C and routines.
 *
 *   bare BOARDS DEPTH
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

static Board board;
static u32 state = 88172645u;

static int below(int n)
{
    state ^= state << 13, state ^= state >> 17, state ^= state << 5;
    return (int)((state >> 8) % (u32)n);
}

/* A board as FEN; not every one is legal. */
static void make(char *out, int more)
{
    static const char men[] = "NBRQ";
    char at[64];
    int alone = below(2), pawns = 1 + below(8), i, k, r, f, n = 0;
    memset(at, 0, sizeof at);
    at[below(64)] = 'K';
    do k = below(64); while (at[k]);
    at[k] = 'k';
    for (i = 0; i < pawns; i++) {
        do k = 8 + below(48); while (at[k]);
        at[k] = alone ? 'P' : 'p';
    }
    if (more) {
        do k = below(64); while (at[k]);
        at[k] = (char)(men[below(4)] + (below(2) ? 32 : 0));
    }
    for (r = 7; r >= 0; r--) {
        int gap = 0;
        for (f = 0; f < 8; f++) {
            char c = at[8 * r + f];
            if (!c) {
                gap++;
                continue;
            }
            if (gap)
                out[n++] = (char)('0' + gap);
            gap = 0;
            out[n++] = c;
        }
        if (gap)
            out[n++] = (char)('0' + gap);
        out[n++] = r ? '/' : ' ';
    }
    strcpy(out + n, below(2) ? "w - - 0 1" : "b - - 0 1");
}

int main(int argc, char **argv)
{
    SearchLimits lim;
    SearchResult res;
    int want = argc > 1 ? atoi(argv[1]) : 1200, n = 0, bare = 0, i = 0;

    if (!asm68k_layout_ok() || !eval_asm_layout_ok())
        return 3;
    init_tables();
    a500_options(1);
    eval_init();
    search_init();
    memset(&lim, 0, sizeof lim);
    lim.max_depth = argc > 2 ? atoi(argv[2]) : 3;
    lim.quiet = 1;
    while (n < want) {
        char fen[100];
        int v, w, alone;
        make(fen, i++ % 4 == 3);
        if (set_fen(&board, fen) != 0)
            continue;
        n++;
        alone = board.phase == 0 && (board.pcount[WHITE] == 1 || board.pcount[BLACK] == 1);
        bare += alone;
        v = evaluate(&board);
        w = evaluate(&board);
        if (n % 16 == 1)
            search_clear();
        think(&board, &lim, &res);
        printf("B %s: %s value %d %d, nodes %lu move %lx score %d\n", alone ? "bare" : "more", fen, v, w, (unsigned long)res.nodes, (unsigned long)res.best, res.score);
    }
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("E %d boards, %d of them pawns against a king alone\n", n, bare);
    return 0;
}
