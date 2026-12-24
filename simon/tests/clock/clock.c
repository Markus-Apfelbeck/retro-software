/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * clock.c - the chess clocks of simon_clock.h, tested with a made-up time.
 *
 * First worked examples, one for each rule, with numbers anybody can check by
 * head.  Then random games against a second clock written for this test only:
 * it keeps true time in 64 bits and a list of all turns, and works everything
 * out again from the start of the game whenever it is asked.  It is slow and
 * plain, and shares no idea with the clock tested but the rules.
 *
 *     clock [games] [seed]
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "simon_clock.h"

static uint64_t now;                           /* true time, microseconds */
#define NOW ((uint32_t)now)
#define MS  1000u

static void fail(int line, const char *what)
{
    printf("FAILED line %d: %s\n", line, what);
    exit(1);
}
#define CHECK(what) do { if (!(what)) fail(__LINE__, #what); } while (0)

static void wait_ms(uint32_t ms) { now += (uint64_t)ms * MS; }

/* ---- Examples --------------------------------------------------------------------- */

static simon_clock_t clock_;

static simon_time_control_t one_period(int kind, uint32_t time_ms, uint32_t bonus_ms)
{
    simon_time_control_t t = { { { time_ms, bonus_ms, 0 } }, (uint8_t)kind };
    return t;
}

static void begin(const simon_time_control_t *white, const simon_time_control_t *black)
{
    CHECK(simon_clock_setup(&clock_, white, black) == SIMON_OK);
    CHECK(simon_clock_start(&clock_, 0, NOW) == SIMON_OK);
}

/* The side to move thinks so long, then moves. */
static void turn(uint32_t ms)
{
    wait_ms(ms);
    CHECK(simon_clock_move(&clock_, NOW) == 1);
}

static uint32_t left(int side) { return simon_clock_left(&clock_, side, NOW); }

static void example_increment(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 180000, 2000);

    begin(&t, &t);
    CHECK(left(0) == 180000 && left(1) == 180000);
    wait_ms(5000);
    CHECK(left(0) == 175000 && simon_clock_used(&clock_, NOW) == 5000);
    turn(0);
    CHECK(left(0) == 177000 && left(1) == 180000);
    turn(1000);                                /* less than the increment: time is won */
    CHECK(left(1) == 181000);
    CHECK(simon_clock_delay(&clock_, NOW) == 0);
}

static void example_delay(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_DELAY, 60000, 5000);

    begin(&t, &t);
    wait_ms(3000);
    CHECK(left(0) == 60000 && simon_clock_delay(&clock_, NOW) == 2000);
    wait_ms(4000);
    CHECK(left(0) == 58000 && simon_clock_delay(&clock_, NOW) == 0);
    turn(0);
    CHECK(left(0) == 58000);
    turn(4999);                                /* within the delay: nothing lost, nothing won */
    CHECK(left(1) == 60000);
    /* the flag falls after time and delay together */
    wait_ms(62999);
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_NONE && left(0) == 1);
    wait_ms(1);
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_WHITE && left(0) == 0);
}

static void example_bronstein(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_BRONSTEIN, 60000, 5000);

    begin(&t, &t);
    wait_ms(3000);
    CHECK(left(0) == 57000);                   /* runs at once ...           */
    turn(0);
    CHECK(left(0) == 60000);                   /* ... and gives it back      */
    turn(7000);
    CHECK(left(1) == 58000);                   /* but at most 5 s            */
    wait_ms(60000);                            /* the bonus comes too late   */
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_WHITE);
}

static void example_per_move(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_PER_MOVE, 10000, 0);

    begin(&t, &t);
    turn(9999);
    CHECK(left(0) == 10000);                   /* a new move, a new 10 s     */
    turn(1);
    CHECK(left(1) == 10000);
    wait_ms(10000);
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_WHITE);
}

static void example_periods(void)
{
    /* 3 moves in 60 s, then 2 in 30 s, then again and again 2 in 30 s; the
     * increment only from the second period on */
    simon_time_control_t t = { { { 60000, 0, 3 }, { 30000, 1000, 2 } }, SIMON_TIME_INCREMENT };
    simon_limits_t lim = { .remaining_ms = 0 };

    begin(&t, NULL);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1);
    CHECK(lim.remaining_ms == 60000 && lim.moves_to_go == 3 && lim.increment_ms == 0);
    turn(10000); turn(0);
    turn(10000); turn(0);
    CHECK(left(0) == 40000);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1 && lim.moves_to_go == 1);
    turn(10000);
    CHECK(left(0) == 60000);                   /* 30 s kept and 30 s new     */
    /* back across the border and over it again */
    CHECK(simon_clock_takeback(&clock_) == SIMON_OK && left(0) == 40000);
    CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1 && lim.moves_to_go == 1);
    turn(39999); turn(0);
    CHECK(left(0) == 30001);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1);
    CHECK(lim.moves_to_go == 2 && lim.increment_ms == 1000);
    turn(1000); turn(0); turn(1000); turn(0);  /* the last period repeats    */
    CHECK(left(0) == 60001);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1 && lim.moves_to_go == 2);
}

static void example_time_odds_and_no_limit(void)
{
    simon_time_control_t person = one_period(SIMON_TIME_INCREMENT, 600000, 0);
    simon_time_control_t engine = one_period(SIMON_TIME_INCREMENT, 60000, 0);
    simon_limits_t lim = { .base = { 700, 9, 5 }, .max_nodes = 77 };

    begin(&person, &engine);
    CHECK(left(0) == 600000 && left(1) == 60000);

    begin(NULL, &engine);
    CHECK(left(0) == SIMON_NO_LIMIT);
    for (int hour = 0; hour < 50 * 24; hour++) {   /* the time used just grows */
        wait_ms(3600000);
        CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_NONE);
    }
    CHECK(simon_clock_used(&clock_, NOW) == SIMON_NO_LIMIT - 1);
    /* without a limit the engine's own settings decide */
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1);
    CHECK(!lim.remaining_ms && !lim.increment_ms && !lim.moves_to_go);
    CHECK(lim.base.max_millis == 700 && lim.base.max_depth == 9 && lim.base.skill == 5
          && lim.max_nodes == 77);
}

static void example_flag(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 1000, 500);
    simon_limits_t lim = { .remaining_ms = 123 };

    begin(&t, &t);
    turn(0);
    now += 999999;                             /* a microsecond before the end */
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_NONE && left(1) == 1);
    now += 1;
    CHECK(simon_clock_move(&clock_, NOW) == 0);    /* exactly at zero: too late */
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_BLACK && left(1) == 0);
    CHECK(simon_clock_resume(&clock_, NOW) == SIMON_E_STATE);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 0 && lim.remaining_ms == 123);
    wait_ms(5000);
    CHECK(left(0) == 1500 && simon_clock_used(&clock_, NOW) == 1000);   /* all stands still */

    /* play on with three seconds more, and win the increment as usual */
    CHECK(simon_clock_give(&clock_, 1, 3000, NOW) == SIMON_OK);
    CHECK(left(1) == 3000 && simon_clock_flag(&clock_, NOW) == SIMON_FLAG_NONE);
    wait_ms(5000);
    CHECK(left(1) == 3000);                    /* paused until resumed       */
    CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);
    turn(1000);
    CHECK(left(1) == 2500);

    /* taking back raises a fallen flag */
    wait_ms(1500);
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_WHITE);
    CHECK(simon_clock_takeback(&clock_) == SIMON_OK);
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_NONE && clock_.side == 1);
}

static void example_pause(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 60000, 0);

    begin(&t, &t);
    wait_ms(1000);
    CHECK(simon_clock_pause(&clock_, NOW) == SIMON_OK);
    now += (uint64_t)3 << 32;                  /* hours, unseen: a paused clock may */
    wait_ms(777);
    CHECK(left(0) == 59000);
    CHECK(simon_clock_pause(&clock_, NOW) == SIMON_OK);
    CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);
    wait_ms(1000);
    CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);   /* must not lose the second */
    CHECK(left(0) == 58000);

    /* the engine has decided, the arm moves the piece, then the turn passes */
    CHECK(simon_clock_pause(&clock_, NOW) == SIMON_OK);
    wait_ms(8000);
    CHECK(simon_clock_move(&clock_, NOW) == 1);
    wait_ms(8000);
    CHECK(left(0) == 58000 && left(1) == 60000);
    CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);
    wait_ms(500);
    CHECK(left(1) == 59500);

    /* stored while paused, and used after a restart with another counter */
    {
        simon_clock_t stored;
        CHECK(simon_clock_pause(&clock_, NOW) == SIMON_OK);
        memcpy(&stored, &clock_, sizeof stored);
        memset(&clock_, 0xa5, sizeof clock_);
        now = 12345;
        memcpy(&clock_, &stored, sizeof stored);
        clock_.control[0] = clock_.control[1] = &t;
        CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);
        turn(500);
        CHECK(left(1) == 59000);
    }
}

static void example_takeback(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 600000, 3000);
    uint32_t before[200][2];

    begin(&t, &t);
    CHECK(simon_clock_takeback(&clock_) == SIMON_E_MOVE);
    for (uint32_t i = 0; i < 200; i++) {
        before[i][0] = left(0);
        before[i][1] = left(1);
        turn(i * 37 % 5000);
    }
    wait_ms(1234);                             /* thinking when it is taken back */
    for (int i = 199; i >= 200 - SIMON_CLOCK_TAKEBACK; i--) {
        CHECK(simon_clock_takeback(&clock_) == SIMON_OK);
        CHECK(clock_.side == i % 2 && left(0) == before[i][0] && left(1) == before[i][1]);
    }
    CHECK(simon_clock_takeback(&clock_) == SIMON_E_MOVE);
    CHECK(clock_.moves[0] + clock_.moves[1] == 200 - SIMON_CLOCK_TAKEBACK);
}

static void example_wrap(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 7200000, 0);

    now = 0xffffffffu - 500000;                /* half a second before the wrap */
    begin(&t, &t);
    wait_ms(1000);
    CHECK(left(0) == 7199000);
    for (int i = 0; i < 100; i++) wait_ms(70 * 1000), left(0);   /* past it twice more */
    CHECK(left(0) == 7199000 - 7000000);
    now += 3600 * 1000000ull;                  /* an hour unseen */
    CHECK(simon_clock_flag(&clock_, NOW) == SIMON_FLAG_WHITE);

    /* readings that are a little old, on both sides of the wrap */
    now = ((uint64_t)1 << 32) + 1000000;
    begin(&t, &t);
    wait_ms(5000);
    CHECK(left(0) == 7195000);
    CHECK(simon_clock_flag(&clock_, NOW - 1) == SIMON_FLAG_NONE);
    CHECK(simon_clock_left(&clock_, 0, NOW - 59000000) == 7195000);
    CHECK(simon_clock_move(&clock_, NOW - 20000) == 1);
    CHECK(left(0) == 7195000 && left(1) == 7200000);
}

static void example_limits(void)
{
    simon_time_control_t delay = one_period(SIMON_TIME_DELAY, 60000, 5000);
    simon_time_control_t each = one_period(SIMON_TIME_PER_MOVE, 16000, 0);
    simon_limits_t lim = { .base = { 0, 0, 12 } };

    begin(&delay, &each);
    wait_ms(2000);                             /* 3 s of the delay remain    */
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1);
    CHECK(lim.remaining_ms == 63000 && lim.increment_ms == 5000 && lim.moves_to_go == 0);
    CHECK(lim.base.max_millis == 0 && lim.base.skill == 12);
    turn(0);
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1);
    CHECK(lim.base.max_millis == 14998 && lim.remaining_ms == 0 && lim.increment_ms == 0);
    lim.base.max_millis = 200;                 /* the caller wants it faster */
    CHECK(simon_clock_limits(&clock_, NOW, &lim) == 1 && lim.base.max_millis == 200);
    CHECK(simon_clock_limits(&clock_, NOW, NULL) == SIMON_E_ARGUMENT);
}

static void example_refused(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 1000, 0), bad;
    simon_clock_t before;

    begin(&t, &t);
    turn(10);
    before = clock_;
#define REFUSED(...) do { \
        bad = (simon_time_control_t){ __VA_ARGS__ }; \
        CHECK(simon_clock_setup(&clock_, &bad, NULL) == SIMON_E_ARGUMENT); \
        CHECK(simon_clock_setup(&clock_, NULL, &bad) == SIMON_E_ARGUMENT); \
        CHECK(memcmp(&before, &clock_, sizeof before) == 0); \
    } while (0)
    REFUSED({ { 1000, 0, 0 } }, 5);                                  /* no such kind    */
    REFUSED({ { 0, 1000, 0 } }, SIMON_TIME_INCREMENT);               /* nothing to start with */
    REFUSED({ { 1000, 0, 0 } }, SIMON_TIME_NONE);                    /* kind forgotten  */
    REFUSED({ { 1000, 0, 0 }, { 1000, 0, 0 } }, SIMON_TIME_DELAY);   /* never reached   */
    REFUSED({ { 1000, 0, 9 }, { 0, 0, 0 }, { 9, 0, 0 } }, SIMON_TIME_DELAY);
    REFUSED({ { 1000, 500, 0 } }, SIMON_TIME_PER_MOVE);
    REFUSED({ { 1000, 0, 1 }, { 1000, 0, 0 } }, SIMON_TIME_PER_MOVE);
    REFUSED({ { SIMON_NO_LIMIT, 0, 0 } }, SIMON_TIME_INCREMENT);
    REFUSED({ { 1000, SIMON_NO_LIMIT, 0 } }, SIMON_TIME_INCREMENT);

    CHECK(simon_clock_start(&clock_, 0, NOW) == SIMON_E_STATE);      /* already begun   */
    CHECK(simon_clock_setup(&clock_, &t, NULL) == SIMON_OK);
    CHECK(simon_clock_start(&clock_, 2, NOW) == SIMON_E_ARGUMENT);
    CHECK(simon_clock_give(&clock_, 0, 0, NOW) == SIMON_E_ARGUMENT);
    CHECK(simon_clock_give(&clock_, 2, 1, NOW) == SIMON_E_ARGUMENT);
    CHECK(simon_clock_give(&clock_, 1, 1, NOW) == SIMON_E_ARGUMENT);
    CHECK(simon_clock_start(&clock_, 1, NOW) == SIMON_OK && clock_.side == 1);
}

static void example_give(void)
{
    simon_time_control_t t = one_period(SIMON_TIME_INCREMENT, 60000, 0);
    simon_time_control_t most = one_period(SIMON_TIME_INCREMENT, SIMON_NO_LIMIT - 1, 5000);

    begin(&t, &t);
    wait_ms(10000);
    CHECK(simon_clock_give(&clock_, 0, 5000, NOW) == SIMON_OK && left(0) == 55000);
    CHECK(simon_clock_give(&clock_, 1, 1000, NOW) == SIMON_OK && left(1) == 61000);
    turn(5000);
    CHECK(left(0) == 50000);
    turn(2000);
    CHECK(simon_clock_give(&clock_, 1, 7000, NOW) == SIMON_OK && left(1) == 66000);
    CHECK(simon_clock_takeback(&clock_) == SIMON_OK && left(1) == 68000);
    CHECK(simon_clock_takeback(&clock_) == SIMON_OK && left(0) == 65000);

    begin(&most, &most);                       /* the top is a wall, not a way round to 0 */
    turn(1000);
    CHECK(left(0) == SIMON_NO_LIMIT - 1);
    CHECK(simon_clock_give(&clock_, 0, SIMON_NO_LIMIT, NOW) == SIMON_OK);
    CHECK(left(0) == SIMON_NO_LIMIT - 1);
}

static void example_presets(void)
{
    int n = simon_time_preset_count();

    CHECK(n > 0 && !simon_time_preset(-1) && !simon_time_preset(n));
    for (int i = 0; i < n; i++) {
        const simon_time_preset_t *p = simon_time_preset(i);
        CHECK(p->name[0] && p->title[0]);
        CHECK(simon_clock_setup(&clock_, &p->control, &p->control) == SIMON_OK);
        for (int j = 0; j < i; j++) CHECK(strcmp(p->name, simon_time_preset(j)->name));
        if (!strcmp(p->name, "tournament-120-60")) {
            CHECK(simon_clock_start(&clock_, 0, NOW) == SIMON_OK);
            for (int half = 0; half < 80; half++) turn(60000);
            CHECK(left(0) == 140 * 60000 && left(1) == 140 * 60000);
        }
    }
}

/* ---- The second clock -------------------------------------------------------------- */

#define TURNS 600

typedef struct {
    int64_t used;                              /* ms, whole ones of each stretch      */
    int64_t given[2];                          /* during this turn                    */
} turn_t;

static struct {
    simon_time_control_t control[2];
    turn_t turn[TURNS];                        /* the last is the one under way       */
    int turns, first_side, running, fallen;
    int64_t stretch;                           /* of it, already in used              */
    uint64_t since;
} ref;

static int ref_side(void) { return (ref.first_side + ref.turns - 1) % 2; }

/* The clock of one side, played through from the beginning; at the end the
 * period it is in and the moves to go. */
static int64_t ref_left(int side, simon_period_t *period, int *to_go)
{
    const simon_time_control_t *t = &ref.control[side];
    int which = 0, made = 0;
    int64_t have = t->period[0].time_ms;

    for (int i = 0; i < ref.turns; i++) {
        int64_t used = ref.turn[i].used, bonus = t->period[which].bonus_ms;
        have += ref.turn[i].given[side];
        if ((ref.first_side + i) % 2 != side) continue;
        if (i == ref.turns - 1) {              /* not finished */
            if (t->kind == SIMON_TIME_DELAY) used = used < bonus ? 0 : used - bonus;
            have -= used;
            continue;
        }
        if (t->kind == SIMON_TIME_PER_MOVE) { have = t->period[0].time_ms; continue; }
        have -= used;
        if (t->kind == SIMON_TIME_INCREMENT) have += bonus;
        else have += used < bonus ? used : bonus;
        if (++made == t->period[which].moves) {
            made = 0;
            if (which < SIMON_PERIODS - 1 && t->period[which + 1].time_ms) which++;
            have += t->period[which].time_ms;
        }
    }
    *period = t->period[which];
    *to_go = period->moves ? period->moves - made : 0;
    return have;
}

static void ref_look(void)
{
    simon_period_t p;
    int to_go;
    int64_t ms;

    if (!ref.running) return;
    ms = (int64_t)((now - ref.since) / 1000);
    ref.turn[ref.turns - 1].used += ms - ref.stretch;
    ref.stretch = ms;
    ms = ref.control[ref_side()].kind ? ref_left(ref_side(), &p, &to_go) : 1;
    if (ms <= 0) {
        ref.turn[ref.turns - 1].used += ms;    /* back to when it fell */
        ref.fallen = 1 + ref_side();
        ref.running = 0;
    }
}

static void ref_run(void) { ref.running = 1; ref.since = now; ref.stretch = 0; }

static void ref_new_turn(void)
{
    memset(&ref.turn[ref.turns++], 0, sizeof ref.turn[0]);
    ref.since = now;
    ref.stretch = 0;
}

/* ---- Random games ------------------------------------------------------------------- */

static uint64_t dice;

static uint32_t roll(uint32_t n)
{
    dice ^= dice << 13;
    dice ^= dice >> 7;
    dice ^= dice << 17;
    return (uint32_t)((dice >> 16) % n);
}

/* All sizes from nothing to `most` equally often, so that borders are met. */
static uint32_t any_size(uint32_t most)
{
    uint32_t top = 1;

    while (top < most && roll(8)) top *= 4;
    return roll(top < most ? top + 1 : most + 1);
}

static simon_time_control_t any_control(void)
{
    simon_time_control_t t;
    int kind = (int)roll(5), periods = 1 + (int)roll(SIMON_PERIODS);

    memset(&t, 0, sizeof t);
    t.kind = (uint8_t)kind;
    if (kind == SIMON_TIME_NONE) return t;
    if (kind == SIMON_TIME_PER_MOVE) periods = 1;
    for (int i = 0; i < periods; i++) {
        t.period[i].time_ms = 1 + any_size(7200000);
        if (kind != SIMON_TIME_PER_MOVE && roll(4)) t.period[i].bonus_ms = any_size(60000);
        if (i < periods - 1 || roll(2)) t.period[i].moves = (uint16_t)(1 + roll(5));
    }
    return t;
}

/* 70 minutes: the counter's 2^32 less the minute by which a reading may be old. */
#define LONGEST_UNSEEN 4200000000u

static struct { long turns, flags, takebacks, pauses, wraps, borders, looks; } seen;

#define SAME(a, b) do { if ((int64_t)(a) != (int64_t)(b)) { \
        printf("game %u, turn %d, kind %d: %s is %lld, should be %lld\n", (unsigned)game, \
               ref.turns, ref.control[ref_side()].kind, #a, (long long)(a), (long long)(b)); \
        exit(1); } } while (0)

static void compare(uint32_t game)
{
    int me = ref_side(), kind = ref.control[me].kind, to_go, unused;
    simon_period_t p, other;
    int64_t mine = ref_left(me, &p, &to_go), theirs = ref_left(me ^ 1, &other, &unused);
    int64_t used = ref.turn[ref.turns - 1].used, wait;
    simon_limits_t lim;
    int r;

    seen.looks++;
    CHECK(simon_clock_flag(&clock_, NOW) == ref.fallen);
    CHECK(simon_clock_flag(&clock_, NOW - roll(59000000)) == ref.fallen);
    SAME(clock_.side, me);
    SAME(simon_clock_flag(&clock_, NOW), ref.fallen);
    SAME(simon_clock_used(&clock_, NOW), used);
    SAME(left(me), kind ? mine : SIMON_NO_LIMIT);
    SAME(left(me ^ 1), !ref.control[me ^ 1].kind ? SIMON_NO_LIMIT : theirs);
    wait = kind == SIMON_TIME_DELAY && used < p.bonus_ms ? p.bonus_ms - used : 0;
    SAME(simon_clock_delay(&clock_, NOW), wait);

    memset(&lim, 0, sizeof lim);
    r = simon_clock_limits(&clock_, NOW, &lim);
    SAME(r, !ref.fallen);
    if (!r) return;
    if (kind == SIMON_TIME_NONE || kind == SIMON_TIME_PER_MOVE) {
        SAME(lim.remaining_ms, 0);
        SAME(lim.base.max_millis, !kind ? 0 : mine > 3 ? mine - mine / 16 - 2 : 1);
    } else {
        SAME(lim.remaining_ms, mine + wait);
        SAME(lim.increment_ms, p.bonus_ms);
        SAME(lim.moves_to_go, to_go);
        SAME(lim.base.max_millis, 0);
    }
}

static void play_game(uint32_t game)
{
    uint64_t last_look;
    int kept = 0, steps = 20 + (int)roll(400), pace = (int)roll(3);

    ref.control[0] = any_control();
    ref.control[1] = roll(2) ? ref.control[0] : any_control();
    ref.first_side = (int)roll(2);
    ref.turns = ref.fallen = 0;
    now = (uint64_t)roll(1000) << 32 | roll(0xffffffffu);
    CHECK(simon_clock_setup(&clock_, &ref.control[0], &ref.control[1]) == SIMON_OK);
    CHECK(simon_clock_start(&clock_, ref.first_side, NOW) == SIMON_OK);
    ref_new_turn();
    ref_run();
    last_look = now;

    while (steps-- && ref.turns < TURNS) {
        /* thinking: microseconds, seconds, or up to 71 minutes unseen */
        uint64_t before = now;
        simon_period_t p;
        int to_go, what = (int)roll(20);

        now += any_size(pace == 0 ? 300000 : pace == 1 ? 60000000 : LONGEST_UNSEEN);
        if (now - last_look > LONGEST_UNSEEN) {    /* the firmware's one duty */
            uint64_t then = now;
            now = last_look = before;
            simon_clock_flag(&clock_, NOW);
            ref_look();
            now = then;
        }
        if (!roll(10) && ref.running && ref.control[ref_side()].kind) {
            /* once in a while just about when the flag falls */
            int64_t have;
            now = before;
            ref_look();
            have = ref_left(ref_side(), &p, &to_go);
            if (ref.control[ref_side()].kind == SIMON_TIME_DELAY
                && ref.turn[ref.turns - 1].used < p.bonus_ms)
                have += p.bonus_ms - ref.turn[ref.turns - 1].used;
            simon_clock_flag(&clock_, NOW);
            if (have > 1 && have < 4000000)
                now = ref.since + (uint64_t)(ref.stretch + have) * 1000 - 1 + roll(3);
        }
        seen.wraps += now >> 32 != before >> 32;

        if (what < 12) {                       /* a move */
            ref_look();
            ref_left(ref_side(), &p, &to_go);
            CHECK(simon_clock_move(&clock_, NOW) == !ref.fallen);
            if (!ref.fallen) {
                ref_new_turn();
                if (kept < SIMON_CLOCK_TAKEBACK) kept++;
                seen.borders += to_go == 1;
                seen.turns++;
            }
        } else if (what < 14) {
            int moves = 1 + (int)roll(roll(4) ? 2 : 70);
            while (moves--) {
                CHECK(simon_clock_takeback(&clock_) == (kept ? SIMON_OK : SIMON_E_MOVE));
                if (!kept) { ref_look(); break; }
                kept--;
                ref.turns--;
                ref.turn[ref.turns - 1].used = 0;
                for (int side = 0; side < 2; side++)
                    ref.turn[ref.turns - 1].given[side] += ref.turn[ref.turns].given[side];
                ref.fallen = ref.running = 0;
                seen.takebacks++;
                if (roll(2)) compare(game);
            }
        } else if (what < 16) {
            ref_look();
            CHECK(simon_clock_pause(&clock_, NOW) == SIMON_OK);
            ref.running = 0;
            seen.pauses++;
        } else if (what == 16) {
            int side = (int)roll(2), r;
            uint32_t ms = 1 + any_size(600000);
            ref_look();
            r = simon_clock_give(&clock_, side, ms, NOW);
            SAME(r, ref.control[side].kind ? SIMON_OK : SIMON_E_ARGUMENT);
            if (!r) {
                ref.turn[ref.turns - 1].given[side] += ms;
                if (side == ref_side()) ref.fallen = 0;
            }
        }
        if (roll(3)) { ref_look(); compare(game); last_look = now; }

        if (ref.fallen && roll(2)) { seen.flags++; if (roll(3)) return; }
        if (!ref.running && !ref.fallen && roll(4)) {
            CHECK(simon_clock_resume(&clock_, NOW) == SIMON_OK);
            ref_run();
        }
    }
}

int main(int argc, char **argv)
{
    uint32_t games = argc > 1 ? (uint32_t)strtoul(argv[1], NULL, 10) : 20000;
    uint32_t seed = argc > 2 ? (uint32_t)strtoul(argv[2], NULL, 10) : 1;

    example_increment();
    example_delay();
    example_bronstein();
    example_per_move();
    example_periods();
    example_time_odds_and_no_limit();
    example_flag();
    example_pause();
    example_takeback();
    example_wrap();
    example_limits();
    example_refused();
    example_give();
    example_presets();

    for (uint32_t game = 0; game < games; game++) {
        dice = 0x9e3779b97f4a7c15u ^ ((uint64_t)seed << 32 | game);
        for (int i = 0; i < 8; i++) roll(2);
        play_game(game);
    }
    printf("clock: ok; %u games, %ld turns, %ld looks compared, %ld flags, %ld half-moves "
           "taken back, %ld pauses, %ld period ends, %ld counter wraps\n", (unsigned)games,
           seen.turns, seen.looks, seen.flags, seen.takebacks, seen.pauses, seen.borders,
           seen.wraps);
    return 0;
}
