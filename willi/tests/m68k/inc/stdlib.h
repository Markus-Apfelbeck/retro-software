/* stdlib.h for Willi's freestanding 68k test build. */
#ifndef WILLI_M68K_STDLIB_H
#define WILLI_M68K_STDLIB_H
#include <stddef.h>
void *malloc(size_t n);
void *calloc(size_t n, size_t size);
void free(void *p);
int atoi(const char *s);
long atol(const char *s);
long strtol(const char *s, char **end, int base);
void abort(void);
void exit(int status);
#endif
