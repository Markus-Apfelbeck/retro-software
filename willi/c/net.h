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
#ifndef NET_MEMO
#define NET_MEMO 6144               /* places of 6 bytes on the 68000, 36 KB: m68k/gen/native000.py memo_place() */
#endif
#if NET_MEMO != 6144 && defined(ASM68K)
#error "m68k/gen/net000.py and native000.py have the offsets of 6,144 places written in"
#endif
/* The place of a position, by its lower key: bits 1 to 12, but for the quarter of the positions without the bits 13 and 14, which have the last third
 * for themselves, by bits 1 to 11. Any other size is a power of two. */
#if NET_MEMO == 6144
#define NET_MEMO_AT(key) ((key) & 0x6000 ? (key) >> 1 & 4095 : 4096 + ((key) >> 1 & 2047))
#else
#define NET_MEMO_AT(key) ((key) >> 1 & (NET_MEMO - 1))
#endif
typedef struct { u32 key; short value; } NetMemo;
extern NetMemo net_memo[NET_MEMO];
/* With 96 sums: 32 bytes of the network's rows, their last 32 weights, and 16 products; four of them to a row of 256 bytes (net.c, net_more[]). */
typedef struct { u32 row[8]; short product[16]; } NetMore;
int evaluate_net(const Board *b);   /* centipawns, from the side to move's view; only where net_applies() */

#endif
