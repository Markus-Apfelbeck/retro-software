/*
 * libc.c -- the small C library of Willi's freestanding 68k test build (tests/m68k).
 *
 * The engine runs here on tools/m68k-run's 680x0 models with no operating system: this file gives
 * it what it asks of a C library (formatted output, a few string functions, sscanf for a FEN's
 * move counters, a heap) on top of the runner's system calls, and the arithmetic helpers a
 * compiler calls for operations the processor lacks: on the 68000 and 68010 every 32-bit
 * multiply and divide, on every model the 64-bit ones. The helpers are written so that the
 * compiler cannot turn them back into calls of themselves: products from 16-bit halves by the
 * 68000's mulu.w, written as an instruction (GCC 13 compiles a product of two unsigned shorts
 * for the 68000 as a call of __mulsi3, which inside __mulsi3 never ends), quotients by shift and
 * subtract.
 *
 * Floating point is not provided. The engine uses it only for rates and times in its printed
 * reports, which the test build does not print; an operation that needs a helper ends the run
 * with a message (fp_unsupported), and %f prints "?".
 *
 * Our own code, MIT licence.
 */
#include <stddef.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>

/* ---- the runner's system calls (tools/m68k-run/src/main.rs) ----
 *
 * Or, built with -DWILLI_SYS_EXTERN, an operating system's (amiga/amigaos.c, 20 Dec 2026): the
 * program then supplies willi_sys() with the same numbers and arguments, and two more calls for
 * the heap, which there comes from the system's allocator: SYS_ALLOC (bytes: an address or 0)
 * and SYS_FREE (an address SYS_ALLOC gave). */

#ifdef WILLI_SYS_EXTERN
long willi_sys(long n, long a, long b, long c);
#define sys willi_sys
#define SYS_ALLOC 8
#define SYS_FREE 9
#else
static long sys(long n, long a, long b, long c)
{
    register long d0 __asm__("d0") = n;
    register long d1 __asm__("d1") = a;
    register long d2 __asm__("d2") = b;
    register long d3 __asm__("d3") = c;
    __asm__ volatile("trap #0" : "+d"(d0) : "d"(d1), "d"(d2), "d"(d3) : "memory", "cc");
    return d0;
}
#endif

#define SYS_EXIT 1
#define SYS_WRITE 2
#define SYS_READ 4
#define SYS_CLOCK 6
#define SYS_RAMTOP 7

void exit(int status)
{
    for (;;)
        sys(SYS_EXIT, status, 0, 0);
}

void abort(void)
{
    static const char m[] = "abort\n";
    sys(SYS_WRITE, 2, (long)m, sizeof m - 1);
    exit(134);
}

static FILE out_file = { 1 }, err_file = { 2 }, in_file = { 0 };
FILE *stdout = &out_file, *stderr = &err_file, *stdin = &in_file;

/* ---- strings and memory ---- */

/* Long words where the destination allows (the tables a search clears are megabytes long). */
void *memset(void *d, int c, size_t n)
{
    unsigned char *p = d;
    unsigned long w = (unsigned char)c;
    w |= w << 8;
    w |= w << 16;
    while (n && ((unsigned long)p & 3)) {
        *p++ = (unsigned char)c;
        n--;
    }
    for (; n >= 4; n -= 4, p += 4)
        *(unsigned long *)p = w;
    while (n--)
        *p++ = (unsigned char)c;
    return d;
}

void *memcpy(void *d, const void *s, size_t n)
{
    unsigned char *p = d;
    const unsigned char *q = s;
    while (n--)
        *p++ = *q++;
    return d;
}

void *memmove(void *d, const void *s, size_t n)
{
    unsigned char *p = d;
    const unsigned char *q = s;
    if (p < q)
        while (n--)
            *p++ = *q++;
    else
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

/* ---- the heap: from the end of the program up to 64 KB below the top of the RAM (the stack
 * and the arguments); free() keeps the memory, which a test run never misses. With an
 * operating system's calls, its allocator's. ---- */

#ifdef SYS_ALLOC
void *malloc(size_t n) { return (void *)sys(SYS_ALLOC, (long)n, 0, 0); }
void free(void *p) { if (p) sys(SYS_FREE, (long)p, 0, 0); }
#else
extern char _end[];
static unsigned long heap_next, heap_limit;

void *malloc(size_t n)
{
    unsigned long p;
    if (!heap_next) {
        heap_next = ((unsigned long)_end + 15) & ~15ul;
        heap_limit = (unsigned long)sys(SYS_RAMTOP, 0, 0, 0) - 0x10000;
    }
    p = heap_next;
    if (n > heap_limit - p)
        return NULL;
    heap_next = (p + n + 15) & ~15ul;
    return (void *)p;
}

void free(void *p) { (void)p; }
#endif

void *calloc(size_t n, size_t size)
{
    unsigned long total = (unsigned long)n * size;   /* small counts: one 32-bit product */
    void *p = malloc(total);
    if (p)
        memset(p, 0, total);
    return p;
}

/* ---- time ---- */

/* The runner's counters: c[0..1] instructions retired, c[2..3] clocks (64 bits, high word first). */
void m68k_counters(unsigned long c[4])
{
    sys(SYS_CLOCK, (long)c, 0, 0);
}

#ifdef WILLI_CLOCK_EXTERN
/* gettimeofday() is the system's file's (amiga/amigaos.c): there a clock need not pass through a count of clocks. */
#elif defined(WILLI_M68K_HZ)
/* The machine's own time: the runner's clocks at the processor's clock rate WILLI_M68K_HZ (a
 * multiple of 1 MHz), so that the engine's time limits are the real machine's (the UCI program
 * of uci68k.c). */
int gettimeofday(struct timeval *tv, void *tz)
{
    unsigned long c[4];
    unsigned long long us;
    (void)tz;
    sys(SYS_CLOCK, (long)c, 0, 0);
    us = (((unsigned long long)c[2] << 32) | c[3]) / (WILLI_M68K_HZ / 1000000ul);
    tv->tv_sec = (long)(us / 1000000ull);
    tv->tv_usec = (long)(us % 1000000ull);
    return 0;
}
#else
/* The count of retired instructions, read as microseconds (the identity runs: a time that does
 * not depend on the model's clocks). */
int gettimeofday(struct timeval *tv, void *tz)
{
    unsigned long c[4];
    (void)tz;
    sys(SYS_CLOCK, (long)c, 0, 0);
    tv->tv_sec = (long)(c[1] / 1000000ul);
    tv->tv_usec = (long)(c[1] % 1000000ul);
    return 0;
}
#endif

/* ---- the process: one program, no signals ---- */

void (*signal(int sig, void (*handler)(int)))(int)
{
    (void)sig;
    (void)handler;
    return 0;
}

int getpid(void) { return 1; }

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
        case 'f': case 'e': case 'g':
            (void)va_arg(ap, double);   /* eight bytes from the list; no arithmetic on them */
            put(&s, '?');
            break;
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
    sys(SYS_WRITE, fd, (long)buf, n < (int)sizeof buf ? n : (int)sizeof buf - 1);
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

int fputs(const char *t, FILE *fp) { return (int)sys(SYS_WRITE, fp->fd, (long)t, (long)strlen(t)); }
int puts(const char *t) { fputs(t, stdout); return putchar('\n'); }
int putchar(int c) { char ch = (char)c; sys(SYS_WRITE, 1, (long)&ch, 1); return c; }
int fflush(FILE *fp) { (void)fp; return 0; }
void setbuf(FILE *fp, char *b) { (void)fp; (void)b; }

/* ---- input: standard input only, a line at a time ---- */

/* The runner's read returns what the host's standard input has (several lines, or part of one),
 * so the bytes after a line wait here for the next call. */
static char in_buf[1024];
static int in_len, in_pos;

/* Before each read of standard input the program reports the clocks it has run so far:
 * "info string clocks HHHHHHHHLLLLLLLL" (hexadecimal, 64 bits). Read before a command and again
 * before the next one, the two give the machine time the command took (the UCI program of
 * uci68k.c, -DWILLI_M68K_CLOCK_LINES; the line is a UCI comment). */
static void clock_line(void)
{
#ifdef WILLI_M68K_CLOCK_LINES
    unsigned long c[4];
    sys(SYS_CLOCK, (long)c, 0, 0);
    printf("info string clocks %08lx%08lx\n", c[2], c[3]);
#endif
}

char *fgets(char *s, int n, FILE *fp)
{
    int k = 0;
    if (fp->fd != 0 || n < 2)
        return NULL;
    clock_line();
    while (k < n - 1) {
        char ch;
        if (in_pos == in_len) {
            long got = sys(SYS_READ, 0, (long)in_buf, sizeof in_buf);
            if (got <= 0)
                break;
            in_len = (int)got;
            in_pos = 0;
        }
        ch = in_buf[in_pos++];
        s[k++] = ch;
        if (ch == '\n')
            break;
    }
    if (k == 0)
        return NULL;
    s[k] = 0;
    return s;
}

/* sscanf: white space, literal characters and %d, which is what the engine's FEN reader asks. */
int sscanf(const char *s, const char *f, ...)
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

/* ---- the compiler's arithmetic helpers ---- */

/* a * b for 16-bit a and b: the 68000's MULU.W, 16 x 16 -> 32 bits. */
static unsigned long mulu16(unsigned short a, unsigned short b)
{
    unsigned long r = a;
    __asm__("mulu.w %1,%0" : "+d"(r) : "dm"(b) : "cc");
    return r;
}

/* a * b modulo 2^32 from 16-bit halves: three MULU.W, never a call. */
unsigned long __mulsi3(unsigned long a, unsigned long b)
{
    unsigned short al = (unsigned short)a, ah = (unsigned short)(a >> 16);
    unsigned short bl = (unsigned short)b, bh = (unsigned short)(b >> 16);
    unsigned long lo = mulu16(al, bl);
    unsigned long mid = mulu16(al, bh) + mulu16(ah, bl);
    return lo + (mid << 16);
}

/* n / d and n % d, unsigned, by shift and subtract (d != 0). */
static unsigned long udivmod32(unsigned long n, unsigned long d, unsigned long *rem)
{
    unsigned long q = 0, r = 0;
    int i;
    for (i = 31; i >= 0; i--) {
        r = (r << 1) | ((n >> i) & 1);
        if (r >= d) {
            r -= d;
            q |= 1ul << i;
        }
    }
    *rem = r;
    return q;
}

unsigned long __udivsi3(unsigned long n, unsigned long d) { unsigned long r; return udivmod32(n, d, &r); }
unsigned long __umodsi3(unsigned long n, unsigned long d) { unsigned long r; udivmod32(n, d, &r); return r; }

long __divsi3(long n, long d)
{
    unsigned long r, q = udivmod32(n < 0 ? -(unsigned long)n : (unsigned long)n,
                                   d < 0 ? -(unsigned long)d : (unsigned long)d, &r);
    return (n < 0) != (d < 0) ? -(long)q : (long)q;
}

long __modsi3(long n, long d)
{
    unsigned long r;
    udivmod32(n < 0 ? -(unsigned long)n : (unsigned long)n, d < 0 ? -(unsigned long)d : (unsigned long)d, &r);
    return n < 0 ? -(long)r : (long)r;
}

/* 32 x 32 -> 64 from 16-bit halves. */
static unsigned long long mul32x32(unsigned long a, unsigned long b)
{
    unsigned short al = (unsigned short)a, ah = (unsigned short)(a >> 16);
    unsigned short bl = (unsigned short)b, bh = (unsigned short)(b >> 16);
    unsigned long ll = mulu16(al, bl), lh = mulu16(al, bh);
    unsigned long hl = mulu16(ah, bl), hh = mulu16(ah, bh);
    unsigned long mid = (ll >> 16) + (lh & 0xffff) + (hl & 0xffff);
    unsigned long lo = (ll & 0xffff) | (mid << 16);
    unsigned long hi = hh + (lh >> 16) + (hl >> 16) + (mid >> 16);
    return (unsigned long long)hi << 32 | lo;
}

unsigned long long __muldi3(unsigned long long a, unsigned long long b)
{
    unsigned long ah = (unsigned long)(a >> 32), al = (unsigned long)a;
    unsigned long bh = (unsigned long)(b >> 32), bl = (unsigned long)b;
    unsigned long long p = mul32x32(al, bl);
    unsigned long cross = __mulsi3(al, bh) + __mulsi3(ah, bl);
    return p + ((unsigned long long)cross << 32);
}

static unsigned long long udivmod64(unsigned long long n, unsigned long long d, unsigned long long *rem)
{
    unsigned long long q = 0, r = 0;
    int i;
    for (i = 63; i >= 0; i--) {
        r = r + r + ((n >> 63) & 1);   /* shifts by constants: no helper calls */
        n = n + n;
        q = q + q;
        if (r >= d) {
            r -= d;
            q |= 1;
        }
    }
    *rem = r;
    return q;
}

unsigned long long __udivdi3(unsigned long long n, unsigned long long d) { unsigned long long r; return udivmod64(n, d, &r); }
unsigned long long __umoddi3(unsigned long long n, unsigned long long d) { unsigned long long r; udivmod64(n, d, &r); return r; }

long long __divdi3(long long n, long long d)
{
    unsigned long long r, q = udivmod64(n < 0 ? -(unsigned long long)n : (unsigned long long)n,
                                        d < 0 ? -(unsigned long long)d : (unsigned long long)d, &r);
    return (n < 0) != (d < 0) ? -(long long)q : (long long)q;
}

long long __moddi3(long long n, long long d)
{
    unsigned long long r;
    udivmod64(n < 0 ? -(unsigned long long)n : (unsigned long long)n,
              d < 0 ? -(unsigned long long)d : (unsigned long long)d, &r);
    return n < 0 ? -(long long)r : (long long)r;
}

/* The software floating point the 68000 build would need: never on the tested paths. */
static void fp_unsupported(const char *what)
{
    fprintf(stderr, "m68k test build: floating point (%s) is not supported here\n", what);
    exit(99);
}

double __adddf3(double a, double b) { (void)a; (void)b; fp_unsupported("add"); return 0; }
double __subdf3(double a, double b) { (void)a; (void)b; fp_unsupported("subtract"); return 0; }
double __muldf3(double a, double b) { (void)a; (void)b; fp_unsupported("multiply"); return 0; }
double __divdf3(double a, double b) { (void)a; (void)b; fp_unsupported("divide"); return 0; }
double __floatsidf(long a) { (void)a; fp_unsupported("convert"); return 0; }
double __floatunsidf(unsigned long a) { (void)a; fp_unsupported("convert"); return 0; }
double __floatdidf(long long a) { (void)a; fp_unsupported("convert"); return 0; }
long __fixdfsi(double a) { (void)a; fp_unsupported("convert"); return 0; }
int __ltdf2(double a, double b) { (void)a; (void)b; fp_unsupported("compare"); return 0; }
int __gtdf2(double a, double b) { (void)a; (void)b; fp_unsupported("compare"); return 0; }
int __ledf2(double a, double b) { (void)a; (void)b; fp_unsupported("compare"); return 0; }
int __gedf2(double a, double b) { (void)a; (void)b; fp_unsupported("compare"); return 0; }
int __eqdf2(double a, double b) { (void)a; (void)b; fp_unsupported("compare"); return 0; }
int __nedf2(double a, double b) { (void)a; (void)b; fp_unsupported("compare"); return 0; }
