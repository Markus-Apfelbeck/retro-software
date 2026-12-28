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
#include "bare.h"
#include <sys/time.h>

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
extern char willi_bss3_start[], willi_bss3_end[], willi_bss4_start[], willi_bss4_end[];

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
    if (amiga_bare)
        return bare_ticks();
    amiga_datestamp(ds);
    return ((unsigned long)ds[0] * 1440ul + (unsigned long)ds[1]) * 3000ul + (unsigned long)ds[2];
}

unsigned long amiga_start_ticks(void)
{
    return start_ticks;
}

/*
 * The child task. Its stack is the program's own below the first PROGRAM_KEEPS bytes: the program goes deeper
 * than that only in a search, and no search of the program's runs beside the child (a500.c), so the engine's
 * room serves both in turn. search_stack_floor, an address, holds for either.
 *
 * The task record is struct Task of the Amiga ROM Kernel Reference Manual (exec/tasks.h), 92 bytes. At
 * its end the child forbids task switching, says that it has ended and removes itself (amigaos.s), so that
 * the program sees the word only when nothing uses the record or the stack any more.
 */
#define PROGRAM_KEEPS 12288ul
#define TASK_BYTES 92
#define TASK_TYPE 8                     /* ln_Type: NT_TASK is 1 */
#define TASK_PRIORITY 9
#define TASK_NAME 10
#define TASK_SPREG 54
#define TASK_SPLOWER 58
#define TASK_SPUPPER 62
#define TASK_MEMENTRY 74                /* struct List, which RemTask() walks */
#define EXEC_THISTASK 276
#define FIELD(type, at) (*(type *)((char *)child + (at)))

static unsigned long child[TASK_BYTES / 4];
static void (*child_run)(void);

void amiga_child_start(void (*run)(void))
{
    unsigned long low = amiga_stack_base(), list = (unsigned long)&FIELD(char, TASK_MEMENTRY);
    memset(child, 0, sizeof child);
    FIELD(char, TASK_TYPE) = 1;
    FIELD(signed char, TASK_PRIORITY) = -1;
    FIELD(unsigned long, TASK_NAME) = (unsigned long)"willi.ponder";
    FIELD(unsigned long, TASK_SPLOWER) = low;
    FIELD(unsigned long, TASK_SPREG) = FIELD(unsigned long, TASK_SPUPPER) = low + amiga_stack_bytes - PROGRAM_KEEPS;
    FIELD(unsigned long, TASK_MEMENTRY) = list + 4;     /* an empty list: head, tail, last */
    FIELD(unsigned long, TASK_MEMENTRY + 8) = list;
    child_run = run;
    amiga_child_ended = 0;
    amiga_add_child(child);
}

void amiga_child_body(void)
{
    child_run();
}

int amiga_child_runs(void)
{
    return child_run && !amiga_child_ended;
}

unsigned long amiga_ticks(void)
{
    /* DateStamp() is for processes alone: the search in the child has no limit of time and reads 0. */
    if (*(unsigned long *)(amiga_sysbase + EXEC_THISTASK) == (unsigned long)child)
        return 0;
    return ticks_now() - start_ticks;
}

/* The engine's clock, from the ticks of 1/50 s straight. The same microseconds as by SYS_CLOCK, whose 64-bit divisions
 * took the 68000 5 ms at each look at the clock, once every 32 nodes. */
int gettimeofday(struct timeval *tv, void *tz)
{
    unsigned long t = amiga_ticks();
    (void)tz;
    tv->tv_sec = (long)(t / 50);
    tv->tv_usec = (long)(t % 50) * 20000L;
    return 0;
}

/* As dos Delay(), 1/50 s each. */
void amiga_wait(long ticks)
{
    if (!amiga_bare)
        amiga_delay(ticks);
    else
        while (ticks-- > 0)
            bare_field();
}

void screen_leave(void);                /* screen.c */

void amiga_no_memory(unsigned long piece)
{
    static const char before[] = "CalcSim Chess needs at least ", after[] = " KB more free memory.\n"
        "It runs on an Amiga with 1 MB and Kickstart 1.3 or KickSlopStart.\n";
    unsigned long all = piece > TABLE_LEAST ? piece + TABLE_LEAST : piece, free, largest, more;
    char digits[8];
    int n = sizeof digits;
    long out;
    screen_leave();                     /* else its picture would hide what is said */
    free = amiga_availmem(0);
    largest = amiga_availmem(MEMF_LARGEST);
    more = piece > largest ? piece - largest : 0;
    if (all > free && all - free > more)
        more = all - free;
    more = (more + 1023) >> 10;
    do
        digits[--n] = (char)('0' + more % 10);
    while ((more /= 10) != 0);
    if (amiga_bare) {
        static char text[] = "CalcSim Chess needs at least\n00000000 KB more free memory.\nIt runs on an Amiga with 1 MB.\n\n"
            "A click starts the machine again.";
        char *number = strchr(text, '\n') + 1;
        memset(number, ' ', sizeof digits);
        memcpy(number, digits + n, sizeof digits - (size_t)n);
        memmove(number + sizeof digits - n, number + sizeof digits, strlen(number + sizeof digits) + 1);
        bare_say(text);
        return;
    }
    out = amiga_output();
    amiga_write(out, before, sizeof before - 1);
    amiga_write(out, digits + n, (long)(sizeof digits - n));
    amiga_write(out, after, sizeof after - 1);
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
        screen_leave();
        free_all();
        amiga_return(a);
        return 0;                                   /* not reached */
    case SYS_WRITE:
        return amiga_bare ? c : amiga_write(out_fh, (const void *)b, c);
    case SYS_READ:
        return amiga_bare ? 0 : amiga_read(in_fh, (void *)b, c);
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
    memset(willi_bss4_start, 0, (size_t)(willi_bss4_end - willi_bss4_start));
    memset(willi_bss_start, 0, (size_t)(willi_bss_end - willi_bss_start));
    if (!amiga_bare) {
        out_fh = amiga_output();
        in_fh = amiga_input();
    }
    start_ticks = ticks_now();
    argc = split_args();
    status = main(argc, arg_v);
    free_all();
    return status;
}
