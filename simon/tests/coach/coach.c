/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * coach.c - tests simon_coach.h: positions set up wrongly, reasons for moves,
 * verdicts on moves, and that none of them changes the game.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "simon_coach.h"

#define CHECK(x) ((x) ? (void)0 : (printf("FAILED line %d: %s\n", __LINE__, #x), exit(1)))

static unsigned char arena[108 * 1024];
static uint32_t dice = 1;

static uint32_t roll(uint32_t n)
{
    dice = dice * 1664525u + 1013904223u;
    return (dice >> 8) % n;
}

static op_move_t text_move(const char *t)
{
    op_move_t m;
    memset(&m, 0, sizeof m);
    memcpy(m.from, t, 2);
    memcpy(m.to, t + 2, 2);
    m.promo = t[4];
    return m;
}

static const struct { const char *fen; int kind, side; const char *square; } FENS[] = {
    { "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", SIMON_FAULT_NONE, 0, "" },
    { "4k3/8/8/8/8/8/8/4K3 b - -", SIMON_FAULT_NONE, 0, "" },
    { "4k3/8/8/8/8/8/PPP5/QQQQQQ1K b - - 0 1", SIMON_FAULT_NONE, 0, "" },
    { "4k3/8/8/8/8/8/PPPP4/QQQQQQ1K w - - 0 1", SIMON_FAULT_PIECES, 0, "" },
    { "4k3/8/8/8/8/8/PPPPPPPP/B1B4K w - - 0 1", SIMON_FAULT_PIECES, 0, "" },
    { "4k3/8/8/8/8/8/PPPPPPPP/BB5K w - - 0 1", SIMON_FAULT_NONE, 0, "" },
    { "", SIMON_FAULT_TEXT, 0, "" },
    { "hello", SIMON_FAULT_TEXT, 0, "" },
    { "4k3/8/8/8/8/8/8/4K3", SIMON_FAULT_TEXT, 0, "" },
    { "4k3/8/8/8/8/8/8/4K3 x - - 0 1", SIMON_FAULT_TEXT, 0, "" },
    { "4k3/8/8/8/8/8/8/4K3 w X - 0 1", SIMON_FAULT_TEXT, 0, "" },
    { "4k3/8/8/8/8/8/4K3 w - - 0 1", SIMON_FAULT_TEXT, 0, "" },
    { "4k3/8/8/8/8/8/8/8/4K3 w - - 0 1", SIMON_FAULT_TEXT, 0, "" },
    { "4k4/8/8/8/8/8/8/4K3 w - - 0 1", SIMON_FAULT_TEXT, 0, "" },
    { "8/8/8/8/8/8/8/4K3 w - - 0 1", SIMON_FAULT_NO_KING, 1, "" },
    { "4k3/8/8/8/8/8/8/8 w - - 0 1", SIMON_FAULT_NO_KING, 0, "" },
    { "4k3/8/8/8/8/8/8/K3K3 w - - 0 1", SIMON_FAULT_KINGS, 0, "e1" },
    { "4k2p/8/8/8/8/8/8/4K3 w - - 0 1", SIMON_FAULT_PAWN_ROW, 1, "h8" },
    { "4k3/8/8/8/8/P7/PPPPPPPP/4K3 w - - 0 1", SIMON_FAULT_PAWNS, 0, "" },
    { "8/8/8/3k4/4K3/8/8/8 w - - 0 1", SIMON_FAULT_KINGS_TOUCH, 0, "e4" },
    { "4k3/8/8/8/8/8/4R3/4K3 w - - 0 1", SIMON_FAULT_CHECK, 1, "e8" },
    { "4k3/8/8/8/8/8/4R3/4K3 b - - 0 1", SIMON_FAULT_NONE, 0, "" },
};

/* Expected: all reasons, in order. */
static const struct { const char *fen, *move, *why; } WHYS[] = {
    { "6k1/5ppp/8/8/8/8/8/K2R4 w - - 0 1", "d1d8", "mate" },
    { "6k1/5ppp/8/8/8/8/8/K1R5 w - - 0 1", "c1d1", "threatens mate" },
    { "4k3/8/8/3n4/8/8/8/3RK3 w - - 0 1", "d1d5", "wins the knight on d5" },
    { "4k3/8/2p5/3n4/8/8/8/3RK3 w - - 0 1", "d1d5", "" },
    { "4k3/8/2p5/3r4/8/8/8/3RK3 w - - 0 1", "d1d5", "exchanges the rook on d5" },
    { "4k3/8/8/8/8/8/8/4K2R w K - 0 1", "e1g1", "castles" },
    { "7k/P7/8/8/8/8/8/K7 w - - 0 1", "a7a8q", "promotes, gives check" },
    { "4k3/8/8/2p5/3N4/8/8/4K3 w - - 0 1", "d4f3", "saves the knight on d4" },
    { "4k3/8/8/2q5/8/8/8/4KN2 w - - 0 1", "f1e3", "" },
    { "4k3/3p4/8/8/2q5/8/8/4KN2 w - - 0 1", "f1d2", "threatens the queen on c4" },
    { "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6", "wins the pawn on d5" },
    { "4k3/8/8/8/8/8/7P/4K3 w - - 0 1", "h2h3", "" },
    { "4k3/8/8/8/8/8/8/R3K3 w - - 0 1", "a1a8", "gives check" },
};

static void check_fens(void)
{
    char now[100], then[100];
    simon_fault_t f;

    CHECK(simon_get_fen(then, sizeof then) == 0);
    for (unsigned i = 0; i < sizeof FENS / sizeof *FENS; i++) {
        int bad = simon_check_fen(FENS[i].fen, &f);
        if (bad != (FENS[i].kind != 0) || f.kind != FENS[i].kind || f.side != FENS[i].side
            || strcmp(f.square, FENS[i].square)) {
            printf("FAILED %s: fault %d side %d %s\n", FENS[i].fen, f.kind, f.side, f.square);
            exit(1);
        }
        CHECK(simon_fault_text(f.kind)[0]);
        CHECK(simon_get_fen(now, sizeof now) == 0 && !strcmp(now, then));
    }
}

static void check_whys(void)
{
    for (unsigned i = 0; i < sizeof WHYS / sizeof *WHYS; i++) {
        op_move_t m = text_move(WHYS[i].move);
        simon_why_t why[8];
        char all[400] = "", one[48], fen[100], after[100];
        int n;

        CHECK(op_engine_set_position_fen(WHYS[i].fen) == 0);
        CHECK(simon_get_fen(fen, sizeof fen) == 0);
        n = simon_why(&m, why, 8);
        CHECK(n >= 0);
        for (int k = 0; k < n; k++) {
            CHECK(simon_why_text(&why[k], one, sizeof one) == 0);
            if (k) strcat(all, ", ");
            strcat(all, one);
        }
        if (strcmp(all, WHYS[i].why)) {
            printf("FAILED %s %s: \"%s\", not \"%s\"\n", WHYS[i].fen, WHYS[i].move,
                   all, WHYS[i].why);
            exit(1);
        }
        CHECK(simon_get_fen(after, sizeof after) == 0 && !strcmp(fen, after));
        CHECK(simon_why(&m, why, 1) == (n > 0));
    }
}

static int judged(const char *fen, const char *move, simon_judge_t *j)
{
    simon_limits_t lim = { .max_nodes = 20000 };
    op_move_t m = text_move(move);
    char before[100], after[100];
    int r;

    CHECK(op_engine_set_position_fen(fen) == 0);
    CHECK(simon_make_move(&m) == 0);
    CHECK(simon_get_fen(before, sizeof before) == 0);
    CHECK(simon_judge_start(j, &lim) == 0);
    while ((r = simon_judge_step(j, 4000)) == 0) { }
    CHECK(r == 1 && !memcmp(&j->played, &m, sizeof m));
    CHECK(simon_get_fen(after, sizeof after) == 0 && !strcmp(before, after));
    return j->verdict;
}

static void check_judge(void)
{
    static const char START[] = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    simon_judge_t j;
    simon_limits_t tiny = { .max_nodes = 5000 };
    op_move_t m;
    char fen[100], now[100];
    int32_t book;

    CHECK(judged(START, "e2e4", &j) <= SIMON_MOVE_GOOD);
    CHECK(judged("6k1/5ppp/8/8/8/8/8/K2R4 w - - 0 1", "d1d8", &j) == SIMON_MOVE_BEST);
    CHECK(judged("6k1/5ppp/8/8/8/8/8/K2R4 w - - 0 1", "d1d7", &j) == SIMON_MOVE_BLUNDER
          || j.verdict == SIMON_MOVE_MISTAKE);
    CHECK(j.better_cp > 30000 && !strcmp(j.better.to, "d8"));
    /* the queen is left where a pawn takes it */
    CHECK(judged("rnbqkbnr/ppp1pppp/8/3p4/6Q1/4P3/PPPP1PPP/RNB1KBNR w KQkq - 0 1", "g4e4", &j)
          == SIMON_MOVE_BLUNDER);
    CHECK(j.played_cp < -400 && j.better_cp > -300);
    /* stalemate thrown in when winning */
    CHECK(judged("7k/8/6K1/8/8/8/8/5Q2 w - - 0 1", "f1f7", &j) == SIMON_MOVE_BLUNDER);
    CHECK(j.played_cp == 0);
    CHECK(simon_verdict_text(j.verdict)[0] == 'b');

    /* at any point: cancel, and the game is as it was; so are the settings */
    op_engine_new_game();
    CHECK(simon_judge_start(&j, NULL) == SIMON_E_MOVE);
    for (int i = 0; i < 40; i++) {
        op_move_t list[218];
        int n = simon_legal_moves(NULL, list, 218), r = 0;
        if (n <= 0 || simon_state() != SIMON_ONGOING) break;
        m = list[roll((uint32_t)n)];
        CHECK(simon_make_move(&m) == 0 && simon_get_fen(fen, sizeof fen) == 0);
        CHECK(simon_judge_start(&j, &tiny) == 0);
        for (uint32_t k = roll(12); k && !r; k--) r = simon_judge_step(&j, 4000);
        CHECK(r >= 0 && simon_judge_cancel(&j) == 0);
        CHECK(simon_get_fen(now, sizeof now) == 0 && !strcmp(fen, now));
    }
    CHECK(simon_get("book", &book) == 0 && book == 1);
    for (int i = 0; simon_undo_move() == 0; i++) CHECK(i < 40);
    CHECK(simon_get_fen(now, sizeof now) == 0 && !strcmp(now, START));
}

/* In random positions, with a search under way or not: the reasons keep to
 * their buffer, and neither they nor the check of a FEN leave a trace. */
static void check_quiet_neighbours(void)
{
    simon_limits_t lim = { .max_nodes = 30000 };
    int asked = 0;

    for (int game = 0; game < 30; game++) {
        op_engine_new_game();
        for (int ply = 0; ply < 80 && simon_state() == SIMON_ONGOING; ply++) {
            op_move_t list[218], plain, m;
            simon_why_t why[10];
            int n = simon_legal_moves(NULL, list, 218);

            for (int i = 0; i < n; i++) {
                int k = simon_why(&list[i], why, 9);
                CHECK(k >= 0 && k <= 9);
                while (k--) {
                    char text[48];
                    CHECK(simon_why_text(&why[k], text, sizeof text) == 0 && text[0]);
                }
                asked++;
            }
            if (ply % 20 == 7) {
                simon_set("seed", 5);
                simon_set("book", 0);
                simon_begin(&lim);
                while (!op_engine_step(4000, &plain)) { }
                simon_begin(&lim);
                while (!op_engine_step(4000, &m)) {
                    check_fens();
                    CHECK(simon_why(&list[roll((uint32_t)n)], why, 9) >= 0);
                }
                CHECK(simon_state() == SIMON_ONGOING);
            }
            CHECK(simon_make_move(&list[roll((uint32_t)n)]) == 0);
        }
    }
    printf("coach: ok, reasons asked for %d moves\n", asked);
}

int main(void)
{
    simon_fault_t f;

    CHECK(simon_check_fen("", &f) == SIMON_E_STATE);
    CHECK(op_engine_init(arena, sizeof arena) == 0);
    check_fens();
    check_whys();
    check_judge();
    check_quiet_neighbours();
    return 0;
}
