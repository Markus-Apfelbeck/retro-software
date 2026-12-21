/* D-NIX 5.3's <string.h> declares the functions but not size_t or strtok()/strstr(), which the engine's callers use:
 * sys/types.h first, then the system header by its full path. */
#ifndef DNIX_STRING_H
#define DNIX_STRING_H
#include <sys/types.h>
#include "/usr/include/string.h"
/* not declared there: strtok() is in libc; strstr() (ANSI) is the port's, dnixport.c */
extern char *strtok();
extern char *strstr();
#endif
