/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * timeuse.c - does the engine keep its time, and does it use it?
 *
 *     timeuse [games per time control]
 *
 * The clock is made up: every look at it finds that some time has passed, as
 * much as eight positions would take on the board, give or take half, and now
 * and then the firmware is held up for longer.  So thousands of games take
 * minutes, and are the same each time.  Both sides are the engine; the
 * thinking is cut into slices with pauses, and every move costs some time for
 * the motors.  A flag that falls fails the test.
 *
 * A move cannot cost less than three or four looks at this clock, 1 to 2 ms.  With
 * one second for the whole game and nothing kept in reserve the time therefore
 * comes to an end if a game is long enough, whatever the engine does: once in
 * 1,200 games, at half-move 388.  Such games are ended after 300 half-moves.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "simon.h"

static _Alignas(8) unsigned char arena[110592];
static uint32_t now = 0xfff00000u;                 /* wraps early on */
static uint32_t lot = 1;

static uint32_t draw(uint32_t below)
{
    lot ^= lot << 13; lot ^= lot >> 17; lot ^= lot << 5;
    return lot % below;
}

static uint32_t clock_us(void) { return now += 160 + draw(320); }

#define CHECK(what) \
    do { if (!(what)) { printf("FAILED line %d: %s\n", __LINE__, #what); exit(1); } } while (0)

typedef struct {
    const char *name;
    uint32_t base_ms, increment_ms;
    int moves;                     /* in a period, 0 = whole game            */
    uint32_t motors_ms;            /* cost of a move, on the engine's clock  */
    int reserve_ms;                /* what the engine is told about it       */
    int ponder;
    int half_moves;                /* a game ends after so many, 0 = 400     */
} control_t;

static const control_t controls[] = {
    { "1 s for the game",                 1000,     0,  0,    0,    0, 0, 300 },
    { "1 s, reserve set for nothing",     1000,     0,  0,    0,  100, 0, 0 },
    { "10 s for the game, pondering",    10000,     0,  0,    0,    0, 1, 0 },
    { "5 s + 0.1 s",                      5000,   100,  0,    5,   10, 0, 0 },
    { "20 s + 3 s, motors take 2 s",     20000,  3000,  0, 2000, 2100, 0, 0 },
    { "20 s + 3 s, the same, pondering", 20000,  3000,  0, 2000, 2100, 1, 0 },
    { "10 moves in 5 s, again and again", 5000,     0, 10,   10,   20, 0, 0 },
};

typedef struct { uint32_t least, moves, hits, thought, total; uint32_t ends[6]; } sums_t;

static void game(const control_t *c, sums_t *sums)
{
    uint32_t left[2] = { c->base_ms * 1000, c->base_ms * 1000 };       /* us */
    int side = 0, made[2] = { 0, 0 }, state = SIMON_ONGOING, result;
    op_move_t move, guess;

    op_engine_new_game();
    for (int plies = 0; plies < (c->half_moves ? c->half_moves : 400) && (state = simon_state()) == SIMON_ONGOING; plies++) {
        simon_limits_t lim = { .base = { .skill = 20 } };
        uint32_t start = now, used;

        lim.remaining_ms = left[side] / 1000 ? left[side] / 1000 : 1;
        lim.increment_ms = c->increment_ms;
        lim.moves_to_go = (uint16_t)(c->moves ? c->moves - made[side] % c->moves : 0);
        CHECK(simon_begin(&lim) == 1);
        while ((result = op_engine_step(2000, &move)) == 0)
            now += draw(200) ? 100 : 5000;         /* the rest of the firmware */
        CHECK(result == 1);
        used = now - start;
        sums->thought += used / 1000;
        used += c->motors_ms * 1000;
        if (used >= left[side]) {
            printf("FAILED: %s: flag fell at half-move %d: %u of %u us\n",
                   c->name, plies + 1, (unsigned)used, (unsigned)left[side]);
            exit(1);
        }
        left[side] -= used;
        if (left[side] < sums->least) sums->least = left[side];
        left[side] += c->increment_ms * 1000;
        if (c->moves && ++made[side] % c->moves == 0) left[side] += c->base_ms * 1000;
        CHECK(simon_make_move(&move) == 0);
        sums->moves++;
        side ^= 1;

        if (c->ponder && simon_ponder(&lim, &guess) == 1) {
            /* The person takes a while, with questions in between, and then
             * plays the guessed move two times out of three. */
            op_move_t reply[218];
            char before[100], after[100];
            int n;
            CHECK(simon_get_fen(before, sizeof before) == 0);
            for (int i = (int)draw(60); i >= 0; i--) {
                CHECK(op_engine_step(2000, &move) == 0);
                n = simon_legal_moves(NULL, reply, 218);
                CHECK(n > 0 && simon_state() == SIMON_ONGOING);
            }
            CHECK(simon_get_fen(after, sizeof after) == 0 && !strcmp(before, after));
            if (draw(3)) reply[0] = guess;
            else         reply[0] = reply[draw((uint32_t)n)];
            CHECK(simon_make_move(&reply[0]) == 0);
            sums->hits += !memcmp(&reply[0], &guess, sizeof guess);
            side ^= 1;
            if (c->moves) made[side ^ 1]++;
        }
    }
    sums->ends[state]++;
    sums->total++;
}

/* The engine's share of the clock for single moves: is it sensible? */
static void single_moves(void)
{
    static const struct { const char *what, *fen; uint32_t left, least, most; int moves_to_go; } at[] = {
        { "15 min left, start of the game",
          "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 900000, 4000, 100000, 0 },
        { "one legal move", "7k/8/8/8/8/8/r7/7K w - - 0 1", 900000, 0, 200, 0 },
        { "last move before new time",
          "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3", 60000, 5000, 57000, 1 },
        { "30 ms left", "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",
          30, 0, 9, 0 },
    };
    op_move_t move;

    simon_set("reserve", 20);
    for (unsigned i = 0; i < sizeof at / sizeof at[0]; i++) {
        simon_limits_t lim = { .base = { .skill = 20 }, .remaining_ms = at[i].left,
                               .moves_to_go = (uint16_t)at[i].moves_to_go };
        uint32_t start, used;
        CHECK(op_engine_set_position_fen(at[i].fen) == 0);
        start = now;
        CHECK(simon_begin(&lim) == 1);
        while (op_engine_step(10000, &move) == 0) { }
        used = (now - start) / 1000;
        printf("  %-34s %6u ms\n", at[i].what, (unsigned)used);
        CHECK(used >= at[i].least && used <= at[i].most);
    }
}

int main(int argc, char **argv)
{
    int games = argc > 1 ? atoi(argv[1]) : 100;

    CHECK(op_engine_init(arena, sizeof arena) == 0);
    simon_set_clock(clock_us);
    simon_set("seed", 1);
    single_moves();
    printf("  %-34s %6s %6s %9s %9s %7s\n", "time control", "games", "moves",
           "ms a move", "least left", "guessed");
    for (unsigned i = 0; i < sizeof controls / sizeof controls[0]; i++) {
        sums_t sums = { .least = 0xffffffffu };
        CHECK(simon_set("reserve", controls[i].reserve_ms) == 0);
        for (int k = 1; k <= games; k++) {
            simon_set("seed", k);
            game(&controls[i], &sums);
        }
        printf("  %-34s %6u %6u %9u %9u %7u\n", controls[i].name, (unsigned)sums.total,
               (unsigned)sums.moves, (unsigned)(sums.thought / sums.moves),
               (unsigned)(sums.least / 1000), (unsigned)sums.hits);
    }
    puts("time use: no flag fell");
    return 0;
}
