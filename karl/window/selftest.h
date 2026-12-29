/*
 * selftest.h -- cschess.exe /selftest: the window tries itself and writes SELFTEST.TXT beside the program (win32/report.h).
 *
 * It opens its real window, plays three moves against Karl and ends by itself. The options in the registry are neither read nor written, and
 * the clipboard is left alone, for it may hold something of the user's.
 *
 * Our own code, MIT licence.
 */
#ifndef SELFTEST_H
#define SELFTEST_H
#include <windows.h>
#include "board.h"

int selftest_asked(const char *line);   /* does the command line ask for it? */
int selftest_on(void);
void selftest_start(void);              /* before the window: the report, the system, the functions, karl.exe's own test */
void selftest_window(HWND w);           /* the window has been made; 0: it has not */
/* Called with every tick of the window's clock. play makes a move for the player. 0: all is done, and the window may close. */
int selftest_tick(HWND w, void (*play)(u32 move), const char *(*game)(void));
int selftest_code(void);                /* for the end of the program: 0 if everything went well */
#endif
