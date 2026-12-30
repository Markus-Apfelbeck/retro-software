/*
 * report.h -- the self-test's report: a text file beside the program that says on which Windows the program runs and what works there.
 *
 * Each step is written to the disk before it is taken and its result behind it, so that the last line of a report that breaks off
 * shows where the program stopped. The report names no user, no computer and no folder.
 *
 * Our own code, MIT licence.
 */
#ifndef REPORT_H
#define REPORT_H
#include <windows.h>

#define REPORT_WINDOW "SELFTEST.TXT"
#define REPORT_KARL "KARLTEST.TXT"

int processor_fits(void);               /* has it CMOV, as every processor from the Pentium Pro on? */

int report_open(const char *file, HANDLE copy); /* beside the program; copy: a second place for the lines, or NULL. 0: no such file can be made */
void report_to(HANDLE out);             /* into an open file only */
void report_step(const char *what, ...);        /* "what ... ", on the disk when this returns */
void report_result(const char *what, ...);      /* the end of that line */
void report_line(const char *what, ...);
void report_system(void);               /* Windows, the processor, the code page */
void report_functions(void);            /* what the program imports, and whether each of them is there */
void report_close(void);

int beside(char *path, const char *file);       /* the file's path in the program's folder; path has MAX_PATH places */
/* A function that some Windows versions lack. It is asked for when it is needed: a missing one that is imported would keep the whole program
 * from starting, with a message of the system's that helps nobody. NULL: it is not there. */
FARPROC function(const char *dll, const char *name);
#endif
