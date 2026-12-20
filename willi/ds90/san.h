/* san.h -- dchess: Standard Algebraic Notation (see san.c). Our own code, MIT licence. */
#ifndef DCHESS_SAN_H
#define DCHESS_SAN_H

#include "board.h"

void san_of(Board *b, u32 m, char *out);    /* the legal move m in SAN; out needs >= 10 bytes */
u32 parse_move(Board *b, const char *s);    /* a legal move typed as UCI (e2e4, e7e8q) or SAN, or 0 */

#endif
