/*
 * x68machine.c -- machine.h's calls under Human68k. The clock is the ROM's time since the machine's start in
 * 1/100 s (ONTIME), which counts to a day and then the days. Our own code, MIT licence.
 */
#include "machine.h"
#include "x68os.h"

unsigned long machine_centiseconds(void)
{
    unsigned long t = (unsigned long)x68_iocs(ONTIME, 0, 0, 0);
    return t + (x68_iocs_d1 & 0xffff) * 8640000ul;
}

long machine_read(void *to, long n)
{
    return x68_read(0, to, n);
}

long machine_write(const void *from, long n)
{
    return x68_write(1, from, n);
}

void *machine_alloc(unsigned long n)
{
    long p = x68_malloc(n);
    return p < 0 ? 0 : (void *)p;
}

void machine_free(void *block)
{
    x68_mfree(block);
}
