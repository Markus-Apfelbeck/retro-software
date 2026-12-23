/*
 * signal.h -- SIGUSR1 for the Windows build of Karl's console program: the signal by which a front end tells the
 * engine to move now (uci/uci.c). Windows has none; Ctrl+Break takes its place, which a program can send to another
 * on the same console (GenerateConsoleCtrlEvent, CTRL_BREAK_EVENT). The C library's own SIGBREAK does not serve:
 * its handler is removed after the first one, and the second ends the program. Our own code, MIT licence.
 */
#ifndef KARL_WIN32_SIGNAL_H
#define KARL_WIN32_SIGNAL_H

#define SIGUSR1 30
void karl_signal(int sig, void (*handler)(int));       /* SIGUSR1 only (win32/system.c) */
#define signal karl_signal
#endif
