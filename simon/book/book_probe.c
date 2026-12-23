/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * book_probe.c -- looking a position up in a book. See FORMAT.md for the bytes.
 *
 * Bytes are read one by one: a book may lie in flash at any address, and one look-up of about
 * twelve steps a move is no place to save time.
 */
#include "book_probe.h"

enum { HEADER = 8, ENTRY = 8 };

static uint32_t word(const uint8_t *p)
{
    return p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24;
}

uint32_t book_key(const uint8_t half[32], uint8_t side, uint8_t castle, uint8_t ep)
{
    const uint8_t rest[4] = { side, castle, ep, 0 };
    uint32_t h = 2166136261u;                       /* FNV-1a, Fowler, Noll and Vo */
    for (int i = 0; i < 32; i++) h = (h ^ half[i]) * 16777619u;
    for (int i = 0; i < 4; i++)  h = (h ^ rest[i]) * 16777619u;
    return h;
}

static uint32_t key_at(const uint8_t *book, uint32_t i) { return word(book + HEADER + i * ENTRY); }

int book_check(const uint8_t *book, size_t bytes)
{
    if (!book || bytes < HEADER || book[0] != 'S' || book[1] != 'I' || book[2] != 'B' || book[3] != '1') return -1;
    uint32_t n = word(book + 4);
    if (n > (bytes - HEADER) / ENTRY) return -1;
    for (uint32_t i = 1; i < n; i++) if (key_at(book, i - 1) > key_at(book, i)) return -1;
    return 0;
}

int book_find(const uint8_t *book, uint32_t key, uint32_t *first)
{
    uint32_t n = word(book + 4), low = 0, high = n;
    while (low < high) {
        uint32_t mid = (low + high) / 2;
        if (key_at(book, mid) < key) low = mid + 1; else high = mid;
    }
    *first = low;
    int found = 0;
    while (low + (uint32_t)found < n && key_at(book, low + (uint32_t)found) == key) found++;
    return found;
}

uint16_t book_entry(const uint8_t *book, uint32_t i, uint8_t *weight, uint8_t *ply)
{
    const uint8_t *e = book + HEADER + i * ENTRY;
    *weight = e[6];
    *ply = e[7];
    return (uint16_t)(e[4] | e[5] << 8);
}

/* "NAM1", count, bytes of text; count times key and offset, sorted by key; the text. */
const char *book_name(const uint8_t *book, size_t bytes, uint32_t key)
{
    size_t start = HEADER + (size_t)word(book + 4) * ENTRY, room;
    if (bytes < start + 12) return 0;
    const uint8_t *names = book + start, *e;
    if (names[0] != 'N' || names[1] != 'A' || names[2] != 'M' || names[3] != '1') return 0;
    uint32_t n = word(names + 4), text = word(names + 8), low = 0, high = n;
    room = bytes - start - 12;
    if (n > room / 6 || text > room - n * 6 || !text || names[12 + n * 6 + text - 1]) return 0;
    while (low < high) {
        uint32_t mid = (low + high) / 2;
        if (word(names + 12 + mid * 6) < key) low = mid + 1; else high = mid;
    }
    e = names + 12 + low * 6;
    if (low == n || word(e) != key || (uint32_t)(e[4] | e[5] << 8) >= text) return 0;
    return (const char *)names + 12 + n * 6 + (e[4] | e[5] << 8);
}
