/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * board_loop.ino - the game loop in a task of its own, played over the serial
 * monitor.  Wait for "ready": a line typed before it can be lost.  Then type
 * moves like "e2e4" or "e7e8q", "back" to take back, "now" to hurry the engine.
 * A firmware replaces the four functions that use Serial.
 */
#include <Arduino.h>
#include <simon_esp32.h>
#include "game_task.h"

static size_t arena_bytes;
static void *arena;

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
    static const board_t board = {simon_esp32_clock, simon_esp32_pause, look, drive, restore, show};
    static const game_setup_t setup = {1, 10, 5000};

    for (;;)
        if (game_play(&board, &setup, arena, arena_bytes) < 0) {
            Serial.println("engine error");
            vTaskDelay(portMAX_DELAY);
        }
}

void setup()
{
    /* First of all, before anything has broken the memory into pieces. */
    Serial.begin(115200);
    arena = simon_esp32_take_arena(&arena_bytes);
    if (!arena) return;                     /* the reason has been printed */
    /* Core 1: the radio runs on core 0.  Priority 1: everything else goes first. */
    if (xTaskCreatePinnedToCore(engine_task, "simon", 4096, NULL, 1, NULL, 1) == pdPASS)
        Serial.println("ready");
}

void loop() { vTaskDelay(1000); }
