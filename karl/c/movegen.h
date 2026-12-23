/*
 * movegen.h -- Karl, the engine core: move generation and the legality filter.
 * Our own code, MIT licence.
 */
#ifndef KARL_MOVEGEN_H
#define KARL_MOVEGEN_H

#include "board.h"

/*
 * Check and pin information for the side to move, computed once per node. With it, the
 * legality of most moves is decided without making them (see legal() in movegen.c).
 */
typedef struct {
    int checkers;               /* number of pieces giving check: 0, 1 or 2 */
    int checker;                /* the square of the (last found) checking piece */
    int npins;
    int pin_sq[8];              /* our pieces pinned against our king ... */
    int pin_dir[8];             /* ... and the unit step from the king through them */
} CheckInfo;

void check_info_c(const Board *b, CheckInfo *ci);
int gen_pseudo(const Board *b, const CheckInfo *ci, u32 *moves);
int gen_pseudo_tactical(const Board *b, const CheckInfo *ci, u32 *moves);
int gen_pseudo_captures(const Board *b, u32 *moves);
int gen_pseudo_tactical_reference(const Board *b, u32 *moves);  /* generate()'s tactical mode, for verify_tree() */
int legal(Board *b, const CheckInfo *ci, u32 m);
/* legal() when the side to move is not in check */
int legal_not_in_check_c(Board *b, u32 m);
#ifdef KARL_ASM_LEGAL
int KARL_P6CALL legal_not_in_check_p6(Board *b, u32 m);
#endif
#if defined(KARL_ASM_LEGAL) && defined(KARL_ASM_CHECK)
int legal_not_in_check(Board *b, u32 m);
#elif defined(KARL_ASM_LEGAL)
#define legal_not_in_check legal_not_in_check_p6
#else
#define legal_not_in_check legal_not_in_check_c
#endif
int pseudo_legal(const Board *b, const CheckInfo *ci, u32 m);
int legal_by_make(Board *b, u32 m);     /* the slow reference, for self-tests */
int gen_legal(Board *b, u32 *moves);
int gen_tactical(Board *b, u32 *moves);
int gen_legal_ci(Board *b, const CheckInfo *ci, u32 *moves);    /* with the node's CheckInfo */
int gen_tactical_ci(Board *b, const CheckInfo *ci, u32 *moves);    /* legal captures, e.p. and queen promotions (quiescence) */
/* legal_filter(): the legal moves among n pseudo-legal ones for the node's CheckInfo; their count */
int legal_filter_c(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
u32 parse_uci_move(Board *b, const char *s);  /* the legal move written s (UCI), or 0 */
/* gives_check(): does legal move m check the opponent? */
int gives_check_c(Board *b, u32 m);
#if defined(KARL_ASM_CHECKS)
void KARL_P6CALL check_info_p6(const Board *b, CheckInfo *ci);
int KARL_P6CALL gives_check_p6(Board *b, u32 m);
int KARL_P6CALL legal_filter_p6(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
#endif
#if defined(KARL_ASM_CHECKS) && defined(KARL_ASM_CHECK)
void check_info(const Board *b, CheckInfo *ci);
int gives_check(Board *b, u32 m);
int legal_filter(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
#elif defined(KARL_ASM_CHECKS)
#define check_info check_info_p6
#define gives_check gives_check_p6
#define legal_filter legal_filter_p6
#else
#define check_info check_info_c
#define gives_check gives_check_c
#define legal_filter legal_filter_c
#endif

#endif
