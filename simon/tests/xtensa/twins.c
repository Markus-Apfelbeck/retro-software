/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * twins.c - the loops in assembly against their C twins, on random data.
 *
 * The source files are included, not linked, as the loops are private to them.
 * Says something only where there is assembly: `make esp32`.
 */
#include <stdio.h>
#include "../../src/simon_search.c"
#include "../../src/simon_hot.c"
#include "workload.h"

static uint32_t random32(void)
{
    static uint32_t x = 1;
    x ^= x << 13;
    x ^= x >> 17;
    return x ^= x << 5;
}

/* Lists of 1 to 60 entries, all different, with values from both ends of the range
 * and a greater entry before the list and behind it. */
static int check_bring_greatest(int cases)
{
    static entry_t list[64], twin[64];
    int wrong = 0;

    for (int k = 0; k < cases; k++) {
        int n = 1 + (int)(random32() % 60), few = random32() % 2 ? 0xffff : 3;
        for (int i = 0; i < 64; i++)
            list[i] = ENTRY(random32() & few, (random32() & 0xffc0) | i);
        list[0] = list[n + 1] = 0xffffffffu;
        if (random32() % 8 == 0) list[n] = ENTRY(0xffff, n);         /* the last one */
        memcpy(twin, list, sizeof twin);
        entry_t e = bring_greatest(list + 1, list + 1 + n);
        wrong += e != bring_greatest_c(twin + 1, twin + 1 + n)
                 || memcmp(twin, list, sizeof twin) != 0;
    }
    printf("greatest entry to the front: %d of %d cases wrong\n", wrong, cases);
    return wrong;
}

#if SIMON_ASM
/* A board with 1 to 15 pieces a side on random squares, a pawn also on the first or
 * the last rank, the lists in random order after the king. */
static void random_board(state_t *s)
{
    memset(s->board, 0, sizeof s->board);
    memset(s->pawns, 0, sizeof s->pawns);
    s->side = random32() & 1;
    s->ep = random32() % 16 == 0 ? (uint8_t)((s->side ? 0x20 : 0x50) + (random32() & 7)) : 0;
    for (int side = 0; side < 2; side++) {
        s->count[side] = (uint8_t)(1 + random32() % 15);
        for (int i = 0; i < s->count[side]; i++) {
            int sq, type = i ? 1 + (int)(random32() % 5) : KING;
            do sq = random32() & 0x77; while (s->board[sq]);
            s->board[sq] = (uint8_t)PIECE(type, side);
            s->list[side][i] = (uint8_t)sq;
            if (type == PAWN) s->pawns[side][FILE_OF(sq) + 1] |= (uint8_t)(1 << RANK_OF(sq));
        }
    }
}

static int check_captures(state_t *s, int cases)
{
    static entry_t list[2][256];
    int wrong = 0, found = 0;

    for (int k = 0; k < cases; k++) {
        random_board(s);
        memset(list, 0x55, sizeof list);
        long n = simon_captures(s, list[0]) - list[0], m = simon_captures_c(s, list[1]) - list[1];
        wrong += n != m || memcmp(list[0], list[1], sizeof list[0]) != 0;
        found += (int)n;
    }
    printf("captures: %d of %d cases wrong, %d found\n", wrong, cases, found);
    return wrong != 0 || found < cases;
}

/* From every place of a list, those behind its end filled with other squares. */
static int check_next_fit(state_t *s, int cases)
{
    int wrong = 0, found = 0;

    for (int k = 0; k < cases; k++) {
        random_board(s);
        int side = random32() & 1;
        const uint8_t *list = s->list[side], *end = list + s->count[side];
        const uint8_t *reach = s->reach + 0x77 + (random32() & 0x77);
        for (const uint8_t *p = list; p <= end; p++) {
            const uint8_t *fit = next_fit(p, end, s->board, reach);
            const uint8_t *twin = next_fit_c(p, end, s->board, reach);
            wrong += (fit < end || twin < end) && fit != twin;
            found += twin < end;
        }
    }
    printf("next piece that fits: %d of %d cases wrong, %d found\n", wrong, cases, found);
    return wrong != 0 || found < cases;
}
#endif

int main(void)
{
    static _Alignas(8) unsigned char arena[WORKLOAD_ARENA];
    int wrong = check_bring_greatest(300000);

#if SIMON_ASM
    if (op_engine_init(arena, sizeof arena) != 0) return 1;
    wrong += check_captures((state_t *)arena, 300000);
    wrong += check_next_fit((state_t *)arena, 200000);
#else
    (void)arena;
    printf("no assembly: C against itself\n");
#endif
    return wrong != 0;
}
