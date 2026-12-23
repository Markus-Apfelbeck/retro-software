/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * main.c - the game loop under ESP-IDF, without Arduino.  The board is empty
 * here: the person plays the first legal move, everything is printed.
 */
#include <stdio.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "simon_esp32.h"
#include "game_task.h"

static size_t arena_bytes;
static void *arena;

static void show(const char *text) { printf("%s\n", text); }
static void drive(const op_move_t *m) { printf("engine: %s%s\n", m->from, m->to); }

static board_event_t look(op_move_t *move)
{
    return simon_legal_moves(NULL, move, 1) > 0 ? BOARD_MOVE : BOARD_NOTHING;
}

static void engine_task(void *unused)
{
    static const board_t BOARD = {simon_esp32_clock, simon_esp32_pause, look, drive, show, show};
    static const game_setup_t SETUP = {1, 10, 1000};

    (void)unused;
    printf("result %d\n", game_play(&BOARD, &SETUP, arena, arena_bytes));
    vTaskDelete(NULL);
}

void app_main(void)
{
    arena = simon_esp32_take_arena(&arena_bytes);
    if (arena)
        xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1);
}
