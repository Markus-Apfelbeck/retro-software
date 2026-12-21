/* D-NIX 5.3 (1989) has no <stddef.h>: this one. size_t is sys/types.h's. */
#ifndef DNIX_STDDEF_H
#define DNIX_STDDEF_H
#include <sys/types.h>
#ifndef NULL
#define NULL 0
#endif
#define offsetof(t, m) ((size_t)&(((t *)0)->m))
#endif
