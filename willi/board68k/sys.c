/*
 * sys.c -- the system calls of tests/m68k/libc.c (built with -DWILLI_SYS_EXTERN) made from the few that a
 * machine provides (machine.h), and the step from its command line to main(argc, argv).
 *
 * The engine's clock is the library's gettimeofday(), which reads processor clocks at WILLI_M68K_HZ; the
 * machine's hundredths of a second are given to it in that unit. Blocks from the heap are linked in a list, so
 * that the end of the program gives all of them back. Nothing here assumes that memory starts as zero: the
 * machine's entry clears the BSS. Our own code, MIT licence.
 */
#include <string.h>
#include "machine.h"

#ifndef WILLI_M68K_HZ
#error "sys.c needs WILLI_M68K_HZ (the clock rate SYS_CLOCK counts at)"
#endif

#define SYS_EXIT 1                      /* the numbers of tests/m68k/libc.c */
#define SYS_WRITE 2
#define SYS_READ 4
#define SYS_CLOCK 6
#define SYS_ALLOC 8
#define SYS_FREE 9

int main(int argc, char **argv);

static unsigned long start;

/* A block's header; 16 bytes, so that the caller's address keeps the alignment of the machine's. */
typedef struct block {
    struct block *next, *prev;
    unsigned long pad[2];
} Block;
static Block *blocks;

static void free_all(void)
{
    while (blocks) {
        Block *b = blocks;
        blocks = b->next;
        machine_free(b);
    }
}

unsigned long machine_start_stamp(void)
{
    return start;
}

static long write_text(const char *s, long n)
{
#if MACHINE_CRLF
    char line[128];
    long i, k = 0;
    for (i = 0; i < n; i++) {
        if (s[i] == '\n')
            line[k++] = '\r';
        line[k++] = s[i];
        if (k > (long)sizeof line - 2) {
            machine_write(line, k);
            k = 0;
        }
    }
    if (k)
        machine_write(line, k);
    return n;
#else
    return machine_write(s, n);
#endif
}

long willi_sys(long n, long a, long b, long c)
{
    switch (n) {
    case SYS_EXIT:
        free_all();
        machine_exit((int)a);
        return 0;                       /* not reached */
    case SYS_WRITE:
        return write_text((const char *)b, c);
    case SYS_READ:
        return machine_read((void *)b, c);
    case SYS_CLOCK: {
        unsigned long *v = (unsigned long *)a;
        unsigned long long clocks = (unsigned long long)(machine_centiseconds() - start) * (WILLI_M68K_HZ / 100ul);
        v[0] = v[1] = 0;
        v[2] = (unsigned long)(clocks >> 32);
        v[3] = (unsigned long)clocks;
        return 0;
    }
    case SYS_ALLOC: {
        Block *k = machine_alloc((unsigned long)a + sizeof(Block));
        if (!k)
            return 0;
        k->prev = 0;
        k->next = blocks;
        if (blocks)
            blocks->prev = k;
        blocks = k;
        return (long)(k + 1);
    }
    case SYS_FREE: {
        Block *k = (Block *)a - 1;
        if (k->prev)
            k->prev->next = k->next;
        else
            blocks = k->next;
        if (k->next)
            k->next->prev = k->prev;
        machine_free(k);
        return 0;
    }
    default:
        return 0;
    }
}

#define MAX_ARGS 16
static char words[256];
static char *arg_v[MAX_ARGS + 1];

int machine_run(const char *s, long n)
{
    long i;
    int argc = 1, status;
    if (n > (long)sizeof words - 1)
        n = (long)sizeof words - 1;
    memcpy(words, s, (size_t)n);
    words[n] = 0;
    arg_v[0] = "chess";
    for (i = 0; i < n; i++) {
        if (words[i] == '\r' || words[i] == '\n') {
            words[i] = 0;
            break;
        }
        if (words[i] == ' ' || words[i] == '\t')
            words[i] = 0;
        else if (words[i] && argc < MAX_ARGS && (i == 0 || !words[i - 1]))
            arg_v[argc++] = words + i;
    }
    arg_v[argc] = 0;
    start = machine_centiseconds();
    status = main(argc, arg_v);
    free_all();
    return status;
}
