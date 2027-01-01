/*
 * uci.h -- Willi: UCI front end. Our own code, MIT licence.
 */
#ifndef WILLI_UCI_H
#define WILLI_UCI_H

int uci_loop(void);
int uci_set_option(const char *name, const char *value);   /* 0 if known */

#ifdef WILLI_READS_WHILE_THINKING
#define UCI_LINE 8192               /* a game of 1,000 plies fits */
#define UCI_HASH_MAX 256            /* megabytes */
/* What such a program's host supplies. A line comes without its end; 1: a line, 0: none yet, -1: no more will come. */
int uci_take_line(char *line, int size);    /* never waits */
int uci_wait_line(char *line, int size);    /* 1 or -1 */
long uci_clock_ms(void);
int uci_room_for(long kilobytes);           /* for a table, with something left for the system */
#endif

#endif
