/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * board_bench.ino - runs the bench once and prints the report at 115200 baud.
 */
#include <Arduino.h>
#include <simon.h>
#include "bench.h"

static void bench_task(void *)
{
    bench_run();
    vTaskDelete(NULL);
}

void setup()
{
    Serial.begin(115200);
    delay(500);
    xTaskCreatePinnedToCore(bench_task, "bench", 12 * 1024, NULL, 1, NULL, 1);
}

void loop() { vTaskDelay(1000); }
