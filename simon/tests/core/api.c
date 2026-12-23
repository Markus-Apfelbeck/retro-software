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

static _Alignas(8) unsigned char arena[110592];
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

    /* questions during a search are about the game, and leave no trace */
    op_engine_new_game();
    move("e2e4");
    {
        op_move_t plain, asked, guess, other;
        char fen[100], now[100];
        int asks = 0, r;
        lim.max_nodes = 30000;
        simon_set("seed", 3);
        CHECK(simon_get_fen(fen, sizeof fen) == 0);
        op_engine_new_game(); move("e2e4");
        CHECK(simon_begin(&lim) == 1);
        while (!op_engine_step(4000, &plain)) { }
        op_engine_new_game(); move("e2e4");
        CHECK(simon_begin(&lim) == 1);
        while (!op_engine_step(4000, &asked)) {
            CHECK(simon_info(&info) == 0 && simon_state() == SIMON_ONGOING);
            CHECK(simon_legal_moves("g8", NULL, 0) == 2 && simon_in_check() == 0);
            CHECK(simon_side_to_move() == 1 && simon_can_mate(0) == 1);
            CHECK(simon_get_fen(now, sizeof now) == 0 && !strcmp(fen, now));
            asks++;
        }
        CHECK(asks > 10 && !memcmp(&plain, &asked, sizeof plain));

        /* thinking on the person's time: guessed right, then wrong */
        CHECK(simon_make_move(&asked) == 0);
        CHECK(simon_get_fen(fen, sizeof fen) == 0);
        CHECK(simon_ponder(&lim, &guess) == 1);
        for (r = 0; r < 20; r++) CHECK(op_engine_step(4000, &m) == 0);
        CHECK(simon_get_fen(now, sizeof now) == 0 && !strcmp(fen, now));
        CHECK(simon_make_move(&guess) == 0 && simon_side_to_move() == 1);
        CHECK(simon_begin(&lim) == 1);
        while (!op_engine_step(4000, &m)) { }
        simon_info(&info);
        CHECK(info.depth > 2 && simon_make_move(&m) == 0);
        CHECK(simon_ponder(&lim, &guess) == 1);
        CHECK(op_engine_step(4000, &m) == 0);
        CHECK(simon_legal_moves(NULL, &other, 1) > 1);
        if (!memcmp(&other, &guess, sizeof other)) {
            op_move_t two[2];
            simon_legal_moves(NULL, two, 2);
            other = two[1];
        }
        CHECK(simon_make_move(&other) == 0);
        CHECK(op_engine_bestmove(&lim.base, &m) == 1 && simon_make_move(&m) == 0);
        r = simon_ponder(&lim, NULL);              /* 0: it expects no reply */
        CHECK(r == 0 || (r == 1 && op_engine_step(4000, &m) == 0));
        for (r = 0; r < 6; r++) CHECK(simon_undo_move() == 0);
        CHECK(simon_undo_move() == SIMON_E_MOVE);
        CHECK(simon_get_fen(now, sizeof now) == 0);
        CHECK(!strcmp(now, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"));
        lim.max_nodes = 2000;
    }

    /* giving up: at the third own move, whatever hints the person asks for */
    {
        op_engine_limits_t five = { .max_depth = 5, .skill = 20 };
        CHECK(op_engine_set_position_fen("4k3/8/8/8/8/8/3PPPPP/R2QKBNR b KQ - 0 1") == 0);
        for (int turn = 1; turn <= 3; turn++) {
            CHECK(op_engine_bestmove(&five, &m) == 1 && simon_info(&info) == 0);
            CHECK(op_engine_bestmove(&five, &m) == 1);      /* twice counts once */
            CHECK(info.score_cp < -900 && info.resign == (turn == 3));
            CHECK(simon_make_move(&m) == 0);
            CHECK(op_engine_bestmove(&five, &m) == 1 && simon_info(&info) == 0);
            CHECK(info.resign == 0);
            move(turn == 1 ? "h2h3" : turn == 2 ? "h3h4" : "h4h5");
        }
    }

    /* so many queens that the search of all captures would not end: a first depth
     * within 20,000 positions all the same (docs/DESIGN.md, "The search is a loop").
     * How many it takes depends on the evaluation, 1,000 to 10,007 with those tried. */
    {
        static const char *const crowded[] = {
            "q2k2q1/2nqn2b/1n1P1n1b/2rnr2Q/1NQ1QN1Q/3Q3B/2RQR2B/Q2K2Q1 w - - 0 1",
            "6k1/1qqqqqq1/2qqq3/8/8/3QQQ2/1QQQQQQ1/1K6 w - - 0 1",
            "qqqqkqqq/q7/8/8/8/8/7Q/QQQQKQQQ w - - 0 1",
            "1k6/1q1q1q1q/q1q1q1q1/8/8/1Q1Q1Q1Q/Q1Q1Q1Q1/6K1 w - - 0 1",
        };
        op_engine_limits_t one = { .max_depth = 1, .skill = 20 };
        for (int i = 0; i < 4; i++) {
            CHECK(op_engine_set_position_fen(crowded[i]) == 0);
            CHECK(op_engine_bestmove(&one, &m) == 1 && simon_info(&info) == 0);
            CHECK(info.depth == 1 && info.nodes < 20000);
        }
    }

    /* flag falls: who could still have won? */
    CHECK(op_engine_set_position_fen("4k3/8/8/8/8/8/8/4KQ2 w - - 0 1") == 0);
    CHECK(simon_can_mate(0) == 1 && simon_can_mate(1) == 0);
    CHECK(op_engine_set_position_fen("4kn2/p7/8/8/8/8/8/4KB2 w - - 0 1") == 0);
    CHECK(simon_can_mate(0) == 1 && simon_can_mate(1) == 1);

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
        printf("\nopening: %s\n", simon_opening());
        CHECK(simon_opening() && strlen(simon_opening()) < 64);

        /* names: by position, more exact with every move, gone after takeback */
        CHECK(simon_abort(&m) == 1);
        op_engine_new_game();
        CHECK(!simon_opening());
        move("g1f3"); move("c7c5"); move("e2e4");
        CHECK(!strcmp(simon_opening(), "Sicilian"));
        move("d7d6"); move("d2d4"); move("c5d4"); move("f3d4"); move("g8f6");
        move("b1c3"); move("g7g6");
        CHECK(!strcmp(simon_opening(), "Sicilian, Dragon"));
        for (int i = 0; i < 10; i++) CHECK(simon_undo_move() == SIMON_OK);
        CHECK(!simon_opening());

        /* a repertoire: the first move of a hundred quiet games */
        simon_set("repertoire", 3);
        for (int i = 1; i <= 100; i++) {
            simon_set("seed", i);
            op_engine_new_game();
            CHECK(simon_begin(&lim) == 1 && op_engine_step(100000, &m) == 1);
            CHECK(strcmp(m.from, "f2") && strcmp(m.from, "b1"));   /* 1.f4, 1.Nc3 */
        }
        simon_set("repertoire", 0);
        simon_set("seed", 7);
        op_engine_new_game();
        CHECK(simon_begin(&lim) == 1);
        CHECK(plies >= 4);
        CHECK(simon_abort(&m) == 1);
        op_engine_new_game();
        simon_set("book", 0);
        CHECK(op_engine_bestmove(&lim.base, &m) == 1);
        simon_info(&info);
        CHECK(!info.from_book && info.depth > 2);
    }
    /* the level follows the person: one step, two from the third equal result on */
    simon_set("level", 8);
    CHECK(simon_game_over(1) == 8);                /* off */
    simon_set("adapt", 1);
    CHECK(simon_game_over(2) == SIMON_E_ARGUMENT);
    CHECK(simon_game_over(1) == 9 && simon_game_over(1) == 10 && simon_game_over(1) == 12);
    CHECK(simon_game_over(0) == 12 && simon_game_over(1) == 13 && simon_game_over(-1) == 12);
    for (int i = 0; i < 20; i++) simon_game_over(-1);
    CHECK(simon_game_over(-1) == 0);
    simon_set("adapt", 0);
    puts("api: ok");
    return 0;
}
