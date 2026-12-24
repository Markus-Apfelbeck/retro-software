/*
 * machine.h -- what a machine gives CalcSim Chess with a drawn board besides its screen (view.h): the names and
 * sizes of its own machine_config.h, and a few system calls, from which sys.c makes the C library's (tests/m68k/libc.c).
 *
 * machine_config.h, in the machine's directory, defines
 *   MACHINE_PROGRAM                 the program's name, "CalcSim Chess ..."
 *   MACHINE_STACK                   the bytes of stack the program's entry provides
 *   MACHINE_INVERSE, MACHINE_NORMAL the console's sequences for inverse video, or ""
 *   MACHINE_CRLF                    1 if a new line on the console is CR and LF
 *
 * Our own code, MIT licence.
 */
#ifndef WILLI_MACHINE_H
#define WILLI_MACHINE_H

#include "machine_config.h"

unsigned long machine_start_stamp(void);    /* the machine's clock at the program's start, in its own unit */

/* called by sys.c alone */
unsigned long machine_centiseconds(void);   /* a clock in 1/100 s that does not run backwards during the program */
long machine_read(void *to, long n);        /* a line of the console, or what a redirected input has; 0: its end */
long machine_write(const void *from, long n);
void *machine_alloc(unsigned long n);       /* a block of memory at an even address; 0: none */
void machine_free(void *block);
void machine_exit(int status);              /* does not come back */

/* what sys.c gives the program's entry */
int machine_run(const char *arguments, long n);  /* the command line without the program's name; main()'s result */

#endif
