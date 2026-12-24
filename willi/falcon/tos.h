/*
 * tos.h -- the calls of the Falcon's operating system that the program makes, as C functions: GEMDOS, BIOS and
 * XBIOS (The Atari Compendium, S. Sanders, 1994, chapters 2 to 4). A call's arguments stand in a structure as they
 * stand on the stack: GCC aligns a 68k long to two bytes, so the structure has no gaps. Our own code, MIT licence.
 */
#ifndef WILLI_TOS_H
#define WILLI_TOS_H

long tos_call(long trap, const void *args, long bytes);
const void *const *tos_fonts(void);
short *tos_line_a(void);
void tos_mousevec(void);
void tos_vbl(void);

#define TOS_GEMDOS 1
#define TOS_BIOS 13
#define TOS_XBIOS 14

typedef struct { short op; } TosNone;
typedef struct { short op, a; } TosWord;
typedef struct { short op; long a; } TosLong;
typedef struct { short op; long a; short b; } TosLongWord;
typedef struct { short op, a, b; long c; } TosWordsLong;
typedef struct { short op, handle; long bytes; void *buf; } TosFile;
typedef struct { short op; long log, phys; short rez; } TosScreen;

static __inline__ long tos_none(long trap, int op)
{
    TosNone t;
    t.op = (short)op;
    return tos_call(trap, &t, sizeof t);
}

static __inline__ long tos_word(long trap, int op, int a)
{
    TosWord t;
    t.op = (short)op;
    t.a = (short)a;
    return tos_call(trap, &t, sizeof t);
}

static __inline__ long tos_long(long trap, int op, long a)
{
    TosLong t;
    t.op = (short)op;
    t.a = a;
    return tos_call(trap, &t, sizeof t);
}

/* Runs a routine in supervisor mode, where the system's variables below $800 can be read (Supexec). */
static __inline__ long tos_supervisor(long (*routine)(void))
{
    return tos_long(TOS_XBIOS, 38, (long)routine);
}

long tos_alloc(long bytes, int kind);   /* Mxalloc: an address, or 0 */
void tos_free(long address);
#define TOS_ST_RAM 0                    /* memory the video hardware reads */
#define TOS_ANY_RAM 3

void screen_close(void);                /* screen.c; does nothing if no screen is open */

#endif
