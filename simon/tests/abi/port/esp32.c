/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * esp32.c - the conformity test in a FreeRTOS task on the chip (ESP-IDF or
 * Arduino).  The task needs 12 KB of stack: 6 KB of it are painted to see how
 * much a call uses.
 */
#include <stdio.h>
#include "esp_heap_caps.h"
#include "esp_timer.h"
#include "abi_port.h"
#include "xtensa_stack.h"

void abi_port_write(const char *text) { fputs(text, stdout); fflush(stdout); }
uint32_t abi_port_micros(void) { return (uint32_t)esp_timer_get_time(); }
uint32_t abi_port_on_stack(void (*fn)(void *), void *argument) { return painted_call(fn, argument); }

/* As much as there is in one piece, up to 128 KB and the guards. */
void *abi_port_block(size_t *bytes)
{
    const uint32_t kind = MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT;
    size_t largest = heap_caps_get_largest_free_block(kind);

    *bytes = largest < 129u * 1024u ? largest : 129u * 1024u;
    return heap_caps_malloc(*bytes, kind);
}

void abi_port_release(void *block) { heap_caps_free(block); }
