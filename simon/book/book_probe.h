/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * book_probe.h -- looking a position up in a book of the form described in FORMAT.md.
 * Freestanding: no memory of its own, no files, no 64-bit arithmetic.
 */
#ifndef SIMON_BOOK_PROBE_H
#define SIMON_BOOK_PROBE_H

#include <stddef.h>
#include <stdint.h>

/* The position as the key wants it. half: 32 bytes, two squares each, a1 in the lower half of
 * the first; ep: 1 + the square if a capture there is possible in appearance, else 0. */
uint32_t book_key(const uint8_t half[32], uint8_t side, uint8_t castle, uint8_t ep);

/* 0 when the bytes are a sound book, else -1. Reads the header and the order of the keys. */
int book_check(const uint8_t *book, size_t bytes);

/* How many moves the book has for the key; *first is the index of the first of them. */
int book_find(const uint8_t *book, uint32_t key, uint32_t *first);

/* Entry i: returns the move (from | to << 6) and, in bits 12..15, its repertoires. */
uint16_t book_entry(const uint8_t *book, uint32_t i, uint8_t *weight, uint8_t *ply);

/* What the opening is called that reaches this position, or 0 if the name does not change here:
 * a display keeps the last one it was given. */
const char *book_name(const uint8_t *book, size_t bytes, uint32_t key);

#endif
