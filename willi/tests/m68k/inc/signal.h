/* signal.h for Willi's freestanding 68k test build: the program runs alone, no signal arrives
 * (tests/m68k/libc.c accepts a handler and never calls it). */
#ifndef WILLI_M68K_SIGNAL_H
#define WILLI_M68K_SIGNAL_H
#define SIGUSR1 10
void (*signal(int sig, void (*handler)(int)))(int);
#endif
