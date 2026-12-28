/*
 * loadtest.c -- what the Amiga program's loaders ask of the system, on a 680x0 model with exec's calls answered here (loadtest.py).
 *
 *   loadtest boot    the disk's own boot block with an aros.library in the ROM: it loads the intro and empties the caches before it
 *                    jumps there. Any other call from then on would come from the intro's code, and stops the test.
 *   loadtest intro   amiga/intro.c itself: load() of c/willi.pak from the disk's blocks with exec 34 and 37, the caches emptied by the
 *                    second alone and with nothing written to the hunks afterwards; upper() with the top of chip memory known, and with
 *                    the 0 that the AROS ROM of an Amiga 4000 leaves there.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#define memset intro_memset               /* the intro brings its own, and the test library has one */
#include "../../amiga/intro.c"
#undef memset

extern UByte test_disk[];               /* the disk's image, 901,120 bytes (loadtest.py) */
unsigned long amiga_sysbase, amiga_dosbase, intro_waves;
Bare *amiga_bare;

static ULong base[256];                 /* before the middle the jumps of exec's calls, from there on ExecBase */
#define EXEC ((ULong)&base[192])
static UByte memory[1024 * 1024];
static ULong used, allocated, abs_asked, emptied, sum_then;
static int boot_run;

static void fail(const char *what, long n)
{
    printf("loadtest FAILED: %s (%ld)\n", what, n);
    exit(1);
}

static ULong hunk_sum(void)
{
    ULong s = 0, i;
    int h;
    for (h = 0; h < hunks; h++)
        for (i = 8; i < hunk_size[h]; i += 4)
            s = (s << 1 | s >> 31) ^ LONG_AT(hunk[h], i);
    return s;
}

static ULong exec_call(long offset, ULong d0, ULong d1, ULong a0, ULong a1)
{
    if (boot_run && emptied)
        fail("a call after the caches were emptied", offset);
    switch (offset) {
    case AllocMem:
        d0 = (d0 + 7) & ~7ul;
        if (used + d0 > sizeof memory)
            fail("memory", (long)d0);
        used += d0;
        allocated = (ULong)memory + used - d0;
        memset((void *)allocated, d1 & MEMF_CLEAR ? 0 : 0xa5, d0);
        return allocated;
    case AllocAbs:
        abs_asked = a1;
        return a1;
    case CopyMem:
        memcpy((void *)a1, (void *)a0, d0);
        return 0;
    case -96:                           /* FindResident: the AROS ROM */
        return strcmp((char *)a1, "aros.library") == 0;
    case DoIO:
    case SendIO:
        if (WORD_AT(a1, 28) == CMD_READ)
            memcpy((void *)LONG_AT(a1, 40), test_disk + LONG_AT(a1, 44), LONG_AT(a1, 36));
        BYTE_AT(a1, 31) = 0;
        return 0;
    case CheckIO:
        return 1;
    case CacheClearU:
        emptied++;
        sum_then = hunk_sum();
        if (boot_run) {
            printf("loadtest boot: the caches are emptied before the intro starts\n");
            exit(0);
        }
        return 0;
    default:                            /* FreeMem, signals, devices: nothing to do */
        if (boot_run && offset != FreeMem)
            fail("the intro runs, and the caches were not emptied", offset);
        return 0;
    }
}

unsigned long amiga_call(unsigned long lib, long offset, long d0, long d1, long d2, long d3, long d4, long d5, unsigned long a0, unsigned long a1)
{
    (void)d2, (void)d3, (void)d4, (void)d5;
    return lib == EXEC ? exec_call(offset, (ULong)d0, (ULong)d1, a0, a1) : 0;
}

/* Exec's jump table for the boot block: each place calls exec_entry, which finds the offset from where it was called. */
ULong exec_jump(ULong place, ULong d0, ULong d1, ULong a1);
ULong exec_jump(ULong place, ULong d0, ULong d1, ULong a1)
{
    return exec_call((long)(place - 6 - EXEC), d0, d1, 0, a1);
}
void exec_entry(void), run_boot(ULong sysbase, ULong request);
__asm__ ("	.text\n"
    "	.even\n"
    "_exec_entry:	movem.l	%d0-%d1/%a1,-(%sp)\n"
    "	move.l	12(%sp),-(%sp)\n"
    "	jsr	_exec_jump\n"
    "	lea	20(%sp),%sp\n"
    "	rts\n"
    "_run_boot:	move.l	4(%sp),%a6\n"
    "	move.l	8(%sp),%a1\n"
    "	jmp	_test_disk+12\n");

/* What the intro has beside its loader: silent and unseen here. */
unsigned long amiga_next_hunk(void) { return 0; }
void amiga_tune_server(void) { }
int bare_rows(void) { return 256; }
int bare_open(unsigned long display, int fresh) { (void)display, (void)fresh; return 0; }
void bare_close(void) { }
void bare_colours(const unsigned short *rgb, int n) { (void)rgb, (void)n; }
int bare_take(unsigned long *class, unsigned short *code, int *x, int *y) { (void)class, (void)code, (void)x, (void)y; return 0; }
void bare_field(void) { }
void bare_say(const char *text) { fail(text, 0); }
int sound_open(void) { return 0; }
void sound_close(void) { }
void tune_play(void) { }

static void test_upper(void)
{
    LONG_AT(EXEC, 62) = 0x80000;
    if (upper(41280) != ((0x80000 - 41280) & ~7ul) || !abs_asked)
        fail("not at the top of chip memory", (long)abs_asked);
    abs_asked = 0;
    LONG_AT(EXEC, 62) = 0;
    if (upper(41280) != allocated || abs_asked)
        fail("an address below 0 was asked for", (long)abs_asked);
}

static void test_load(int version)
{
    static Bare bare;
    ULong first;
    bare.key[1] = LONG_AT(test_disk, 1016);     /* c/willi.pak's header block, where mkadf.py has named it */
    amiga_bare = &bare;
    WORD_AT(EXEC, 20) = (UWord)version;
    emptied = used = 0;
    hunks = part = unpacked = all_in = 0;
    first = load("c/willi.pak");
    if (!first)
        fail("the program was not loaded with exec", version);
    if (emptied != (version >= 37))
        fail("the caches: calls", (long)emptied);
    if (emptied && sum_then != hunk_sum())
        fail("the program was written to after the caches were emptied", version);
}

int main(int argc, char **argv)
{
    static ULong request[14];
    int i;
    amiga_sysbase = EXEC;
    if (argc > 1 && strcmp(argv[1], "boot") == 0) {
        for (i = 6; i <= 126 * 6; i += 6) {
            WORD_AT(EXEC, -i) = 0x4eb9;         /* JSR */
            LONG_AT(EXEC, -i + 2) = (ULong)exec_entry;
        }
        LONG_AT(4, 0) = EXEC;                   /* where every program finds it */
        boot_run = 1;
        run_boot(EXEC, (ULong)request);
        fail("the boot block came back", 0);
    }
    test_upper();
    test_load(34);
    test_load(37);
    printf("loadtest intro: the picture's memory, the program's loading and the caches as they should be\n");
    return 0;
}
