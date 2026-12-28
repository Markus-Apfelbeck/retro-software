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
 * A piece is en prise if an enemy worth less attacks it, or any enemy and no man of ours defends it: a screen, no exchange.
 * pieces_en_prise(): the squares of the knights, bishops, rooks and queens of side us that are, in the order of the piece
 * list, their count returned; best_en_prise(): the value of the most valuable one, or 0. The C or, with ASM68K, the
 * routines of m68k/<set>/enprise.s; with EN_PRISE_CHECK or ASM68K_CHECK each answer is compared with en_prise_c(), which
 * asks the same of one piece in the plain way.
 */
int en_prise_c(Board *b, int s);
int pieces_en_prise_c(Board *b, int us, int *squares);
int best_en_prise_c(Board *b, int us);
#ifdef ASM68K_ENPRISE
int pieces_en_prise_68k(Board *b, int us, int *squares);
int best_en_prise_68k(Board *b, int us);
#endif
#if defined(EN_PRISE_CHECK) || (defined(ASM68K_CHECK) && defined(ASM68K_ENPRISE))
int pieces_en_prise(Board *b, int us, int *squares);
int best_en_prise(Board *b, int us);
#elif defined(ASM68K_ENPRISE)
#define pieces_en_prise pieces_en_prise_68k
#define best_en_prise best_en_prise_68k
#else
#define pieces_en_prise pieces_en_prise_c
#define best_en_prise best_en_prise_c
#endif
int threatens(const Board *b, int s);
#if defined(ASM68K_SEEGE) && !defined(ASM68K_CHECK)
int see_ge_scan_68k(Board *b, u32 m, int t);
#endif

#endif
