/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * qemu_esp32.c - the conformity test on Espressif's emulator of the ESP32.
 *
 * Without an operating system; the C library talks to the emulator ("semihosting",
 * sys.qemu.specs of the toolchain).  The emulator executes the chip's instructions
 * truly but not in the chip's time: every time printed here is meaningless as a
 * speed, the counts and the results are not.
 */
#include <stdio.h>
#include "abi_port.h"
#include "xtensa_stack.h"

static uint32_t cycles(void)
{
    uint32_t c;
    __asm__ volatile("rsr.ccount %0" : "=a"(c));
    return c;
}

uint32_t abi_port_micros(void)
{
    static uint32_t last, rest, micros;     /* the cycle counter wraps every 18 s */
    uint32_t now = cycles();
    rest += now - last;
    last = now;
    micros += rest / 240u;
    rest %= 240u;
    return micros;
}

void abi_port_write(const char *text) { fputs(text, stdout); fflush(stdout); }
uint32_t abi_port_on_stack(void (*fn)(void *), void *argument) { return painted_call(fn, argument); }

void abi_port_release(void *block_of_memory) { (void)block_of_memory; }
void *abi_port_block(size_t *bytes)
{
    static uint32_t block[(128u * 1024u + 1024u) / 4u];
    *bytes = sizeof block;
    return block;
}

int main(void) { return abi_test_run(1) ? 1 : 0; }
