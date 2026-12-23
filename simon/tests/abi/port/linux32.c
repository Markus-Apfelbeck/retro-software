/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * linux32.c - the conformity test as a 32-bit program without a C library.
 *
 * The chip has 32-bit pointers and a 32-bit size_t, as this program has.  It is
 * linked with -nostdlib: a call to malloc, printf, a floating point routine or a
 * 64-bit division anywhere in the engine is a link error here, not a matter of
 * opinion.  Only the four memory functions that a compiler may call by itself
 * are supplied.
 */
#include <stddef.h>
#include <stdint.h>
#include "abi_port.h"

#if !defined(__i386__)
#error "build with -m32"
#endif

#define STACK_BYTES (128u * 1024u)
#define PAINT 0xC5

void *memset(void *to, int value, size_t n)
{
    unsigned char *t = to;
    while (n--) *t++ = (unsigned char)value;
    return to;
}
void *memcpy(void *restrict to, const void *restrict from, size_t n)
{
    unsigned char *t = to; const unsigned char *f = from;
    while (n--) *t++ = *f++;
    return to;
}
void *memmove(void *to, const void *from, size_t n)
{
    unsigned char *t = to; const unsigned char *f = from;
    if (t < f) while (n--) *t++ = *f++;
    else while (n--) t[n] = f[n];
    return to;
}
int memcmp(const void *a, const void *b, size_t n)
{
    const unsigned char *x = a, *y = b;
    for (; n--; x++, y++) if (*x != *y) return *x - *y;
    return 0;
}

enum { SYS_EXIT = 1, SYS_WRITE = 4, SYS_CLOCK_GETTIME = 265, THREAD_CPUTIME = 3 };

static long system_call(long number, long a, long b, long c)
{
    long result;
    __asm__ volatile("int $0x80" : "=a"(result) : "a"(number), "b"(a), "c"(b), "d"(c) : "memory");
    return result;
}

void abi_port_write(const char *text)
{
    long n = 0;
    while (text[n]) n++;
    system_call(SYS_WRITE, 1, (long)text, n);
}

uint32_t abi_port_micros(void)
{
    int32_t t[2] = {0, 0};
    system_call(SYS_CLOCK_GETTIME, THREAD_CPUTIME, (long)t, 0);
    return (uint32_t)t[0] * 1000000u + (uint32_t)t[1] / 1000u;
}

static _Alignas(16) unsigned char block[132 * 1024];
static _Alignas(16) unsigned char stack[STACK_BYTES];

void abi_port_release(void *block_of_memory) { (void)block_of_memory; }
void *abi_port_block(size_t *bytes) { *bytes = sizeof block; return block; }

/* switch_stack(fn, argument, top): the classic exchange of esp, kept in ebx. */
void switch_stack(void (*fn)(void *), void *argument, void *top);
__asm__(".text\n.globl switch_stack\nswitch_stack:\n"
        "  push %ebx\n  mov %esp, %ebx\n"
        "  mov 8(%ebx), %eax\n  mov 12(%ebx), %ecx\n  mov 16(%ebx), %esp\n"
        "  sub $12, %esp\n  push %ecx\n  call *%eax\n"
        "  mov %ebx, %esp\n  pop %ebx\n  ret\n");

uint32_t abi_port_on_stack(void (*fn)(void *), void *argument)
{
    uint32_t untouched = 0;
    memset(stack, PAINT, sizeof stack);
    switch_stack(fn, argument, stack + STACK_BYTES);
    while (untouched < STACK_BYTES && stack[untouched] == PAINT)
        untouched++;
    return STACK_BYTES - untouched;
}

__attribute__((used, noreturn, force_align_arg_pointer)) void _start(void)
{
    system_call(SYS_EXIT, abi_test_run(1) ? 1 : 0, 0, 0);
    for (;;) { }
}
