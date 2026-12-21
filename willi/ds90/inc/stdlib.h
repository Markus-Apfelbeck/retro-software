/* D-NIX 5.3 (1989) has no <stdlib.h>: the declarations the engine uses, as its libc has them
 * (K&R: malloc returns char *). */
#ifndef DNIX_STDLIB_H
#define DNIX_STDLIB_H
#include <sys/types.h>
extern char *malloc();
extern void free();
extern int atoi();
extern long atol();
extern double atof();
extern long strtol();
extern void exit();
extern void abort();
#endif
