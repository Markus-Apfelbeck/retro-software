/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * sim_port.h - the hook for the speed estimate: which rows of the network are
 * read.  On the chip an instruction without effect marks the place, on the
 * desktop the rows go to a file.  lx6cost.c puts the two together.
 */
#ifndef SIM_PORT_H
#define SIM_PORT_H

#ifdef __XTENSA__
#define SIMON_NET_SEEN(row) __asm__ volatile("excw")
#else
void sim_row(int number);
#define SIMON_NET_SEEN(row) sim_row(row)
#endif

#endif
