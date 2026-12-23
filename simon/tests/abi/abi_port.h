/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * abi_port.h - the five things the conformity test needs from its surroundings.
 *
 * port/posix.c serves a desktop, port/linux32.c a 32-bit program without any C
 * library, port/esp32.c a FreeRTOS task on the chip.  Another board needs one
 * more file of this kind and nothing else.
 */
#ifndef ABI_PORT_H
#define ABI_PORT_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Prints a string, without adding a line end. */
void abi_port_write(const char *text);

/* Free-running microseconds, wrapping at 2^32.  Where the machine is shared, the
 * time of this thread alone, so that a busy desktop fails no test. */
uint32_t abi_port_micros(void);

/* One block of memory for the arena and its guards; at least 96 KB + 1 KB. */
void *abi_port_block(size_t *bytes);
void abi_port_release(void *block);

/* Runs fn(argument) on a fresh stack and returns how many bytes of it were used. */
uint32_t abi_port_on_stack(void (*fn)(void *), void *argument);

/* The test itself: returns the number of failed checks.  `all` = 0 prints the
 * failed ones only. */
int abi_test_run(int all);

#ifdef __cplusplus
}
#endif
#endif
