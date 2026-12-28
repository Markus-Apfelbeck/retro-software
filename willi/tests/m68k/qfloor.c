/*
 * qfloor.c -- the quiescence's floor (search.c, search_stack_low) on the 68000 (tests/m68k/qfloor.py).
 *
 * QFLOOR_PLY: a node is below the floor from a given ply on, in C and, with one instruction exchanged by qfloor.py, in the routine. So both meet the floor
 * at the same nodes, whatever their frames measure, and whole searches are compared: nodes, move, score, the table, the history.
 *
 * Else: the floor as the programs have it, an address. The stack is painted; after each search the deepest byte written. QFLOOR_ROOM bytes below
 * the quiescence's floor have to be enough: what lies under them must stay whole.
 *
 * replay.c is included for its sums, and with it search.c. Our own code, MIT licence.
 */
short test_low = 32767;
#ifdef QFLOOR_PLY
#define BELOW_LOW(ply, here) ((ply) >= test_low)
#endif
#define main replay_main
#include "replay.c"
#undef main

/* Many captures and checks: boards with several queens, middle games, open kings. */
static const char *const places[] = {
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "r2q1rk1/ppp2ppp/2n1bn2/2bpp3/4P3/2PP1NN1/PP2BPPP/R1BQ1RK1 w - - 0 9",
    "1R3R2/rNQ1qQ2/3r1qK1/nq2qQ2/B4Q1q/k1qq2Q1/5QQq/2qQQ1b1 w - - 0 1",
    "qq1n3q/1P1PPPQ1/5n2/PP1k4/p5B1/Q7/3KP3/6b1 b - - 0 1",
    "1q5q/1Q2Q2n/4pP2/1p1p4/4Qr1N/1p1B2Qp/n2k1p2/7K w - - 0 1",
    "5Q2/1qP2n2/2P1p3/4p2q/2p1p2K/8/p1Q2nNp/1RQNr1kq w - - 0 1",
    "2qN3r/PP2r1pp/7P/1PPBR3/bp2P1P1/2KpB1k1/p3Qbp1/2q1RQqn w - - 0 1",
    "3kNQ2/6pP/3q1P1K/4PPN1/n3R1p1/4q1R1/P6n/qq4Qq w - - 0 1",
    "8/5pk1/6p1/3q3p/7P/3Q2P1/5PK1/8 w - - 0 1",
    0
};

int main(void)
{
    int i, k;
#ifndef QFLOOR_PLY
    char here;
    static const long floors[] = { 9000, 10500, 12300, 14100 };
    long most = 0, n = 0;
#endif
    init_tables();
    eval_init();
    search_init();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    for (i = 0; places[i]; i++) {
#ifdef QFLOOR_PLY
        static const short from[] = { 2, 4, 6, 9 };
        for (k = 0; k < 4; k++) {
            if (set_fen(&board, places[i]) != 0)
                return 3;
            test_low = from[k];
            search_clear();
            line_no = i * 100 + k;
            search_it(1600);            /* the second one on what the first has left */
            search_it(700);
        }
#else
        for (k = 0; k < 4; k++) {
            char *low = (char *)((unsigned long)&here - floors[k] - 6000), *under = low - 60000L, *p;
            SearchLimits lim;
            if (set_fen(&board, places[i]) != 0)
                return 3;
            search_stack_floor = low + 6000;
            search_stack_low = low;
            search_clear();
            memset(under, 0xa5, (size_t)(&here - under) - 900);
            memset(&lim, 0, sizeof lim);
            lim.quiet = 1;
            lim.max_nodes = 1600;
            think(&board, &lim, &res);
            for (p = under; *p == (char)0xa5; p++) ;
            n++;
            if (low - p > most)
                most = low - p;
        }
#endif
    }
#ifndef QFLOOR_PLY
    printf("D %ld searches, deepest %ld bytes below the quiescence's floor\n", n, most);
#endif
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("E\n");
    return 0;
}
