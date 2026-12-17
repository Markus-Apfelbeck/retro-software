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
    unsigned char depth, bound, age, pad;
    u32 pad2;                       /* 16 bytes: two entries per 32-byte bucket */
} TTEntry;

typedef struct {
    u32 move;
    int score, eval, depth, bound;
} TTHit;

int tt_init(int megabytes);
void tt_clear(void);
void tt_new_search(void);
int tt_probe(const Board *b, int ply, TTHit *hit);
void tt_store(const Board *b, int ply, u32 move, int score, int eval, int depth, int bound);
void tt_store_q(const Board *b, int ply, u32 move, int score, int eval, int bound);
int tt_hashfull(void);

#endif
