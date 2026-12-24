/*
 * booktool.c -- writes and asks the opening book of the A500 program (amiga/book.c), on a host.
 *
 *   booktool pack OUT < lines    each line "FEN;move;weight" (move in UCI form, weight 1-15) a move of
 *                                the book; the file, sorted by position. An illegal move, a promotion,
 *                                a move named twice, two positions of one key: an error, no file
 *   booktool probe BOOK          each line of the input "seed N", or a FEN, answered by the move that the
 *                                program would play there, or "-"
 *
 * It uses the engine's board and keys and the program's own reader, so that there is one definition
 * of both.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "../../amiga/book.h"

typedef struct {
    u32 key;
    unsigned move;                      /* as the file has it */
    char fen[100];
} Entry;

static Board board;

static int by_key(const void *a, const void *b)
{
    const Entry *x = (const Entry *)a, *y = (const Entry *)b;
    if (x->key != y->key)
        return x->key < y->key ? -1 : 1;
    return (int)(y->move & 15) - (int)(x->move & 15) ? (int)(y->move & 15) - (int)(x->move & 15)
                                                     : (int)x->move - (int)y->move;
}

static void put(FILE *f, u32 v, int bytes)
{
    while (bytes--)
        putc((int)(v >> (8 * bytes)) & 255, f);
}

/* two FENs of one position: the first three fields; the en-passant square is in the key */
static int same_position(const char *a, const char *b)
{
    int blanks = 0;
    for (; *a && *a == *b; a++, b++)
        if (*a == ' ' && ++blanks == 3)
            return 1;
    return *a == *b;
}

static int pack(const char *out)
{
    static Entry e[10001];
    char line[200];
    static int count[10001];
    static unsigned char file[BOOK_BYTES];
    BookSum sum = { 0, 0 };
    long size;
    int n = 0, p = 0, i, k, b;
    FILE *f;
    while (fgets(line, sizeof line, stdin)) {
        char *mv = strchr(line, ';'), *w = mv ? strchr(mv + 1, ';') : 0;
        u32 m;
        int weight;
        if (!w || n == 10000) {
            fprintf(stderr, "booktool: %s: %s", w ? "too many moves" : "not FEN;move;weight", line);
            return 1;
        }
        *mv++ = 0;
        *w++ = 0;
        weight = atoi(w);
        if (set_fen(&board, line) != 0 || !(m = parse_uci_move(&board, mv)) || M_PROMO(m) || weight < 1 || weight > 15) {
            fprintf(stderr, "booktool: not a move of the book: %s %s %d\n", line, mv, weight);
            return 1;
        }
        e[n].key = book_key(&board);
        e[n].move = (unsigned)(((RANK_OF(M_FROM(m)) * 8 + FILE_OF(M_FROM(m))) << 10)
                               | ((RANK_OF(M_TO(m)) * 8 + FILE_OF(M_TO(m))) << 4) | weight);
        strcpy(e[n++].fen, line);
    }
    qsort(e, (size_t)n, sizeof e[0], by_key);
    for (i = 0; i < n; i++) {
        int first = !i || e[i].key >> 2 != e[i - 1].key >> 2;
        if (!first && (!same_position(e[i].fen, e[i - 1].fen) || (e[i].move >> 4) == (e[i - 1].move >> 4))) {
            fprintf(stderr, "booktool: one key or one move twice: %s | %s\n", e[i - 1].fen, e[i].fen);
            return 1;
        }
        if (first)
            count[p++] = 0;
        if (++count[p - 1] > 4) {
            fprintf(stderr, "booktool: more than four moves: %s\n", e[i].fen);
            return 1;
        }
    }
    f = fopen(out, "w+b");
    if (!f)
        return 1;
    fwrite("WILLBOOK", 1, 8, f);
    put(f, 2, 2);
    put(f, (u32)p, 2);
    put(f, (u32)n, 2);
    put(f, 0, 2);
    for (b = i = k = 0; b < 257; b++) {
        while (i < n && (int)(e[i].key >> 24) < b)
            i += count[k++];
        put(f, (u32)k, 2);
        put(f, (u32)i, 2);
    }
    for (i = k = 0; k < p; i += count[k++])
        put(f, e[i].key >> 8, 2);
    for (i = k = 0; k < p; i += count[k++])
        put(f, (e[i].key & 0xfc) | (u32)(count[k] - 1), 1);
    if (p & 1)
        put(f, 0, 1);
    for (i = 0; i < n; i++)
        put(f, e[i].move, 2);
    size = ftell(f);
    if (size > BOOK_BYTES) {
        fprintf(stderr, "booktool: %ld bytes, more than the %ld that a book may have\n", size, BOOK_BYTES);
        fclose(f);
        remove(out);
        return 1;
    }
    rewind(f);
    if (fread(file, 1, (size_t)size, f) != (size_t)size)
        return 1;
    fseek(f, 14L, SEEK_SET);
    put(f, book_sum(file + 16, size - 16, &sum), 2);
    return fclose(f) != 0;
}

int main(int argc, char **argv)
{
    char line[200], mv[6];
    init_tables();
    eval_init();
    if (argc == 3 && strcmp(argv[1], "pack") == 0)
        return pack(argv[2]);
    if (argc != 3 || strcmp(argv[1], "probe") != 0 || book_open(argv[2]) != BOOK_OPEN) {
        fprintf(stderr, "usage: booktool pack OUT | probe BOOK\n");
        return 2;
    }
    while (fgets(line, sizeof line, stdin)) {
        u32 m = 0;
        if (strncmp(line, "seed ", 5) == 0) {
            book_seed((u32)strtoul(line + 5, 0, 10));
            continue;
        }
        if (set_fen(&board, line) == 0)
            m = book_move(&board);
        if (m)
            move_to_uci(m, mv);
        else
            strcpy(mv, "-");
        printf("%s\n", mv);
        fflush(stdout);
    }
    return 0;
}
