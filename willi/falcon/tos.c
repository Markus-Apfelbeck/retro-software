/*
 * tos.c -- the calls ../board68k/machine.h asks for, answered by TOS 4 or EmuTOS, and the program's start.
 * Our own code, MIT licence.
 */
#include <string.h>
#include "machine.h"
#include "tos.h"

unsigned char *tos_basepage;            /* tos.s */

static long read_ticks(void)            /* _hz_200, the system's counter of 1/200 s */
{
    return *(volatile long *)0x4ba;
}

unsigned long machine_centiseconds(void)
{
    return (unsigned long)tos_supervisor(read_ticks) / 2;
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

void *machine_alloc(unsigned long n)
{
    long address = tos_alloc((long)n, TOS_ANY_RAM);
    return address > 0 ? (void *)address : 0;
}

void machine_free(void *block)
{
    tos_free((long)block);
}

static long file_call(int op, int handle, long n, void *buf)
{
    TosFile t;
    t.op = (short)op;
    t.handle = (short)handle;
    t.bytes = n;
    t.buf = buf;
    return tos_call(TOS_GEMDOS, &t, sizeof t);
}

long machine_write(const void *from, long n)
{
    return file_call(0x40, 1, n, (void *)from);
}

/* The console hands over a line without its end, a file with it. The caller gets one newline in both cases. */
long machine_read(void *to, long n)
{
    char *s = to;
    long k = n > 1 ? file_call(0x3f, 0, n - 1, s) : 0;
    if (k <= 0)
        return 0;
    while (k > 0 && (s[k - 1] == '\r' || s[k - 1] == '\n'))
        k--;
    machine_write("\r\n", 2);
    s[k++] = '\n';
    return k;
}

void machine_exit(int status)
{
    screen_close();
    tos_word(TOS_GEMDOS, 0x4c, status);  /* Pterm */
}

/* Called by tos.s. The command line stands in the basepage, its length before it. */
void tos_main(void)
{
    extern char willi_bss_start[], willi_bss_end[];
    unsigned char *base = tos_basepage;
    int n = base[0x80] < 125 ? base[0x80] : 125;
    memset(willi_bss_start, 0, (size_t)(willi_bss_end - willi_bss_start));
    machine_exit(machine_run((const char *)base + 0x81, n));
}
