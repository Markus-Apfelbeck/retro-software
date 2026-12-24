/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * rules.h -- the referee: the rules of chess, written a second time.
 *
 * A match is only evidence if somebody other than the players says which moves are legal
 * and how the game ended. This file therefore shares nothing with the engine under src/:
 * not the board, not the move generator, not a table. It is written to be read, not to be
 * fast; one game costs it far less than one move costs an engine.
 */
#ifndef SIMON_RULES_H
#define SIMON_RULES_H

#include <stddef.h>
#include <stdint.h>

/* Squares are 0..63, a1 = 0, b1 = 1, h8 = 63. A piece is its FEN letter, an empty square 0. */
typedef struct {
    char    sq[64];
    int     black;      /* 1 when Black is to move */
    int     castle;     /* bits: 1 K, 2 Q, 4 k, 8 q */
    int     ep;         /* the square behind a pawn that has just moved two squares, or -1 */
    int     half;       /* moves since the last capture or pawn move, in plies */
    int     full;       /* move number, starting at 1 */
} r_pos;

typedef struct { int8_t from, to; char promo; } r_move;     /* promo: 'q' 'r' 'b' 'n' or 0 */

enum { R_MAXMOVES = 256 };

typedef enum {
    R_PLAYING, R_CHECKMATE, R_STALEMATE, R_REPETITION, R_FIFTY, R_MATERIAL
} r_state;

int     r_parse(r_pos *p, const char *fen);         /* 0, or -1 when the FEN makes no sense */
void    r_fen(const r_pos *p, char out[96]);
int     r_attacked(const r_pos *p, int sq, int by_black);
int     r_in_check(const r_pos *p);
int     r_legal(const r_pos *p, r_move *out);       /* the number of legal moves */
void    r_play(r_pos *p, r_move m);                 /* m must be legal */
int     r_same(const r_pos *a, const r_pos *b);     /* the same position in the sense of article 9.2 */
int     r_dead_material(const r_pos *p);            /* no series of legal moves can give mate */

/* The state after a game: history[0..n-1] are all positions, the last one is to be judged. */
r_state r_judge(const r_pos *history, int n);
const char *r_state_name(r_state s);

int     r_from_uci(const r_pos *p, const char *text, r_move *m);    /* 1 when legal */
void    r_to_uci(r_move m, char out[6]);
void    r_to_san(const r_pos *p, r_move m, char out[12]);
uint64_t r_perft(const r_pos *p, int depth);

#define R_START "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

#endif
