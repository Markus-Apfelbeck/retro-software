/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * board_loop.ino - the game loop in a task of its own, played over the serial
 * monitor.  Type moves like "e2e4" or "e7e8q", "back" to take back, "now" to
 * hurry the engine.  A firmware replaces the four functions that use Serial.
 */
#include <Arduino.h>
#include "game_task.h"

static const size_t ARENA_BYTES = 96 * 1024;
static void *arena;

static uint32_t now_us() { return micros(); }
static void pause_1ms() { vTaskDelay(1); }
static void show(const char *text) { Serial.println(text); }
static void restore(const char *fen) { Serial.println(fen); }
static void drive(const op_move_t *m)
{
    Serial.printf("engine: %s%s%c\n", m->from, m->to, m->promo ? m->promo : ' ');
}

static board_event_t look(op_move_t *m)
{
    static char line[8];
    static unsigned n;

    while (Serial.available()) {
        int c = Serial.read();
        if (c != '\n' && c != '\r') {
            if (n < sizeof line - 1) line[n++] = (char)c;
            continue;
        }
        if (!n) continue;
        line[n] = 0;
        n = 0;
        if (!strcmp(line, "back")) return BOARD_TAKE_BACK;
        if (!strcmp(line, "now")) return BOARD_MOVE_NOW;
        if (strlen(line) < 4) return BOARD_NOTHING;
        memset(m, 0, sizeof *m);
        memcpy(m->from, line, 2);
        memcpy(m->to, line + 2, 2);
        m->promo = line[4];
        return BOARD_MOVE;
    }
    return BOARD_NOTHING;
}

static void engine_task(void *)
{
    static const board_t board = {now_us, pause_1ms, look, drive, restore, show};
    static const game_setup_t setup = {1, 10, 5000};

    for (;;)
        if (game_play(&board, &setup, arena, ARENA_BYTES) < 0) {
            Serial.println("engine error");
            vTaskDelay(portMAX_DELAY);
        }
}

void setup()
{
    /* First of all, before anything has broken the memory into pieces. */
    arena = heap_caps_malloc(ARENA_BYTES, MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT);
    Serial.begin(115200);
    if (!arena) {
        Serial.println("no memory for the engine");
        return;
    }
    /* Core 1: the radio runs on core 0.  Priority 1: everything else goes first. */
    xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1);
}

void loop() { vTaskDelay(1000); }
