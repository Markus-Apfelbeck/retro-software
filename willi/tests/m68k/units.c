/*
 * units.c -- T_NVU on the 68000: whether a null move's cut-off is verified goes by the men of the side to move (tests/m68k/units.py).
 *
 * c/search.c adds up units, 3 for a knight or a bishop, 5 for a rook, 9 for a queen, and verifies with 5 or fewer, or from depth T_NVD on;
 * m68k/68000-late/search.s asks the board's counts for a queen or two of the other men. The positions below have every set of men round that
 * border, for either colour, with other men on the other side, so that a look at the wrong side shows; men that came by promotion, and pawns
 * that promote in the search, so that the counts are asked after that and after its undoing; and mates behind the pass. Of each one node
 * below the root is searched with a null window under the evaluation, at depths on either side of T_NVD. units.py compares the lines.
 *
 * search.c is included, not linked: its functions are static. Our own code, MIT licence.
 */
#include "board.h"
#include "movegen.h"
#include "see.h"
#include "call68k.h"
#include "search.c"

/* White has the men in question and the move. units.c turns each round for Black. */
#include "a500_options.h"

static const char *const fens[] = {
    /* 3 and 5 units: verified */
    "6k1/2q2ppp/8/3p4/3P4/8/5PPP/1R4K1 w - - 0 1",              /* a rook against a queen */
    "2b3k1/1p3ppp/8/3p4/3P4/8/1P3PPP/2R3K1 w - - 0 1",          /* a rook against a bishop */
    "r1b3k1/1p3ppp/8/3p4/3P4/8/PP3PPP/2R3K1 w - - 0 1",         /* a rook against two men */
    "3nk3/2p2p2/8/3p4/3P4/8/2P2PP1/3BK3 w - - 0 1",             /* a bishop against a knight */
    "3bk3/2p2pp1/8/3p4/3P4/8/2P2PP1/3NK3 w - - 0 1",            /* a knight against a bishop */
    "1n1bk3/2p2pp1/8/3p4/3P4/8/PPP2PP1/3NK3 w - - 0 1",         /* a knight against two men */
    /* 6 units: not verified */
    "3rk3/2p2p2/8/3p4/3P4/8/2P2PP1/2N1KN2 w - - 0 1",           /* two knights against a rook */
    "3bk3/2p2p2/8/3p4/3P4/8/2P2PP1/2B1KB2 w - - 0 1",           /* two bishops against a bishop */
    "3rk3/2p2p2/8/3p4/3P4/8/2P2PP1/2B1KN2 w - - 0 1",           /* a bishop and a knight against a rook */
    "1n2k3/2p2p2/8/3p4/3P4/8/2P2PP1/2N1KB2 w - - 0 1",          /* a knight and a bishop against a knight */
    /* 8 to 10 */
    "r5k1/1p3ppp/8/3p4/3P4/8/1P3PPP/1RN3K1 w - - 0 1",          /* a rook and a knight against a rook */
    "r5k1/1p3ppp/8/3p4/3P4/8/1P3PPP/1RB3K1 w - - 0 1",          /* a rook and a bishop */
    "r5k1/1p3ppp/8/3p4/3P4/8/1P3PPP/3Q2K1 w - - 0 1",           /* a queen against a rook */
    "r5k1/1p3ppp/8/3p4/3P4/8/1P3PPP/1R1R2K1 w - - 0 1",         /* two rooks */
    /* men by promotion, and pawns before it */
    "4r1k1/5ppp/8/8/8/8/5PPP/1Q1Q2K1 w - - 0 1",                /* two queens */
    "4r1k1/5ppp/8/2N5/8/2N5/5PPP/1N4K1 w - - 0 1",              /* three knights */
    "6k1/P4ppp/8/8/8/8/5PPP/1R4K1 w - - 0 1",                   /* a rook, and a pawn that becomes the second man */
    "6k1/2P2p1p/6p1/8/8/3N4/5PPP/6K1 w - - 0 1",                /* a knight, and such a pawn */
    "1r4k1/P4ppp/8/8/8/8/5PPP/B5K1 w - - 0 1",                  /* a bishop, and a pawn that promotes by a capture too */
    "6k1/5ppp/8/8/8/1R6/p4PPP/6K1 w - - 0 1",                   /* the other side promotes */
    "6k1/P4ppp/8/8/8/3N4/p4PPP/1R4K1 w - - 0 1",                /* both do */
    /* a mate behind the pass */
    "7k/R7/8/8/8/8/8/1R4K1 w - - 0 1",
    "7k/8/R7/8/8/8/5PPP/1R4K1 w - - 0 1",
    "7k/R7/8/8/8/8/8/1Q4K1 w - - 0 1",
    "k7/2Q5/8/1p6/1P6/8/8/6K1 w - - 0 1",
    "7k/5K2/8/6N1/8/8/8/6R1 w - - 0 1",
    "7k/8/6KP/8/8/8/8/2BN4 w - - 0 1",
    "7k/R7/5p2/5P2/8/8/8/1R4K1 w - - 0 1",
    /* more of them, for how often a search meets one depends on the network */
    "k7/7R/8/8/8/8/8/1K4R1 w - - 0 1",
    "1k6/7R/8/8/8/8/8/K5R1 w - - 0 1",
    "6k1/R7/8/8/8/8/5PPP/1R4K1 w - - 0 1",
    "7k/R7/7p/7P/8/8/8/1R4K1 w - - 0 1",
    "7k/8/5K2/8/8/8/8/R5R1 w - - 0 1",
    "k7/8/2K5/8/8/8/8/1R4R1 w - - 0 1",
    "7k/1Q6/8/8/8/8/R7/6K1 w - - 0 1",
    "k7/6R1/8/8/8/8/8/1K3Q2 w - - 0 1",
    "k7/6Q1/p7/P7/8/8/8/1K5R w - - 0 1",
    0
};
static Board board;

/* The same position with the colours changed, the board turned over and Black to move. */
static void turned(const char *fen, char *out)
{
    const char *rank[8], *p = fen;
    int r, n = 0;
    for (r = 0; r < 8; r++) {
        rank[r] = p;
        while (*p != '/' && *p != ' ')
            p++;
        p++;
    }
    for (r = 7; r >= 0; r--) {
        for (p = rank[r]; *p != '/' && *p != ' '; p++)
            out[n++] = *p >= 'a' ? (char)(*p - 32) : *p >= 'A' ? (char)(*p + 32) : *p;
        out[n++] = r ? '/' : ' ';
    }
    strcpy(out + n, "b - - 0 1");
}

int main(void)
{
    static const int below[4] = { 1, 30, 220, 420 };    /* so far under the evaluation: 0, 1 or 2 plies more for the null move (T_NULLE 200) */
    SearchLimits lim;
    SearchResult res;
    char fen[100];
    int f, side, depth, k, v, eval;
    const Board *b = &board;

    if (!asm68k_layout_ok() || !eval_asm_layout_ok())
        return 3;
    init_tables();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    search_init();
    memset(&lim, 0, sizeof lim);
    lim.max_depth = 1;
    lim.quiet = 1;
    for (f = 0; fens[f]; f++)
        for (side = 0; side < 2; side++) {
            if (side)
                turned(fens[f], fen);
            else
                strcpy(fen, fens[f]);
            if (set_fen(&board, fen) != 0 || in_check(&board)) {
                printf("? %d %s\n", f, fen);
                continue;
            }
            think(&board, &lim, &res);          /* what a search needs beside its arguments */
            tt_mask = 1023;                     /* a small table, quickly cleared */
            for (depth = 2; depth <= 8; depth++)
                for (k = 0; k < 4; k++) {
                    memset(tt_table, 0, (tt_mask + 1) * 2 * sizeof *tt_table);
                    memset(pd, 0, sizeof pd);
                    memset(history, 0, sizeof history);
                    eval = evaluate(&board);
                    SET_NODES((u64)0);
                    stop = 0;
                    root_depth = depth;
                    v = search_child(eval - below[k], eval - below[k] + 1, depth, 1, 1, 0);
                    printf("U %d side %d units %d depth %d under %d: %d nodes %lu best %lx\n", f, side, nonpawn_units(b, b->side), depth, below[k], v,
                           (unsigned long)NODES(), (unsigned long)pd[1].best);
                }
        }
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("E\n");
    return 0;
}
