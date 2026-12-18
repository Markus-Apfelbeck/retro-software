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
    int history2;               /* Willi II history: bounded, aged, with continuation history (on since Willi II) */
    int qs_tt;                  /* Willi II: the quiescence probes and stores the table (on since Willi II) */
    int tt_eval;                /* Willi II: a stored bound sharpens the static evaluation (off; not yet measured) */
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

void search_init(void);                      /* once at start */
extern volatile int search_stop_request;      /* set by a signal handler: stop at the next poll */
void search_clear(void);                     /* new game: history, killers, table */
void think(Board *b, const SearchLimits *lim, SearchResult *res);
int alphabeta_reference(Board *b, int alpha, int beta, int depth, int ply, u64 *nodes);
int search_fixed_nosel(Board *b, int depth, u64 *nodes, u32 *best);

#endif
