/*
 * linux.c -- Karl without a C library as a static Linux program: four system calls, for tools/p6sim.c, which counts
 * its instructions (a C library would bring instructions of its own). The time stands still, so that a run is the same
 * every time. Our own code, MIT licence.
 */
#include "sys.h"

int main(int argc, char **argv);

__asm__(".globl _start\n"
        "_start: movl %esp, %ebx\n"
        "    andl $-32, %esp\n"
        "    subl $24, %esp\n"
        "    leal 4(%ebx), %eax\n"
        "    pushl %eax\n"
        "    pushl (%ebx)\n"
        "    call main\n"
        "    pushl %eax\n"
        "    call exit\n");

static int call(int n, int a, int b, int c)
{
    int r;
    __asm__ volatile("int $0x80" : "=a"(r) : "0"(n), "b"(a), "c"(b), "d"(c) : "memory");
    return r;
}

void sys_exit(int status) { call(1, status, 0, 0); }
int sys_write(int fd, const char *s, int n) { return call(4, fd, (int)s, n); }
int sys_read(char *s, int n) { return call(3, 0, (int)s, n); }
unsigned long long sys_microseconds(void) { return 0; }

static unsigned top;

void *sys_more(unsigned n)
{
    unsigned p;
    if (!top)
        top = ((unsigned)call(45, 0, 0, 0) + 31) & ~31u;
    p = top;
    if ((unsigned)call(45, (int)(p + n), 0, 0) < p + n)
        return 0;
    top += n;
    return (void *)p;
}

void sys_back(void *p) { top = (unsigned)p; }
