/*
 * time_bank.c -- the time a move as an average (option TimeBank, search.c): games of the engine against itself at a few
 * levels in nodes. No move may take more than T_TBX hundredths of the level, and after every move all of a game's
 * searches together no more than the level times their number. The clock is looked at every WILLI_POLL nodes, which is
 * the one excess allowed, with a few nodes more. The last line says how much of the level was used and how many moves went over it.
 *
 *   time_bank GAMES [NODES]
 *
 * With NODES the engine is the A500 program's, with the network and its own values of the constants, and the levels are 1, 2, 5, 10 and
 * 15 seconds of a machine that searches NODES nodes a second; every other game is a short one of 24 moves.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "eval.h"
#include "net.h"
#include "movegen.h"
#include "search.h"

#define TUNE(name, value) enum { name = value };
#define TUNE2(name, value, net) enum { name = value, name##_NET = net };
#include "tune.h"

#ifndef WILLI_POLL
#define WILLI_POLL 32
#endif

#define SLACK (WILLI_POLL + 8)          /* what is between two looks, and a few nodes that a stopped search still counts on its way back */

static unsigned long rng = 2463534242UL;

/* Marsaglia's xorshift, 32 bits */
static unsigned rnd(unsigned n)
{
    rng ^= (rng << 13) & 0xffffffffUL;
    rng ^= rng >> 17;
    rng ^= (rng << 5) & 0xffffffffUL;
    return (unsigned)((rng >> 8) % n);
}

int main(int argc, char **argv)
{
    static const long plain[] = { 700, 3000, 8000 }, seconds[] = { 1, 2, 5, 10, 15 };
    static Board b;
    int games = argc > 1 ? atoi(argv[1]) : 6, g, ply;
    const long nodes = argc > 2 ? atol(argv[2]) : 0;
    const int cap = nodes ? T_TBX_NET : T_TBX;
    unsigned long moves = 0, over = 0;
    double used = 0, longest = 0, fullest = 0;
    init_tables();
    if (nodes) {                        /* the options of the A500 program (amiga/a500.c) */
        search_options.qs_tt = search_options.tt_eval = search_options.graded_threats = search_options.razoring = 1;
        search_options.net_margins = 1;
        eval_second_fit = eval_net = eval_bare_pawns = 1;
    }
    eval_init();
    search_init();
    for (g = 0; g < games; g++) {
        long level = nodes ? nodes * seconds[g / 2 % 5] : plain[g % 3], sum = 0, n = 0;
        int last = nodes && g % 2 ? 8 + 24 : 160;
        set_fen(&b, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
        search_clear();
        search_options.time_bank = 1;
        for (ply = 0; ply < last && b.fifty < 100; ply++) {
            u32 list[MAX_MOVES], m;
            int k = gen_legal(&b, list);
            if (k == 0)
                break;
            m = list[rnd((unsigned)k)];
            if (ply >= 8) {
                SearchLimits lim;
                SearchResult res;
                memset(&lim, 0, sizeof lim);
                lim.quiet = 1;
                lim.max_nodes = (u64)level;
                think(&b, &lim, &res);
                m = res.best;
                sum += (long)res.nodes;
                n++;
                if ((double)res.nodes / (double)level > longest)
                    longest = (double)res.nodes / (double)level;
                if ((double)sum / ((double)n * (double)level) > fullest)
                    fullest = (double)sum / ((double)n * (double)level);
                over += (long)res.nodes > level + WILLI_POLL;
                if ((long)res.nodes > level * cap / 100 + SLACK || sum > n * (level + SLACK)) {
                    printf("time_bank: game %d, move %ld: %ld nodes, %ld in all, level %ld\n", g, n, (long)res.nodes, sum, level);
                    return 1;
                }
            }
            make_move(&b, m);
        }
        moves += (unsigned long)n;
        used += (double)sum / (double)level;
    }
    printf("time_bank: %lu searches, none over %d %% of the level, no average over it; used %.1f %%, %lu over the level; the longest move %.1f %%, the highest average %.1f %%\n",
           moves, cap, 100 * used / (double)moves, over, 100 * longest, 100 * fullest);
    return moves == 0 || over == 0;
}
