/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * stand_in.c - an engine that keeps the contract and plays badly.
 *
 * It implements all of openphantom_engine.h and simon.h on top of rules.c: a
 * mate in one if there is one, else any legal move; the "search" only spends
 * its budget.  Two uses:
 *   - a firmware can be wired up and tested before the real engine is linked;
 *   - it tests the test.  Built with -DFAULT=n it breaks the contract in one
 *     way, and `make faults` demands that abi_test.c notices each of them.
 */
#include "rules.h"
#include "simon.h"

#ifndef FAULT
#define FAULT 0
#endif

enum { HISTORY = 300 };

typedef struct {
    rules_position_t now, history[HISTORY];
    int plies, searching;
    uint32_t nodes, node_limit, time_limit, elapsed, last_reading;
    rules_move_t best;
    int32_t level, seed;
    simon_info_t info;
} state_t;

static state_t *engine;
static simon_clock_fn now_us;

static void clear(void *at, size_t n) { unsigned char *b = at; while (n--) *b++ = 0; }

static int equal(const char *a, const char *b)
{
    while (*a && *a == *b) a++, b++;
    return *a == *b;
}

/* ---- Settings ------------------------------------------------------------- */

static const simon_setting_t SETTINGS[] = {
    {"level", "Playing strength", 0, 0, 20, 20, SIMON_NUMBER},
    {"seed", "Seed for repeatable games", 0, 0, INT32_MAX, 0, SIMON_NUMBER}};

int simon_setting_count(void) { return 2; }
const simon_setting_t *simon_setting(int i) { return i >= 0 && i < 2 ? &SETTINGS[i] : 0; }

static int32_t *setting(const char *name, const simon_setting_t **s)
{
    int i;
    for (i = 0; name && engine && i < 2; i++)
        if (equal(name, SETTINGS[i].name)) {
            *s = &SETTINGS[i];
            return i ? &engine->seed : &engine->level;
        }
    return 0;
}

int simon_get(const char *name, int32_t *value)
{
    const simon_setting_t *s;
    int32_t *v = setting(name, &s);
    if (!v || !value) return SIMON_E_ARGUMENT;
    *value = *v;
    return 0;
}

int simon_set(const char *name, int32_t value)
{
    const simon_setting_t *s;
    int32_t *v = setting(name, &s);
    if (!v || (FAULT != 15 && (value < s->min || value > s->max))) return SIMON_E_ARGUMENT;
    *v = value;
    return 0;
}

/* ---- Setting up ------------------------------------------------------------ */

#define START "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

const char *op_engine_name(void) { return "Stand-in (no engine)"; }
size_t simon_arena_min(void) { return sizeof(state_t) + 8; }
size_t simon_arena_used(void) { return engine ? sizeof(state_t) : 0; }
void simon_set_clock(simon_clock_fn clock) { now_us = clock; }

int op_engine_init(void *arena, size_t bytes)
{
    unsigned char *a = arena;
    uint32_t left_over;

    engine = 0;
    if (!arena || bytes < 16 || (bytes < simon_arena_min() && FAULT != 17)) return SIMON_E_ARENA;
    if (FAULT == 1) a[bytes] = 0;
    if (FAULT == 2) a[-1] = 0;
    if (bytes < simon_arena_min()) return 0;
    engine = (state_t *)(((uintptr_t)a + 7) & ~(uintptr_t)7);
    left_over = engine->nodes;
    clear(engine, sizeof *engine);
    if (FAULT == 8) engine->seed = (int32_t)(left_over & 0xFF);
    engine->level = 20;
    rules_parse(&engine->now, START);
    return 0;
}

void op_engine_new_game(void) { if (engine) op_engine_set_position_fen(START); }

int op_engine_set_position_fen(const char *fen)
{
    rules_position_t p;
    const char *t;
    int i, df, dr, white = 0, black = 0, at[2] = {0, 0};

    if (!engine) return SIMON_E_STATE;
    if (!fen || rules_parse(&p, fen)) return SIMON_E_FEN;
    for (i = 0; i < 64; i++) {
        char c = p.board[i];
        for (t = "PNBRQKpnbrqk"; *t && *t != c; t++) { }
        if (c && !*t) return SIMON_E_FEN;
        if ((c == 'P' || c == 'p') && (i < 8 || i > 55) && FAULT != 9) return SIMON_E_FEN;
        if (c == 'K') white++, at[0] = i;
        if (c == 'k') black++, at[1] = i;
    }
    if (white != 1 || black != 1) return SIMON_E_FEN;
    df = (at[0] & 7) - (at[1] & 7);
    dr = (at[0] >> 3) - (at[1] >> 3);
    if (df * df <= 1 && dr * dr <= 1) return SIMON_E_FEN;
    if (rules_in_check(&p, !p.black_to_move)) return SIMON_E_FEN;
    engine->now = p;
    engine->plies = engine->searching = 0;
    return 0;
}

/* ---- "Thinking" ------------------------------------------------------------- */

static op_move_t write_move(rules_move_t m)
{
    op_move_t t = {{(char)('a' + (m.from & 7)), (char)('1' + (m.from >> 3)), 0},
                   {(char)('a' + (m.to & 7)), (char)('1' + (m.to >> 3)), 0}, m.promo};
    if (FAULT == 3 && m.from == 4 && m.to == 6 && engine->now.board[4] == 'K') t.to[0] = 'h';
    if (FAULT == 5 && m.promo) t.promo = (char)(m.promo - 32);
    return t;
}

static int all_moves(rules_move_t *list)
{
    int i, k = 0, n = rules_moves(&engine->now, list);
    if (FAULT != 4) return n;
    for (i = 0; i < n; i++)
        if (engine->now.ep < 0 || list[i].to != engine->now.ep) list[k++] = list[i];
    return k;
}

static int gives_mate(rules_move_t m)
{
    rules_move_t list[RULES_MAX_MOVES];
    rules_position_t p = engine->now;
    rules_make(&p, m);
    return rules_in_check(&p, p.black_to_move) && !rules_moves(&p, list);
}

static int start(uint32_t millis, uint32_t depth, uint32_t nodes)
{
    rules_move_t list[RULES_MAX_MOVES];
    int i, n = all_moves(list);

    if (!n) return 0;
    engine->nodes = engine->elapsed = 0;
    engine->time_limit = millis ? millis * 1000u : UINT32_MAX;
    if (!millis && !depth && !nodes) engine->time_limit = 1000000u;
    engine->node_limit = depth ? depth * 200u : nodes ? nodes : UINT32_MAX;
    if (!now_us && engine->time_limit < UINT32_MAX && engine->time_limit / 200u < engine->node_limit)
        engine->node_limit = engine->time_limit / 200u;
    if (now_us) engine->last_reading = now_us();
    engine->best = list[(uint32_t)(engine->seed + engine->now.halfmoves * 7 + engine->now.board[20]) % (uint32_t)n];
    clear(&engine->info, sizeof engine->info);
    for (i = 0; i < n; i++)
        if (gives_mate(list[i])) { engine->best = list[i]; engine->info.mate_in = 1; break; }
    engine->searching = 1;
    return 1;
}

static uint32_t elapsed(void)
{
    uint32_t t = now_us();
    if (FAULT == 14 && t < engine->last_reading) return engine->elapsed;   /* fears the wrap */
    engine->elapsed += t - engine->last_reading;
    engine->last_reading = t;
    return engine->elapsed;
}

static int run(uint32_t slice, op_move_t *out)
{
    uint32_t begun = now_us ? elapsed() : 0, n = 0;
    volatile uint32_t work = 0;

    for (;;) {
        int k;
        for (k = 0; k < 300; k++) work = work * 3u + 1u;
        engine->nodes++;
        n++;
        if (engine->nodes >= engine->node_limit) break;
        if (now_us) {
            uint32_t t = elapsed();
            if (t >= engine->time_limit) break;
            if (slice != UINT32_MAX && FAULT != 7 && t - begun >= slice) return 0;
        } else if (slice != UINT32_MAX && n >= 1 + slice / 200u) {
            return 0;
        }
    }
    engine->searching = 0;
    *out = write_move(engine->best);
    engine->info.nodes = engine->nodes;
    engine->info.depth = 1;
    engine->info.pv_length = 1;
    engine->info.pv[0] = *out;
    return 1;
}

int op_engine_bestmove(const op_engine_limits_t *lim, op_move_t *out)
{
    if (!engine) return SIMON_E_STATE;
    if (!lim || !out) return SIMON_E_ARGUMENT;
    if (!start(lim->max_millis, lim->max_depth, 0)) return 0;
    return run(UINT32_MAX, out);
}

int simon_begin(const simon_limits_t *l)
{
    if (!engine) return SIMON_E_STATE;
    return l ? start(l->base.max_millis, l->base.max_depth, l->max_nodes) : start(0, 0, 0);
}

int op_engine_step(uint32_t micros, op_move_t *out)
{
    if (!engine) return SIMON_E_STATE;
    if (FAULT == 12) { volatile char big[8192]; big[0] = 1; big[8191] = big[0]; }
    if (!engine->searching && !start(0, 0, 0)) return FAULT == 6 ? 0 : SIMON_E_MOVE;
    return run(micros, out);
}

int simon_abort(op_move_t *out)
{
    if (!engine) return SIMON_E_STATE;
    if (!engine->searching || (FAULT == 10 && !engine->nodes)) return 0;
    engine->searching = 0;
    *out = write_move(engine->best);
    return 1;
}

int simon_info(simon_info_t *out)
{
    if (!engine || !out) return engine ? SIMON_E_ARGUMENT : SIMON_E_STATE;
    *out = engine->info;
    return 0;
}

/* ---- The game ----------------------------------------------------------------- */

int simon_make_move(const op_move_t *m)
{
    rules_move_t list[RULES_MAX_MOVES];
    int i, n;

    if (!engine) return SIMON_E_STATE;
    if (!m) return SIMON_E_ARGUMENT;
    n = all_moves(list);
    for (i = 0; i < n; i++) {
        op_move_t t = write_move(list[i]);
        if (!equal(t.from, m->from) || !equal(t.to, m->to) || t.promo != m->promo) continue;
        if (engine->plies == HISTORY) {             /* forget the oldest */
            int k;
            for (k = 1; k < HISTORY; k++) engine->history[k - 1] = engine->history[k];
            engine->plies--;
        }
        engine->history[engine->plies++] = engine->now;
        rules_make(&engine->now, list[i]);
        return 0;
    }
    return SIMON_E_MOVE;
}

int simon_undo_move(void)
{
    uint8_t rights;

    if (!engine) return SIMON_E_STATE;
    if (!engine->plies) return SIMON_E_MOVE;
    rights = engine->now.castling;
    engine->now = engine->history[--engine->plies];
    if (FAULT == 11) engine->now.castling = rights;
    return 0;
}

static int same_position(const rules_position_t *a, const rules_position_t *b)
{
    int i;
    for (i = 0; i < 64; i++)
        if (a->board[i] != b->board[i]) return 0;
    return a->black_to_move == b->black_to_move && a->castling == b->castling;
}

int simon_state(void)
{
    rules_move_t list[RULES_MAX_MOVES];
    int i, times = 1, minor = 0, other = 0, colours = 0, knights = 0;

    if (!engine) return SIMON_E_STATE;
    if (!all_moves(list))
        return FAULT == 16 || simon_in_check() ? SIMON_CHECKMATE : SIMON_STALEMATE;
    for (i = 0; i < engine->plies; i++)
        times += same_position(&engine->history[i], &engine->now);
    if (times >= (FAULT == 13 ? 2 : 3)) return SIMON_DRAW_REPETITION;
    if (engine->now.halfmoves >= 100) return SIMON_DRAW_FIFTY;
    for (i = 0; i < 64; i++) {
        char c = engine->now.board[i];
        if (!c || c == 'K' || c == 'k') continue;
        if (c == 'B' || c == 'b') minor++, colours |= 1 << ((i ^ i >> 3) & 1);
        else if (c == 'N' || c == 'n') minor++, knights++;
        else other++;
    }
    return !other && (minor < 2 || (!knights && colours != 3)) ? SIMON_DRAW_MATERIAL : SIMON_ONGOING;
}

int simon_in_check(void)
{
    return engine ? rules_in_check(&engine->now, engine->now.black_to_move) : SIMON_E_STATE;
}
int simon_side_to_move(void) { return engine ? engine->now.black_to_move : SIMON_E_STATE; }

int simon_legal_moves(const char *square, op_move_t *out, int max)
{
    rules_move_t list[RULES_MAX_MOVES];
    int i, n, found = 0;

    if (!engine) return SIMON_E_STATE;
    n = all_moves(list);
    for (i = 0; i < n; i++) {
        op_move_t t = write_move(list[i]);
        if (square && !equal(square, t.from)) continue;
        if (found < max) out[found] = t;
        found++;
    }
    return found;
}

/* Empty squares one by one ("1111"): correct, though nobody writes it so. */
int simon_get_fen(char *t, size_t bytes)
{
    const rules_position_t *p;
    int rank, file, i, n;

    if (!engine) return SIMON_E_STATE;
    if (!t || bytes < 90) return SIMON_E_ARGUMENT;
    p = &engine->now;
    for (rank = 7; rank >= 0; rank--) {
        for (file = 0; file < 8; file++)
            *t++ = p->board[rank * 8 + file] ? p->board[rank * 8 + file] : '1';
        *t++ = rank ? '/' : ' ';
    }
    *t++ = p->black_to_move ? 'b' : 'w';
    *t++ = ' ';
    if (!p->castling) *t++ = '-';
    for (i = 0; i < 4; i++)
        if (p->castling >> i & 1) *t++ = "KQkq"[i];
    *t++ = ' '; *t++ = '-'; *t++ = ' ';
    n = p->halfmoves;
    *t++ = (char)('0' + n / 100 % 10);
    *t++ = (char)('0' + n / 10 % 10);
    *t++ = (char)('0' + n % 10);
    *t++ = ' '; *t++ = '1'; *t = 0;
    return 0;
}
