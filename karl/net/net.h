/*
 * net.h -- Karl's experiment: a network of 16 sums in evaluate()'s place (KARL_NET; off by default). Our own code, MIT licence.
 */
#ifndef KARL_NET_H
#define KARL_NET_H

#include "board.h"

int evaluate_net(const Board *b);           /* centipawns, from the side to move's view */
void net_refresh(const Board *b);           /* the sums of the position on the board, from nothing */
int KARL_P6CALL own_evaluation(const Board *b); /* Karl's, for the positions that keep it */
int net_out_c(const Board *b);              /* the network alone; the sums must be there */
void KARL_P6CALL net_step_c(const Board *b);    /* the sums after the last move (or pass) from those before it */
#ifdef KARL_ASM_NET
int KARL_P6CALL net_out_p6(const Board *b);     /* evaluate_net() */
void KARL_P6CALL net_step_p6(const Board *b);
#endif

#endif
