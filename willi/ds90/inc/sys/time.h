/* D-NIX 5.3 has no gettimeofday(): the port's, from times() (HZ 50: 20 ms steps), dnixport.c. */
#ifndef DNIX_SYS_TIME_H
#define DNIX_SYS_TIME_H
struct timeval { long tv_sec; long tv_usec; };
extern int gettimeofday();
#endif
