/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * simon_api.c - the interface: openphantom_engine.h and simon.h.
 */
#include "simon_internal.h"

#define SIMON_NAME "Simon 0.1"

/* The only two variables outside the arena. */
static state_t *engine;
simon_clock_fn simon_clock;

#define TABLE_MIN   4096
#define FOREVER     0xffffffffu

void simon_set_clock(simon_clock_fn now_us) { simon_clock = now_us; }

/* ---- Moves in text ------------------------------------------------------------ */

static void write_square(char *c, int sq)
{
    c[0] = (char)('a' + FILE_OF(sq));
    c[1] = (char)('1' + RANK_OF(sq));
    c[2] = 0;
}

static void write_move(op_move_t *out, move_t m, int promotes)
{
    write_square(out->from, FROM(m));
    write_square(out->to, TO(m));
    out->promo = promotes ? "??nbrq"[PROMO_TYPE(m)] : 0;
}

static int promotes(const state_t *s, move_t m)
{
    return TYPE(s->board[FROM(m)]) == PAWN && (RANK_OF(TO(m)) == 0 || RANK_OF(TO(m)) == 7);
}

static int read_square(const char *c)
{
    if (c[0] < 'a' || c[0] > 'h' || c[1] < '1' || c[1] > '8') return -1;
    return SQ(c[0] - 'a', c[1] - '1');
}

/* 0 if the text is no move.  A promotion without a letter means a queen. */
static move_t read_move(const op_move_t *in)
{
    int from = read_square(in->from), to = read_square(in->to), type = QUEEN;

    if (from < 0 || to < 0) return 0;
    switch (in->promo) {
    case 'n': case 'N': type = KNIGHT; break;
    case 'b': case 'B': type = BISHOP; break;
    case 'r': case 'R': type = ROOK;   break;
    default: break;
    }
    return MOVE_PROMO(from, to, type);
}

/* ---- The game --------------------------------------------------------------------- */

static void look_at_king(state_t *s)
{
    s->ply = 0;
    s->frames[0].in_check =
        (uint8_t)simon_attacked(s, s->list[s->side][0], s->side ^ 1);
}

static int is_legal(state_t *s, move_t m)
{
    if (!simon_possible(s, m) || !simon_make(s, s->frames, m)) return 0;
    simon_unmake(s, s->frames);
    return 1;
}

/* Two positions are the same for the repetition rule only if the same moves
 * are possible.  make() notes an en passant square if a pawn stands beside;
 * here it is dropped again if that pawn is pinned. */
static void settle(state_t *s)
{
    look_at_king(s);
    if (s->ep) {
        int behind = s->ep - FORWARD(s->side), file = FILE_OF(s->ep);
        if (!((file > 0 && is_legal(s, MOVE(behind - 1, s->ep)))
              || (file < 7 && is_legal(s, MOVE(behind + 1, s->ep))))) {
            s->key_lo ^= s->ep_key[file][0];
            s->key_hi ^= s->ep_key[file][1];
            s->ep = 0;
        }
    }
}

/* Makes a legal move for good. */
static void play(state_t *s, move_t m)
{
    if (s->history_length == HISTORY - MAX_PLY - 1) {
        s->history_length--;
        memmove(s->history, s->history + 1, s->history_length * sizeof s->history[0]);
    }
    s->history[s->history_length++] = s->key_lo;
    simon_make(s, s->frames, m);
    if (s->fifty == 0) s->history_length = 0;
    if (s->fifty > 150) s->fifty = 150;
    if (s->side == WHITE && s->fullmove < 9999) s->fullmove++;
    settle(s);
}

/* From the start of the game through its first `length` moves. */
static void replay(state_t *s, int length)
{
    simon_unpack(s, &s->start);
    s->history_length = 0;
    look_at_king(s);
    for (int i = 0; i < length; i++) play(s, s->game[i]);
    s->finished = 0;
}

static void stop(state_t *s)
{
    if (s->running) simon_search_unwind(s);
    s->running = s->finished = 0;
}

/* Leaves the legal ones of the generated moves in `out`; returns how many. */
int simon_legal_list(state_t *s, entry_t *out)
{
    entry_t *end = simon_quiets(s, simon_captures(s, out));
    int n = 0;

    for (entry_t *e = out; e != end; e++)
        if (is_legal(s, ENTRY_MOVE(*e))) out[n++] = *e;
    return n;
}

static void begin_game(state_t *s)
{
    simon_pack(s, &s->start);
    s->game_length = 0;
}

void op_engine_new_game(void)
{
    state_t *s = engine;

    if (!s) return;
    stop(s);
    memset(s->table, 0, s->table_pairs * 2 * sizeof *s->table);
    for (int piece = 2; piece < PIECES; piece++)
        for (int i = 0; i < 64; i++)
            CELL_HISTORY(CELL(s, piece, SQ(i & 7, i >> 3))) = 0;
    s->age = 0;
    s->random = 0;
    simon_read_fen(s, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
    s->history_length = 0;
    look_at_king(s);
    begin_game(s);
}

int op_engine_set_position_fen(const char *fen)
{
    state_t *s = engine;
    int error;

    if (!s) return SIMON_E_STATE;
    if (!fen) return SIMON_E_ARGUMENT;
    stop(s);
    error = simon_read_fen(s, fen);
    if (error) {
        replay(s, s->game_length);             /* the old position stays */
        return error;
    }
    s->history_length = 0;
    settle(s);
    begin_game(s);
    return SIMON_OK;
}

int simon_make_move(const op_move_t *move)
{
    state_t *s = engine;
    move_t m;

    if (!s) return SIMON_E_STATE;
    if (!move) return SIMON_E_ARGUMENT;
    if (s->running) return SIMON_E_BUSY;
    m = read_move(move);
    if (!promotes(s, m)) m &= 0x3fff;
    if (!is_legal(s, m)) return SIMON_E_MOVE;
    if (s->game_length == GAME_MOVES) {
        /* A very long game: its first moves can no longer be taken back. */
        const int drop = 64;
        replay(s, drop);
        simon_pack(s, &s->start);
        s->game_length -= drop;
        memmove(s->game, s->game + drop, s->game_length * sizeof s->game[0]);
        replay(s, s->game_length);
    }
    s->game[s->game_length++] = m;
    play(s, m);
    s->finished = 0;
    return SIMON_OK;
}

int simon_undo_move(void)
{
    state_t *s = engine;

    if (!s) return SIMON_E_STATE;
    if (s->running) return SIMON_E_BUSY;
    if (!s->game_length) return SIMON_E_MOVE;
    replay(s, --s->game_length);
    return SIMON_OK;
}

int simon_state(void)
{
    state_t *s = engine;

    if (!s) return SIMON_E_STATE;
    if (s->running) return SIMON_E_BUSY;
    if (!simon_legal_list(s, s->pool))
        return s->frames[0].in_check ? SIMON_CHECKMATE : SIMON_STALEMATE;
    s->ply = 0;
    if (simon_repetitions(s) >= 2) return SIMON_DRAW_REPETITION;
    if (s->fifty >= 100) return SIMON_DRAW_FIFTY;
    if (simon_material_draw(s)) return SIMON_DRAW_MATERIAL;
    return SIMON_ONGOING;
}

int simon_in_check(void)
{
    if (!engine) return SIMON_E_STATE;
    return engine->frames[0].in_check;
}

int simon_side_to_move(void)
{
    if (!engine) return SIMON_E_STATE;
    return engine->side ^ (engine->ply & 1);
}

int simon_legal_moves(const char *square, op_move_t *out, int max)
{
    state_t *s = engine;
    int n, sq = -1, found = 0;

    if (!s) return SIMON_E_STATE;
    if (s->running) return SIMON_E_BUSY;
    if (square && (sq = read_square(square)) < 0) return SIMON_E_ARGUMENT;
    n = simon_legal_list(s, s->pool);
    for (int i = 0; i < n; i++) {
        move_t m = ENTRY_MOVE(s->pool[i]);
        if (sq >= 0 && FROM(m) != sq) continue;
        if (out && found < max) write_move(&out[found], m, promotes(s, m));
        found++;
    }
    return found;
}

int simon_get_fen(char *buffer, size_t bytes)
{
    if (!engine) return SIMON_E_STATE;
    if (!buffer) return SIMON_E_ARGUMENT;
    if (engine->running) return SIMON_E_BUSY;
    return simon_write_fen(engine, buffer, bytes);
}

/* ---- Settings ------------------------------------------------------------------------ */

static const simon_setting_t settings[SETTINGS] = {
    [SET_LEVEL]     = { "level", "Playing strength", NULL, 0, 20, 8, SIMON_NUMBER },
    [SET_MOVE_TIME] = { "move_time", "Thinking time per move, ms", NULL,
                        50, 3600000, 5000, SIMON_NUMBER },
    [SET_DEPTH]     = { "depth", "Look ahead at most, half-moves (0 = no limit)", NULL,
                        0, 60, 0, SIMON_NUMBER },
    [SET_NODES]     = { "nodes", "Positions per move at most (0 = no limit)", NULL,
                        0, 1000000000, 0, SIMON_NUMBER },
    [SET_SEED]      = { "seed", "Seed for repeatable games (0 = different each time)",
                        NULL, 0, 0x7fffffff, 0, SIMON_NUMBER },
    [SET_BOOK]      = { "book", "Use the opening book", NULL, 0, 1, 1, SIMON_SWITCH },
    [SET_VARIETY]   = { "variety", "Vary the openings", NULL, 0, 1, 1, SIMON_SWITCH },
};

int simon_setting_count(void) { return SETTINGS; }

const simon_setting_t *simon_setting(int index)
{
    return index >= 0 && index < SETTINGS ? &settings[index] : NULL;
}

static int find_setting(const char *name)
{
    if (!engine) return SIMON_E_STATE;
    for (int i = 0; name && i < SETTINGS; i++) {
        const char *a = settings[i].name, *b = name;
        while (*a && *a == *b) a++, b++;
        if (*a == *b) return i;
    }
    return SIMON_E_ARGUMENT;
}

int simon_get(const char *name, int32_t *value)
{
    int i = find_setting(name);

    if (i < 0) return i;
    if (!value) return SIMON_E_ARGUMENT;
    *value = engine->setting[i];
    return SIMON_OK;
}

int simon_set(const char *name, int32_t value)
{
    int i = find_setting(name);

    if (i < 0) return i;
    if (value < settings[i].min || value > settings[i].max) return SIMON_E_ARGUMENT;
    engine->setting[i] = value;
    return SIMON_OK;
}

int simon_set_book(const void *bytes, size_t length)
{
    if (!engine) return SIMON_E_STATE;
    engine->book = NULL;
    if (!bytes) return SIMON_OK;
    if (!simon_book_check(bytes, length)) return SIMON_E_ARGUMENT;
    engine->book = bytes;
    return SIMON_OK;
}

/* ---- Thinking ---------------------------------------------------------------------------- */

static uint32_t to_micros(uint32_t ms) { return ms > 4000000 ? 4000000000u : ms * 1000; }

static uint32_t lesser(uint32_t a, uint32_t b) { return a < b ? a : b; }

static void set_limits(state_t *s, const simon_limits_t *given)
{
    simon_limits_t lim = *given;
    int level = lim.base.skill == SIMON_SKILL_FROM_SETTINGS ? s->setting[SET_LEVEL]
              : lim.base.skill > 20 ? 20 : lim.base.skill;
    const level_t *l = &simon_levels[level];
    uint32_t hard = lim.base.max_millis, soft = 0, depth;

    if (!hard && !lim.base.max_depth && !lim.max_nodes && !lim.remaining_ms) {
        hard = (uint32_t)s->setting[SET_MOVE_TIME];
        lim.base.max_depth = (uint16_t)s->setting[SET_DEPTH];
        lim.max_nodes = (uint32_t)s->setting[SET_NODES];
    }
    /* A new depth costs about as much as all before it: with more than half
     * of the time gone it would not be finished. */
    if (hard) soft = hard / 2;
    if (lim.remaining_ms) {
        uint32_t left = lim.remaining_ms - lim.remaining_ms / 16;
        uint32_t moves = lim.moves_to_go && lim.moves_to_go < 28 ? lim.moves_to_go + 1u : 28;
        uint32_t share = lesser(left / moves + lim.increment_ms / 4 * 3, left / 2);
        soft = soft ? lesser(soft, share) : share;
        share = lesser(share < 1000000 ? share * 3 : share, left / 2);
        hard = hard ? lesser(hard, share) : share;
        if (!hard) hard = 1;
    }

    depth = lim.base.max_depth && lim.base.max_depth < 60 ? lim.base.max_depth : 60;
    if (l->depth) depth = lesser(depth, l->depth);
    s->depth_limit = (uint8_t)depth;
    s->node_limit = lim.max_nodes ? lim.max_nodes : FOREVER;
    if (l->nodes) s->node_limit = lesser(s->node_limit, l->nodes);
    s->time_limit = s->soft_limit = FOREVER;
    if (hard && simon_clock) {
        s->time_limit = to_micros(hard);
        s->soft_limit = to_micros(soft);
    } else if (hard) {
        s->node_limit = lesser(s->node_limit, hard < FOREVER / SIMON_NODES_PER_MS
                                              ? hard * SIMON_NODES_PER_MS : FOREVER);
    }
    s->level = (uint8_t)level;
    s->overlook = l->overlook;
    s->margin = l->margin;
    s->restless = l->restless;
}

int simon_begin(const simon_limits_t *limits)
{
    static const simon_limits_t from_settings =
        { .base = { .skill = SIMON_SKILL_FROM_SETTINGS } };
    state_t *s = engine;
    int n;

    if (!s) return SIMON_E_STATE;
    stop(s);
    set_limits(s, limits ? limits : &from_settings);
    s->elapsed = 0;
    s->from_book = 0;
    s->last_tick = simon_clock ? simon_clock() : 0;

    if (s->setting[SET_SEED]) s->random = (uint32_t)s->setting[SET_SEED];
    else                      s->random = simon_scramble(s->random + s->last_tick + 1);
    s->noise = simon_scramble(s->random ^ s->key_lo ^ (uint32_t)s->game_length << 20);

    look_at_king(s);
    n = simon_legal_list(s, s->pool);
    if (!n) return 0;
    s->root_moves = (uint16_t)n;
    simon_search_start(s);

    if (s->book && s->setting[SET_BOOK]) {
        move_t m = simon_book_move(s, s->pool, simon_levels[s->level].book,
                                   s->setting[SET_VARIETY] ? s->noise >> 1 : 0);
        if (m) {
            s->root_best = m;
            s->from_book = 1;
            s->running = 0;
            s->finished = 1;
        }
    }
    return 1;
}

/* Lets the search run until it ends or its slice is over. */
static int think(state_t *s, uint32_t micros)
{
    s->slice_first = s->nodes;
    s->slice_length = micros;
    s->slice_start = simon_clock ? simon_clock() : 0;
    /* micros / 1000 * rate without overflow or 64-bit division */
    s->slice_nodes = micros == FOREVER ? FOREVER
                   : s->nodes + 1 + micros / (1000 / SIMON_NODES_PER_MS + 1);
    if (!simon_search_run(s)) return 0;
    s->running = 0;
    s->finished = 1;
    return 1;
}

static int answer(const state_t *s, op_move_t *out)
{
    write_move(out, s->root_best, promotes(s, s->root_best));
    return 1;
}

int op_engine_bestmove(const op_engine_limits_t *lim, op_move_t *out)
{
    simon_limits_t limits;
    int started;

    if (!engine) return SIMON_E_STATE;
    if (!out) return SIMON_E_ARGUMENT;
    memset(&limits, 0, sizeof limits);
    if (lim) limits.base = *lim;
    started = simon_begin(lim ? &limits : NULL);
    if (started <= 0) return started;
    while (engine->running && !think(engine, FOREVER)) { }
    return answer(engine, out);
}

int op_engine_step(uint32_t budget_micros, op_move_t *out)
{
    state_t *s = engine;

    if (!s) return SIMON_E_STATE;
    if (!out) return SIMON_E_ARGUMENT;
    if (!s->running && !s->finished) {
        int started = simon_begin(NULL);
        if (started < 0) return started;
        if (!started) return SIMON_E_NO_MOVE;
    }
    if (s->running && !think(s, budget_micros)) return 0;
    return answer(s, out);
}

int simon_abort(op_move_t *out)
{
    state_t *s = engine;

    if (!s) return SIMON_E_STATE;
    if (!out) return SIMON_E_ARGUMENT;
    if (s->running) {
        simon_search_unwind(s);
        s->running = 0;
        s->finished = 1;
    }
    return s->finished ? answer(s, out) : 0;
}

int simon_info(simon_info_t *out)
{
    state_t *s = engine;
    int score;

    if (!s) return SIMON_E_STATE;
    if (!out) return SIMON_E_ARGUMENT;
    memset(out, 0, sizeof *out);
    if (!s->running && !s->finished) return SIMON_OK;
    score = s->done_score;
    out->score_cp = score;
    if (score >= MATE_BOUND) out->mate_in = (int16_t)((MATE - score + 1) / 2);
    if (score <= -MATE_BOUND) out->mate_in = (int16_t)-((MATE + score + 1) / 2);
    out->depth = s->depth_done;
    out->seldepth = s->seldepth;
    out->nodes = s->nodes;
    out->micros = s->elapsed;
    out->from_book = s->from_book;
    out->resign = score < -1000 && s->depth_done > 3;
    out->accept_draw = score < -50 && s->depth_done > 3;

    /* Follow the line to know which of its moves are promotions; a move
     * found after the last finished depth has no line yet. */
    if (s->finished) {
        int n = s->done_pv_length, ply = 0;
        if (!n || s->done_pv[0] != s->root_best) {
            write_move(&out->pv[0], s->root_best, promotes(s, s->root_best));
            out->pv_length = 1;
            return SIMON_OK;
        }
        while (ply < n) {
            move_t m = s->done_pv[ply];
            frame_t *f = s->frames + ply;
            f->in_check = (uint8_t)simon_attacked(s, s->list[s->side][0], s->side ^ 1);
            if (!simon_possible(s, m)) break;
            write_move(&out->pv[ply], m, promotes(s, m));
            if (!simon_make(s, f, m)) break;
            ply++;
        }
        out->pv_length = (uint8_t)ply;
        while (ply) simon_unmake(s, s->frames + --ply);
    }
    return SIMON_OK;
}

/* ---- Memory and start -------------------------------------------------------------------- */

size_t simon_arena_min(void) { return sizeof(state_t) + TABLE_MIN + 7; }

size_t simon_arena_used(void) { return engine ? engine->arena_used : 0; }

int op_engine_init(void *arena, size_t arena_bytes)
{
    size_t skew = (size_t)(-(uintptr_t)arena & 7);
    state_t *s;

    engine = NULL;
    if (!arena || arena_bytes < simon_arena_min()) return SIMON_E_ARENA;
    s = (state_t *)((uint8_t *)arena + skew);
    memset(s, 0, sizeof *s);
    s->table = (slot_t *)(s + 1);
    s->table_pairs = (uint32_t)((arena_bytes - skew - sizeof *s) / (2 * sizeof(slot_t)));
    s->arena_used = skew + sizeof *s + s->table_pairs * 2 * sizeof(slot_t);
    simon_build_tables(s);
    for (int i = 0; i < SETTINGS; i++) s->setting[i] = settings[i].preset;
    engine = s;
    op_engine_new_game();
    return SIMON_OK;
}

const char *op_engine_name(void) { return SIMON_NAME; }

#ifdef SIMON_TUNE
#include "simon_tune.h"

/* Desktop only: the evaluation from outside, for the tuning tools. */
simon_weights_t *simon_tune_weights(void) { return engine ? &engine->weights : NULL; }

void simon_tune_refresh(void)
{
    if (!engine) return;
    simon_build_scores(engine);
    replay(engine, engine->game_length);
}

level_t *simon_tune_level(int level)
{
    return level >= 0 && level < LEVELS ? &simon_levels[level] : NULL;
}

int simon_tune_eval(void)
{
    int score = engine ? simon_evaluate(engine) : 0;
    return engine && engine->side ? -score : score;
}
#endif
