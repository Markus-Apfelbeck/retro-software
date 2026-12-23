/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * mkbook.c -- compiles the hand-written lines into the bytes of a book.
 *
 *   mkbook [-p PLIES] [-x COUNT] [-e ENDS] OUT.book LINES.txt...
 *
 * -p cuts every line after PLIES half-moves, -x takes only lines that count COUNT times or more:
 * the two ways to a smaller book. The format of the lines is explained in docs/BOOK.md, that of
 * the bytes in FORMAT.md.
 *
 * Every move is checked by the referee of the match runner, so a slip of the pen in the lines
 * is an error here and not an illegal move on the board. Two entries for the same position
 * become one with their weights added. ENDS receives every line in coordinate moves, for the
 * check that no line ends in a position the engine considers bad.
 *
 * Names. A position is called what all lines through it have in common: "Sicilian" when a
 * Najdorf and a Dragon still pass, "Sicilian, Dragon" when only Dragons do. "= Name: moves"
 * settles it by hand. Written are the positions where the name changes, and all of the
 * first three moves.
 */
#include "../tools/rules.h"
#include "book_probe.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct { uint32_t key; uint16_t move; uint16_t weight; uint8_t ply; uint8_t sets; char fen[96]; } entry;

typedef struct { uint32_t key; char name[64]; int fixed, given; } place;

enum { ROOM = 16384 };
static entry all[ROOM];
static place places[ROOM];
static int   entries, positions, lines, faults, placed;
static int   most_plies = 255, least_count = 1;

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

static void add(const r_pos *p, r_move m, int weight, int ply, uint8_t sets)
{
    entry e = { key_of(p), (uint16_t)(m.from | m.to << 6), (uint16_t)weight, (uint8_t)ply, sets, "" };
    r_fen(p, e.fen);
    /* Two different positions under one key would be a fault of the book, not of a visitor. */
    size_t board = strcspn(e.fen, " ") + 2;
    for (int i = 0; i < entries; i++) {
        if (all[i].key != e.key) continue;
        if (strncmp(all[i].fen, e.fen, board)) { fprintf(stderr, "key %08x twice: %s, %s\n", (unsigned)e.key, all[i].fen, e.fen); faults++; }
        if (all[i].move == e.move) { all[i].weight = (uint16_t)(all[i].weight + weight); all[i].sets |= sets; return; }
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

/* ---- names ---- */

static place *place_of(uint32_t key)
{
    int i = 0;
    while (i < placed && places[i].key != key) i++;
    if (i == ROOM) { fprintf(stderr, "mkbook: more than %d positions\n", ROOM); exit(1); }
    if (i == placed) { places[placed].key = key; placed++; }
    return &places[i];
}

/* A line of this name passes here: what remains is what it shares with those before. */
static void pass(uint32_t key, const char *name)
{
    place *q = place_of(key);
    size_t same = 0;
    if (q->fixed) return;
    if (!q->given) { q->given = 1; snprintf(q->name, sizeof q->name, "%s", name); return; }
    for (size_t i = 0; ; i++) {                     /* whole parts, from comma to comma */
        char a = q->name[i], b = name[i];
        if ((!a || a == ',') && (!b || b == ',')) same = i;
        if (!a || a != b) break;
    }
    q->name[same] = 0;
}

/* ---- the lines ---- */

/* NAME [LETTERS] xCOUNT: the letters and the count may be missing. */
static void read_head(char *head, int *count, uint8_t *sets)
{
    static const char LETTERS[] = "csqo";
    char *x = strrchr(head, ' '), *open;
    if (x && x[1] == 'x' && isdigit((unsigned char)x[2])) { *count = atoi(x + 2); *x = 0; }
    if ((open = strstr(head, " ["))) {
        for (char *c = open + 2; *c && *c != ']'; c++) {
            const char *at = strchr(LETTERS, *c);
            if (at) *sets |= (uint8_t)(1 << (at - LETTERS));
            else { fprintf(stderr, "%s: no repertoire \"%c\"\n", head, *c); faults++; }
        }
        *open = 0;
    }
    if (!*sets) *sets = 1;
    if (strlen(head) >= sizeof places->name) { fprintf(stderr, "%s: name too long\n", head); faults++; }
}

/* First round: names set by hand. Second: everything else. Third: which places change the name. */
static void read_line(char *text, FILE *ends, int round, uint8_t *changes)
{
    char *colon = strchr(text, ':'), *name = text;
    const char *before = "";
    int count = 1, ply = 0, fixing = text[0] == '=', silent = text[0] == '~';
    uint8_t sets = 0;
    r_pos p;
    if (!colon) { if (!round) { fprintf(stderr, "no colon: %s\n", text); faults++; } return; }
    if (fixing && round == 1) return;
    if (!fixing && !round) return;
    *colon = 0;
    if (fixing) name = text + 1 + strspn(text + 1, " ");
    else read_head(text, &count, &sets);
    if (count < least_count && !fixing) return;
    r_parse(&p, R_START);
    if (round == 1) lines++;
    for (char *t = strtok(colon + 1, " "); t && (fixing || ply < most_plies); t = strtok(0, " "), ply++) {
        size_t n = strlen(t);
        int shunned = t[n - 1] == '?';
        char uci[6];
        r_move m;
        t[n - (size_t)shunned] = 0;
        t[strcspn(t, "+#")] = 0;
        if (!read_san(&p, t, &m)) { fprintf(stderr, "%s: move %d: %s is not legal\n", text, ply / 2 + 1, t); faults++; break; }
        if (round == 1 && !shunned) add(&p, m, count, ply, sets);
        r_to_uci(m, uci);
        if (round == 1 && ends) fprintf(ends, "%s%s", ply ? " " : "", uci);
        r_play(&p, m);
        if (round == 1 && !silent) pass(key_of(&p), name);
        if (round == 2) {
            place *q = place_of(key_of(&p));
            size_t n = strlen(q->name);
            /* Back to a shorter form of the same name is no news. */
            /* Early on the same position is reached in many orders, some of them no line's. */
            if (n && ply < 6) changes[q - places] = 1;
            if (n && (strncmp(q->name, before, n) || (before[n] && before[n] != ',')))
                { changes[q - places] = 1; before = q->name; }
        }
    }
    if (round == 1 && ends) fprintf(ends, "\t%s\n", text);
    if (!round) {
        place *q = place_of(key_of(&p));
        snprintf(q->name, sizeof q->name, "%s", name);
        q->fixed = q->given = 1;
    }
}

static int by_place(const void *a, const void *b)
{
    const place *x = *(place *const *)a, *y = *(place *const *)b;
    return x->key < y->key ? -1 : x->key > y->key;
}

static uint8_t *put32(uint8_t *e, uint32_t v)
{
    for (int k = 0; k < 4; k++) *e++ = (uint8_t)(v >> 8 * k);
    return e;
}

/* The section of names, behind the entries; returns its length. */
static size_t write_names(uint8_t *out, const uint8_t *changes, int *named)
{
    static place *sorted[ROOM];
    static char texts[65536];
    size_t used = 0;
    int n = 0;
    uint8_t *e = out + 12;
    for (int i = 0; i < placed; i++) if (changes[i]) sorted[n++] = &places[i];
    qsort(sorted, (size_t)n, sizeof *sorted, by_place);
    for (int i = 0; i < n; i++) {
        size_t at = 0, length = strlen(sorted[i]->name) + 1;
        while (at < used && strcmp(texts + at, sorted[i]->name)) at += strlen(texts + at) + 1;
        if (at == used) {
            if (used + length > sizeof texts) { fprintf(stderr, "mkbook: too many names\n"); exit(1); }
            memcpy(texts + used, sorted[i]->name, length); used += length;
        }
        e = put32(e, sorted[i]->key);
        *e++ = (uint8_t)at; *e++ = (uint8_t)(at >> 8);
    }
    memcpy(out, "NAM1", 4);
    put32(out + 4, (uint32_t)n);
    put32(out + 8, (uint32_t)used);
    memcpy(e, texts, used);
    *named = n;
    return (size_t)(e - out) + used;
}

int main(int argc, char **argv)
{
    char text[1024];
    const char *ends_name = 0;
    int c;
    while ((c = getopt(argc, argv, "p:x:e:")) != -1) switch (c) {
        case 'p': most_plies = atoi(optarg); break;
        case 'x': least_count = atoi(optarg); break;
        case 'e': ends_name = optarg; break;
        default:  return 2;
    }
    if (argc - optind < 2) { fprintf(stderr, "usage: mkbook [-p PLIES] [-x COUNT] [-e ENDS] OUT.book LINES.txt...\n"); return 2; }
    const char *out_name = argv[optind++];
    FILE *ends = ends_name ? fopen(ends_name, "w") : 0;
    if (ends_name && !ends) { perror(ends_name); return 2; }
    static uint8_t changes[ROOM];
    for (int round = 0; round < 3; round++) for (int i = optind; i < argc; i++) {
        FILE *in = fopen(argv[i], "r");
        if (!in) { perror(argv[i]); return 2; }
        while (fgets(text, sizeof text, in)) {
            text[strcspn(text, "\r\n")] = 0;
            if (text[0] && text[0] != '#') read_line(text, ends, round, changes);
        }
        fclose(in);
    }
    if (ends) fclose(ends);
    if (faults) { fprintf(stderr, "mkbook: %d faults, no book written\n", faults); return 1; }

    qsort(all, (size_t)entries, sizeof *all, by_key);
    size_t bytes = 8 + 8 * (size_t)entries;
    uint8_t *book = calloc(1, bytes + 262144);
    if (!book) return 2;
    memcpy(book, "SIB1", 4);
    for (int i = 0; i < 4; i++) book[4 + i] = (uint8_t)((unsigned)entries >> 8 * i);
    for (int i = 0; i < entries; i++) {
        uint8_t *e = book + 8 + 8 * i;
        for (int k = 0; k < 4; k++) e[k] = (uint8_t)(all[i].key >> 8 * k);
        e[4] = (uint8_t)all[i].move; e[5] = (uint8_t)(all[i].move >> 8 | all[i].sets << 4);
        e[6] = (uint8_t)(all[i].weight > 255 ? 255 : all[i].weight);
        e[7] = all[i].ply;
        positions += !i || all[i].key != all[i - 1].key;
    }
    int named;
    size_t moves_end = bytes;
    bytes += write_names(book + bytes, changes, &named);
    /* Read the result back the way the engine will. */
    if (book_check(book, bytes)) { fprintf(stderr, "mkbook: the finished book is not sound\n"); return 1; }
    for (int i = 0; i < entries; i++) {
        uint32_t first;
        uint8_t w, ply;
        int n = book_find(book, all[i].key, &first), seen = 0;
        for (int k = 0; k < n; k++) seen += (book_entry(book, first + (uint32_t)k, &w, &ply) & 0xfff) == all[i].move;
        if (seen != 1) { fprintf(stderr, "mkbook: entry %d not found again\n", i); return 1; }
    }
    for (int i = 0; i < placed; i++) if (changes[i]) {
        const char *name = book_name(book, bytes, places[i].key);
        if (!name || strcmp(name, places[i].name)) { fprintf(stderr, "mkbook: name of %08x not found again\n", (unsigned)places[i].key); return 1; }
    }
    FILE *out = fopen(out_name, "wb");
    if (!out || fwrite(book, 1, bytes, out) != bytes || fclose(out)) { perror(out_name); return 2; }
    printf("%s: %d lines, %d positions, %d moves, %d named positions; %zu bytes, %zu without names\n",
           out_name, lines, positions, entries, named, bytes, moves_end);
    return 0;
}
