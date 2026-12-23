/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * mkbook.c -- compiles the hand-written lines into the bytes of a book.
 *
 *   mkbook lines.txt simon.book [ends.txt]
 *
 * Every move is checked by the referee of the match runner, so a slip of the pen in the lines
 * is an error here and not an illegal move on the board. Two entries for the same position
 * become one with their weights added. ends.txt receives every line in coordinate moves, for
 * the check that no line ends in a position the engine considers bad.
 */
#include "../tools/rules.h"
#include "book_probe.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { uint32_t key; uint16_t move; uint16_t weight; uint8_t ply; char fen[96]; } entry;

enum { ROOM = 16384 };
static entry all[ROOM];
static int   entries, positions, lines, faults;

static uint32_t key_of(const r_pos *p)
{
    static const char TYPE[] = "PNBRQK";
    uint8_t half[32] = {0};
    int ep = 0;
    for (int s = 0; s < 64; s++) {
        char c = p->sq[s];
        if (!c) continue;
        int v = (int)(strchr(TYPE, toupper((unsigned char)c)) - TYPE + 1) * 2 + (islower((unsigned char)c) != 0);
        half[s / 2] |= (uint8_t)(s & 1 ? v << 4 : v);
    }
    if (p->ep >= 0) for (int df = -1; df <= 1; df += 2) {
        int f = (p->ep & 7) + df, s = p->ep + (p->black ? 8 : -8) + df;
        if (f >= 0 && f < 8 && p->sq[s] == (p->black ? 'p' : 'P')) ep = p->ep + 1;
    }
    return book_key(half, (uint8_t)p->black, (uint8_t)p->castle, (uint8_t)ep);
}

static void add(const r_pos *p, r_move m, int weight, int ply)
{
    entry e = { key_of(p), (uint16_t)(m.from | m.to << 6), (uint16_t)weight, (uint8_t)ply, "" };
    r_fen(p, e.fen);
    /* Two different positions under one key would be a fault of the book, not of a visitor. */
    size_t board = strcspn(e.fen, " ") + 2;
    for (int i = 0; i < entries; i++) {
        if (all[i].key != e.key) continue;
        if (strncmp(all[i].fen, e.fen, board)) { fprintf(stderr, "key %08x twice: %s, %s\n", (unsigned)e.key, all[i].fen, e.fen); faults++; }
        if (all[i].move == e.move) { all[i].weight = (uint16_t)(all[i].weight + weight); return; }
    }
    if (entries == ROOM) { fprintf(stderr, "mkbook: more than %d entries\n", ROOM); exit(1); }
    all[entries++] = e;
}

static int by_key(const void *a, const void *b)
{
    const entry *x = a, *y = b;
    if (x->key != y->key) return x->key < y->key ? -1 : 1;
    if (x->weight != y->weight) return y->weight - x->weight;
    return x->move - y->move;
}

/* The move written in SAN; check marks may be missing. */
static int read_san(const r_pos *p, const char *san, r_move *m)
{
    r_move list[R_MAXMOVES];
    for (int i = r_legal(p, list); i-- > 0; ) {
        char s[12];
        r_to_san(p, list[i], s);
        s[strcspn(s, "+#")] = 0;
        if (!strcmp(s, san)) { *m = list[i]; return 1; }
    }
    return 0;
}

static void read_line(char *text, FILE *ends)
{
    char *colon = strchr(text, ':'), *x = 0;
    int weight = 1, ply = 0;
    r_pos p;
    if (!colon) { fprintf(stderr, "no colon: %s\n", text); faults++; return; }
    *colon = 0;
    if ((x = strrchr(text, ' ')) && x[1] == 'x' && isdigit((unsigned char)x[2])) weight = atoi(x + 2);
    r_parse(&p, R_START);
    lines++;
    for (char *t = strtok(colon + 1, " "); t; t = strtok(0, " "), ply++) {
        size_t n = strlen(t);
        int shunned = t[n - 1] == '?';
        char uci[6];
        r_move m;
        t[n - (size_t)shunned] = 0;
        t[strcspn(t, "+#")] = 0;
        if (!read_san(&p, t, &m)) { fprintf(stderr, "%s: move %d: %s is not legal\n", text, ply / 2 + 1, t); faults++; break; }
        if (!shunned) add(&p, m, weight, ply);
        r_to_uci(m, uci);
        if (ends) fprintf(ends, "%s%s", ply ? " " : "", uci);
        r_play(&p, m);
    }
    if (ends) fprintf(ends, "\t%s\n", text);
}

int main(int argc, char **argv)
{
    char text[1024];
    if (argc < 3) { fprintf(stderr, "usage: mkbook lines.txt simon.book [ends.txt]\n"); return 2; }
    FILE *in = fopen(argv[1], "r"), *ends = argc > 3 ? fopen(argv[3], "w") : 0;
    if (!in || (argc > 3 && !ends)) { perror("mkbook"); return 2; }
    while (fgets(text, sizeof text, in)) {
        text[strcspn(text, "\r\n")] = 0;
        if (text[0] && text[0] != '#') read_line(text, ends);
    }
    fclose(in);
    if (ends) fclose(ends);
    if (faults) { fprintf(stderr, "mkbook: %d faults, no book written\n", faults); return 1; }

    qsort(all, (size_t)entries, sizeof *all, by_key);
    size_t bytes = 8 + 8 * (size_t)entries;
    uint8_t *book = calloc(1, bytes);
    if (!book) return 2;
    memcpy(book, "SIB1", 4);
    for (int i = 0; i < 4; i++) book[4 + i] = (uint8_t)((unsigned)entries >> 8 * i);
    for (int i = 0; i < entries; i++) {
        uint8_t *e = book + 8 + 8 * i;
        for (int k = 0; k < 4; k++) e[k] = (uint8_t)(all[i].key >> 8 * k);
        e[4] = (uint8_t)all[i].move; e[5] = (uint8_t)(all[i].move >> 8);
        e[6] = (uint8_t)(all[i].weight > 255 ? 255 : all[i].weight);
        e[7] = all[i].ply;
        positions += !i || all[i].key != all[i - 1].key;
    }
    /* Read the result back the way the engine will. */
    if (book_check(book, bytes)) { fprintf(stderr, "mkbook: the finished book is not sound\n"); return 1; }
    for (int i = 0; i < entries; i++) {
        uint32_t first;
        uint8_t w, ply;
        int n = book_find(book, all[i].key, &first), seen = 0;
        for (int k = 0; k < n; k++) seen += book_entry(book, first + (uint32_t)k, &w, &ply) == all[i].move;
        if (seen != 1) { fprintf(stderr, "mkbook: entry %d not found again\n", i); return 1; }
    }
    FILE *out = fopen(argv[2], "wb");
    if (!out || fwrite(book, 1, bytes, out) != bytes || fclose(out)) { perror(argv[2]); return 2; }
    printf("%d lines, %d positions, %d moves, %zu bytes\n", lines, positions, entries, bytes);
    return 0;
}
