/*
 * search.h -- Willi: the search. Our own code, MIT licence.
 */
#ifndef WILLI_SEARCH_H
#define WILLI_SEARCH_H

#include "board.h"
#include "tt.h"

/*
 * Every selective technique can be switched off on its own, so that a suspected blind spot
 * can be traced to its cause (a diagnosis LEO's development asked for) and so that the
 * search-correctness gate can run the search with no selectivity at all.
 */
typedef struct {
    int tt, pvs, aspiration, nullmove, verify, rfp, futility, lmr, see_qs, delta, check_ext;
    int threat_policy;          /* the threat-aware exemptions of search.c §"Threat policy" */
    int iid;
    int threat_moves;           /* FTHR: no LMR for a quiet move that threatens a winning capture (off) */
    int safe_checks;            /* FCXS: extend a check only if the checker cannot be won (off) */
    int lmp;                    /* Willi II: late-move (move-count) pruning near the leaves */
    int history2;               /* Willi II history: bounded, aged (both profiles); see cont_hist */
    int qs_tt;                  /* Willi II: the quiescence probes and stores the table (full profile) */
    int tt_eval;                /* Willi II: a stored bound sharpens the static evaluation (off; not yet measured) */
    int cont_hist;              /* Willi II full: History2's continuation history (needs WILLI_CONTHIST) */
    int stronger_reductions;    /* Willi II: LMR table with divisor 2.0, adaptive null-move R (off: Willi I's) */
    int deep_rfp;               /* Willi II: reverse futility to 6 plies at 80 cp, en prise counted as lost */
    int lazy_eval;              /* Willi III full: the evaluation without the mobility scan when far outside the window */
    int partial_root;           /* Willi II.1 light, III.1: a stopped iteration's best root move, where one was searched to the end */
    int gated_verify;           /* verify a null cut-off only at depth >= 8 or with at most a rook of non-pawn material,
                                 * and pass only where the table holds no upper bound below beta (Willi III.2 full) */
    int graded_threats;         /* a piece en prise no longer switches futility, late-move pruning and one ply of reduction off
                                 * for the quiet moves that do not answer the threat (Willi II.3 light, a default of the A500 program) */
    int razoring;               /* the quiescence decides far below alpha within two plies of the horizon (Willi II.4 light, as above) */
    int time_bank;              /* a fixed time a move is an average: clear moves save, hard ones spend (off) */
    int net_margins;            /* the pruning constants fitted with the network's evaluation (tune.h; off) */
} SearchOptions;

typedef struct {
    int max_depth;              /* 0: unlimited (until time) */
    long movetime_ms;           /* fixed time per move, or 0 */
    long soft_ms, hard_ms;      /* from the clock, or 0 */
    u64 max_nodes;              /* 0: unlimited */
    int quiet;                  /* no UCI info lines */
} SearchLimits;

typedef struct {
    u32 best, ponder;
    int score, depth, seldepth;
    u64 nodes;
    long ms;
} SearchResult;

extern SearchOptions search_options;
extern char *search_stack_floor;             /* the lowest address of a search frame, 0: none (search.c) */
extern char *search_stack_low;               /* the same for the quiescence, below it */
#ifndef SEARCH_QUIET                    /* how far below: here for every program with 96 KB of stack, in C and assembly; a test may name another */
#define SEARCH_QUIET (18L * 1024)
#endif
extern int lazy_margin;                      /* LazyEval's margin in centipawns (UCI LazyMargin) */

/* Every option of a profile at once (config.h: WILLI_PROFILE_I, _LIGHT, _FULL); -1 for an
 * unknown name. The continuation history is on in the full profile only where the build has
 * its table (WILLI_CONTHIST). */
int profile_by_name(const char *name);
void search_set_profile(int profile);
extern int search_profile;                   /* the last profile set (the build's at start) */

void search_init(void);                      /* once at start */
#ifdef WILLI_READS_WHILE_THINKING   /* a UCI program that hears "stop" (uci/uci.c) */
void uci_poll(void);
#endif
extern volatile int search_stop_request;      /* set by a signal handler: stop at the next poll */
void search_clear(void);                     /* new game: history, killers, table */
void think(Board *b, const SearchLimits *lim, SearchResult *res);
int alphabeta_reference(Board *b, int alpha, int beta, int depth, int ply, u64 *nodes);
int search_fixed_nosel(Board *b, int depth, u64 *nodes, u32 *best);

#endif
