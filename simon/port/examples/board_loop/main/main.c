/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * main.c - the game loop under ESP-IDF, without Arduino.  The board is empty
 * here: the person plays the first legal move, everything is printed.
 */
#include <stdio.h>
#include "esp_heap_caps.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "game_task.h"

#define ARENA_BYTES (96 * 1024)
static void *arena;

static uint32_t now_us(void) { return (uint32_t)esp_timer_get_time(); }
static void pause_1ms(void) { vTaskDelay(1); }
static void show(const char *text) { printf("%s\n", text); }
static void drive(const op_move_t *m) { printf("engine: %s%s\n", m->from, m->to); }

static board_event_t look(op_move_t *move)
{
    return simon_legal_moves(NULL, move, 1) > 0 ? BOARD_MOVE : BOARD_NOTHING;
}

static void engine_task(void *unused)
{
    static const board_t BOARD = {now_us, pause_1ms, look, drive, show, show};
    static const game_setup_t SETUP = {1, 10, 1000};

    (void)unused;
    printf("result %d\n", game_play(&BOARD, &SETUP, arena, ARENA_BYTES));
    vTaskDelete(NULL);
}

void app_main(void)
{
    arena = heap_caps_malloc(ARENA_BYTES, MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT);
    if (arena)
        xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1);
}
