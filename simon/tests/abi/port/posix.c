/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * posix.c - the conformity test on a desktop.
 */
#define _XOPEN_SOURCE 700
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <ucontext.h>
#include "abi_port.h"

#define STACK_BYTES (256u * 1024u)
#define PAINT 0xC5

static _Alignas(16) unsigned char block[256 * 1024];
static _Alignas(16) unsigned char stack[STACK_BYTES];

void abi_port_write(const char *text) { fputs(text, stdout); fflush(stdout); }

uint32_t abi_port_micros(void)
{
    struct timespec t;
    clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t);
    return (uint32_t)((uint64_t)t.tv_sec * 1000000u + (uint64_t)t.tv_nsec / 1000u);
}

void abi_port_release(void *block_of_memory) { (void)block_of_memory; }
void *abi_port_block(size_t *bytes) { *bytes = sizeof block; return block; }

/* makecontext passes integers only, hence the two variables. */
static void (*run_fn)(void *);
static void *run_argument;
static void trampoline(void) { run_fn(run_argument); }

uint32_t abi_port_on_stack(void (*fn)(void *), void *argument)
{
    static ucontext_t here, there;
    uint32_t untouched = 0;

    memset(stack, PAINT, sizeof stack);
    run_fn = fn;
    run_argument = argument;
    getcontext(&there);
    there.uc_stack.ss_sp = stack;
    there.uc_stack.ss_size = sizeof stack;
    there.uc_link = &here;
    makecontext(&there, trampoline, 0);
    swapcontext(&here, &there);
    while (untouched < STACK_BYTES && stack[untouched] == PAINT)
        untouched++;
    return STACK_BYTES - untouched;
}

int main(void) { return abi_test_run(1) ? 1 : 0; }
