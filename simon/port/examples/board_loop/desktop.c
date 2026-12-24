/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * desktop.c - the game loop at the desk, with a made-up board and clock.
 *
 * The clock moves by 40 us whenever it is read and by 1 ms in every pause, so
 * the run is the same each time and takes no waiting.  The "person" plays any
 * legal move, tries a wrong one now and then, takes back once and gets
 * impatient once.  Checks what a firmware relies on: that the loop gives way
 * often enough and that the game comes to an end.
 */
#if !defined(ARDUINO) && !defined(ESP_PLATFORM)
#include <stdio.h>
#include "game_task.h"

static uint32_t now, last_pause, longest, pauses, dice = 7, looks;
static int moves, taken_back, hurried;
enum { ENGINE_SIDE = 0 };                       /* White */

static uint32_t now_us(void) { return now += 40; }

static void pause_1ms(void)
{
    if (now - last_pause > longest)
        longest = now - last_pause;
    now += 1000;
    last_pause = now;
    pauses++;
}

static board_event_t look(op_move_t *move)
{
    static const op_move_t WRONG = {"a1", "h7", 0};
    op_move_t list[218];
    int n = simon_legal_moves(NULL, list, 218);

    looks++;
    if (simon_side_to_move() == ENGINE_SIDE) {  /* it is thinking */
        if (moves == 6 && !hurried && looks % 50 == 0) { hurried = 1; return BOARD_MOVE_NOW; }
        return BOARD_NOTHING;
    }
    if (looks % 3)                              /* the person thinks as well */
        return BOARD_NOTHING;
    if (moves == 9 && !taken_back) { taken_back = 1; return BOARD_TAKE_BACK; }
    dice = dice * 1664525u + 1013904223u;
    if (dice >> 28 == 0) { *move = WRONG; return BOARD_MOVE; }
    *move = list[(dice >> 8) % (unsigned)n];
    printf("  person %s%s", move->from, move->to);
    moves++;
    return BOARD_MOVE;
}

static void drive(const op_move_t *m)
{
    simon_info_t info;
    simon_info(&info);
    printf("%s  engine %s%s%c  depth %d, %d\n", moves ? "" : "               ", m->from, m->to,
           m->promo ? m->promo : ' ', info.depth, (int)info.score_cp);
}

static void restore(const char *fen) { printf("  board back to %s\n", fen); }
static void show(const char *text) { printf("  [%s]\n", text); }

int main(void)
{
    static const board_t BOARD = {now_us, pause_1ms, look, drive, restore, show};
    static const game_setup_t SETUP = {ENGINE_SIDE, 20, 300};
    static unsigned char arena[108 * 1024];
    int state = game_play(&BOARD, &SETUP, arena, sizeof arena);

    printf("%s: %d moves by the person, %u pauses, longest time between two: %u us\n",
           op_engine_name(), moves, (unsigned)pauses, (unsigned)longest);
    /* At most the end of one slice, an immediate answer and the next slice. */
    return state <= SIMON_ONGOING || longest > 4500 || !taken_back || !hurried;
}
#endif
