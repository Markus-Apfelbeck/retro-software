/* sys.h -- what libc.c asks of the machine; linux.c and pc.c answer it. Our own code, MIT licence. */
#ifndef KARL_BARE_SYS_H
#define KARL_BARE_SYS_H

void sys_exit(int status);
int sys_write(int fd, const char *s, int n);            /* the count written */
int sys_read(char *s, int n);                           /* waits; the count read, 0 at the end */
void *sys_more(unsigned n);                             /* n more bytes of memory (a multiple of 32), or 0 */
void sys_back(void *p);                                 /* the memory from p on is free again */
unsigned long long sys_microseconds(void);

#endif
