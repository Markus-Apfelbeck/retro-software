/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * game_task.h - a game between a person and the engine on a board.
 *
 * game_task.c knows the engine, but neither motors nor sensors nor the operating
 * system: what it needs of them is the list of functions below.  A firmware
 * fills it in; desktop.c fills it with a made-up board for a try at the desk.
 */
#ifndef GAME_TASK_H
#define GAME_TASK_H

#include "simon.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef enum { BOARD_NOTHING, BOARD_MOVE, BOARD_TAKE_BACK, BOARD_MOVE_NOW } board_event_t;

typedef struct {
    uint32_t (*now_us)(void);                  /* free-running microseconds */
    void (*pause)(void);                       /* give way to other tasks, about 1 ms */
    board_event_t (*look)(op_move_t *move);    /* what has the person done? */
    void (*drive)(const op_move_t *move);      /* move a piece; also rook and captured pawn */
    void (*restore)(const char *fen);          /* set the pieces up like this again */
    void (*show)(const char *text);
} board_t;

typedef struct {
    uint8_t  engine_side;                      /* 0 = White, 1 = Black */
    uint8_t  level;                            /* 0..20 */
    uint32_t move_ms;
} game_setup_t;

/* Plays one game to its end and returns its simon_state_t, or <0 on error.
 * `arena` is the engine's memory; nothing else is allocated. */
int game_play(const board_t *board, const game_setup_t *setup, void *arena, size_t arena_bytes);

#ifdef __cplusplus
}
#endif
#endif
