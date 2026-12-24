/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * bench.h - conformity and speed on a real board, see bench.c.
 */
#ifndef BENCH_H
#define BENCH_H

#ifdef __cplusplus
extern "C" {
#endif

/* Needs a task with 12 KB of stack, pinned to the core the engine will use.
 * Prints everything between two marker lines; takes one to three minutes. */
void bench_run(void);

#ifdef __cplusplus
}
#endif
#endif
