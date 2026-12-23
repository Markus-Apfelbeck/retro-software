/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * api.c - book, clock, level preset and draws, through the public interface.
 * (The binary interface as the firmware sees it is tested in tests/abi.)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "simon.h"

static _Alignas(8) unsigned char arena[131072];
static unsigned char book[65536];
static uint32_t ticks;

static uint32_t clock_us(void) { return ticks += 50; }

#define CHECK(what) \
    do { if (!(what)) { printf("FAILED line %d: %s\n", __LINE__, #what); exit(1); } } while (0)

static void move(const char *text)
{
    op_move_t m = { { text[0], text[1], 0 }, { text[2], text[3], 0 }, text[4] };
    CHECK(simon_make_move(&m) == SIMON_OK);
}

int main(int argc, char **argv)
{
    simon_limits_t lim = { .base = { .skill = 20 }, .max_nodes = 2000 };
    op_move_t m;
    simon_info_t info;
    FILE *file = argc > 1 ? fopen(argv[1], "rb") : NULL;
    int plies = 0;

    CHECK(op_engine_init(arena, sizeof arena) == 0);

    /* the clock: wraps on the way, and ends the search on time */
    ticks = 0xffffffffu - 100000;
    simon_set_clock(clock_us);
    CHECK(op_engine_bestmove(&(op_engine_limits_t){ 1000, 0, 20 }, &m) == 1);
    simon_info(&info);
    CHECK(info.micros >= 400000 && info.micros <= 1000100);
    CHECK(simon_begin(&(simon_limits_t){ .base = { 0, 5, 20 } }) == 1);
    for (;;) {
        uint32_t before = ticks;
        int r = op_engine_step(2000, &m);
        CHECK(ticks - before <= 2200);
        if (r) { CHECK(r == 1); break; }
    }
    simon_set_clock(NULL);
    CHECK(op_engine_bestmove(&(op_engine_limits_t){ 1000, 0, 20 }, &m) == 1);

    /* the third occurrence, not the second, ends the game */
    op_engine_new_game();
    for (int i = 0; i < 2; i++) {
        CHECK(simon_state() == SIMON_ONGOING);
        move("g1f3"); move("g8f6"); move("f3g1"); move("f6g8");
    }
    CHECK(simon_state() == SIMON_DRAW_REPETITION);

    /* no move: an answer for each of the three calls */
    CHECK(op_engine_set_position_fen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1") == 0);
    CHECK(simon_state() == SIMON_STALEMATE);
    CHECK(simon_begin(NULL) == 0 && op_engine_bestmove(NULL, &m) == 0);
    CHECK(op_engine_step(1000, &m) == SIMON_E_NO_MOVE);

    if (file) {
        size_t bytes = fread(book, 1, sizeof book, file);
        fclose(file);
        CHECK(simon_set_book(book, bytes - 1) == SIMON_E_ARGUMENT);
        CHECK(simon_set_book(book, bytes) == SIMON_OK);
        simon_set("seed", 7);
        op_engine_new_game();
        printf("book:");
        for (;;) {
            CHECK(simon_begin(&lim) == 1 && op_engine_step(100000, &m) >= 0);
            simon_info(&info);
            if (!info.from_book) break;
            printf(" %s%s", m.from, m.to);
            CHECK(simon_make_move(&m) == SIMON_E_BUSY || simon_undo_move() == 0);
            CHECK(simon_make_move(&m) == SIMON_OK);
            plies++;
        }
        puts("");
        CHECK(plies >= 4);
        CHECK(simon_abort(&m) == 1);
        op_engine_new_game();
        simon_set("book", 0);
        CHECK(op_engine_bestmove(&lim.base, &m) == 1);
        simon_info(&info);
        CHECK(!info.from_book && info.depth > 2);
    }
    puts("api: ok");
    return 0;
}
