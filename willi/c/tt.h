/*
 * tt.h -- Willi: transposition table. Our own code, MIT licence.
 */
#ifndef WILLI_TT_H
#define WILLI_TT_H

#include "board.h"

#define MATE 30000
#define MATE_BOUND 29000            /* |score| >= this: a mate score */
#define INF 32000

#define TT_UPPER 1
#define TT_LOWER 2
#define TT_EXACT 3

typedef struct {
    u32 check;                      /* high half of the key */
    u32 move;
    short score, eval;
    unsigned char depth, bound, age, pad;   /* 16 bytes: two entries per 32-byte bucket */
} TTEntry;                          /* (until 18 Dec 2026 a fifth word made it 20 bytes, so that a
                                     * table took 1.25 times its size; the buckets, and so every
                                     * node, are the same without it) */

typedef struct {
    u32 move;
    int score, eval, depth, bound;
} TTHit;

int tt_init(int megabytes);
int tt_init_kb(long kilobytes);              /* the same in kilobytes (a machine below 1 MB) */
void tt_clear(void);
void tt_new_search(void);
int tt_probe(const Board *b, int ply, TTHit *hit);
void tt_store(const Board *b, int ply, u32 move, int score, int eval, int depth, int bound);
void tt_store_q(const Board *b, int ply, u32 move, int score, int eval, int bound);
int tt_hashfull(void);

/* The table itself, for m68k/qsearchtt.s, which probes and stores in place. */
extern TTEntry *tt_table;
extern u32 tt_mask;                          /* buckets - 1 */
extern int tt_age;
#ifdef ASM68K_CHECK
void tt_check_begin(void);                   /* note what tt_store_q() overwrites from here on */
void tt_check_undo(void);                    /* put it back, keeping what was stored */
int tt_check_same(void);                     /* 1: the table holds again what was stored then */
#endif

#endif
