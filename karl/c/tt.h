/*
 * tt.h -- Karl: transposition table. Our own code, MIT licence.
 */
#ifndef KARL_TT_H
#define KARL_TT_H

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

/* The table, its number of buckets less 1 and the age of its new entries, for tt_touch() and p6/qsearch.S. */
extern TTEntry *tt_table;
extern u32 tt_mask;
extern int tt_age;

/*
 * tt_touch(): the bucket of the position on the board will be wanted soon. A search finds it in no cache almost every
 * time, and a Pentium Pro then waits some 40 clocks. It has no instruction to fetch a line in advance, and a load
 * would hold up everything behind it once the reorder buffer is full. A store waits in the store buffer instead: this
 * one writes the 0 that 'pad' always holds, so the table stays the same. The price is a line that goes back to
 * memory although nothing in it has changed.
 */
#define tt_touch(b) ((void)(*(volatile unsigned char *)&tt_table[((b)->key_lo & tt_mask) * 2].pad = 0))

/* 0: as asked; 1: a smaller table, the largest that there was memory for; -1: none at all */
int tt_init(int megabytes);
int tt_init_kb(long kilobytes);              /* the same in kilobytes (a machine below 1 MB) */
void tt_clear(void);
void tt_new_search(void);
int tt_probe(const Board *b, int ply, TTHit *hit);
void tt_store(const Board *b, int ply, u32 move, int score, int eval, int depth, int bound);
void tt_store_q(const Board *b, int ply, u32 move, int score, int eval, int bound);
int tt_hashfull(void);

#endif
