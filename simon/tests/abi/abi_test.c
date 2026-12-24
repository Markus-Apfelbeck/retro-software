/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * abi_test.c - does an engine keep the contract of openphantom_engine.h?
 *
 * The test sees the engine as a firmware does: through its C functions and
 * nothing else.  It runs unchanged on a desktop and on the chip (abi_port.h)
 * and prints one line per check, "ok" or "NOT OK", and a count at the end; or, if
 * asked to be brief, the failed checks and the count.
 *
 * Two builds:
 *   default                 the received contract and the additions of simon.h
 *   -DABI_RECEIVED_ONLY     openphantom_engine.h alone, for any engine that
 *                           implements it, and as proof that a firmware which
 *                           knows no more than that header still works
 *
 * Three habits hold for every call made here:
 *   - the arena lies between two guard zones, which are inspected afterwards;
 *   - every move is judged by rules.c, never by the engine itself;
 *   - every loop has an end of its own, so that a hanging engine is reported.
 */
#include "abi_port.h"
#include "rules.h"
#ifdef ABI_RECEIVED_ONLY
#include "openphantom_engine.h"
#else
#include "simon.h"              /* includes the other, which has no include guard */
#endif

/* The stack an engine call may use.  The chip's figure is the one that counts;
 * a 64-bit desktop spends about twice as much on the same functions. */
#ifndef ABI_STACK_LIMIT
#define ABI_STACK_LIMIT (sizeof(void *) == 8 ? 4096u : 2048u)
#endif

#define GUARD_BYTES   256u
#define GUARD_PATTERN 0x5Au
#define ARENA_PROMISED (96u * 1024u)        /* the contract guarantees this much */
#define START "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
#define MIDDLE "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"

/* ---- Reporting ----------------------------------------------------------- */

static int checks, failures, verbose;

static void write_number(uint32_t value)
{
    char digits[11];
    int i = 10;
    digits[10] = 0;
    do digits[--i] = (char)('0' + value % 10); while (value /= 10);
    abi_port_write(digits + i);
}

static void note(const char *text, uint32_t value, const char *unit)
{
    if (!verbose) return;
    abi_port_write("  # ");
    abi_port_write(text);
    abi_port_write(" ");
    write_number(value);
    abi_port_write(unit);
    abi_port_write("\n");
}

static int check(int passed, const char *what)
{
    checks++;
    if (!passed) failures++;
    else if (!verbose) return 1;
    abi_port_write(passed ? "ok      " : "NOT OK  ");
    abi_port_write(what);
    abi_port_write("\n");
    return passed;
}

/* ---- The arena between its guards ---------------------------------------- */

static unsigned char *arena;                /* as handed to the engine */
static size_t arena_size, arena_largest;
static unsigned char *block;
static size_t block_size;
static int guards_broken;

static void inspect_guards(void)
{
    size_t i;
    for (i = 0; i < GUARD_BYTES; i++)
        if (arena[i - GUARD_BYTES] != GUARD_PATTERN || arena[arena_size + i] != GUARD_PATTERN)
            guards_broken = 1;
}

/* Hands over `bytes` bytes, `offset` bytes off alignment, filled with `fill`. */
static int start_engine(size_t bytes, unsigned offset, unsigned char fill)
{
    size_t i;
    int result;

    arena = block + GUARD_BYTES + offset;
    arena_size = bytes;
    for (i = 0; i < GUARD_BYTES; i++)
        arena[i - GUARD_BYTES] = arena[bytes + i] = GUARD_PATTERN;
    for (i = 0; i < bytes; i++)
        arena[i] = fill;
    result = op_engine_init(arena, bytes);
    inspect_guards();
    return result;
}

/* ---- Moves --------------------------------------------------------------- */

static int square_of(const char *text)      /* "e4" with its closing zero, else -1 */
{
    if (text[0] < 'a' || text[0] > 'h' || text[1] < '1' || text[1] > '8' || text[2])
        return -1;
    return (text[1] - '1') * 8 + (text[0] - 'a');
}

static int same(rules_move_t a, rules_move_t b)
{
    return a.from == b.from && a.to == b.to && a.promo == b.promo;
}

/* Is the engine's move well written and legal in `p`?  Then it is in *m. */
static int legal(const rules_position_t *p, const op_move_t *move, rules_move_t *m)
{
    rules_move_t list[RULES_MAX_MOVES];
    int from = square_of(move->from), to = square_of(move->to), i, n;

    if (from < 0 || to < 0)
        return 0;
    m->from = (uint8_t)from; m->to = (uint8_t)to; m->promo = move->promo;
    n = rules_moves(p, list);
    for (i = 0; i < n; i++)
        if (same(list[i], *m))
            return 1;
    return 0;
}

/* One question as the firmware asks it.  Returns op_engine_bestmove's result, or
 * -100 for an illegal move, -101 if something beside *out was written. */
static int ask(const char *fen, uint32_t millis, uint16_t depth, uint8_t skill, rules_move_t *m)
{
    struct { uint32_t before; op_move_t move; uint32_t after; } out;
    op_engine_limits_t lim;
    rules_position_t p;
    int result;

    lim.max_millis = millis; lim.max_depth = depth; lim.skill = skill;
    out.before = out.after = 0xA5C3F00Du;
    result = op_engine_set_position_fen(fen);
    if (result < 0)
        return result;
    result = op_engine_bestmove(&lim, &out.move);
    inspect_guards();
    if (out.before != 0xA5C3F00Du || out.after != 0xA5C3F00Du)
        return -101;
    if (result == 1 && (rules_parse(&p, fen) || !legal(&p, &out.move, m)))
        return -100;
    return result;
}

/* ---- The rules module proves itself first -------------------------------- */

static void check_rules(void)
{
    /* Published move counts; see the Chess Programming Wiki, "Perft Results". */
    static const struct { const char *fen; uint8_t depth; uint32_t moves; } KNOWN[] = {
        {START, 3, 8902},
        {MIDDLE, 2, 2039},
        {"8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 3, 2812},
        {"r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467},
        {"rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 2, 1486}};
    unsigned i;
    int good = 1;

    for (i = 0; i < sizeof KNOWN / sizeof KNOWN[0]; i++) {
        rules_position_t p;
        good &= !rules_parse(&p, KNOWN[i].fen) && rules_perft(&p, KNOWN[i].depth) == KNOWN[i].moves;
    }
    check(good, "the test's own rules give the published move counts");
}

/* ---- Before and during initialisation ------------------------------------ */

static void check_init(void)
{
    static const op_engine_limits_t LIM = {0, 1, 20};
    size_t size, step;
    unsigned offset;
    op_move_t out;
    rules_move_t m;
    int good;

    check(op_engine_name() && op_engine_name()[0], "the engine has a name");
    if (verbose) {
        abi_port_write("  # ");
        abi_port_write(op_engine_name() ? op_engine_name() : "(none)");
        abi_port_write("\n");
    }

    check(op_engine_set_position_fen(START) < 0, "a position before init is refused");
    check(op_engine_bestmove(&LIM, &out) < 0, "bestmove before init is refused");
    check(op_engine_step(1000, &out) < 0, "step before init is refused");
    op_engine_new_game();
    check(1, "new_game before init does no harm");

    check(op_engine_init(0, ARENA_PROMISED) < 0, "no arena is refused");
    check(start_engine(0, 0, 0xEE) < 0, "an arena of 0 bytes is refused");
    check(start_engine(1024, 0, 0xEE) < 0, "an arena of 1 KB is refused");
    check(op_engine_set_position_fen(START) < 0, "after a refused arena the engine stays closed");

    /* The smallest arena taken, to a kilobyte: just below and at it is where a
     * wrong size computation shows. */
    for (size = 2048, step = 1024; size <= ARENA_PROMISED; size += step)
        if (start_engine(size, 0, 0xEE) >= 0)
            break;
    note("smallest arena taken:", (uint32_t)size, " bytes");
    check(size <= ARENA_PROMISED, "96 KB are enough");
    check(start_engine(size, 0, 0xEE) >= 0 && ask(MIDDLE, 0, 3, 20, &m) == 1,
          "the smallest arena gives a legal move");
#ifndef ABI_RECEIVED_ONLY
    size = simon_arena_min();
    check(size <= ARENA_PROMISED && start_engine(size, 0, 0xEE) == 0, "simon_arena_min() is enough");
    check(ask(MIDDLE, 0, 3, 20, &m) == 1, "... and gives a legal move");
    check(start_engine(size - 1, 0, 0xEE) == SIMON_E_ARENA, "one byte less is refused");
#endif
    good = 1;
    for (offset = 1; offset < 8; offset++) {
        int result = start_engine(ARENA_PROMISED, offset, 0xEE);
        good &= result < 0 || ask(MIDDLE, 0, 2, 20, &m) == 1;
    }
    check(good, "an unaligned arena is used correctly or refused");
    check(start_engine(arena_largest - 3, 0, 0xEE) >= 0 && ask(MIDDLE, 0, 3, 20, &m) == 1,
          "an arena of an odd size works");
    check(start_engine(arena_largest, 0, 0xEE) >= 0 && ask(MIDDLE, 0, 3, 20, &m) == 1,
          "the largest arena at hand works");
    note("its size:", (uint32_t)arena_largest, " bytes");
#ifndef ABI_RECEIVED_ONLY
    note("of it in use:", (uint32_t)simon_arena_used(), " bytes");
    check(simon_arena_used() <= arena_size, "simon_arena_used() stays below the size given");
#endif
    check(!guards_broken, "init and first searches leave the guards alone");
}

/* ---- Positions good and bad ---------------------------------------------- */

static void check_fen(void)
{
    static const char *const BAD[] = {
        "", " ", "hello", "w KQkq - 0 1",
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP w KQkq - 0 1",             /* seven ranks */
        "rnbqkbnr/pppppppp/8/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",  /* nine */
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPP/RNBQKBNR w KQkq - 0 1",     /* seven files */
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPPP/RNBQKBNR w KQkq - 0 1",   /* nine */
        "rnbqkbnr/pppppppp/9/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        "rnbqkbnr/pppppppp/8/8/4X3/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",  /* no such piece */
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR",                 /* side missing */
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x KQkq - 0 1",
        "8/8/8/8/8/8/8/8 w - - 0 1",                                   /* no kings */
        "4k3/8/8/8/8/8/8/8 w - - 0 1", "8/8/8/8/8/8/8/4K3 w - - 0 1",  /* one king */
        "4k3/8/8/8/8/8/8/K3K3 w - - 0 1",                              /* three */
        "P3k3/8/8/8/8/8/8/4K3 w - - 0 1",                              /* pawn on rank 8 */
        "4k3/8/8/8/8/8/8/p3K3 w - - 0 1",                              /* pawn on rank 1 */
        "4k3/8/8/8/8/8/4R3/4K3 w - - 0 1",                             /* king can be taken */
        "8/8/8/3kK3/8/8/8/8 w - - 0 1"};                               /* kings touch */
    /* Unusual, but nothing is wrong with them. */
    static const char *const GOOD[] = {
        START, MIDDLE,
        "4k3/8/8/8/8/8/8/4K2R w K - 99 180",
        "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2",
        "7k/pppppppp/8/8/8/8/QQQQQQQQ/KQ6 w - - 0 1",                   /* nine queens */
        "R6R/3Q4/1Q4Q1/4Q3/2Q4Q/Q4Q2/pp1Q4/kBNN1KB1 w - - 0 1"};       /* 218 moves */
    unsigned i;
    int good = 1;
    rules_move_t m;

    check(op_engine_set_position_fen(0) < 0, "a null pointer as FEN is refused");
    for (i = 0; i < sizeof BAD / sizeof BAD[0]; i++)
        if (op_engine_set_position_fen(BAD[i]) >= 0) {
            good = 0;
            abi_port_write("  # taken: ");
            abi_port_write(BAD[i]);
            abi_port_write("\n");
        }
    check(good, "impossible FENs are refused");
    for (good = 1, i = 0; i < sizeof GOOD / sizeof GOOD[0]; i++) {
        int result = ask(GOOD[i], 0, 1, 20, &m);
        if (result == 1)
            continue;
        good = 0;
        abi_port_write("  # no legal move for: ");
        abi_port_write(GOOD[i]);
        abi_port_write("\n");
    }
    check(good, "unusual but correct FENs are played");
    check(ask("4k3/8/8/8/8/8/8/4K2R w KQkq e6 0 1", 0, 3, 20, &m) != -100,
          "rights that the board contradicts lead to no illegal move");
    check(!guards_broken, "the guards are intact after all FENs");
}

/* Valid FENs with random damage.  Whatever the engine takes, it must survive; and
 * where the damage left a proper position, its move must be legal. */
static void check_damaged_fen(void)
{
    static const char LETTERS[] = "KQRBNPkqrbnp12345678/ w-bae36x";
    static const char *const SOURCES[] = {
        START, MIDDLE, "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
        "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2"};
    uint32_t dice = 20261223u, taken = 0;
    int round, good = 1;

    for (round = 0; round < 2000; round++) {
        const char *source = SOURCES[round & 3];
        char text[100];
        rules_position_t p;
        rules_move_t m;
        int n, i, damage, result;

        for (n = 0; source[n]; n++) text[n] = source[n];
        text[n] = 0;
        for (damage = 1 + (round >> 2) % 3; damage--; ) {
            dice = dice * 1664525u + 1013904223u;
            text[(dice >> 8) % (unsigned)n] = LETTERS[(dice >> 20) % (sizeof LETTERS - 1)];
        }
        if (rules_parse(&p, text)) {        /* not even the shape is right */
            if (op_engine_set_position_fen(text) < 0) continue;
            result = -102;
        } else {
            result = ask(text, 0, 1, 20, &m);
        }
        taken += result >= 0;
        if (result <= -100) {
            good = 0;
            abi_port_write(result == -102 ? "  # misshapen, yet taken: " : "  # illegal move for: ");
            for (i = 0; i < n; i++) if ((unsigned char)text[i] < 32) text[i] = '?';
            abi_port_write(text);
            abi_port_write("\n");
        }
    }
    check(good && !guards_broken, "2000 damaged FENs do no harm");
    note("of them still positions:", taken, "");
}

/* ---- The special moves, by asking for them -------------------------------- */

static void check_special_moves(void)
{
    /* Each position has one move that gives mate, or one legal move at all, and it
     * is a special one.  So a plain bestmove shows how the engine writes it. */
    static const struct { const char *fen, *move, *what; } CASES[] = {
        {"8/3P4/8/8/8/8/5Q2/1k2K2R w K - 0 1", "e1g1", "White castles short as e1g1"},
        {"8/8/8/8/1N6/8/1R6/R3K1k1 w Q - 0 1", "e1c1", "White castles long as e1c1"},
        {"1K2k2r/7q/8/8/8/1P6/8/1Q6 b k - 0 1", "e8g8", "Black castles short as e8g8"},
        {"r3k2K/p1r5/7n/8/8/8/8/8 b q - 0 1", "e8c8", "Black castles long as e8c8"},
        {"8/7P/8/Pp6/K1k5/B7/8/8 w - b6 0 1", "a5b6", "White takes en passant (only move)"},
        {"8/8/b7/k1K5/pP6/8/7p/8 b - b3 0 1", "a4b3", "Black takes en passant (only move)"},
        {"8/7P/3q4/5k2/pP6/b7/K7/3q4 b - b3 0 1", "a4b3", "Black gives mate en passant"},
        {"8/8/8/8/1bR2q1k/1K6/rp4p1/8 b - - 0 1", "b2b1q", "Black promotes: 'q', lower case"},
        {"7R/3KQP2/4B1k1/8/8/8/8/8 w - - 0 1", "f7f8n", "White promotes to a knight: 'n'"},
        {"8/1N4q1/8/8/5q2/3K4/1kp5/8 b - - 0 1", "c2c1n", "Black promotes to a knight: 'n'"}};
    unsigned i;

    for (i = 0; i < sizeof CASES / sizeof CASES[0]; i++) {
        const char *want = CASES[i].move;
        rules_move_t m = {0, 0, 0};
        int result = ask(CASES[i].fen, 0, 3, 20, &m);
        check(result == 1 && m.from == (want[1] - '1') * 8 + want[0] - 'a'
              && m.to == (want[3] - '1') * 8 + want[2] - 'a' && m.promo == want[4], CASES[i].what);
    }
}

static const char *const MATED[] = {
    "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3",
    "R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1"};
static const char *const STALEMATED[] = {
    "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1", "8/8/8/8/8/5k2/5p2/5K2 w - - 0 1"};

/* Steps until something other than "more slices" comes back; 0 = never. */
static int step_to_the_end(uint32_t micros, op_move_t *out, uint32_t most)
{
    int result = 0;
    while (most-- && !(result = op_engine_step(micros, out))) { }
    inspect_guards();
    return result;
}

static void check_ends(void)
{
    rules_move_t m;
    op_move_t out;
    int result;

    check(ask(MATED[0], 0, 3, 20, &m) == 0 && ask(MATED[1], 50, 0, 0, &m) == 0, "checkmate returns 0");
    check(ask(STALEMATED[0], 0, 3, 20, &m) == 0 && ask(STALEMATED[1], 50, 0, 0, &m) == 0,
          "stalemate returns 0");
    /* 0 from step means "call again": here it would keep the firmware waiting for ever. */
    op_engine_set_position_fen(MATED[0]);
    result = step_to_the_end(1000, &out, 1000);
    check(result < 0, "step without a legal move returns an error, not 0");
}

/* ---- Whole games, the way the firmware plays them ------------------------- */

static void write_fen(const rules_position_t *p, char *t)
{
    int rank, file, i;
    uint16_t n = p->halfmoves;

    for (rank = 7; rank >= 0; rank--) {
        int empty = 0;
        for (file = 0; file < 8; file++) {
            char c = p->board[rank * 8 + file];
            if (!c) { empty++; continue; }
            if (empty) *t++ = (char)('0' + empty);
            empty = 0;
            *t++ = c;
        }
        if (empty) *t++ = (char)('0' + empty);
        *t++ = rank ? '/' : ' ';
    }
    *t++ = p->black_to_move ? 'b' : 'w';
    *t++ = ' ';
    if (!p->castling) *t++ = '-';
    for (i = 0; i < 4; i++)
        if (p->castling >> i & 1) *t++ = "KQkq"[i];
    *t++ = ' ';
    if (p->ep < 0) *t++ = '-';
    else { *t++ = (char)('a' + (p->ep & 7)); *t++ = (char)('1' + (p->ep >> 3)); }
    *t++ = ' ';
    if (n >= 100) *t++ = (char)('0' + n / 100 % 10);
    if (n >= 10) *t++ = (char)('0' + n / 10 % 10);
    *t++ = (char)('0' + n % 10);
    *t++ = ' '; *t++ = '1'; *t = 0;
}

static void check_games(void)
{
    static const uint8_t SKILLS[4][2] = {{20, 0}, {5, 12}, {0, 0}, {20, 20}};
    uint32_t moves = 0, finished = 0;
    int game, good = 1;

    for (game = 0; game < 4 && good; game++) {
        rules_position_t p;
        int ply;

        rules_parse(&p, game == 3 ? MIDDLE : START);
        op_engine_new_game();
        for (ply = 0; ply < 300 && p.halfmoves < 100; ply++, moves++) {
            char fen[100];
            rules_move_t m, list[RULES_MAX_MOVES];
            int result;

            write_fen(&p, fen);
            result = ask(fen, 0, (uint16_t)(1 + ply % 3), SKILLS[game][ply & 1], &m);
            if (result != (rules_moves(&p, list) > 0)) {
                good = 0;
                abi_port_write("  # failed at: ");
                abi_port_write(fen);
                abi_port_write("\n");
                break;
            }
            if (!result) { finished++; break; }
            rules_make(&p, m);
        }
    }
    check(good && !guards_broken, "four games at several levels: every move legal");
    note("moves played:", moves, "");
    note("games ended by mate or stalemate:", finished, "");
}

/* ---- Time ------------------------------------------------------------------ */

static void check_time(void)
{
    rules_move_t m;
    uint32_t start, used;

    /* Without a clock the engine must estimate; it must not search for ever. */
    start = abi_port_micros();
    check(ask(MIDDLE, 100, 0, 20, &m) == 1, "max_millis 100, no clock given: a legal move");
    used = abi_port_micros() - start;
    note("it took", used / 1000, " ms (the fixed rate is meant for the chip)");
    check(used < 10000000u, "... within ten seconds");
    check(ask(MIDDLE, 0, 1, 20, &m) == 1, "max_depth 1 gives a legal move");

#ifndef ABI_RECEIVED_ONLY
    {
        static const uint16_t BUDGETS[] = {1, 20, 200, 1000};
        unsigned i;
        int good = 1;
        simon_set_clock(abi_port_micros);
        for (i = 0; i < 4; i++) {
            start = abi_port_micros();
            good &= ask(MIDDLE, BUDGETS[i], 0, 20, &m) == 1;
            used = abi_port_micros() - start;
            good &= used <= BUDGETS[i] * 1000u + 10000u;
            note("asked for, ms:", BUDGETS[i], "");
            note("  used, us:", used, "");
        }
        check(good, "max_millis 1, 20, 200, 1000 hold to 10 ms");
        start = abi_port_micros();
        check(ask(MIDDLE, 60000, 2, 20, &m) == 1 && abi_port_micros() - start < 5000000u,
              "max_depth ends the search before max_millis");
    }
#endif
}

#ifndef ABI_RECEIVED_ONLY

/* A clock that moves only when it is read: it makes the engine's use of time
 * countable, on any machine and under any load. */
static uint32_t fake_now, fake_tick, fake_reads;
static uint32_t fake_clock(void)
{
    fake_reads++;
    return fake_now += fake_tick;
}

static void begin_middle(uint32_t millis, uint32_t nodes)
{
    simon_limits_t lim = {{0, 0, 20}, 0, 0, 0, 0};
    lim.base.max_millis = millis;
    lim.max_nodes = nodes;
    op_engine_set_position_fen(MIDDLE);
    check(simon_begin(&lim) == 1, "simon_begin starts a search");
}

static void check_clock(void)
{
    rules_move_t m;

    simon_set_clock(fake_clock);
    fake_tick = 100;
    fake_reads = 0;
    fake_now = 0xFFFFF000u;                 /* wraps after some forty reads */
    /* The depth is out of reach within the time; it ends the search of an engine
     * that the wrap has made blind to time, so that the next check reports it. */
    check(ask(MIDDLE, 100, 9, 20, &m) == 1, "a clock that wraps during the search: a legal move");
    note("clock reads of 100 us for 100 ms:", fake_reads, "");
    check(fake_reads >= 200 && fake_reads <= 1050, "... and neither cut short nor overrun");
    fake_tick = 0;
    check(ask(MIDDLE, 100, 3, 20, &m) == 1, "a clock that stands still: max_depth still ends it");
    simon_set_clock(0);
    check(ask(MIDDLE, 20, 0, 20, &m) == 1, "the clock can be taken away again");
}

static void check_slices(void)
{
    static const uint16_t BUDGETS[] = {500, 2000, 10000};
    op_move_t out = {{0}, {0}, 0};
    rules_position_t p;
    rules_move_t m;
    unsigned i;
    int result = 0;
    uint32_t reads_worst = 0, slices;

    rules_parse(&p, MIDDLE);

    /* Counted: a slice of 2000 us with 50 us per reading has room for 40 readings. */
    simon_set_clock(fake_clock);
    fake_tick = 50;
    begin_middle(200, 1000000);             /* positions: only if time does not end it */
    for (slices = 0; slices < 1000u && !result; slices++) {
        fake_reads = 0;
        result = op_engine_step(2000, &out);
        if (fake_reads > reads_worst) reads_worst = fake_reads;
    }
    inspect_guards();
    check(result == 1 && legal(&p, &out, &m), "a sliced search ends with a legal move");
    note("slices:", slices, "");
    note("clock reads in the longest slice of 40:", reads_worst, "");
    /* An engine may stop early when another depth would not be finished in time,
     * hence a tenth of the hundred slices that fit. */
    check(slices >= 10, "the slices are real: 200 ms do not pass in a few calls");
    check(reads_worst <= 44, "no slice reads the clock beyond its end");

    /* Measured: how late can a slice end?  On a shared desktop one in a hundred is
     * forgiven, on the chip the worst one is the number to look at. */
    simon_set_clock(abi_port_micros);
    for (i = 0; i < 3; i++) {
        uint32_t worst = 0, late = 0;
        begin_middle(1000, 0);
        for (slices = 0, result = 0; slices < 100000u && !result; slices++) {
            uint32_t start = abi_port_micros(), used;
            result = op_engine_step(BUDGETS[i], &out);
            used = abi_port_micros() - start;
            if (used > worst) worst = used;
            late += used > BUDGETS[i] + 500u;
        }
        inspect_guards();
        note("slice budget, us:", BUDGETS[i], "");
        note("  slices:", slices, "");
        note("  worst, us:", worst, "");
        check(result == 1 && legal(&p, &out, &m) && late * 100u <= slices,
              "real slices end within 500 us of their budget");
    }

    /* A budget of nothing must still get somewhere. */
    begin_middle(0, 2000);
    result = step_to_the_end(0, &out, 1000000u);
    check(result == 1 && legal(&p, &out, &m), "slices of 0 us still finish");

    /* The received header has no "begin": step has to start by itself. */
    simon_set_clock(fake_clock);
    fake_tick = 1000;
    fake_reads = 0;
    op_engine_set_position_fen(MIDDLE);
    result = step_to_the_end(10000, &out, 1000000u);
    check(result == 1 && legal(&p, &out, &m), "step without begin starts and finishes a search");
    simon_set_clock(0);
}

static void check_abort(void)
{
    rules_position_t p;
    rules_move_t m;
    op_move_t out;
    int steps, i, good = 1;

    rules_parse(&p, MIDDLE);
    simon_set_clock(0);
    begin_middle(0, 1000000);
    check(simon_abort(&out) == 1 && legal(&p, &out, &m), "abort before the first step: a legal move");
    for (steps = 1; steps < 200; steps += steps < 20 ? 1 : 30) {
        op_engine_set_position_fen(MIDDLE);
        good &= simon_begin(&(simon_limits_t){{0, 0, 20}, 0, 0, 10000000, 0}) == 1;
        for (i = 0; i < steps; i++)
            good &= op_engine_step(100, &out) == 0;
        good &= simon_abort(&out) == 1 && legal(&p, &out, &m);
        inspect_guards();
    }
    check(good, "abort after 1 to 200 steps: always a legal move");
    check(ask(START, 0, 2, 20, &m) == 1, "after an abort the engine plays on");
    op_engine_set_position_fen(MATED[1]);
    check(simon_begin(0) == 0, "begin in a mate position returns 0");
    check(simon_abort(&out) <= 0, "abort in a mate position gives no move");
}

/* ---- The game as the engine keeps it --------------------------------------- */

static op_move_t written(rules_move_t m)
{
    op_move_t t = {{(char)('a' + (m.from & 7)), (char)('1' + (m.from >> 3)), 0},
                   {(char)('a' + (m.to & 7)), (char)('1' + (m.to >> 3)), 0}, m.promo};
    return t;
}

/* Does the engine see the same position, the same moves and the same state? */
static int agrees(const rules_position_t *p)
{
    static op_move_t theirs[RULES_MAX_MOVES];       /* static: 1.8 KB */
    static rules_move_t ours[RULES_MAX_MOVES];
    rules_position_t q;
    rules_move_t m;
    char fen[90];
    int i, k, state, sum = 0, n = rules_moves(p, ours);

    if (simon_get_fen(fen, sizeof fen) < 0 || rules_parse(&q, fen))
        return 0;
    for (i = 0; i < 64; i++)
        if (p->board[i] != q.board[i])
            return 0;
    if (p->black_to_move != q.black_to_move || p->castling != q.castling || p->halfmoves != q.halfmoves
        || simon_side_to_move() != p->black_to_move
        || simon_in_check() != rules_in_check(p, p->black_to_move))
        return 0;
    if (simon_legal_moves(0, theirs, RULES_MAX_MOVES) != n)
        return 0;
    for (i = 0; i < n; i++) {
        if (!legal(p, &theirs[i], &m))
            return 0;
        for (k = 0; k < i; k++)
            if (square_of(theirs[k].from) == m.from && square_of(theirs[k].to) == m.to
                && theirs[k].promo == m.promo)
                return 0;                           /* listed twice */
    }
    for (i = 0; i < 64; i++) {                      /* square by square: the same sum */
        char name[3] = {(char)('a' + (i & 7)), (char)('1' + (i >> 3)), 0};
        int here = simon_legal_moves(name, theirs, RULES_MAX_MOVES);
        if (here < 0)
            return 0;
        for (k = 0; k < here; k++)
            if (square_of(theirs[k].from) != i)
                return 0;
        sum += here;
    }
    state = simon_state();
    if (n == 0)
        return sum == 0 && state == (rules_in_check(p, p->black_to_move) ? SIMON_CHECKMATE : SIMON_STALEMATE);
    return sum == n && state != SIMON_CHECKMATE && state != SIMON_STALEMATE;
}

static void check_make_and_undo(void)
{
    static const char *const FROM[] = {
        START, MIDDLE, "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
        "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1"};
    enum { PLIES = 60 };
    static rules_position_t history[PLIES + 1];
    uint32_t dice = 1;
    int round, good = 1, refused = 1;

    for (round = 0; round < 12 && good; round++) {
        int ply = 0, n;
        good &= op_engine_set_position_fen(FROM[round & 3]) >= 0 && !rules_parse(&history[0], FROM[round & 3]);
        for (; ply < PLIES && good; ply++) {
            rules_move_t list[RULES_MAX_MOVES];
            op_move_t move;
            good &= agrees(&history[ply]);
            n = rules_moves(&history[ply], list);
            if (!n) break;
            dice = dice * 1664525u + 1013904223u;
            move = written(list[(dice >> 8) % (unsigned)n]);
            good &= simon_make_move(&move) >= 0;
            history[ply + 1] = history[ply];
            rules_make(&history[ply + 1], list[(dice >> 8) % (unsigned)n]);
        }
        while (ply-- > 0 && good)
            good &= simon_undo_move() >= 0 && agrees(&history[ply]);
        refused &= simon_undo_move() == SIMON_E_MOVE;
        inspect_guards();
    }
    check(good, "random games made and taken back: position, moves and state agree");
    check(refused, "undo beyond the first move is refused");
    op_engine_set_position_fen(START);
    {
        op_move_t wrong = {"e2", "e5", 0}, black = {"e7", "e5", 0}, junk = {"z9", "", 'x'};
        check(simon_make_move(&wrong) == SIMON_E_MOVE && simon_make_move(&black) == SIMON_E_MOVE
              && simon_make_move(&junk) < 0 && simon_make_move(0) < 0, "illegal moves are refused");
        rules_parse(&history[0], START);
        check(agrees(&history[0]), "... and leave the position as it was");
    }
}

/* Longer than any engine will keep in a small arena: it has to forget something,
 * and must do so without losing the position. */
static void check_long_game(void)
{
    static rules_position_t p;
    static rules_position_t back[41];
    uint32_t dice = 99;
    int ply, good = 1;

    op_engine_new_game();
    rules_parse(&p, START);
    for (ply = 0; ply < 1200 && good; ply++) {
        rules_move_t list[RULES_MAX_MOVES];
        op_move_t move;
        int i, n = rules_moves(&p, list);
        if (!n) break;
        /* Knights and rooks only while there are any: nothing disappears and the
         * game goes on for ever.  Every 90th move a pawn, against the fifty moves. */
        dice = dice * 1664525u + 1013904223u;
        i = (int)((dice >> 8) % (unsigned)n);
        if (p.halfmoves < 90) {
            int k;
            for (k = 0; k < n; k++, i = (i + 1) % n) {
                char c = p.board[list[i].from];
                if ((c == 'N' || c == 'n' || c == 'R' || c == 'r') && !p.board[list[i].to]) break;
            }
        }
        if (ply >= 1160) back[ply - 1160] = p;
        move = written(list[i]);
        good &= simon_make_move(&move) >= 0;
        rules_make(&p, list[i]);
        if (ply % 50 == 0) good &= agrees(&p);
    }
    note("half-moves in the long game:", (uint32_t)ply, "");
    good &= agrees(&p);
    if (ply == 1200)
        while (ply-- > 1160 && good)
            good &= simon_undo_move() >= 0 && agrees(&back[ply - 1160]);
    inspect_guards();
    check(good, "a game of many hundred half-moves keeps its position, and 40 go back");
}

static void check_draws(void)
{
    static const op_move_t SHUFFLE[4] = {{"g1", "f3", 0}, {"g8", "f6", 0}, {"f3", "g1", 0}, {"f6", "g8", 0}};
    op_move_t king = {"e1", "d1", 0};
    int i, good = 1;

    op_engine_new_game();
    for (i = 0; i < 8; i++) {
        good &= simon_state() == SIMON_ONGOING;
        simon_make_move(&SHUFFLE[i & 3]);
    }
    check(good && simon_state() == SIMON_DRAW_REPETITION, "the third time a position occurs is a draw");
    simon_undo_move();
    check(simon_state() == SIMON_ONGOING, "... and no longer after taking back");

    op_engine_set_position_fen("4k3/8/8/8/8/8/8/4K2R w - - 99 80");
    good = simon_state() == SIMON_ONGOING;
    simon_make_move(&king);
    check(good && simon_state() == SIMON_DRAW_FIFTY, "fifty moves without capture or pawn move");
    op_engine_set_position_fen("R5k1/5ppp/8/8/8/8/8/6K1 b - - 100 80");
    check(simon_state() == SIMON_CHECKMATE, "mate on the last of the fifty moves is mate");
    for (good = 1, i = 0; i < 2; i++) {
        op_engine_set_position_fen(MATED[i]);
        good &= simon_state() == SIMON_CHECKMATE && simon_in_check() == 1;
        op_engine_set_position_fen(STALEMATED[i]);
        good &= simon_state() == SIMON_STALEMATE && simon_in_check() == 0;
    }
    check(good, "checkmate and stalemate are told apart");

    good = 1;
    {
        static const char *const DEAD[] = {"4k3/8/8/8/8/8/8/4K3 w - - 0 1", "4k3/8/8/8/8/8/8/4KB2 w - - 0 1",
            "4kn2/8/8/8/8/8/8/4K3 w - - 0 1", "4kb2/8/8/8/8/8/8/2B1K3 w - - 0 1"};
        static const char *const ALIVE[] = {"4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", "4k3/8/8/8/8/8/8/4KBN1 w - - 0 1",
            "4k3/8/8/8/8/8/8/4K2R w - - 0 1", "4kb2/8/8/8/8/8/8/4KB2 w - - 0 1"};
        for (i = 0; i < 4; i++) {
            op_engine_set_position_fen(DEAD[i]);
            good &= simon_state() == SIMON_DRAW_MATERIAL;
            op_engine_set_position_fen(ALIVE[i]);
            good &= simon_state() == SIMON_ONGOING;
        }
    }
    check(good, "a draw by material where no mate is possible, and only there");
}

/* ---- Settings, repeatability, information ---------------------------------- */

static int equal_text(const char *a, const char *b)
{
    while (*a && *a == *b) a++, b++;
    return *a == *b;
}

static void check_settings(void)
{
    int i, k, n = simon_setting_count(), good = n > 0, bounds = 1, choices = 1;
    int32_t value;

    note("settings:", (uint32_t)(n > 0 ? n : 0), "");
    for (i = 0; i < n; i++) {
        const simon_setting_t *s = simon_setting(i);
        if (!s || !s->name || !s->name[0] || !s->title || !s->title[0]
            || s->min > s->preset || s->preset > s->max || s->kind > SIMON_CHOICE) {
            good = 0;
            break;
        }
        for (k = 0; k < i; k++)
            good &= !equal_text(s->name, simon_setting(k)->name);
        if (s->kind == SIMON_CHOICE)
            for (k = 0; k <= (int)(s->max - s->min); k++)
                choices &= s->choices && s->choices[k] && s->choices[k][0];
        good &= simon_get(s->name, &value) >= 0 && value == s->preset;
        bounds &= simon_set(s->name, s->max) >= 0 && simon_get(s->name, &value) >= 0 && value == s->max;
        bounds &= simon_set(s->name, s->min) >= 0 && simon_get(s->name, &value) >= 0 && value == s->min;
        if (s->max < INT32_MAX) bounds &= simon_set(s->name, s->max + 1) < 0;
        if (s->min > INT32_MIN) bounds &= simon_set(s->name, s->min - 1) < 0;
        bounds &= simon_get(s->name, &value) >= 0 && value == s->min;
        simon_set(s->name, s->preset);
    }
    check(good, "every setting has a name of its own, a title and a preset within its range");
    check(choices, "every choice has a text");
    check(bounds, "settings take their limits and refuse one beyond");
    check(!simon_setting(-1) && !simon_setting(n), "no setting before the first or after the last");
    check(simon_set("no such setting", 1) < 0 && simon_get("no such setting", &value) < 0
          && simon_set(0, 1) < 0 && simon_get("level", 0) < 0, "unknown settings and null pointers are refused");
}

static void check_repeatable(void)
{
    static const unsigned char FILLS[] = {0x00, 0xFF, 0xA5};
    simon_info_t info[3];
    op_move_t out[3];
    int i, good = 1;

    for (i = 0; i < 3; i++) {
        start_engine(ARENA_PROMISED, 0, FILLS[i]);
        begin_middle(0, 20000);
        good &= step_to_the_end(1000, &out[i], 1000000u) == 1 && simon_info(&info[i]) >= 0;
    }
    for (i = 1; i < 3; i++)
        good &= square_of(out[i].from) == square_of(out[0].from) && square_of(out[i].to) == square_of(out[0].to)
             && info[i].nodes == info[0].nodes && info[i].score_cp == info[0].score_cp;
    check(good, "same position, same nodes: same move, whatever the arena held before");
    note("nodes for a limit of 20000:", info[0].nodes, "");
    check(info[0].nodes <= 20064u, "max_nodes is kept");
    note("depth reached:", info[0].depth, "");

    good = info[0].pv_length >= 1 && info[0].pv_length <= SIMON_PV_MAX
        && square_of(info[0].pv[0].from) == square_of(out[0].from)
        && square_of(info[0].pv[0].to) == square_of(out[0].to);
    {
        rules_position_t p;
        rules_move_t m;
        rules_parse(&p, MIDDLE);
        for (i = 0; good && i < info[0].pv_length; i++) {
            good &= legal(&p, &info[0].pv[i], &m);
            if (good) rules_make(&p, m);
        }
    }
    check(good, "the expected line starts with the move played and is legal to its end");
    ask("8/3P4/8/8/8/8/5Q2/1k2K2R w K - 0 1", 0, 3, 20, &(rules_move_t){0, 0, 0});
    check(simon_info(&info[0]) >= 0 && info[0].mate_in == 1, "mate in one is reported as such");
}
#endif /* !ABI_RECEIVED_ONLY */

/* ---- Stack ------------------------------------------------------------------ */

static op_move_t stack_out;
static op_engine_limits_t stack_limits = {0, 5, 20};
static void call_nothing(void *unused) { (void)unused; }
static void call_position(void *unused) { (void)unused; op_engine_set_position_fen(MIDDLE); }
static void call_bestmove(void *unused) { (void)unused; op_engine_bestmove(&stack_limits, &stack_out); }
static void call_step(void *unused)
{
    (void)unused;
    op_engine_set_position_fen(START);      /* else step repeats bestmove's answer */
    op_engine_step(100000, &stack_out);
}
static void call_init(void *unused) { (void)unused; op_engine_init(arena, arena_size); }
#ifndef ABI_RECEIVED_ONLY
static void call_state(void *unused)
{
    static op_move_t list[RULES_MAX_MOVES];
    static char fen[90];
    static simon_info_t info;
    (void)unused;
    simon_state(); simon_legal_moves(0, list, RULES_MAX_MOVES); simon_get_fen(fen, sizeof fen); simon_info(&info);
}
#endif

static void check_stack(void)
{
    static const struct { const char *name; void (*call)(void *); } CALLS[] = {
        {"init:", call_init}, {"set_position_fen:", call_position}, {"bestmove:", call_bestmove},
        {"step:", call_step},
#ifndef ABI_RECEIVED_ONLY
        {"state, legal moves, FEN, info:", call_state},
#endif
    };
    uint32_t base = abi_port_on_stack(call_nothing, 0), most = 0;
    unsigned i;

    /* An interrupt saves its registers on the running stack.  One that falls into the
     * empty call would make the base larger than a short engine call. */
    for (i = 0; i < 8; i++) {
        uint32_t again = abi_port_on_stack(call_nothing, 0);
        if (again < base) base = again;
    }
    start_engine(ARENA_PROMISED, 0, 0xEE);
    for (i = 0; i < sizeof CALLS / sizeof CALLS[0]; i++) {
        uint32_t used = abi_port_on_stack(CALLS[i].call, 0) - base;
        note(CALLS[i].name, used, " bytes of stack");
        if (used > most) most = used;
    }
    inspect_guards();
    note("allowed:", (uint32_t)ABI_STACK_LIMIT, " bytes");
    check(most <= ABI_STACK_LIMIT, "no call needs more stack than that");
}

int abi_test_run(int all)
{
    verbose = all;
    checks = failures = guards_broken = 0;
    block = abi_port_block(&block_size);
    if (!check(block && block_size >= ARENA_PROMISED + 2 * GUARD_BYTES + 8, "memory for an arena of 96 KB"))
        return failures;
    arena_largest = block_size - 2 * GUARD_BYTES - 8;
    if (arena_largest > 128u * 1024u)
        arena_largest = 128u * 1024u;

    check_rules();
    check_init();
    check_fen();
    check_damaged_fen();
    check_special_moves();
    check_ends();
    check_time();
#ifndef ABI_RECEIVED_ONLY
    check_clock();
    check_slices();
    check_abort();
    check_make_and_undo();
    check_long_game();
    check_draws();
    check_settings();
    check_repeatable();
#endif
    check_games();
    check_stack();
    check(!guards_broken, "nothing outside the arena was written");

    op_engine_init(0, 0);                   /* the engine lets go of the memory */
    abi_port_release(block);

    write_number((uint32_t)checks);
    abi_port_write(" checks, ");
    write_number((uint32_t)failures);
    abi_port_write(" failed\n");
    return failures;
}
