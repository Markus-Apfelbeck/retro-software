/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * workload.h - see workload.c.
 */
#ifndef WORKLOAD_H
#define WORKLOAD_H

#include "simon.h"

#define WORKLOAD_POSITIONS 6
#define WORKLOAD_ARENA (108u * 1024u)      /* the check sums hold for this size only */
extern const char *const workload_positions[WORKLOAD_POSITIONS];

/* Searches `nodes` positions; returns a check sum over move, value and depth. */
uint32_t workload_run(int position, uint32_t nodes, simon_info_t *info);

#endif
