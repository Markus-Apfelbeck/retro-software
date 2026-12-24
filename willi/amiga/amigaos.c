/*
 * amigaos.c -- the system layer of the A500 program: the test library's system calls
 * (tests/m68k/libc.c, built with -DWILLI_SYS_EXTERN) answered by AmigaOS 1.3, and the step from
 * the CLI's argument line to main(argc, argv).
 *
 *   SYS_EXIT   back to the CLI with the status as its return code (amigaos.s, amiga_return),
 *              after every block the heap took has been given back
 *   SYS_WRITE  dos Write() to the CLI's output (standard output and standard error alike)
 *   SYS_READ   dos Read() from the CLI's input: the console hands over a line at a time, after
 *              Return, which is what fgets() wants
 *   SYS_CLOCK  the time since the program started as a clock count at WILLI_M68K_HZ, from dos
 *              DateStamp(): ticks of 1/50 s, so the engine's clock steps by 20 ms (its time
 *              limits are seconds); the instruction count is not known here and reads 0
 *   SYS_RAMTOP not used with an allocator (0)
 *   SYS_ALLOC  exec AllocMem(MEMF_PUBLIC): any memory, chip or slow, the system's choice; each
 *              block carries a header that links it into a list, so that exit frees them all
 *   SYS_FREE   FreeMem() of such a block
 *
 * Nothing here assumes that memory starts as zero: AllocMem's blocks are not cleared (the
 * engine clears its table itself), and the BSS is cleared before main() although the loader
 * clears it too.
 *
 * Our own code, MIT licence.
 */
#include <stddef.h>
#include <string.h>
#include "amigaos.h"

#ifndef WILLI_M68K_HZ
#error "amigaos.c needs WILLI_M68K_HZ (the clock rate SYS_CLOCK counts at)"
#endif

#define SYS_EXIT 1
#define SYS_WRITE 2
#define SYS_READ 4
#define SYS_CLOCK 6
#define SYS_RAMTOP 7
#define SYS_ALLOC 8
#define SYS_FREE 9

#define MEMF_PUBLIC 1ul

int main(int argc, char **argv);

/* amiga/link.ld: the BSS's hunks */
extern char willi_bss_start[], willi_bss_end[];
extern char willi_bss1_start[], willi_bss1_end[], willi_bss2_start[], willi_bss2_end[];
extern char willi_bss3_start[], willi_bss3_end[];

static long out_fh, in_fh;
static unsigned long start_ticks;

/* Each block from SYS_ALLOC: this header, then the caller's bytes (16 bytes on, so that the
 * caller's address keeps the 16-byte alignment the test library's heap gives). */
typedef struct block {
    struct block *next, *prev;
    unsigned long size;          /* the whole allocation, header included */
    unsigned long pad;
} Block;
static Block *blocks;
unsigned long amiga_heap_bytes;  /* bytes in blocks now (the front end reports it) */

static unsigned long ticks_now(void)
{
    long ds[3];
    amiga_datestamp(ds);
    return ((unsigned long)ds[0] * 1440ul + (unsigned long)ds[1]) * 3000ul + (unsigned long)ds[2];
}

unsigned long amiga_start_ticks(void)
{
    return start_ticks;
}

unsigned long amiga_ticks(void)
{
    return ticks_now() - start_ticks;
}

static void free_all(void)
{
    while (blocks) {
        Block *b = blocks;
        blocks = b->next;
        amiga_freemem((unsigned long)b, b->size);
    }
    amiga_heap_bytes = 0;
}

long willi_sys(long n, long a, long b, long c)
{
    switch (n) {
    case SYS_EXIT:
        free_all();
        amiga_return(a);
        return 0;                                   /* not reached */
    case SYS_WRITE:
        return amiga_write(out_fh, (const void *)b, c);
    case SYS_READ:
        return amiga_read(in_fh, (void *)b, c);
    case SYS_CLOCK: {
        unsigned long *v = (unsigned long *)a;
        unsigned long long clocks = (unsigned long long)amiga_ticks() * (WILLI_M68K_HZ / 50ul);
        v[0] = v[1] = 0;
        v[2] = (unsigned long)(clocks >> 32);
        v[3] = (unsigned long)clocks;
        return 0;
    }
    case SYS_ALLOC: {
        unsigned long size = (unsigned long)a + sizeof(Block);
        Block *k = (Block *)amiga_allocmem(size, MEMF_PUBLIC);
        if (!k)
            return 0;
        k->size = size;
        k->prev = 0;
        k->next = blocks;
        if (blocks)
            blocks->prev = k;
        blocks = k;
        amiga_heap_bytes += size;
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
        amiga_heap_bytes -= k->size;
        amiga_freemem((unsigned long)k, k->size);
        return 0;
    }
    default:
        return 0;
    }
}

/* The CLI's argument line (up to its newline) as words separated by blanks; a word in double
 * quotes may hold blanks. argv[0] is the program's name as the disk knows it. */
#define MAX_ARGS 16
static char arg_buf[256];
static char *arg_v[MAX_ARGS + 1];

static int split_args(void)
{
    const char *s = (const char *)amiga_arg_line;
    long n = amiga_arg_len, i = 0, k = 0;
    int argc = 0;
    if (n > (long)sizeof arg_buf - 1)
        n = (long)sizeof arg_buf - 1;
    arg_v[argc++] = "willi";
    while (i < n && argc < MAX_ARGS) {
        char ch = s[i];
        if (ch == ' ' || ch == '\t') {
            i++;
            continue;
        }
        if (ch == '\n' || ch == '\r' || ch == 0)
            break;
        arg_v[argc++] = arg_buf + k;
        if (ch == '"') {
            i++;
            while (i < n && s[i] != '"' && s[i] != '\n')
                arg_buf[k++] = s[i++];
            if (i < n && s[i] == '"')
                i++;
        } else {
            while (i < n && s[i] != ' ' && s[i] != '\t' && s[i] != '\n' && s[i] != '\r')
                arg_buf[k++] = s[i++];
        }
        arg_buf[k++] = 0;
    }
    arg_v[argc] = 0;
    return argc;
}

/* Called by amigaos.s on the program's own stack; its result is the CLI's return code. */
long amiga_main(void)
{
    int argc, status;
    memset(willi_bss1_start, 0, (size_t)(willi_bss1_end - willi_bss1_start));
    memset(willi_bss2_start, 0, (size_t)(willi_bss2_end - willi_bss2_start));
    memset(willi_bss3_start, 0, (size_t)(willi_bss3_end - willi_bss3_start));
    memset(willi_bss_start, 0, (size_t)(willi_bss_end - willi_bss_start));
    out_fh = amiga_output();
    in_fh = amiga_input();
    start_ticks = ticks_now();
    argc = split_args();
    status = main(argc, arg_v);
    free_all();
    return status;
}
