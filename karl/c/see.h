/*
 * see.h -- Karl: static exchange evaluation and threat tests. Our own code, MIT licence.
 */
#ifndef KARL_SEE_H
#define KARL_SEE_H

#include "asm.h"
#include "board.h"

extern const int piece_value[8];   /* by kind, centipawns (king large, for SEE only) */

int least_attacker(const Board *b, int s, int by);
int see(Board *b, u32 m);
/* see_ge(): see(b, m) >= t, decided early */
#if defined(KARL_ASM_SEEGE) && !defined(KARL_ASM_CHECK)
int KARL_P6CALL see_ge_p6(Board *b, u32 m, int t);
#define see_ge see_ge_p6
#else
int see_ge(Board *b, u32 m, int t);
#endif
/* en_prise(): is the piece on s attacked by a less valuable one, or attacked and not defended? */
int en_prise_c(Board *b, int s);
#if defined(KARL_ASM_ENPRISE) && defined(KARL_ASM_CHECK)
int en_prise(Board *b, int s);
#elif defined(KARL_ASM_ENPRISE)
int KARL_P6CALL en_prise_p6(Board *b, int s);
#define en_prise en_prise_p6
#else
#define en_prise en_prise_c
#endif
int threatens(const Board *b, int s);

#endif
