/*
 * net.h -- Willi's evaluation by a small integer network (option Net). Our own code, MIT licence.
 */
#ifndef WILLI_NET_H
#define WILLI_NET_H

#include "board.h"

extern int eval_net;                /* option Net: the network in the place of the hand-set evaluation; -1: on, but not in this search (net_prepare()) */
extern int eval_bare_pawns;         /* option BarePawns: with Net, bare_pawns() in net.c */
void net_init(void);                /* the tables from the weights */
void net_prepare(const Board *b);   /* before a search from b */
int net_applies(const Board *b);    /* 0: a position that keeps the hand-set evaluation */
int bare_pawns(const Board *b, int v); /* the hand-set evaluation v, halved with pawns against a king alone */
/* the values of positions evaluated not long ago (net.c) */
#define NET_MEMO 2048               /* places of 8 bytes; 0x3ff8 in m68k/gen/net000.py is the mask of their offsets */
typedef struct { u32 key; short value, free; } NetMemo;
extern NetMemo net_memo[NET_MEMO];
/* With 96 sums: 32 bytes of the network's rows, their last 32 weights, and 16 products; four of them to a row of 256 bytes (net.c, net_more[]). */
typedef struct { u32 row[8]; short product[16]; } NetMore;
int evaluate_net(const Board *b);   /* centipawns, from the side to move's view; only where net_applies() */

#endif
