/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * rules.h - the rules of chess, written a second time.
 *
 * A conformity test that asked the engine whether the engine's move is legal
 * would prove nothing.  This is therefore a separate implementation that shares
 * no code with the engine, and it is written for being checked by eye rather
 * than for speed: a board of 64 characters, copied for every move.  Its own
 * proof are the published move counts of the usual test positions
 * (check_rules in abi_test.c).
 */
#ifndef ABI_RULES_H
#define ABI_RULES_H

#include <stdint.h>

#define RULES_MAX_MOVES 256         /* no position has more than 218 */

typedef struct {
    char    board[64];              /* a1 = 0, h8 = 63; 0 = empty, else "PNBRQKpnbrqk" */
    uint8_t black_to_move;
    uint8_t castling;               /* RULES_CASTLE_* */
    int8_t  ep;                     /* square behind a pawn that just moved two, or -1 */
    uint16_t halfmoves;
} rules_position_t;

enum { RULES_CASTLE_WK = 1, RULES_CASTLE_WQ = 2, RULES_CASTLE_BK = 4, RULES_CASTLE_BQ = 8 };

typedef struct { uint8_t from, to; char promo; } rules_move_t;

/* 0 = fine.  Reads well-formed FENs only: the test's own, or the engine's. */
int  rules_parse(rules_position_t *p, const char *fen);
int  rules_in_check(const rules_position_t *p, int black);
int  rules_moves(const rules_position_t *p, rules_move_t *list);   /* legal moves */
void rules_make(rules_position_t *p, rules_move_t m);
uint32_t rules_perft(const rules_position_t *p, int depth);

#endif
