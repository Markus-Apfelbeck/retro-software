/* sys/time.h for Willi's freestanding 68k test build: the time is the runner's clock count. */
#ifndef WILLI_M68K_SYS_TIME_H
#define WILLI_M68K_SYS_TIME_H
struct timeval { long tv_sec; long tv_usec; };
int gettimeofday(struct timeval *tv, void *tz);
#endif
