/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * first_game.h - what first_game.c needs of a board.
 */
#ifndef FIRST_GAME_H
#define FIRST_GAME_H

#include "simon_pgn.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef enum { PERSON_THINKS, PERSON_MOVES, PERSON_TAKES_BACK, PERSON_WANTS_HINT } person_t;

/* The firmware writes these eight. */
uint32_t board_now_us(void);                   /* free-running microseconds             */
void     board_pause(void);                    /* let other tasks work                  */
person_t board_look(op_move_t *move);          /* what has the person done?             */
void     board_drive(const op_move_t *move);   /* move a piece, on castling the rook too */
void     board_restore(const char *fen);       /* put the pieces back like this         */
void     board_times(uint32_t white_ms, uint32_t black_ms); /* clocks, for a display    */
void     board_say(const char *what, const char *more);
void     board_record(void *unused, const char *text);      /* the game, for a file */

/* One game; the person has White.  `book` may be NULL.  Returns 0, or the
 * negative error of the call that failed. */
int first_game(void *arena, size_t arena_bytes, const void *book, size_t book_bytes,
               int level, const simon_time_control_t *control);

#ifdef __cplusplus
}
#endif

#endif
