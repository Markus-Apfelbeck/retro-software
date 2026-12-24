/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * main.c - first_game.c under ESP-IDF.  person.c stands for the board; a firmware
 * writes its functions for real motors and sensors instead.
 */
#include <stdio.h>
#include "simon_esp32.h"
#include "first_game.h"
#include "simon_book_data.h"

static void *arena;
static size_t arena_bytes;

uint32_t board_now_us(void) { return simon_esp32_clock(); }
void board_pause(void) { simon_esp32_pause(); }

static void engine_task(void *unused)
{
    static const simon_time_control_t FIVE_MINUTES =
        { { { 300000, 3000, 0 } }, SIMON_TIME_INCREMENT };

    (void)unused;
    printf("%s, %u bytes\n", op_engine_name(), (unsigned)arena_bytes);
    printf("result %d\n", first_game(arena, arena_bytes, simon_book_data, simon_book_data_bytes,
                                     8, &FIVE_MINUTES));
    printf("stack never used: %u bytes\n", (unsigned)uxTaskGetStackHighWaterMark(NULL));
    vTaskDelete(NULL);
}

void app_main(void)
{
    arena = simon_esp32_take_arena(&arena_bytes);   /* before WiFi and Bluetooth */
    if (arena) xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1);
}
