/*
 * net.h -- Willi's evaluation by a small integer network (option Net). Our own code, MIT licence.
 */
#ifndef WILLI_NET_H
#define WILLI_NET_H

#include "board.h"

extern int eval_net;                /* option Net: the network in the place of the hand-set evaluation */
void net_init(void);                /* the tables from the weights */
void net_prepare(const Board *b);   /* before a search from b */
int net_applies(const Board *b);    /* 0: a position that keeps the hand-set evaluation */
int evaluate_net(const Board *b);   /* centipawns, from the side to move's view; only where net_applies() */

#endif
