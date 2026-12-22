/*
 * system.c -- what Willi's console program asks of its operating system, for Windows NT 4.0: two
 * clocks and the order to move now.
 *
 * Only calls that NT 4.0 has. The C library's own gettimeofday() is not used, so that nothing in the program depends on
 * what a later Windows offers. GetTickCount() counts milliseconds and moves with the system's clock interrupt, every
 * 10 to 16 ms. It starts again from 0 after 49.7 days; the unsigned difference of two readings is right across that,
 * and the time is summed from such differences.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <signal.h>
#include <sys/time.h>
#include <sys/resource.h>

int gettimeofday(struct timeval *t, void *zone)
{
    static DWORD last;
    static unsigned long seconds, ms;
    DWORD now = GetTickCount(), passed = now - last;

    (void)zone;
    last = now;
    seconds += passed / 1000;
    ms += passed % 1000;
    if (ms >= 1000) {
        ms -= 1000;
        seconds++;
    }
    t->tv_sec = (long)seconds;
    t->tv_usec = (long)ms * 1000;
    return 0;
}

static void split(const FILETIME *f, struct timeval *t)      /* units of 100 ns */
{
    unsigned long long n = (unsigned long long)f->dwHighDateTime << 32 | f->dwLowDateTime;
    t->tv_sec = (long)(n / 10000000);
    t->tv_usec = (long)(n % 10000000 / 10);
}

int getrusage(int who, struct rusage *ru)
{
    FILETIME created, ended, kernel, user;

    (void)who;
    if (!GetProcessTimes(GetCurrentProcess(), &created, &ended, &kernel, &user))
        return -1;
    split(&kernel, &ru->ru_stime);
    split(&user, &ru->ru_utime);
    return 0;
}

static void (*move_now)(int);

/* Called by Windows in a thread of its own; the handler only sets a flag the search reads (c/search.c). */
static BOOL WINAPI console_event(DWORD event)
{
    if (event != CTRL_BREAK_EVENT || !move_now)
        return FALSE;           /* Ctrl+C and a closed window end the program, as usual */
    move_now(SIGUSR1);
    return TRUE;
}

void willi_signal(int sig, void (*handler)(int))
{
    if (sig != SIGUSR1)
        return;
    if (!move_now)
        SetConsoleCtrlHandler(console_event, TRUE);
    move_now = handler;
}

int profil(void *buffer, unsigned long size, unsigned long offset, unsigned int scale)
{
    (void)buffer, (void)size, (void)offset, (void)scale;
    return -1;
}
