/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * perft.c - counts the leaves of the legal move tree against known numbers.
 *
 * On the way every position is checked against one built afresh: keys, sums,
 * lists and the quick test for check.  A wrong unmake() that happens not to
 * change the count would otherwise only show as odd play.
 *
 *     perft <depth>              the suite, up to that depth
 *     perft <depth> "<fen>"      one position, one line a depth
 */
#include <stdio.h>
#include <stdlib.h>
#include "simon_internal.h"

static _Alignas(8) unsigned char arena[110592];
static state_t *s;
static entry_t lists[16][256];
static frame_t frames[16];
static int thorough;

static void fail(const char *what)
{
    char fen[100];
    simon_write_fen(s, fen, sizeof fen);
    printf("FAILED: %s at %s\n", what, fen);
    exit(1);
}

static void check_state(const frame_t *f)
{
    static state_t fresh;
    packed_t p;

    if (!fresh.cells[0].b) memcpy(&fresh, s, sizeof fresh);     /* the tables */
    simon_pack(s, &p);
    simon_unpack(&fresh, &p);
    if (fresh.key_lo != s->key_lo || fresh.key_hi != s->key_hi) fail("key");
    if (fresh.psq != s->psq) fail("sum of scores");
    if (fresh.phase != s->phase) fail("phase");
    if (memcmp(fresh.pawns, s->pawns, sizeof s->pawns)) fail("pawn files");
    if (memcmp(fresh.number, s->number, sizeof s->number)) fail("number of pieces");
    if (memcmp(fresh.count, s->count, 2)) fail("list length");
    for (int side = 0; side < 2; side++)
        for (int i = 0; i < s->count[side]; i++) {
            int sq = s->list[side][i];
            if (!s->board[sq] || COLOUR(s->board[sq]) != side || SLOT(s, sq) != EDGE + i)
                fail("piece list");
        }
    /* lines of squares end at the rim only if no byte of it is taken for one */
    for (size_t i = 0; i < sizeof s->rim_below; i++)
        if (s->rim_below[i] != EDGE) fail("rim below the board");
    for (size_t i = 0; i < sizeof s->rim_above; i++)
        if (s->rim_above[i] != EDGE) fail("rim above the board");
    for (int sq = 0; sq < 128; sq++)
        if (OFF_BOARD(sq) ? s->board[sq] < EDGE || s->board[sq] >= 2 * EDGE
                          : s->board[sq] >= PIECES) fail("board");
    if (f->in_check != simon_attacked(s, s->list[s->side][0], s->side ^ 1))
        fail("gives_check");

    /* With the colours exchanged and the board turned over, the value for the
     * side to move is the same, but for the last unit: the taper rounds down as
     * White sees it.  That unit can decide whether a lead without pawns reaches
     * 400 or is divided by eight. */
    {
        packed_t turned = p;
        for (int sq = 0; sq < 64; sq++) {
            int piece = p.half[(sq ^ 56) >> 1] >> (sq & 1) * 4 & 15;
            if (piece) piece ^= 1;
            if (sq & 1) turned.half[sq >> 1] |= (uint8_t)(piece << 4);
            else        turned.half[sq >> 1] = (uint8_t)piece;
        }
        turned.side ^= 1;
        turned.castle = (uint8_t)(p.castle >> 2 | (p.castle & 3) << 2);
        turned.ep = 0;
        simon_unpack(&fresh, &turned);
#if SIMON_NET                                          /* no search has begun */
        simon_net_refresh(s);
        simon_net_refresh(&fresh);
#endif
        int here = simon_evaluate(s, -INFINITE, INFINITE);
        int there = simon_evaluate(&fresh, -INFINITE, INFINITE);
        int off = here > there ? here - there : there - here;
        int limit = here == 400 || here == -400 || there == 400 || there == -400;
        if (off > 1 && !(limit && off == 400 - 399 / 8))
            fail("value of the mirror image");
    }
}

static unsigned long long perft(int depth)
{
    frame_t *f = &frames[depth];
    entry_t *e = lists[depth], *end;
    unsigned long long n = 0;

    if (thorough) check_state(f);
    end = simon_quiets(s, simon_captures(s, e));
    if (end - e > 218) fail("too many moves");
    for (; e != end; e++) {
        if (thorough && !simon_possible(s, ENTRY_MOVE(*e))) fail("possible");
        if (!simon_make(s, f, ENTRY_MOVE(*e))) continue;
        if (depth == 1 && !thorough) {
            n++;
        } else {
            f[-1].in_check = (uint8_t)simon_gives_check(s, f);
            n += depth == 1 ? (check_state(f - 1), 1) : perft(depth - 1);
        }
        simon_unmake(s, f);
    }
    if (thorough) check_state(f);
    return n;
}

static unsigned long long count(int depth)
{
    frames[depth].in_check =
        (uint8_t)simon_attacked(s, s->list[s->side][0], s->side ^ 1);
    return perft(depth);
}

int main(int argc, char **argv)
{
    int max = argc > 1 ? atoi(argv[1]) : 4, positions = 0;
    unsigned long long total = 0;
    char line[512];
    FILE *file;

#ifdef __SANITIZE_ADDRESS__
    thorough = 1;
#endif
    op_engine_init(arena, sizeof arena);
    s = (state_t *)arena;
    if (argc > 2) {
        if (op_engine_set_position_fen(argv[2])) return puts("bad FEN"), 1;
        for (int d = 1; d <= max; d++) printf("%d %llu\n", d, count(d));
        return 0;
    }
    file = fopen("tests/core/perftsuite.epd", "r");
    if (!file) return puts("run from the top directory"), 1;
    while (fgets(line, sizeof line, file)) {
        char *field;
        if (line[0] == '#' || line[0] == '\n') continue;
        field = strtok(line, ";");
        if (op_engine_set_position_fen(field)) fail("FEN refused");
        positions++;
        while ((field = strtok(NULL, ";"))) {
            int depth;
            unsigned long long expected, got;
            if (sscanf(field, "D%d %llu", &depth, &expected) != 2 || depth > max) continue;
            got = count(depth);
            total += got;
            if (got != expected) {
                printf("%s depth %d: %llu, expected %llu\n", line, depth, got, expected);
                return 1;
            }
        }
    }
    fclose(file);
    printf("perft: %d positions to depth %d%s, %llu leaves, all counts right\n",
           positions, max, thorough ? " with full state checks" : "", total);
    return 0;
}
