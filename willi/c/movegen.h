/*
 * movegen.h -- Willi, the engine core: move generation and the legality filter.
 * Our own code, MIT licence.
 */
#ifndef WILLI_MOVEGEN_H
#define WILLI_MOVEGEN_H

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

/* check_info(): the C (check_info_c) or, with ASM68K_CHECKINFO, m68k/checkinfo.s; both with
 * ASM68K_CHECK. */
void check_info_c(const Board *b, CheckInfo *ci);
#if defined(ASM68K_CHECKINFO) && defined(ASM68K_CHECK)
void check_info_68k(const Board *b, CheckInfo *ci);
void check_info(const Board *b, CheckInfo *ci);
#elif defined(ASM68K_CHECKINFO)
void check_info_68k(const Board *b, CheckInfo *ci);
#define check_info check_info_68k
#else
#define check_info check_info_c
#endif
int gen_pseudo(const Board *b, const CheckInfo *ci, u32 *moves);
int gen_pseudo_tactical(const Board *b, const CheckInfo *ci, u32 *moves);
int gen_pseudo_captures(const Board *b, u32 *moves);
int gen_pseudo_tactical_reference(const Board *b, u32 *moves);  /* generate()'s tactical mode, for verify_tree() */
int legal(Board *b, const CheckInfo *ci, u32 m);
/* legal_not_in_check(): the C or, with ASM68K_LEGALNIC, m68k/legalnic.s; both with ASM68K_CHECK. */
int legal_not_in_check_c(Board *b, u32 m);
#if defined(ASM68K_LEGALNIC) && defined(ASM68K_CHECK)
int legal_not_in_check_68k(Board *b, u32 m);
int legal_not_in_check(Board *b, u32 m);
#elif defined(ASM68K_LEGALNIC)
int legal_not_in_check_68k(Board *b, u32 m);
#define legal_not_in_check legal_not_in_check_68k
#else
#define legal_not_in_check legal_not_in_check_c
#endif
int asm68k_layout_ok(void);   /* the 68040 routines' Board offsets hold (always 1 without ASM68K) */   /* legal() when the side to move is not in check */
/* pseudo_legal(): the C (pseudo_legal_c) or, with ASM68K_PSEUDOLEG, m68k/<set>/pseudoleg.s; both with ASM68K_CHECK. */
int pseudo_legal_c(const Board *b, const CheckInfo *ci, u32 m);
#ifdef ASM68K_PSEUDOLEG
int pseudo_legal_68k(const Board *b, const CheckInfo *ci, u32 m);
#endif
#if defined(ASM68K_PSEUDOLEG) && defined(ASM68K_CHECK)
int pseudo_legal(const Board *b, const CheckInfo *ci, u32 m);
#elif defined(ASM68K_PSEUDOLEG)
#define pseudo_legal pseudo_legal_68k
#else
#define pseudo_legal pseudo_legal_c
#endif
int legal_by_make(Board *b, u32 m);     /* the slow reference, for self-tests */
int gen_legal(Board *b, u32 *moves);
int gen_tactical(Board *b, u32 *moves);
int gen_legal_ci(Board *b, const CheckInfo *ci, u32 *moves);    /* with the node's CheckInfo */
int gen_tactical_ci(Board *b, const CheckInfo *ci, u32 *moves);    /* legal captures, e.p. and queen promotions (quiescence) */
/* legal_filter(): the legal moves among n pseudo-legal ones for the node's CheckInfo, their count;
 * the C (legal_filter_c) or, with ASM68K_LEGALFILT, m68k/legalfilt.s; both with ASM68K_CHECK. */
int legal_filter_c(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
#if defined(ASM68K_LEGALFILT) && defined(ASM68K_CHECK)
int legal_filter_68k(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
int legal_filter(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
#elif defined(ASM68K_LEGALFILT)
int legal_filter_68k(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves);
#define legal_filter legal_filter_68k
#else
#define legal_filter legal_filter_c
#endif
u32 parse_uci_move(Board *b, const char *s);  /* the legal move written s (UCI), or 0 */
/* gives_check(): does legal move m check the opponent? The C (gives_check_c) or, with ASM68K,
 * m68k/givescheck.s (castling and en passant still in C); both with ASM68K_CHECK. */
int gives_check_c(Board *b, u32 m);
#if defined(ASM68K_GIVESCHECK) && defined(ASM68K_CHECK)
int gives_check(Board *b, u32 m);
#elif defined(ASM68K_GIVESCHECK)
int gives_check_68k(Board *b, u32 m);
#define gives_check gives_check_68k
#else
#define gives_check gives_check_c
#endif

#endif
