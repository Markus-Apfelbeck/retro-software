/* stddef.h for Willi's freestanding 68k test build (tests/m68k): the few names the engine uses. */
#ifndef WILLI_M68K_STDDEF_H
#define WILLI_M68K_STDDEF_H
typedef unsigned long size_t;
typedef long ptrdiff_t;
#define NULL ((void *)0)
#define offsetof(t, m) __builtin_offsetof(t, m)
#endif
