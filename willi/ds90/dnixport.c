/*
 * dnixport.c -- what Willi's sources take from a 1990s Unix and D-NIX 5.3
 * (System V, 1989) lacks: gettimeofday() and getrusage(), both from times(2), and the ANSI
 * strstr(). D-NIX's clock
 * ticks at HZ = 50 (<sys/param.h>), so both step in 20 ms. gettimeofday() gives the time since
 * the first call, which is all the search's clock needs (it subtracts two readings).
 */
#include <sys/types.h>
#include <sys/times.h>
#include <sys/param.h>
#include <sys/time.h>
#include <sys/resource.h>

extern long times();

static void ticks_to_tv(t, tv)
long t;
struct timeval *tv;
{
    tv->tv_sec = t / HZ;
    tv->tv_usec = (t % HZ) * (1000000L / HZ);
}

int gettimeofday(tv, tz)
struct timeval *tv;
char *tz;
{
    struct tms tm;
    ticks_to_tv(times(&tm), tv);
    return 0;
}

int getrusage(who, ru)
int who;
struct rusage *ru;
{
    struct tms tm;
    times(&tm);
    ticks_to_tv((long)tm.tms_utime, &ru->ru_utime);
    ticks_to_tv((long)tm.tms_stime, &ru->ru_stime);
    return 0;
}

/* strstr(): the first occurrence of needle in hay, or 0 (ANSI X3.159-1989 4.11.5.7). */
char *strstr(hay, needle)
char *hay, *needle;
{
    char *h, *n;
    if (!*needle)
        return hay;
    for (; *hay; hay++) {
        for (h = hay, n = needle; *n && *h == *n; h++, n++)
            ;
        if (!*n)
            return hay;
    }
    return 0;
}
