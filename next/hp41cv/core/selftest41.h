/* The HP-41CV test vectors on the native core (see selftest41.c). */
#ifndef SELFTEST41_H
#define SELFTEST41_H
#include "hp41.h"

/* Loads a 4K ROM file by name into words; 0 on success. */
typedef int (*hp41_selftest_load_fn)(void *ctx, const char *name, unsigned short *words);
/* Loads a MOD file by name into the machine (port 0: its fixed pages); pages loaded or -1. */
typedef int (*hp41_selftest_mod_fn)(void *ctx, const char *name, struct hp41 *m, int port, char *err, int errlen);
typedef void (*hp41_selftest_out_fn)(void *ctx, const char *line);

int hp41_key_code_of(const char *id);
/* Runs the vectors; returns the number of failures (the transcript goes to out). */
int hp41_selftest(const char *vectors, hp41_selftest_load_fn load, hp41_selftest_mod_fn load_mod, void *ctx,
                  hp41_selftest_out_fn out, void *octx);
#endif
