/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * desktop.c - first_game.c at the desk.  The time is made up: each look at the
 * counter and each pause move it on, so every run is the same.
 *
 *     first_game [level]
 */
#if !defined(ARDUINO) && !defined(ESP_PLATFORM)
#include <stdio.h>
#include <stdlib.h>
#include "first_game.h"
#include "simon_book_data.h"

extern unsigned person_hints, person_backs, person_errors;
static uint32_t now;

uint32_t board_now_us(void) { return now += 100; }
void board_pause(void) { now += 1000; }

int main(int argc, char **argv)
{
    static const simon_time_control_t FIVE_MINUTES =
        { { { 300000, 3000, 0 } }, SIMON_TIME_INCREMENT };
    static unsigned char arena[108 * 1024];
    int level = argc > 1 ? atoi(argv[1]) : 8;
    int result = first_game(arena, sizeof arena, simon_book_data, simon_book_data_bytes,
                            level, &FIVE_MINUTES);

    printf("%s: result %d\n", op_engine_name(), result);
    return result < 0 || !person_hints || !person_backs || !person_errors;
}
#endif
