/*
 * pc.c -- Karl on a bare PC, for an emulated Pentium Pro without BIOS and operating system: an ELF program at 1 MB
 * (pc.ld), entered in flat 32-bit protected mode with
 *   EAX  the first free byte behind the program, a multiple of 4,096
 *   EBX  the end of the memory, also in ESP
 *   ECX  the command line, a string that ends in 0
 * Text goes through the first serial port (3F8h), polled. The program ends with HLT, its status in EAX. The clock is
 * the time stamp counter at KARL_HZ. The upper 8 MB are the stack's.
 *
 * After a reset the caches are off and all memory is uncacheable (Intel Architecture Software Developer's Manual,
 * volume 3, 11.10; cited after PPRO-CORE); no BIOS has changed that here, so the program does: every address is written back
 * (IA32_MTRR_DEF_TYPE = 806h) and CR0's CD and NW are cleared. Not for a PC with devices in its memory's range.
 *
 * KARL_PAGING: the memory is reached through pages of 4 KB, each at its own address, as a program under Windows NT reaches
 * it. Then the processor's 32 and 64 translation entries (IA SDM volume 3, table 11-1) count: without paging no access misses them.
 * Our own code, MIT licence.
 */
#include "sys.h"

#ifndef KARL_HZ
#define KARL_HZ 200000000u
#endif
#define STACK 0x800000u

int main(int argc, char **argv);
void exit(int status);

__asm__(".globl _start\n"
        "_start: movl %eax, %esi\n"
        "    movl %ecx, %edi\n"
        "    movl $0x2ff, %ecx\n"
        "    movl $0x806, %eax\n"
        "    xorl %edx, %edx\n"
        "    wrmsr\n"
        "    movl %cr0, %eax\n"
        "    andl $0x9fffffff, %eax\n"
        "    movl %eax, %cr0\n"
        "    movl %esi, %eax\n"
        "    movl %edi, %ecx\n"
        "    andl $-32, %esp\n"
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
#ifdef KARL_PAGING
    {   /* one table of 1,024 pages for each 4 MB, behind the program; then the directory */
        unsigned *entry = (unsigned *)top, *directory, pages = (to + 4095) >> 12, tables = (pages + 1023) >> 10, i;
        for (i = 0; i < tables * 1024; i++)
            entry[i] = i < pages ? i << 12 | 7 : 0;             /* present, writable, for users */
        directory = entry + tables * 1024;
        for (i = 0; i < 1024; i++)
            directory[i] = i < tables ? (unsigned)(entry + i * 1024) | 7 : 0;
        top = (unsigned)(directory + 1024);
        __asm__ volatile("movl %0, %%cr3; movl %%cr0, %%eax; orl $0x80000000, %%eax; movl %%eax, %%cr0; jmp 1f; 1:"
                         : : "r"(directory) : "eax", "memory");
    }
#endif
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
