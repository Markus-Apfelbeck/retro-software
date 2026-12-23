/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * together.c - the clock and the engine, joined as docs/CLOCKS.md advises.
 *
 *     together [games per time control]
 *
 * The engine plays both sides, one of them with less time than the other where
 * the table says so.  It is told of its clock by simon_clock_limits, thinks in
 * slices, and the clock is paused while the made-up arm moves the piece.  A
 * flag that falls, or a game that does not end, fails the test.
 */
#include <stdio.h>
#include <stdlib.h>
#include "simon_clock.h"

static _Alignas(8) unsigned char arena[110592];
static uint32_t now = 0xfff00000u, lot = 1;

/* Each look at the counter finds some time gone, as on the board. */
static uint32_t now_us(void)
{
    lot ^= lot << 13; lot ^= lot >> 17; lot ^= lot << 5;
    return now += 160 + lot % 320;
}

#define CHECK(what) \
    do { if (!(what)) { printf("FAILED line %d: %s\n", __LINE__, #what); exit(1); } } while (0)

static const struct { const char *name; simon_time_control_t white, black; } pairings[] = {
    { "4 s for the game",
      { { { 4000, 0, 0 } }, SIMON_TIME_INCREMENT }, { { { 4000, 0, 0 } }, SIMON_TIME_INCREMENT } },
    { "2 s + 0.1 s against 4 s + 0.05 s",
      { { { 2000, 100, 0 } }, SIMON_TIME_INCREMENT }, { { { 4000, 50, 0 } }, SIMON_TIME_INCREMENT } },
    { "1 s with 0.1 s delay, simple against Bronstein",
      { { { 1000, 100, 0 } }, SIMON_TIME_DELAY }, { { { 1000, 100, 0 } }, SIMON_TIME_BRONSTEIN } },
    { "10 moves in 2 s, 10 in 1 s, then 1 s + 0.05 s; 5 in 1 s repeated",
      { { { 2000, 0, 10 }, { 1000, 0, 10 }, { 1000, 50, 0 } }, SIMON_TIME_INCREMENT },
      { { { 1000, 0, 5 } }, SIMON_TIME_INCREMENT } },
    { "0.1 s a move against 0.05 s a move",
      { { { 100, 0, 0 } }, SIMON_TIME_PER_MOVE }, { { { 50, 0, 0 } }, SIMON_TIME_PER_MOVE } },
};

typedef struct { uint32_t games, moves, least, thought, longest; } sums_t;

static void play(const simon_time_control_t *white, const simon_time_control_t *black, sums_t *sums)
{
    simon_clock_t clock;
    int state;

    op_engine_new_game();
    CHECK(simon_clock_setup(&clock, white, black) == SIMON_OK);
    CHECK(simon_clock_start(&clock, 0, now_us()) == SIMON_OK);
    while ((state = simon_state()) == SIMON_ONGOING) {
        simon_limits_t limits = { .base = { .skill = 20 } };
        op_move_t move;
        uint32_t used, left;
        int side = simon_side_to_move(), result;

        CHECK(clock.side == side);
        CHECK(simon_clock_limits(&clock, now_us(), &limits) == 1);
        CHECK(simon_begin(&limits) == 1);
        while ((result = op_engine_step(2000, &move)) == 0) now += 1000;
        CHECK(result == 1);

        simon_clock_pause(&clock, now_us());
        used = simon_clock_used(&clock, now);
        left = simon_clock_left(&clock, side, now);
        CHECK(simon_clock_flag(&clock, now) == SIMON_FLAG_NONE);
        now += 3000000;                                  /* the arm */
        CHECK(simon_make_move(&move) == SIMON_OK);
        CHECK(simon_clock_move(&clock, now_us()) == 1);
        CHECK(simon_clock_resume(&clock, now) == SIMON_OK);

        sums->moves++;
        sums->thought += used;
        if (used > sums->longest) sums->longest = used;
        if (left < sums->least) sums->least = left;
        CHECK(clock.moves[0] < 400);
    }
    CHECK(state > SIMON_ONGOING);
    sums->games++;
}

int main(int argc, char **argv)
{
    int games = argc > 1 ? atoi(argv[1]) : 5;

    simon_set_clock(now_us);
    CHECK(op_engine_init(arena, sizeof arena) == SIMON_OK);
    for (size_t i = 0; i < sizeof pairings / sizeof pairings[0]; i++) {
        sums_t sums = { 0, 0, SIMON_NO_LIMIT, 0, 0 };
        for (int g = 0; g < games; g++) play(&pairings[i].white, &pairings[i].black, &sums);
        printf("%s: %u games, %u moves, %u ms a move, longest %u, least left %u ms\n",
               pairings[i].name, (unsigned)sums.games, (unsigned)sums.moves,
               (unsigned)(sums.thought / sums.moves), (unsigned)sums.longest,
               (unsigned)sums.least);
    }
    puts("together: ok");
    return 0;
}
