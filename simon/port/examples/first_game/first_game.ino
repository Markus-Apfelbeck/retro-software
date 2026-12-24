/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * first_game.ino - first_game.c as an Arduino sketch; look at it in the serial
 * monitor at 115200 baud.  person.c stands for the board; a firmware writes its
 * functions for real motors and sensors instead.
 */
#include <Arduino.h>
#include <simon_esp32.h>
#include <simon_book_data.h>
#include "first_game.h"

static void *arena;
static size_t arena_bytes;

uint32_t board_now_us(void) { return simon_esp32_clock(); }
void board_pause(void) { simon_esp32_pause(); }

static void engine_task(void *)
{
    static const simon_time_control_t FIVE_MINUTES =
        { { { 300000, 3000, 0 } }, SIMON_TIME_INCREMENT };

    printf("%s, %u bytes\n", op_engine_name(), (unsigned)arena_bytes);
    printf("result %d\n", first_game(arena, arena_bytes, simon_book_data, simon_book_data_bytes,
                                     8, &FIVE_MINUTES));
    printf("stack never used: %u bytes\n", (unsigned)uxTaskGetStackHighWaterMark(NULL));
    vTaskDelete(NULL);
}

void setup()
{
    Serial.begin(115200);
    arena = simon_esp32_take_arena(&arena_bytes);   /* before WiFi and Bluetooth */
    if (arena) xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1);
}

void loop() { vTaskDelay(1000); }
