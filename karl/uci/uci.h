/*
 * uci.h -- Karl: UCI front end. Our own code, MIT licence.
 */
#ifndef KARL_UCI_H
#define KARL_UCI_H

int uci_loop(void);
int uci_set_option(const char *name, const char *value);   /* 0 if known */

#endif
