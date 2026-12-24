/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * netdata.c - games of Simon against itself, and the positions in them, for
 * training the network in the evaluation's place.
 *
 *   netdata games FIRST COUNT NODES > GAMES     plays the games of these numbers
 *   netdata positions OUT GAMES...              the quiet positions, each once
 *   netdata evals SHARE < POSITIONS > VALUES    the engine's evaluation of each
 *                                               position of a share, 16 bits
 *
 * Simon alone plays and scores.  Every game is decided by its number: eight or
 * nine random moves (kept if the engine, thinking as in the game, sees at most a
 * pawn and a half for either side), then NODES positions a move at full strength,
 * the opening book closed.  A game ends by the rules, or when both sides have
 * agreed for six half-moves that it is decided by 20 pawns, or as a draw after
 * 400 half-moves.  So any computer makes the same games, in any number of parts.
 *
 * A game is stored as its number, result, lengths, and move and score of each
 * half-move, eight and four bytes in the order of a little-endian machine.
 *
 * A position is used if the side to move is not in check, its best move neither
 * captures nor promotes, its score is under 15 pawns, and the network would be
 * asked for its value.  Games whose number ends in 9 are kept for a last look,
 * those in 8 decide when training stops.  A position that occurs more than once
 * counts the first time, the training games before the others.
 */
#include "../src/simon_internal.h"

#include <stdio.h>
#include <stdlib.h>

enum { MAX_PLIES = 400, NO_SCORE = 0x7fff, OPENING_LIMIT = 150, SCORE_LIMIT = 1500,
       DECIDED = 2000, AGREED = 6 };

typedef struct { uint32_t number; uint16_t plies; uint8_t opening, result; } game_t;
typedef struct { uint16_t move; int16_t score; } half_move_t;

/* 32 bytes, as nettrain.c reads them.  Pieces in the order of the squares a1,
 * b1 .. h8: 0-5 White's pawn, knight, bishop, rook, queen, king, 6-11 Black's. */
typedef struct {
    uint8_t occupied[8], pieces[16];
    int16_t score;                    /* hundredths of a pawn, side to move */
    uint8_t result;                   /* 2 = won by the side to move        */
    uint8_t side, share, spare[3];
} record_t;

static _Alignas(8) uint8_t arena[110592];

static void fail(const char *what)
{
    fprintf(stderr, "netdata: %s\n", what);
    exit(1);
}

/* Marsaglia's xorshift (J. Stat. Software 8/14, 2003). */
static uint64_t lot;
static unsigned draw(unsigned below)
{
    lot ^= lot << 13; lot ^= lot >> 7; lot ^= lot << 17;
    return (unsigned)((lot >> 32) % below);
}

/* ---- Games ------------------------------------------------------------------ */

static int search(uint32_t nodes, op_move_t *move)
{
    simon_limits_t lim = { .base = { .skill = 20 }, .max_nodes = nodes };
    simon_info_t info;

    if (simon_begin(&lim) != 1) fail("no move to search");
    while (!op_engine_step(1000000, move)) { }
    simon_info(&info);
    return info.score_cp;
}

/* Leaves the opening of game `number` on the board; returns its length. */
static int open_game(uint32_t number, uint32_t nodes, half_move_t *line)
{
    lot = (number + 1ull) * 0x9e3779b97f4a7c15ull;
    for (;;) {
        int plies = 8 + (int)draw(2), i;
        op_move_t list[218], best;

        op_engine_new_game();
        for (i = 0; i < plies; i++) {
            int n = simon_legal_moves(NULL, list, 218);
            if (n <= 0) break;
            simon_make_move(&list[draw((unsigned)n)]);
            line[i].move = simon_engine()->game[i];
            line[i].score = NO_SCORE;
        }
        if (i < plies || simon_state() != SIMON_ONGOING || simon_in_check()) continue;
        i = search(nodes, &best);
        if (i <= OPENING_LIMIT && i >= -OPENING_LIMIT) return plies;
    }
}

static void play_games(uint32_t first, uint32_t count, uint32_t nodes)
{
    static half_move_t line[MAX_PLIES];

    simon_set("book", 0);
    simon_set("seed", 1);
    for (uint32_t number = first; number < first + count; number++) {
        game_t g = { .number = number, .result = 1 };
        int plies = open_game(number, nodes, line), state, agreed = 0, ahead = 0;

        g.opening = (uint8_t)plies;
        while ((state = simon_state()) == SIMON_ONGOING && plies < MAX_PLIES) {
            op_move_t move;
            int score = search(nodes, &move), white, now;

            simon_make_move(&move);
            line[plies].move = simon_engine()->game[plies];
            line[plies].score = (int16_t)score;
            white = plies & 1 ? -score : score;
            plies++;
            now = white >= DECIDED ? 1 : white <= -DECIDED ? -1 : 0;
            agreed = now && now == ahead ? agreed + 1 : now != 0;
            ahead = now;
            if (agreed == AGREED) break;
        }
        if (state == SIMON_CHECKMATE) g.result = simon_side_to_move() ? 2 : 0;
        else if (agreed == AGREED)    g.result = ahead > 0 ? 2 : 0;
        g.plies = (uint16_t)plies;
        fwrite(&g, sizeof g, 1, stdout);
        fwrite(line, sizeof line[0], (size_t)plies, stdout);
    }
    if (fflush(stdout)) fail("cannot write");
}

/* ---- Positions ----------------------------------------------------------------- */

static uint64_t *seen;
static size_t seen_size, seen_count;

/* Has this position been met before?  By 64 bits of its key; keys are never 0. */
static int met(uint64_t key)
{
    size_t i = (size_t)(key * 0x9e3779b97f4a7c15ull) & (seen_size - 1);

    while (seen[i]) {
        if (seen[i] == key) return 1;
        i = (i + 1) & (seen_size - 1);
    }
    seen[i] = key;
    if (++seen_count > seen_size - seen_size / 4) fail("too many positions");
    return 0;
}

static void write_record(const state_t *s, const game_t *g, int score, FILE *out)
{
    record_t r;
    int n = 0;

    memset(&r, 0, sizeof r);
    for (int i = 0; i < 64; i++) {
        int piece = s->board[SQ(i & 7, i >> 3)];
        if (!piece) continue;
        r.occupied[i >> 3] |= (uint8_t)(1 << (i & 7));
        r.pieces[n >> 1] |= (uint8_t)((TYPE(piece) - 1 + 6 * COLOUR(piece)) << (n & 1) * 4);
        n++;
    }
    r.score = (int16_t)score;
    r.result = (uint8_t)(s->side ? 2 - g->result : g->result);
    r.side = s->side;
    r.share = (uint8_t)(g->number % 10);
    fwrite(&r, sizeof r, 1, out);
}

static long take_positions(const uint8_t *data, size_t bytes, int lowest, int highest, FILE *out)
{
    state_t *s = simon_engine();
    long taken = 0;

    for (size_t at = 0; at < bytes;) {
        game_t g;
        half_move_t h;
        int share;

        memcpy(&g, data + at, sizeof g);
        at += sizeof g;
        share = (int)(g.number % 10);
        if (share < lowest || share > highest) {
            at += g.plies * sizeof h;
            continue;
        }
        op_engine_new_game();
        for (int i = 0; i < g.plies; i++, at += sizeof h) {
            unsigned to;
            memcpy(&h, data + at, sizeof h);
            to = TO(h.move);
            simon_look_at_king(s);
            if (h.score != NO_SCORE && h.score < SCORE_LIMIT && h.score > -SCORE_LIMIT
                && !DESK(s)->in_check && !s->board[to] && !simon_promotes(s, h.move)
                && !(to == s->ep && TYPE(s->board[FROM(h.move)]) == PAWN)
                && s->phase && s->count[0] > 1 && s->count[1] > 1
                && !met((uint64_t)s->key_hi << 32 | s->key_lo)) {
                write_record(s, &g, h.score, out);
                taken++;
            }
            if (!simon_is_legal(s, h.move)) fail("a move that is not legal");
            simon_step_on(s, h.move);
        }
    }
    return taken;
}

static void collect(const char *name, char **files)
{
    static const int shares[3][2] = { { 0, 7 }, { 8, 8 }, { 9, 9 } };
    uint8_t *data = NULL;
    size_t bytes = 0, got;
    FILE *out = fopen(name, "wb"), *in;

    for (; *files; files++) {
        if (!(in = fopen(*files, "rb"))) fail("cannot read the games");
        do {
            data = realloc(data, bytes + (1 << 24));
            if (!data) fail("no memory");
            got = fread(data + bytes, 1, 1 << 24, in);
            bytes += got;
        } while (got);
        fclose(in);
    }
    for (seen_size = 1 << 16; seen_size < bytes / 2; seen_size *= 2) { }
    seen = calloc(seen_size, sizeof *seen);
    if (!seen || !out) fail("no memory, or no file to write");
    for (int i = 0; i < 3; i++)
        printf("shares %d to %d: %ld positions\n", shares[i][0], shares[i][1],
               take_positions(data, bytes, shares[i][0], shares[i][1], out));
    if (fclose(out)) fail("cannot write");
}

/* ---- Values ---------------------------------------------------------------------- */

/* What the engine this program is built with says about the positions of a share:
 * with the network's integers (SIMON_NET, NET_FILE) or without.  This, not the
 * trainer's floats, tells how good a set of weights is. */
static void write_values(int share)
{
    record_t r;

    while (fread(&r, sizeof r, 1, stdin) == 1) {
        char fen[100], *p = fen;
        int n = 0;
        int16_t value;

        if (r.share != share) continue;
        for (int row = 7; row >= 0; row--) {
            for (int i = 0; i < row; i++) n += __builtin_popcount(r.occupied[i]);
            for (int file = 0; file < 8; file++) {
                if (r.occupied[row] >> file & 1) {
                    *p++ = "PNBRQKpnbrqk"[r.pieces[n >> 1] >> (n & 1) * 4 & 15];
                    n++;
                } else
                    *p++ = '1';
            }
            *p++ = row ? '/' : ' ';
            n = 0;
        }
        strcpy(p, r.side ? "b - - 0 1" : "w - - 0 1");
        if (op_engine_set_position_fen(fen)) fail("a position the engine does not take");
#if SIMON_NET
        simon_net_refresh(simon_engine());     /* as a search does at its start */
#endif
        value = (int16_t)simon_evaluate(simon_engine(), -32000, 32000);
        fwrite(&value, sizeof value, 1, stdout);
    }
    if (fflush(stdout)) fail("cannot write");
}

int main(int argc, char **argv)
{
    if (op_engine_init(arena, sizeof arena)) fail("no engine");
    if (argc == 5 && !strcmp(argv[1], "games"))
        play_games((uint32_t)strtoul(argv[2], 0, 10), (uint32_t)strtoul(argv[3], 0, 10),
                   (uint32_t)strtoul(argv[4], 0, 10));
    else if (argc > 3 && !strcmp(argv[1], "positions"))
        collect(argv[2], argv + 3);
    else if (argc == 3 && !strcmp(argv[1], "evals"))
        write_values(atoi(argv[2]));
    else
        fail("games FIRST COUNT NODES, positions OUT GAMES..., or evals SHARE");
    return 0;
}
