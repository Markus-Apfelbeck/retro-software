/*
 * sys/resource.h -- getrusage() for the Windows build of Willi's console program (win32/system.c): the processor time
 * of this process, which the benches print. Our own code, MIT licence.
 */
#ifndef WILLI_WIN32_RESOURCE_H
#define WILLI_WIN32_RESOURCE_H
#include <sys/time.h>

#define RUSAGE_SELF 0
struct rusage {
    struct timeval ru_utime, ru_stime;
};
int getrusage(int who, struct rusage *ru);
#endif
