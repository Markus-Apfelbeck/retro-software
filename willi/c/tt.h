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

/* WILLI_TT12: entries of 12 bytes, for the A500's program with 96 sums a view (c/net.c): 192 KB hold as many as 256 KB with entries of 16.
 * what: the depth, 63 at the most (bits 26 to 31), the bound (24, 25), the age (21 to 23), the move (0 to 20). The byte that a 68000 finds first is
 * 0 in an empty entry alone. tt_age then goes in steps of 32. */
#ifndef WILLI_TT12
#define WILLI_TT12 0
#endif
#if WILLI_TT12
typedef struct {
    u32 check, what;
    short score, eval;
} TTEntry;
#define E_MOVE(e) ((e)->what & 0x1ffffful)
#define E_DEPTH(e) ((int)((e)->what >> 26))
#define E_BOUND(e) ((int)((e)->what >> 24 & 3))
#define E_AGE(e) ((int)((e)->what >> 16 & 0xe0))
#define TT_DEEPEST 63
#define TT_NEXT_AGE(a) (((a) + 32) & 0xe0)
#else
#define E_MOVE(e) ((e)->move)
#define E_DEPTH(e) ((e)->depth)
#define E_BOUND(e) ((e)->bound)
#define E_AGE(e) ((e)->age)
#define TT_NEXT_AGE(a) (((a) + 1) & 63)
typedef struct {
    u32 check;                      /* high half of the key */
    u32 move;
    short score, eval;
    unsigned char depth, bound, age, pad;   /* 16 bytes: two entries per 32-byte bucket */
} TTEntry;                          /* (until 18 Dec 2026 a fifth word made it 20 bytes, so that a
                                     * table took 1.25 times its size; the buckets, and so every
                                     * node, are the same without it) */
#endif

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
