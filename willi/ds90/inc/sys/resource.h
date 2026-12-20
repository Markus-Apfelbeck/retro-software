/* D-NIX 5.3 has no getrusage(): the port's, from times() (HZ 50), dnixport.c. Only the user and
 * system times are filled. */
#ifndef DNIX_SYS_RESOURCE_H
#define DNIX_SYS_RESOURCE_H
#include <sys/time.h>
#define RUSAGE_SELF 0
struct rusage { struct timeval ru_utime, ru_stime; };
extern int getrusage();
#endif
