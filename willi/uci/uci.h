/*
 * uci.h -- Willi: UCI front end. Our own code, MIT licence.
 */
#ifndef WILLI_UCI_H
#define WILLI_UCI_H

int uci_loop(void);
int uci_set_option(const char *name, const char *value);   /* 0 if known */

#endif
