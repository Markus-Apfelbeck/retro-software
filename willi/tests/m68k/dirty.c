/*
 * dirty.c -- the 68000's routines called with dirty registers.
 *
 * A C caller mostly leaves small numbers in its registers, and the routines beside their C (-DASM68K_CHECK) are called by C.
 * A routine that loads half a register and uses the whole passes there and fails in a search written by hand: gen_evasions_68k() once
 * took a square off the board for a capture that way. Here each routine with a C entry is called with several patterns in all
 * registers but the one that holds its address. It has to give the answer and leave the lists it leaves with zeros, keep the registers
 * that are the caller's, and leave the board as it was. Whether the answer with zeros is right is the business of the check build.
 * The positions are double checks built by hand and those of random games with more checks than chance gives. A routine that the tree does not have is left out,
 * so the file can be built with an older tree. The last lines name each routine with its calls, and count the positions.
 *
 *   dirty GAMES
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
#include "tt.h"
#include "a500_options.h"

/* The routines by name alone: one test for all of them, whatever their arguments. */
#define ROUTINES(X) \
    X(attacked) X(check_info) X(gen_full) X(gen_captures) X(gen_quiets) X(gen_evasions) X(legal_filter) X(legal_not_in_check) \
    X(pseudo_legal) X(gives_check) X(see_ge_scan) X(see_attacker) X(pieces_en_prise) X(best_en_prise) X(pick_stable) X(sort_stable) \
    X(pick_captures) X(pick_quiets) X(prune_quiets) X(keep_undropped) X(pawn_fill) X(mobility_scan) X(evaluate) X(qsearch) \
    X(qsearch_tt) X(search) X(make_move) X(unmake_move)
#define DECLARE(name) extern char r_##name[] __asm__("_" #name "_68k") __attribute__((weak));
ROUTINES(DECLARE)
#define NUMBER(name) N_##name,
enum { ROUTINES(NUMBER) N_ROUTINES };
#define ENTRY(name) { #name, r_##name, 0 },
static struct { const char *name; void *at; unsigned long calls; } routine[] = { ROUTINES(ENTRY) { 0, 0, 0 } };

/* dirty_call(routine, pattern, eight arguments): d0 back; dirty_kept is set if a register of the caller came back changed */
#define ARGS 8
long dirty_call(void *at, unsigned long pattern, const long *args);
unsigned long dirty_kept;
__asm__(
"	.text\n	.even\n	.globl _dirty_call\n"
"_dirty_call:\n"
"	movem.l %d2-%d7/%a2-%a6,-(%sp)\n"
"	move.l 48(%sp),%a0\n	move.l 52(%sp),%d0\n	move.l 56(%sp),%a1\n	lea 32(%a1),%a1\n"
"	move.l -(%a1),-(%sp)\n	move.l -(%a1),-(%sp)\n	move.l -(%a1),-(%sp)\n	move.l -(%a1),-(%sp)\n"
"	move.l -(%a1),-(%sp)\n	move.l -(%a1),-(%sp)\n	move.l -(%a1),-(%sp)\n	move.l -(%a1),-(%sp)\n"
"	move.l %d0,%d1\n	move.l %d0,%d2\n	move.l %d0,%d3\n	move.l %d0,%d4\n	move.l %d0,%d5\n	move.l %d0,%d6\n	move.l %d0,%d7\n"
"	move.l %d0,%a1\n	move.l %d0,%a2\n	move.l %d0,%a3\n	move.l %d0,%a4\n	move.l %d0,%a5\n	move.l %d0,%a6\n"
"	jsr (%a0)\n"
"	lea 32(%sp),%sp\n	move.l 52(%sp),%d1\n"
"	cmp.l %d1,%d2\n	jne 1f\n	cmp.l %d1,%d3\n	jne 1f\n	cmp.l %d1,%d4\n	jne 1f\n	cmp.l %d1,%d5\n	jne 1f\n"
"	cmp.l %d1,%d6\n	jne 1f\n	cmp.l %d1,%d7\n	jne 1f\n	cmp.l %a2,%d1\n	jne 1f\n	cmp.l %a3,%d1\n	jne 1f\n"
"	cmp.l %a4,%d1\n	jne 1f\n	cmp.l %a5,%d1\n	jne 1f\n	cmp.l %a6,%d1\n	jeq 2f\n"
"1:	addq.l #1,_dirty_kept\n"
"2:	movem.l (%sp)+,%d2-%d7/%a2-%a6\n	rts\n");

static const unsigned long patterns[] = { 0, 0xffffffffUL, 0xa5a5a5a5UL, 0x5a5a5a5aUL, 0x00800080UL, 0x7fff8000UL };
#define PATTERNS (int)(sizeof patterns / sizeof patterns[0])

static unsigned long rng = 2463534242UL;
static unsigned long positions, checked, doubles, promotions, castlings;
static Board board, before;
static int hist[16][128];

/* What the routines write: a list with its scores behind it, as the search keeps them, a list from the top down, some numbers */
typedef struct { u32 moves[MAX_MOVES]; int scores[MAX_MOVES]; u32 aside[MAX_MOVES]; long more[256]; } Lists;
static Lists given, work, first;

/* Marsaglia's xorshift, 32 bits */
static unsigned rnd(unsigned n)
{
    rng ^= (rng << 13) & 0xffffffffUL;
    rng ^= rng >> 17;
    rng ^= (rng << 5) & 0xffffffffUL;
    return (unsigned)((rng >> 8) % n);
}

/* Is the board another one than `was`? The slot of an empty square may hold what a move left there, and with WILLI_LATE_SUMS
 * the two sums are what the evaluation counted last (board.h). */
static int changed(Board *was)
{
    int s;
    for (s = 0; s < 128; s++)
        if (SQUARES(&board)[s] == EMPTY || (s & 0x88))
            board.pidx[s] = was->pidx[s] = 0;
#if WILLI_LATE_SUMS
    was->psq_mg = board.psq_mg;
    was->psq_eg = board.psq_eg;
#endif
    return memcmp(&board, was, offsetof(Board, hist)) != 0;
}

static void differ(int r, unsigned long pattern, const char *what)
{
    char fen[100];
    get_fen(&before, fen);
    printf("dirty: %s with %08lx in the registers: %s, %s\n", routine[r].name, pattern, what, fen);
    exit(1);
}

enum { WHOLE, TRUTH, NOTHING };             /* the answer counts as a number, as yes or no, or the routine has none */

/* Routine r with zeros and with every pattern. Unless `bare`, the board goes in front of the arguments a. fresh: the engine's tables
 * are emptied before. */
#define FRESH 1
#define BARE 2
static void ask(int r, int answer, int how, long a, long b, long c, long d, long e, long f, long g)
{
    long args[ARGS], n0 = 0, n;
    int i;
    if (!routine[r].at)
        return;
    routine[r].calls++;
    args[0] = (long)&board, args[1] = a, args[2] = b, args[3] = c, args[4] = d, args[5] = e, args[6] = f, args[7] = g;
    if (how & BARE)
        memmove(args, args + 1, (ARGS - 1) * sizeof args[0]);
    for (i = 0; i < PATTERNS; i++) {
        memcpy(&work, &given, sizeof work);
        if (how & FRESH) {
            search_clear();
            net_init();
        }
        dirty_kept = 0;
        n = dirty_call(routine[r].at, patterns[i], args);
        n = answer == NOTHING ? 0 : answer == TRUTH ? n != 0 : n;
        if (dirty_kept)
            differ(r, patterns[i], "a register of the caller came back changed");
        if (changed(&before))
            differ(r, patterns[i], "the board came back changed");
        if (i == 0)
            n0 = n, memcpy(&first, &work, sizeof work);
        else if (n != n0)
            differ(r, patterns[i], "another answer");
        else if (memcmp(&first, &work, sizeof work))
            differ(r, patterns[i], "another list");
    }
}

#define L(x) ((long)(x))

/* The quiet moves of the list, without under-promotions, as the quiet stage hands them on; how many */
static int quiets_only(u32 *moves, int n)
{
    int i, k = 0;
    for (i = 0; i < n; i++)
        if (!(M_FLAGS(moves[i]) & F_CAPTURE) && !M_PROMO(moves[i]))
            moves[k++] = moves[i];
    for (i = k; i < n; i++)
        moves[i] = 0;
    return k;
}

static void position(int searches)
{
    static u32 moves[MAX_MOVES], tried[4];
    static CheckInfo ci;
    static struct { int n; int sq[16]; u32 nullthreat; int known; } threats;       /* search.c, Threats */
    static Board after;
    int i, n, k, us = board.side;
    memcpy(&before, &board, sizeof board);
    changed(&before);
    memset(&given, 0, sizeof given);
    check_info(&board, &ci);
    positions++;
    checked += ci.checkers > 0;
    doubles += ci.checkers > 1;
    n = gen_legal(&board, moves);
    for (i = 0; i < 4; i++)
        tried[i] = n ? moves[rnd((unsigned)n)] : 0;
    threats.known = 1;
    threats.nullthreat = 0;
    threats.n = 0;
    if (routine[N_pieces_en_prise].at) {
        long args[ARGS];
        memset(args, 0, sizeof args);
        args[0] = L(&board), args[1] = us, args[2] = L(threats.sq);
        threats.n = (int)dirty_call(routine[N_pieces_en_prise].at, 0, args);
    }

    ask(N_check_info, NOTHING, 0, L(work.more), 0, 0, 0, 0, 0, 0);
    ask(N_gen_full, WHOLE, 0, L(work.moves), 0, 0, 0, 0, 0, 0);
    ask(N_gen_captures, WHOLE, 0, L(work.moves), 0, 0, 0, 0, 0, 0);
    ask(ci.checkers ? N_gen_evasions : N_gen_quiets, WHOLE, 0, L(&ci), L(work.moves), L(tried), L(hist), 0, 0, 0);
    for (i = 0; i < 2; i++) {
        ask(N_pieces_en_prise, WHOLE, 0, i, L(work.more), 0, 0, 0, 0, 0);
        ask(N_best_en_prise, WHOLE, 0, i, 0, 0, 0, 0, 0, 0);
        ask(N_attacked, TRUTH, 0, L(rnd(8) * 16 + rnd(8)), i, 0, 0, 0, 0, 0);
        ask(N_see_attacker, WHOLE, 0, L(rnd(8) * 16 + rnd(8)), i, L(work.more), 0, 0, 0, 0);
    }
    ask(N_mobility_scan, NOTHING, 0, L(work.more), L(work.more + 100), 0, 0, 0, 0, 0);
    ask(N_pawn_fill, NOTHING, 0, L(work.more), 0, 0, 0, 0, 0, 0);

    /* the filters, on a list with scores: many of them equal, so that a sort has to keep an order */
    k = gen_pseudo(&board, &ci, given.moves);
    ask(N_legal_filter, WHOLE, 0, L(&ci), L(work.moves), k, L(work.moves), 0, 0, 0);
    if (n)
        memcpy(given.moves, moves, (size_t)n * sizeof(u32));
    for (i = 0; i < n; i++)
        given.scores[i] = (int)rnd(n) * 40 - 300;
    if (!ci.checkers)
        ask(N_pick_quiets, WHOLE, 0, L(work.moves), L(work.scores), n, L(tried), L(work.aside + MAX_MOVES - 1), L(work.more), L(hist));
    k = quiets_only(given.moves, n);
    if (!ci.checkers && k > 0) {
        ask(N_prune_quiets, WHOLE, 0, L(work.moves), L(work.scores), k, L(&threats), 0, 0, 0);
        ask(N_prune_quiets, WHOLE, 0, L(work.moves), L(work.scores), k, L(&threats), 1, 0, 0);
        ask(N_keep_undropped, WHOLE, 0, L(work.moves), k, L(&threats), 0, 0, 0, 0);
    }
    k = 2 + (int)rnd(rnd(2) ? 40 : MAX_MOVES - 2);          /* short lists and long ones, which are sorted another way */
    for (i = 0; i < k; i++)
        given.moves[i] = (u32)i + 1, given.scores[i] = (int)rnd((unsigned)k) * 40 - 300;
    ask(N_sort_stable, NOTHING, BARE, L(work.moves), L(work.scores), k, 0, 0, 0, 0);
    ask(N_pick_stable, NOTHING, BARE, L(work.moves), L(work.scores), k, (long)rnd((unsigned)k), 0, 0, 0);
    memset(given.moves, 0, sizeof given.moves);
    k = gen_pseudo_captures(&board, given.moves);
    if (!ci.checkers && k)
        ask(N_pick_captures, WHOLE, 0, L(work.moves), L(work.scores), k, tried[0], L(work.aside), L(work.more), 0);

    for (i = 0; i < n; i++) {
        long m = L(moves[i]);
        int p;
        promotions += M_PROMO(moves[i]) != 0;
        castlings += (M_FLAGS(moves[i]) & F_CASTLE) != 0;
        ask(N_gives_check, TRUTH, 0, m, 0, 0, 0, 0, 0, 0);
        ask(N_pseudo_legal, TRUTH, 0, L(&ci), m, 0, 0, 0, 0, 0);
        if (!ci.checkers)
            ask(N_legal_not_in_check, TRUTH, 0, m, 0, 0, 0, 0, 0, 0);
        if ((M_FLAGS(moves[i]) & F_CAPTURE) && !(M_FLAGS(moves[i]) & F_EP) && !M_PROMO(moves[i]))
            ask(N_see_ge_scan, TRUTH, 0, m, L((int)rnd(5) * 100 - 200), 0, 0, 0, 0, 0);
        routine[N_make_move].calls++;
        routine[N_unmake_move].calls++;
        for (p = 0; p < PATTERNS; p++) {
            long args[ARGS];
            memset(args, 0, sizeof args);
            args[0] = L(&board), args[1] = m;
            dirty_kept = 0;
            dirty_call(routine[N_make_move].at, patterns[p], args);
            if (p == 0)
                memcpy(&after, &board, offsetof(Board, hist));
            if (dirty_kept || changed(&after))
                differ(N_make_move, patterns[p], "another board, or a register of the caller");
            dirty_call(routine[N_unmake_move].at, patterns[p], args);
            if (dirty_kept || changed(&before))
                differ(N_unmake_move, patterns[p], "another board, or a register of the caller");
        }
    }
    if (searches && n) {                    /* the engine's own state first: think() sets it for this board */
        SearchLimits lim;
        SearchResult res;
        int check = ci.checkers != 0;
        memset(&lim, 0, sizeof lim);
        lim.quiet = 1;
        lim.max_depth = 1;
        think(&board, &lim, &res);
        ask(N_evaluate, WHOLE, FRESH, 0, 0, 0, 0, 0, 0, 0);
        ask(N_qsearch_tt, WHOLE, FRESH | BARE, res.score - 50, res.score + 50, 1, check, 0, 0, 0);
        ask(N_qsearch, WHOLE, FRESH | BARE, res.score - 50, res.score + 50, 1, check, 0, 0, 0);
        ask(N_search, WHOLE, FRESH | BARE, res.score, res.score + 1, 3, 1, 256, check, 0);
        ask(N_search, WHOLE, FRESH | BARE, res.score - 30, res.score + 30, 3, 1, 256, check, 0);
    }
}

/* Two pieces give check: only the king may move, a way of its own in gen_evasions(), which random games hardly ever reach. */
static const char *const double_checks[] = {
    /* rook and bishop; then the colours changed */
    "r3k2r/ppp2ppp/8/1B6/8/8/PPP2PPP/4R1K1 b kq - 0 1", "4r1k1/ppp2ppp/8/8/1b6/8/PPP2PPP/R3K2R w KQ - 0 1",
    /* rook and knight; then the colours changed */
    "r2qk2r/ppp2ppp/5N2/3p4/8/8/PPP2PPP/4R1K1 b kq - 0 1", "4r1k1/ppp2ppp/8/8/3P4/5n2/PPP2PPP/R2QK2R w KQ - 0 1",
    /* bishop and knight, which a pawn could take; then the colours changed */
    "3q1r1k/pp5p/6N1/3p4/8/8/PBP2PPP/4R1K1 b - - 0 1", "4r1k1/pbp2ppp/8/8/3P4/6n1/PP5P/3Q1R1K w - - 0 1",
    /* rook and pawn, mate; then the colours changed */
    "r1bqkb1r/pppP1ppp/8/8/8/8/PPP2PPP/R1BQR1K1 b kq - 0 1", "r1bqr1k1/ppp2ppp/8/8/8/8/PPPp1PPP/R1BQKB1R w KQ - 0 1",
    /* bishop and pawn; then the colours changed */
    "rnbq3r/ppp3pp/4kn2/3P4/6B1/8/PPP2PPP/R2Q2K1 b - - 0 1", "r2q2k1/ppp2ppp/8/6b1/3p4/4KN2/PPP3PP/RNBQ3R w - - 0 1",
    /* rook and pawn, which could be taken en passant; then the colours changed */
    "4r1k1/pp3ppp/8/2Pp4/4K3/8/PP3PPP/R7 w - d6 0 2", "r7/pp3ppp/8/4k3/2pP4/8/PP3PPP/4R1K1 b - - 0 2",
    /* rook and knight, with a promotion at hand; then the colours changed */
    "r3r1k1/1P3ppp/8/8/8/5n2/PPP2P1P/R3K2R w KQ - 0 1", "r3k2r/ppp2p1p/5N2/8/8/8/1p3PPP/R3R1K1 b kq - 0 1"
};
#define DOUBLE_CHECKS (int)(sizeof double_checks / sizeof double_checks[0])

/* The search without the network (net_prepare(): one side far ahead), and the end games that keep the hand-set evaluation. */
static const char *const without_net[] = {
    "r3k2r/pppq1ppp/2n2n2/4p3/4P3/8/PP4PP/4K3 w kq - 0 1", "4k3/pp4pp/8/4p3/4P3/2N2N2/PPPQ1PPP/R3K2R b KQ - 0 1",
    "3qkr2/p7/8/8/8/2r5/1P6/4K3 w - - 0 1", "4k3/1p6/2R5/8/8/8/P7/3QKR2 b - - 0 1",
    "8/8/8/4k3/8/8/4K3/3QR3 b - - 0 1", "8/8/3k4/8/2K5/8/3rq3/8 w - - 0 1",
    "8/5pp1/4k2p/1p6/1P2K2P/5PP1/8/8 w - - 0 1", "8/1P6/4k3/8/8/4K3/6p1/8 b - - 0 1"
};
#define WITHOUT_NET (int)(sizeof without_net / sizeof without_net[0])

int main(int argc, char **argv)
{
    static const char *const starts[] = {
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
        "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
        "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
        "2R3k1/5b2/8/3pPp2/3P1p2/7P/1r4P1/5K2 b - - 24 61",
        "3qk2r/8/8/3Q4/8/8/8/R3K1q1 w k - 0 1",
        "8/2p2k2/3p4/1P6/2P1p3/5P2/4K3/8 w - - 0 1"
    };
    int games = argc > 1 ? atoi(argv[1]) : 7, plies = argc > 2 ? atoi(argv[2]) : 40, g, ply, n, i, off = 0;
    u32 moves[MAX_MOVES];
    init_tables();
    a500_options(1);                        /* those of amiga/a500.c (options.py) */
    eval_init();
    search_init();
    tt_init_kb(32);                         /* small: it is emptied before every search */
    for (g = 0; g < DOUBLE_CHECKS; g++) {
        set_fen(&board, double_checks[g]);
        position(1);
    }
    if (doubles != DOUBLE_CHECKS) {
        printf("dirty: %lu of the %d positions with a double check are none\n", DOUBLE_CHECKS - doubles, DOUBLE_CHECKS);
        return 1;
    }
    for (g = 0; g < WITHOUT_NET; g++) {
        set_fen(&board, without_net[g]);
        position(1);
        off += eval_net < 0;
    }
    if (off < 4) {
        printf("dirty: only %d searches ran without the network\n", off);
        return 1;
    }
    for (g = 0; g < games; g++) {
        set_fen(&board, starts[g % 7]);
        for (i = 0; i < 16 * 128; i++)
            hist[i >> 7][i & 127] = (int)rnd(4000) - 2000;
        for (ply = 0; ply < plies; ply++) {
            position(ply % 8 == 0);
            n = gen_legal(&board, moves);
            if (!n)
                break;
            for (i = 0; i < 6; i++) {
                u32 m = moves[rnd((unsigned)n)];
                if (i == 5 || gives_check_c(&board, m)) {
                    make_move(&board, m);
                    break;
                }
            }
        }
    }
    for (i = 0; i < N_ROUTINES; i++)
        if (routine[i].at)
            printf("dirty: %s, %lu calls\n", routine[i].name, routine[i].calls);
        else
            printf("dirty: %s, not in this tree\n", routine[i].name);
    printf("dirty: %lu positions, %lu in check, %lu in double check, %lu promotions, %lu castlings: all equal\n",
           positions, checked, doubles, promotions, castlings);
    if (a500_options(0)) {
        printf("dirty: an option of amiga/a500.c is no longer on\n");
        return 1;
    }
    return 0;
}
