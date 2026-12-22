/*
 * tos.c -- the system layer of the Falcon program: the test library's system calls (tests/m68k/libc.c, built with
 * -DWILLI_SYS_EXTERN) answered by TOS 4 or EmuTOS, and the step from GEMDOS's command line to main(argc, argv).
 *
 *   SYS_EXIT   back to the desktop with the status, the screen as it was before
 *   SYS_WRITE  Fwrite to standard output, a line's end as carriage return and line feed
 *   SYS_READ   Fread from standard input: the console hands over a line at a time
 *   SYS_CLOCK  the system's 200 Hz counter since the program's start, as clocks at WILLI_M68K_HZ
 *   SYS_ALLOC, SYS_FREE  Mxalloc, Mfree; GEMDOS frees what is left when the program ends
 *
 * Our own code, MIT licence.
 */
#include <stddef.h>
#include <string.h>
#include "tos.h"

#define SYS_EXIT 1
#define SYS_WRITE 2
#define SYS_READ 4
#define SYS_CLOCK 6
#define SYS_ALLOC 8
#define SYS_FREE 9

int main(int argc, char **argv);

unsigned char *tos_basepage;            /* tos.s */
static unsigned long start_ticks;

static long read_ticks(void)            /* _hz_200, the system's counter of 1/200 s */
{
    return *(volatile long *)0x4ba;
}

static unsigned long ticks(void)
{
    return (unsigned long)tos_supervisor(read_ticks);
}

unsigned long tos_start_ticks(void)
{
    return start_ticks;
}

long tos_alloc(long bytes, int kind)
{
    TosLongWord t;
    t.op = 0x44;
    t.a = bytes;
    t.b = (short)kind;
    return tos_call(TOS_GEMDOS, &t, sizeof t);
}

void tos_free(long address)
{
    tos_long(TOS_GEMDOS, 0x49, address);
}

static long file_call(int op, int handle, void *buf, long n)
{
    TosFile t;
    t.op = (short)op;
    t.handle = (short)handle;
    t.bytes = n;
    t.buf = buf;
    return tos_call(TOS_GEMDOS, &t, sizeof t);
}

static long write_text(const char *s, long n)
{
    char out[128];
    long i, k = 0;
    for (i = 0; i < n; i++) {
        if (s[i] == '\n')
            out[k++] = '\r';
        out[k++] = s[i];
        if (k >= (long)sizeof out - 1 || i == n - 1) {
            file_call(0x40, 1, out, k);
            k = 0;
        }
    }
    return n;
}

/* A line without its end from the console, with it from a file: the caller gets it with one newline. */
static long read_line(char *s, long n)
{
    long k = n > 1 ? file_call(0x3f, 0, s, n - 1) : 0;
    if (k <= 0)
        return 0;
    while (k > 0 && (s[k - 1] == '\r' || s[k - 1] == '\n'))
        k--;
    write_text("\n", 1);
    s[k++] = '\n';
    return k;
}

static void leave(long status)
{
    screen_close();
    tos_word(TOS_GEMDOS, 0x4c, (int)status);    /* Pterm */
}

long willi_sys(long n, long a, long b, long c)
{
    switch (n) {
    case SYS_EXIT:
        leave(a);
        return 0;                       /* not reached */
    case SYS_WRITE:
        return write_text((const char *)b, c);
    case SYS_READ:
        return read_line((char *)b, c);
    case SYS_CLOCK: {
        unsigned long *v = (unsigned long *)a;
        unsigned long long clocks = (unsigned long long)(ticks() - start_ticks) * (WILLI_M68K_HZ / 200ul);
        v[0] = v[1] = 0;
        v[2] = (unsigned long)(clocks >> 32);
        v[3] = (unsigned long)clocks;
        return 0;
    }
    case SYS_ALLOC:
        return tos_alloc(a, TOS_ANY_RAM);
    case SYS_FREE:
        tos_free(a);
        return 0;
    default:
        return 0;
    }
}

/* The command line in the basepage (its length, then up to 125 characters) as words separated by blanks; without
 * one, as from the desktop, the program shows its board. */
#define MAX_ARGS 16

long tos_main(void)
{
    static char text[128];
    static char *arg[MAX_ARGS + 1];
    int argc = 0, i, n = tos_basepage[0x80];
    extern char willi_bss_start[], willi_bss_end[];
    unsigned char *base = tos_basepage;
    long status;
    memset(willi_bss_start, 0, (size_t)(willi_bss_end - willi_bss_start));
    tos_basepage = base;
    start_ticks = ticks();
    if (n > 125)
        n = 125;
    memcpy(text, tos_basepage + 0x81, (size_t)n);
    arg[argc++] = "willi";
    for (i = 0; i < n && text[i] && text[i] != '\r' && argc < MAX_ARGS; ) {
        if (text[i] == ' ') {
            i++;
            continue;
        }
        arg[argc++] = text + i;
        while (i < n && text[i] && text[i] != ' ' && text[i] != '\r')
            i++;
        text[i++] = 0;
    }
    if (argc == 1)
        arg[argc++] = "board";
    status = main(argc, arg);
    screen_close();
    return status;
}
