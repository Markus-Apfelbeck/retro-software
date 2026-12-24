/*
 * see.h -- Willi: static exchange evaluation and threat tests. Our own code, MIT licence.
 */
#ifndef WILLI_SEE_H
#define WILLI_SEE_H

#include "board.h"

extern const int piece_value[8];   /* by kind, centipawns (king large, for SEE only) */

int least_attacker(const Board *b, int s, int by);
int see(Board *b, u32 m);
int see_ge(Board *b, u32 m, int t);    /* see(b, m) >= t, decided early */
/*
 * en_prise(): the C (en_prise_c) or, on the NeXT built with ASM68K, the hand-written 68040
 * routine of m68k/enprise.s. With ASM68K_CHECK as well, en_prise() runs both
 * on every call and aborts on a difference: the equivalence test of the routine.
 */
int en_prise_c(Board *b, int s);
#if defined(ASM68K_ENPRISE) && !defined(ASM68K_CHECK)
int en_prise_68k(Board *b, int s);
#define en_prise en_prise_68k
#elif defined(ASM68K_ENPRISE) && defined(ASM68K_CHECK)
int en_prise(Board *b, int s);
#else
#define en_prise en_prise_c
#endif
int threatens(const Board *b, int s);
#if defined(ASM68K_SEEGE) && !defined(ASM68K_CHECK)
int see_ge_scan_68k(Board *b, u32 m, int t);
#endif

#endif
