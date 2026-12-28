/* amigaos.h -- the AmigaOS calls of amigaos.s, as C functions (see there). Our own code, MIT. */
#ifndef WILLI_AMIGAOS_H
#define WILLI_AMIGAOS_H

#define MEMF_CHIP 2ul
#define MEMF_FAST 4ul
#define MEMF_LARGEST 0x20000ul

extern unsigned long amiga_sysbase, amiga_dosbase, amiga_arg_line;
extern long amiga_arg_len;

long amiga_read(long fh, void *buf, long len);
long amiga_write(long fh, const void *buf, long len);
long amiga_input(void);
long amiga_output(void);
void amiga_datestamp(long ds[3]);
unsigned long amiga_allocmem(unsigned long size, unsigned long requirements);
void amiga_freemem(unsigned long address, unsigned long size);
unsigned long amiga_availmem(unsigned long requirements);
unsigned long amiga_setsignal(unsigned long new_signals, unsigned long mask);
unsigned long amiga_stack_base(void);
unsigned long amiga_next_hunk(void);
unsigned long amiga_call(unsigned long base, long offset, long d0, long d1, long d2, long d3, long d4, long d5,
                         unsigned long a0, unsigned long a1);
void amiga_return(long status);
void amiga_delay(long ticks);           /* dos Delay(): 1/50 s each, at least 1 */
void amiga_wait(long ticks);            /* the same, with or without AmigaDOS (amigaos.c) */
void amiga_add_child(void *task);       /* exec AddTask() of a task that runs amiga_child_body() and ends */
extern unsigned long amiga_stack_bytes; /* the program's stack */
extern volatile long amiga_child_ended;

/* Said when the program cannot start: the title picture goes, and how much is missing at least. `piece` is what was asked
 * for in one piece; the engine's stack and its smallest table are needed in all. */
#define TABLE_LEAST (32 * 1024ul + 64)  /* c/search.c, search_init(), with the heap's own words */
void amiga_no_memory(unsigned long piece);

unsigned long amiga_ticks(void);
unsigned long amiga_start_ticks(void);  /* the program's start, 1/50 s since 1 Jan 1978 */        /* 1/50 s since the program started (amigaos.c) */

/* A second line of work below the program's priority: run() in a task of its own, one at a time
 * (amigaos.c). It may call no dos function; the clock stands still for it. */
void amiga_child_start(void (*run)(void));
int amiga_child_runs(void);
void amiga_child_body(void);            /* for amigaos.s */

extern unsigned long amiga_heap_bytes;  /* bytes the heap holds now (amigaos.c) */

#endif
