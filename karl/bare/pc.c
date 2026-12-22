/*
 * pc.c -- Karl on a bare PC, for an emulated Pentium Pro without BIOS and operating system: an ELF program at 1 MB
 * (pc.ld), entered in flat 32-bit protected mode with
 *   EAX  the first free byte behind the program, a multiple of 4,096
 *   EBX  the end of the memory, also in ESP
 *   ECX  the command line, a string that ends in 0
 * Text goes through the first serial port (3F8h), polled. The program ends with HLT, its status in EAX. The clock is
 * the time stamp counter at KARL_HZ. The upper 8 MB are the stack's. Our own code, MIT licence.
 */
#include "sys.h"

#ifndef KARL_HZ
#define KARL_HZ 200000000u
#endif
#define STACK 0x800000u

int main(int argc, char **argv);
void exit(int status);

__asm__(".globl _start\n"
        "_start: andl $-32, %esp\n"
        "    subl $20, %esp\n"
        "    pushl %ecx\n"
        "    pushl %ebx\n"
        "    pushl %eax\n"
        "    call start\n");

static unsigned top, end;

static inline void out(unsigned port, unsigned char v) { __asm__ volatile("outb %b0, %w1" : : "a"(v), "d"(port)); }
static inline unsigned char in(unsigned port)
{
    unsigned char v;
    __asm__ volatile("inb %w1, %b0" : "=a"(v) : "d"(port));
    return v;
}

void start(unsigned from, unsigned to, char *line)
{
    static char *argv[64], name[] = "karl";
    int argc = 1;
    argv[0] = name;
    top = from;
    end = to - STACK;
    while (line && *line && argc < 63) {
        while (*line == ' ')
            *line++ = 0;
        if (*line)
            argv[argc++] = line;
        while (*line && *line != ' ')
            line++;
    }
    exit(main(argc, argv));
}

void sys_exit(int status) { __asm__ volatile("cli; hlt" : : "a"(status)); }

int sys_write(int fd, const char *s, int n)
{
    int i;
    (void)fd;
    for (i = 0; i < n; i++) {
        while (!(in(0x3fd) & 0x20))
            ;
        out(0x3f8, (unsigned char)s[i]);
    }
    return n;
}

int sys_read(char *s, int n)
{
    (void)n;
    while (!(in(0x3fd) & 1))
        ;
    *s = (char)in(0x3f8);
    return 1;
}

void *sys_more(unsigned n)
{
    unsigned p = top;
    if (n > end - top)
        return 0;
    top += n;
    return (void *)p;
}

void sys_back(void *p) { top = (unsigned)p; }

unsigned long long sys_microseconds(void)
{
    unsigned long long t;
    __asm__ volatile("rdtsc" : "=A"(t));
    return t / (KARL_HZ / 1000000u);
}
