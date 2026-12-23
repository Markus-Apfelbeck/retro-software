/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * xtensa_stack.h - the stack a call uses on an Xtensa core.
 *
 * The unused part of the running stack is painted, the function called, and the
 * paint inspected.  The windowed calling convention keeps the callers' registers
 * in the processor until they are needed for something else and saves them just
 * below their stack frame then; those 64 bytes are left out of the painting.
 */
#ifndef XTENSA_STACK_H
#define XTENSA_STACK_H

#include <stdint.h>

#define PAINTED_BYTES 6144u
#define PAINT 0xC5C5C5C5u

static __attribute__((noinline)) uint32_t painted_call(void (*fn)(void *), void *argument)
{
    volatile uint32_t *top, *bottom, *p;
    uint32_t sp;

    __asm__ volatile("mov %0, a1" : "=a"(sp));
    top = (uint32_t *)((sp - 64u) & ~15u);
    bottom = top - PAINTED_BYTES / 4u;
    for (p = bottom; p < top; p++)
        *p = PAINT;
    fn(argument);
    for (p = bottom; p < top && *p == PAINT; p++) { }
    return sp - (uint32_t)(uintptr_t)p;
}

#endif
