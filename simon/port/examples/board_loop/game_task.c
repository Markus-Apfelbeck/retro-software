/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * game_task.c - see game_task.h.
 */
#include "game_task.h"

/* Long enough to be worth a call, short enough for smooth motors. */
#define SLICE_US 2000

static const char *const ENDS[] = {
    "", "Checkmate", "Stalemate", "Draw by repetition", "Draw by the fifty-move rule",
    "Draw: too little material"};

/* The engine thinks; between two slices the rest of the firmware runs.  Returns
 * like op_engine_step: 1 = move in *move, <0 = error. */
static int think(const board_t *board, const game_setup_t *setup, op_move_t *move)
{
    simon_limits_t limits = {{0, 0, 0}, 0, 0, 0, 0};
    op_move_t ignored;
    int result;

    limits.base.max_millis = setup->move_ms;
    limits.base.skill = setup->level;
    result = simon_begin(&limits);
    if (result <= 0)
        return result ? result : SIMON_E_NO_MOVE;
    while ((result = op_engine_step(SLICE_US, move)) == 0) {
        board->pause();
        if (board->look(&ignored) == BOARD_MOVE_NOW)
            return simon_abort(move);
    }
    return result;
}

/* Waits for the person.  An impossible move is not played, the board is put back. */
static int listen(const board_t *board)
{
    op_move_t move;
    char fen[90];

    for (;;) {
        switch (board->look(&move)) {
        case BOARD_MOVE:
            if (simon_make_move(&move) >= 0)
                return 0;
            board->show("Not a legal move");
            break;
        case BOARD_TAKE_BACK:                   /* the engine's move and the person's own */
            if (simon_undo_move() < 0)
                continue;
            simon_undo_move();
            board->show("Taken back");
            break;
        default:
            board->pause();
            continue;
        }
        if (simon_get_fen(fen, sizeof fen) < 0)
            return SIMON_E_STATE;
        board->restore(fen);
        /* Taking back the engine's opening move makes it the engine's turn. */
        return 0;
    }
}

int game_play(const board_t *board, const game_setup_t *setup, void *arena, size_t arena_bytes)
{
    int state, result;

    simon_set_clock(board->now_us);
    result = op_engine_init(arena, arena_bytes);
    if (result < 0)
        return result;
    op_engine_new_game();

    while ((state = simon_state()) == SIMON_ONGOING) {
        op_move_t move;

        if (simon_side_to_move() != setup->engine_side) {
            result = listen(board);
            if (result < 0)
                return result;
            continue;
        }
        result = think(board, setup, &move);
        if (result < 0)
            return result;
        board->drive(&move);                    /* first: simon_info() still tells of it */
        result = simon_make_move(&move);        /* reported like the person's move: so   */
        if (result < 0)                         /* the engine sees repetitions           */
            return result;
        if (simon_in_check() == 1)
            board->show("Check");
    }
    if (state >= 0)
        board->show(ENDS[state]);
    return state;
}
