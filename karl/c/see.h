/*
 * see.h -- Karl: static exchange evaluation and threat tests. Our own code, MIT licence.
 */
#ifndef KARL_SEE_H
#define KARL_SEE_H

#include "board.h"

extern const int piece_value[8];   /* by kind, centipawns (king large, for SEE only) */

int least_attacker(const Board *b, int s, int by);
int see(Board *b, u32 m);
int see_ge(Board *b, u32 m, int t);    /* see(b, m) >= t, decided early */
/* en_prise(): is the piece on s attacked by a less valuable one, or attacked and not defended? */
int en_prise_c(Board *b, int s);
#define en_prise en_prise_c
int threatens(const Board *b, int s);

#endif
