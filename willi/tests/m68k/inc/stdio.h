/* stdio.h for Willi's freestanding 68k test build: output to the runner's standard output and
 * error (tests/m68k/libc.c), formatted by a small vsnprintf; lines from its standard input; no files. */
#ifndef WILLI_M68K_STDIO_H
#define WILLI_M68K_STDIO_H
#include <stddef.h>
#include <stdarg.h>
typedef struct willi_file { int fd; } FILE;
extern FILE *stdout, *stderr, *stdin;
#define EOF (-1)
int printf(const char *fmt, ...);
int fprintf(FILE *f, const char *fmt, ...);
int sprintf(char *out, const char *fmt, ...);
int snprintf(char *out, size_t n, const char *fmt, ...);
int vsnprintf(char *out, size_t n, const char *fmt, va_list ap);
int sscanf(const char *s, const char *fmt, ...);
int putchar(int c);
int puts(const char *s);
int fputs(const char *s, FILE *f);
int fflush(FILE *f);
void setbuf(FILE *f, char *buf);
char *fgets(char *s, int n, FILE *f);
#endif
