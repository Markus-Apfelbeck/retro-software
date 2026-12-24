/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * main.c - the bench under ESP-IDF, without Arduino.
 */
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "bench.h"

static void bench_task(void *unused)
{
    (void)unused;
    bench_run();
    vTaskDelete(NULL);
}

void app_main(void) { xTaskCreatePinnedToCore(bench_task, "bench", 12 * 1024, NULL, 1, NULL, 1); }
