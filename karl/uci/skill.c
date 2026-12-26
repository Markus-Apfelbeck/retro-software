/*
 * skill.c -- Karl plays weaker, for a person to win.
 *
 * Less time alone makes no weak opponent: after a hundredth of a second Karl still sees every short combination. So a weak Karl
 * looks at each move for itself, only DEPTH plies deep, and misjudges it by chance, by up to ERROR centipawns either way (the
 * difference of two equal chances, so that small errors are the most frequent). It plays the move that then looks best. A piece
 * left standing is thus overlooked now and then, the more often the smaller it is; a mate that it sees it gives.
 *
 * The table was found by games: neighbouring skills are 280 to 420 Elo apart, and the last is as far from Karl at 20,000 nodes a
 * move (CHANGELOG.md).
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "tt.h"
#include "search.h"
#include "skill.h"

static const struct { int depth, error; } skills[SKILLS + 1] = {
    { 0, 0 }, { 1, 600 }, { 1, 370 }, { 1, 220 }, { 1, 110 }, { 2, 102 }, { 3, 80 }, { 3, 40 }, { 4, 25 }
};

/* Marsaglia's xorshift for words of 32 bits (Journal of Statistical Software 8, no. 14, 2003), the triple 13, 17, 5 */
static u32 next(u32 *x)
{
    *x ^= *x << 13;
    *x ^= *x >> 17;
    *x ^= *x << 5;
    return *x;
}

u32 skill_move(Board *b, int skill, u32 chance)
{
    u32 moves[MAX_MOVES], best = 0, x = chance ? chance : 1;
    int n = gen_legal(b, moves), i, top = 0, error = skills[skill].error;
    SearchLimits lim;
    SearchResult res;

    for (i = 0; i < 8; i++)
        next(&x);                       /* neighbouring numbers drift apart */
    memset(&lim, 0, sizeof lim);
    lim.max_depth = skills[skill].depth;
    lim.quiet = 1;
    for (i = 0; i < n; i++) {
        int v;
        memset(&res, 0, sizeof res);
        make_move(b, moves[i]);
        if (b->fifty >= 100 || is_repetition(b) || insufficient_material(b))
            v = 0;
        else {
            think(b, &lim, &res);
            v = -res.score;
        }
        unmake_move(b);
        if (v < MATE_BOUND) {
            v += (int)(next(&x) % (u32)(error + 1));
            v -= (int)(next(&x) % (u32)(error + 1));
        }
        if (!best || v > top)
            top = v, best = moves[i];
    }
    return best;
}
