/*
 * system.c -- what Karl's console program asks of its operating system, for Windows NT 4.0: two
 * clocks, the order to move now, and the input while it thinks.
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
#include "uci/input.h"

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
    if (!GetProcessTimes(GetCurrentProcess(), &created, &ended, &kernel, &user)) {      /* Windows 95 and 98 do not count it: all time then */
        DWORD now = GetTickCount();
        ZeroMemory(ru, sizeof *ru);
        ru->ru_utime.tv_sec = (long)(now / 1000);
        ru->ru_utime.tv_usec = (long)(now % 1000) * 1000;
        return 0;
    }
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

void karl_signal(int sig, void (*handler)(int))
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

/*
 * The input. A pipe can be asked how much waits in it, a console cannot be asked for whole lines, and a file never waits: a
 * thread that reads and waits serves all three. It fills a ring, and the engine takes from it. Each of the two moves only
 * its own end of the ring, and on the x86 a word is written in one piece, so the ring needs no lock.
 */
#define RING 16384              /* a power of two */
static volatile char ring[RING];
static volatile LONG written, taken, closed;
static HANDLE more, room;

static DWORD WINAPI reader(LPVOID unused)
{
    HANDLE in = GetStdHandle(STD_INPUT_HANDLE);
    DWORD n;

    (void)unused;
    for (;;) {
        LONG at = written & (RING - 1), space;
        while ((space = RING - (written - taken)) == 0)
            WaitForSingleObject(room, 100);
        if (space > RING - at)
            space = RING - at;
        if (!ReadFile(in, (char *)ring + at, (DWORD)space, &n, NULL) || n == 0)
            break;              /* the other end of the pipe is closed, or the file has ended */
        written += (LONG)n;
        SetEvent(more);
    }
    closed = 1;
    SetEvent(more);
    return 0;
}

int input_bytes(char *to, int size, int wait)
{
    static int started;
    int n = 0;

    if (!started) {
        DWORD id;
        HANDLE thread;
        started = 1;
        more = CreateEventA(NULL, FALSE, FALSE, NULL);
        room = CreateEventA(NULL, FALSE, FALSE, NULL);
        thread = CreateThread(NULL, 65536, reader, NULL, 0, &id);
        if (!thread)
            closed = 1;
        else
            CloseHandle(thread);
    }
    if (written == taken && !closed && wait)
        WaitForSingleObject(more, 100);         /* not for ever: Ctrl+Break is only a flag */
    while (n < size && taken != written)
        to[n++] = ring[taken++ & (RING - 1)];
    if (n) {
        SetEvent(room);
        return n;
    }
    return closed && written == taken ? -1 : 0;
}
