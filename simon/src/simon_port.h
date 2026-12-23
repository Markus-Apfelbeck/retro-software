/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * simon_port.h - the few things that differ from one target to the next.
 *
 * Everything has a default that is right for a desktop computer.  A port
 * defines its own values with -D or in a file named by SIMON_PORT_FILE.
 */
#ifndef SIMON_PORT_H
#define SIMON_PORT_H

#ifdef SIMON_PORT_FILE
#include SIMON_PORT_FILE
#endif

/* Functions that run once or more per position.  Fast code memory is scarce on
 * the ESP32 and everything else runs from flash through a small cache, so
 * only src/simon_hot.c uses this mark. */
#ifndef SIMON_HOT
#define SIMON_HOT
#endif

/* Small constant tables read in the same loops. */
#ifndef SIMON_HOT_DATA
#define SIMON_HOT_DATA
#endif

/* Positions searched per millisecond, used only to turn a time limit into a
 * node limit when the firmware has set no clock.  An estimate for the ESP32 at
 * 240 MHz; it errs on the slow side, so that a limit is rather undercut. */
#ifndef SIMON_NODES_PER_MS
#define SIMON_NODES_PER_MS 12
#endif

/* The clock is read once in this many positions. */
#ifndef SIMON_CLOCK_INTERVAL
#define SIMON_CLOCK_INTERVAL 8
#endif

#endif
