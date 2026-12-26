/*
 * libc.c -- the part of the C library that Karl's console program needs, for a program without an operating system.
 *
 * The engine's object files are those of the Linux build. This file takes the C library's place, and one of two small
 * files the system's: linux.c (static, for the simulator tools/p6sim.c) or pc.c (a PC's serial port and halt, for an
 * emulated Pentium Pro; ELF at 1 MB, bare.ld). Files cannot be opened, so the commands "suite" and "abtest" say so.
 *
 * Compiled with -ffreestanding. Our own code, MIT licence.
 */
#include <stdarg.h>
#include <stddef.h>
#include "sys.h"

typedef struct bare_file { int fd; } FILE;
static FILE in_file = { 0 }, out_file = { 1 }, err_file = { 2 };
FILE *stdin = &in_file, *stdout = &out_file, *stderr = &err_file;

struct timeval { long tv_sec, tv_usec; };

void exit(int status)
{
    for (;;)
        sys_exit(status);
}

void abort(void)
{
    sys_write(2, "abort\n", 6);
    exit(134);
}

/* ---- memory and strings ---- */

void *memset(void *d, int c, size_t n)
{
    void *p = d;
    size_t words = n >> 2, rest = n & 3;
    unsigned v = (c & 255u) * 0x01010101u;
    __asm__ volatile("rep stosl" : "+D"(p), "+c"(words) : "a"(v) : "memory");
    __asm__ volatile("rep stosb" : "+D"(p), "+c"(rest) : "a"(v) : "memory");
    return d;
}

void *memcpy(void *d, const void *s, size_t n)
{
    void *p = d;
    size_t words = n >> 2, rest = n & 3;
    __asm__ volatile("rep movsl" : "+D"(p), "+S"(s), "+c"(words) : : "memory");
    __asm__ volatile("rep movsb" : "+D"(p), "+S"(s), "+c"(rest) : : "memory");
    return d;
}

void *memchr(const void *s, int c, size_t n)
{
    const unsigned char *p = s;
    for (; n; n--, p++)
        if (*p == (unsigned char)c)
            return (void *)p;
    return 0;
}

void *memmove(void *d, const void *s, size_t n)
{
    unsigned char *p = d;
    const unsigned char *q = s;
    if (p <= q || p >= q + n)
        return memcpy(d, s, n);
    while (n--)
        p[n] = q[n];
    return d;
}

int memcmp(const void *a, const void *b, size_t n)
{
    const unsigned char *p = a, *q = b;
    for (; n; n--, p++, q++)
        if (*p != *q)
            return *p < *q ? -1 : 1;
    return 0;
}

size_t strlen(const char *s)
{
    size_t n = 0;
    while (s[n])
        n++;
    return n;
}

int strcmp(const char *a, const char *b)
{
    while (*a && *a == *b)
        a++, b++;
    return (unsigned char)*a - (unsigned char)*b;
}

int strncmp(const char *a, const char *b, size_t n)
{
    for (; n; n--, a++, b++) {
        if (*a != *b)
            return (unsigned char)*a - (unsigned char)*b;
        if (!*a)
            return 0;
    }
    return 0;
}

char *strchr(const char *s, int c)
{
    for (;; s++) {
        if (*s == (char)c)
            return (char *)s;
        if (!*s)
            return NULL;
    }
}

char *strstr(const char *h, const char *n)
{
    size_t k = strlen(n);
    for (; *h; h++)
        if (strncmp(h, n, k) == 0)
            return (char *)h;
    return k ? NULL : (char *)h;
}

/* The input while the engine thinks (uci/input.c): without a system no line can come then, and reading waits by itself. */
struct pollfd;
int poll(struct pollfd *fds, unsigned long n, int ms);
int poll(struct pollfd *fds, unsigned long n, int ms)
{
    (void)fds, (void)n;
    return ms != 0;
}

int read(int fd, void *to, size_t n);
int read(int fd, void *to, size_t n)
{
    (void)fd;
    return sys_read(to, (int)n);
}

/* strtok: one tokenizer state, as the C library's (the UCI front end reads a move list with it). */
char *strtok(char *s, const char *delim)
{
    static char *next;
    char *tok;
    if (s)
        next = s;
    if (!next)
        return NULL;
    while (*next && strchr(delim, *next))
        next++;
    if (!*next) {
        next = NULL;
        return NULL;
    }
    tok = next;
    while (*next && !strchr(delim, *next))
        next++;
    if (*next)
        *next++ = 0;
    else
        next = NULL;
    return tok;
}

char *strcpy(char *d, const char *s)
{
    char *r = d;
    while ((*d++ = *s++) != 0)
        ;
    return r;
}

long strtol(const char *s, char **end, int base)
{
    long v = 0;
    int neg = 0;
    while (*s == ' ' || *s == '\t' || *s == '\n')
        s++;
    if (*s == '-' || *s == '+')
        neg = *s++ == '-';
    if (base == 0)
        base = 10;
    for (;; s++) {
        int d = *s >= '0' && *s <= '9' ? *s - '0' : *s >= 'a' && *s <= 'z' ? *s - 'a' + 10 : 99;
        if (d >= base)
            break;
        v = v * base + d;
    }
    if (end)
        *end = (char *)s;
    return neg ? -v : v;
}

int atoi(const char *s) { return (int)strtol(s, NULL, 10); }
long atol(const char *s) { return strtol(s, NULL, 10); }

/* Decimal numbers without an exponent. */
double strtod(const char *s, char **end)
{
    double v = 0, unit = 1;
    int neg = 0, point = 0;
    while (*s == ' ' || *s == '\t')
        s++;
    if (*s == '-' || *s == '+')
        neg = *s++ == '-';
    for (;; s++) {
        if (*s == '.' && !point)
            point = 1;
        else if (*s >= '0' && *s <= '9') {
            v = v * 10 + (*s - '0');
            if (point)
                unit *= 10;
        } else
            break;
    }
    if (end)
        *end = (char *)s;
    return (neg ? -v : v) / unit;
}

double atof(const char *s) { return strtod(s, NULL); }

size_t strcspn(const char *s, const char *stop)
{
    size_t n = 0;
    while (s[n] && !strchr(stop, s[n]))
        n++;
    return n;
}

/* The heap grows and is never given back, except for its last block (the table's size changes at the start). */
static char *last_block;

void *malloc(size_t n)
{
    char *p = sys_more((n + 31) & ~(size_t)31);
    if (p)
        last_block = p;
    return p;
}

void free(void *p)
{
    if (p && p == last_block)
        sys_back(p);
}

void *calloc(size_t n, size_t size)
{
    void *p = malloc(n * size);         /* small counts: the product fits */
    return p ? memset(p, 0, n * size) : NULL;
}

/* The old length is not kept: n bytes are copied, which are there, because the new block lies behind the old. */
void *realloc(void *old, size_t n)
{
    void *p = malloc(n);
    return p && old ? memcpy(p, old, n) : p;
}

/* ---- time, and what a program without a system has not got ---- */

int gettimeofday(struct timeval *tv, void *zone)
{
    unsigned long long us = sys_microseconds();
    (void)zone;
    tv->tv_sec = (long)(us / 1000000u);
    tv->tv_usec = (long)(us % 1000000u);
    return 0;
}

struct usage { struct timeval user, system; long other[14]; };
int getrusage(int who, struct usage *u)
{
    (void)who;
    gettimeofday(&u->user, 0);
    u->system.tv_sec = u->system.tv_usec = 0;
    return 0;
}

int getpid(void) { return 1; }
void (*signal(int sig, void (*handler)(int)))(int) { (void)sig, (void)handler; return 0; }
int profil(void *buffer, size_t size, size_t offset, unsigned scale) { (void)buffer, (void)size, (void)offset, (void)scale; return -1; }
FILE *fopen(const char *name, const char *mode) { (void)name, (void)mode; return NULL; }
int fclose(FILE *f) { (void)f; return -1; }
size_t fwrite(const void *p, size_t size, size_t n, FILE *f) { return f->fd ? (size_t)sys_write(f->fd, p, (int)(size * n)) / size : 0; }

/* ---- formatted output ---- */

struct sink { char *buf; size_t cap, len; };

static void put(struct sink *s, char c)
{
    if (s->len + 1 < s->cap)
        s->buf[s->len] = c;
    s->len++;
}

static void put_num(struct sink *s, unsigned long long v, int neg, unsigned base, int upper,
                    int width, int zero, int left, int plus)
{
    char d[24];
    int n = 0, len, pad;
    const char *digits = upper ? "0123456789ABCDEF" : "0123456789abcdef";
    do {
        unsigned long long q = v / base;
        d[n++] = digits[(int)(v - q * base)];
        v = q;
    } while (v);
    len = n + (neg || plus);
    pad = width > len ? width - len : 0;
    if (!left && !zero)
        while (pad-- > 0)
            put(s, ' ');
    if (neg)
        put(s, '-');
    else if (plus)
        put(s, '+');
    if (!left && zero)
        while (pad-- > 0)
            put(s, '0');
    while (n)
        put(s, d[--n]);
    if (left)
        while (pad-- > 0)
            put(s, ' ');
}

int vsnprintf(char *out, size_t cap, const char *f, va_list ap)
{
    struct sink s;
    s.buf = out;
    s.cap = cap;
    s.len = 0;
    for (; *f; f++) {
        int left = 0, zero = 0, plus = 0, width = 0, prec = -1, lng = 0;
        if (*f != '%') {
            put(&s, *f);
            continue;
        }
        for (f++;; f++) {
            if (*f == '-') left = 1;
            else if (*f == '0') zero = 1;
            else if (*f == '+') plus = 1;
            else if (*f == ' ') ;
            else break;
        }
        if (*f == '*') {
            width = va_arg(ap, int);
            f++;
        } else
            while (*f >= '0' && *f <= '9')
                width = width * 10 + *f++ - '0';
        if (*f == '.') {
            prec = 0;
            for (f++; *f >= '0' && *f <= '9'; f++)
                prec = prec * 10 + *f - '0';
        }
        while (*f == 'l' || *f == 'h' || *f == 'z') {
            if (*f == 'l')
                lng++;
            f++;
        }
        switch (*f) {
        case 'd': case 'i': {
            long long v = lng >= 2 ? va_arg(ap, long long) : lng ? va_arg(ap, long) : va_arg(ap, int);
            put_num(&s, v < 0 ? (unsigned long long)-v : (unsigned long long)v, v < 0, 10, 0, width, zero, left, plus);
            break;
        }
        case 'u': case 'x': case 'X': case 'o': {
            unsigned long long v = lng >= 2 ? va_arg(ap, unsigned long long)
                                 : lng ? va_arg(ap, unsigned long) : va_arg(ap, unsigned int);
            put_num(&s, v, 0, *f == 'u' ? 10 : *f == 'o' ? 8 : 16, *f == 'X', width, zero, left, 0);
            break;
        }
        case 'p':
            put_num(&s, (unsigned long)va_arg(ap, void *), 0, 16, 0, width, zero, left, 0);
            break;
        case 'c':
            put(&s, (char)va_arg(ap, int));
            break;
        case 's': {
            const char *t = va_arg(ap, const char *);
            int n = (int)strlen(t), pad;
            if (prec >= 0 && n > prec)
                n = prec;
            pad = width > n ? width - n : 0;
            if (!left)
                while (pad-- > 0)
                    put(&s, ' ');
            while (n--)
                put(&s, *t++);
            if (left)
                while (pad-- > 0)
                    put(&s, ' ');
            break;
        }
        case 'f': {                     /* rates and times: positive, at most six places */
            double v = va_arg(ap, double);
            unsigned long whole, scale = 1, part;
            int i;
            for (i = prec < 0 ? prec = 6 : prec; i > 0; i--)
                scale *= 10;
            whole = (unsigned long)v;
            part = (unsigned long)((v - whole) * scale + 0.5);
            if (part >= scale)
                part -= scale, whole++;
            put_num(&s, whole, 0, 10, 0, prec ? width - prec - 1 : width, zero, left, 0);
            if (prec) {
                put(&s, '.');
                put_num(&s, part, 0, 10, 0, prec, 1, 0, 0);
            }
            break;
        }
        case '%':
            put(&s, '%');
            break;
        default:
            put(&s, '%');
            if (*f)
                put(&s, *f);
            else
                f--;
        }
    }
    if (cap)
        out[s.len < cap ? s.len : cap - 1] = 0;
    return (int)s.len;
}

int snprintf(char *out, size_t n, const char *f, ...)
{
    va_list ap;
    int r;
    va_start(ap, f);
    r = vsnprintf(out, n, f, ap);
    va_end(ap);
    return r;
}

int sprintf(char *out, const char *f, ...)
{
    va_list ap;
    int r;
    va_start(ap, f);
    r = vsnprintf(out, 0x7fffffff, f, ap);
    va_end(ap);
    return r;
}

static int vfprint(int fd, const char *f, va_list ap)
{
    char buf[512];
    int n = vsnprintf(buf, sizeof buf, f, ap);
    sys_write(fd, buf, n < (int)sizeof buf ? n : (int)sizeof buf - 1);
    return n;
}

int printf(const char *f, ...)
{
    va_list ap;
    int r;
    va_start(ap, f);
    r = vfprint(1, f, ap);
    va_end(ap);
    return r;
}

int fprintf(FILE *fp, const char *f, ...)
{
    va_list ap;
    int r;
    va_start(ap, f);
    r = vfprint(fp->fd, f, ap);
    va_end(ap);
    return r;
}

int fputs(const char *t, FILE *fp) { return sys_write(fp->fd, t, (int)strlen(t)); }
int putchar(int c) { char ch = (char)c; sys_write(1, &ch, 1); return c; }
int puts(const char *t) { fputs(t, stdout); return putchar('\n'); }
int fflush(FILE *fp) { (void)fp; return 0; }
void setbuf(FILE *fp, char *b) { (void)fp, (void)b; }
int setvbuf(FILE *fp, char *b, int mode, size_t n) { (void)fp, (void)b, (void)mode, (void)n; return 0; }
void perror(const char *s) { fprintf(stderr, "%s: there are no files here\n", s); }

/* ---- input ---- */

char *fgets(char *s, int n, FILE *fp)
{
    static char buf[512];
    static int len, pos;
    int k = 0;
    if (fp->fd != 0 || n < 2)
        return NULL;
    while (k < n - 1) {
        if (pos == len) {
            len = sys_read(buf, sizeof buf);
            pos = 0;
            if (len <= 0) {
                len = 0;
                break;
            }
        }
        s[k++] = buf[pos++];
        if (s[k - 1] == '\n')
            break;
    }
    if (k == 0)
        return NULL;
    s[k] = 0;
    return s;
}

/* sscanf: white space, literal characters and %d, which is what the engine's FEN reader asks. */
int __isoc99_sscanf(const char *s, const char *f, ...)     /* the name glibc's header gives sscanf */
{
    va_list ap;
    int n = 0;
    va_start(ap, f);
    for (; *f; f++) {
        if (*f == ' ' || *f == '\t' || *f == '\n') {
            while (*s == ' ' || *s == '\t' || *s == '\n')
                s++;
        } else if (f[0] == '%' && f[1] == 'd') {
            char *e;
            long v;
            while (*s == ' ' || *s == '\t' || *s == '\n')
                s++;
            v = strtol(s, &e, 10);
            if (e == s || (e == s + 1 && (*s == '-' || *s == '+')))
                break;
            *va_arg(ap, int *) = (int)v;
            n++;
            s = e;
            f++;
        } else if (*f == *s)
            s++;
        else
            break;
    }
    va_end(ap);
    return n;
}

/* ---- 64-bit divisions, which the compiler calls ---- */

unsigned long long __udivmoddi4(unsigned long long n, unsigned long long d, unsigned long long *rem)
{
    unsigned long long q = 0, r = 0;
    int i;
    for (i = 63; i >= 0; i--) {
        r = r << 1 | (n >> i & 1);
        if (r >= d) {
            r -= d;
            q |= 1ULL << i;
        }
    }
    if (rem)
        *rem = r;
    return q;
}

unsigned long long __udivdi3(unsigned long long n, unsigned long long d) { return __udivmoddi4(n, d, 0); }

unsigned long long __umoddi3(unsigned long long n, unsigned long long d)
{
    unsigned long long r;
    __udivmoddi4(n, d, &r);
    return r;
}
