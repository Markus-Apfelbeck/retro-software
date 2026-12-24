/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * pgn.c - short notation and the written game.
 *
 *     pgn [games] [seed]
 *
 * Hand-written examples first, among them whole texts that must come out letter
 * for letter.  Then random games: every legal move of a position is written by
 * simon_move_text and by a second writer, made for this test, which knows only
 * the public functions of simon.h and finds the shortest text by trying.  Each
 * game is written, read back in pieces of random size, and written again.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "simon_pgn.h"

static _Alignas(8) unsigned char arena[110592];
static uint32_t dice = 1;

static void fail(int line, const char *what)
{
    char fen[100] = "";
    simon_get_fen(fen, sizeof fen);
    printf("FAILED line %d: %s\n  %s\n", line, what, fen);
    exit(1);
}
#define CHECK(what) do { if (!(what)) fail(__LINE__, #what); } while (0)

static uint32_t roll(uint32_t n)
{
    dice ^= dice << 13; dice ^= dice >> 17; dice ^= dice << 5;
    return dice % n;
}

/* ---- Where the text goes -------------------------------------------------------------- */

typedef struct { char text[60000]; size_t length; } paper_t;
static paper_t paper, second;

static void put(void *context, const char *text)
{
    paper_t *p = context;
    size_t n = strlen(text);
    CHECK(p->length + n < sizeof p->text);
    memcpy(p->text + p->length, text, n + 1);
    p->length += n;
}

static void write_to(paper_t *p, const simon_pgn_tags_t *tags)
{
    p->length = 0;
    CHECK(simon_pgn_write(tags, put, p) == SIMON_OK);
}

static void expect(const paper_t *p, const char *text)
{
    if (strcmp(p->text, text)) {
        printf("FAILED, written:\n%s\nexpected:\n%s\n", p->text, text);
        exit(1);
    }
}

/* ---- The second writer ------------------------------------------------------------------ */

static char piece_on(const char *fen, const char *square)
{
    int rank = 7, file = 0;
    for (; *fen != ' '; fen++) {
        if (*fen == '/') { rank--; file = 0; }
        else if (*fen >= '1' && *fen <= '8') file += *fen - '0';
        else if (file++ == square[0] - 'a' && rank == square[1] - '1') return *fen;
    }
    return 0;
}

static int same_square(const char *a, const char *b) { return a[0] == b[0] && a[1] == b[1]; }

static void by_trying(const op_move_t *m, const op_move_t *list, int n, char *out)
{
    char fen[100], piece;
    int king_way = m->to[0] - m->from[0], takes, state;

    CHECK(simon_get_fen(fen, sizeof fen) == SIMON_OK);
    piece = piece_on(fen, m->from) & ~32;
    takes = piece_on(fen, m->to) || (piece == 'P' && m->from[0] != m->to[0]);
    if (piece == 'K' && king_way == 2) strcpy(out, "O-O");
    else if (piece == 'K' && king_way == -2) strcpy(out, "O-O-O");
    else if (piece == 'P') {
        sprintf(out, "%.*s%s%s", takes, m->from, takes ? "x" : "", m->to);
        if (m->promo) sprintf(out + strlen(out), "=%c", m->promo & ~32);
    } else {
        /* nothing, the file, the rank, both: the first that leaves one move */
        for (int how = 0; how < 4; how++) {
            int fitting = 0;
            for (int i = 0; i < n; i++)
                fitting += same_square(list[i].to, m->to)
                    && (piece_on(fen, list[i].from) & ~32) == piece
                    && (!(how & 1) || list[i].from[0] == m->from[0])
                    && (!(how & 2) || list[i].from[1] == m->from[1]);
            if (fitting > 1) continue;
            sprintf(out, "%c%.*s%.*s%s%s", piece, how & 1, m->from, how >> 1, m->from + 1,
                    takes ? "x" : "", m->to);
            break;
        }
    }
    CHECK(simon_make_move(m) == SIMON_OK);
    if (simon_in_check()) {
        state = simon_state();
        strcat(out, state == SIMON_CHECKMATE ? "#" : "+");
    }
    CHECK(simon_undo_move() == SIMON_OK);
}

/* ---- Moves ---------------------------------------------------------------------------------- */

static int same_move(const op_move_t *a, const op_move_t *b)
{
    return same_square(a->from, b->from) && same_square(a->to, b->to) && a->promo == b->promo;
}

static op_move_t move_of(const char *text)
{
    op_move_t m = { { text[0], text[1], 0 }, { text[2], text[3], 0 }, text[4] };
    return m;
}

static void one_move(const char *fen, const char *move, const char *text)
{
    op_move_t m = move_of(move), back;
    char out[SIMON_MOVE_TEXT_MAX];

    CHECK(op_engine_set_position_fen(fen) == SIMON_OK);
    CHECK(simon_move_text(&m, out, sizeof out) == SIMON_OK);
    if (strcmp(out, text)) { printf("%s written as %s\n", text, out); fail(__LINE__, move); }
    CHECK(simon_move_from_text(text, &back) == SIMON_OK && same_move(&m, &back));
}

static void meant(const char *text, const char *move)
{
    op_move_t m = { "", "", 0 }, wanted;
    int result = simon_move_from_text(text, &m);

    if (!move) {
        if (result != SIMON_E_MOVE) fail(__LINE__, text);
        return;
    }
    wanted = move_of(move);
    if (result != SIMON_OK || !same_move(&m, &wanted)) fail(__LINE__, text);
}

static void examples_of_moves(void)
{
    op_move_t m = move_of("e2e5");
    char out[SIMON_MOVE_TEXT_MAX];

    one_move("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "g1f3", "Nf3");
    one_move("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1", "O-O");
    one_move("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8", "O-O-O");
    one_move("5k2/8/8/8/8/8/8/4K2R w K - 0 1", "e1g1", "O-O+");
    one_move("4k3/8/8/2pP4/8/8/8/4K3 w - c6 0 2", "d5c6", "dxc6");
    one_move("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7b8q", "axb8=Q+");
    one_move("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8n", "a8=N");
    one_move("4k3/8/8/8/8/8/8/RK5R w - - 0 1", "h1h8", "Rh8+");
    one_move("4k3/8/8/8/8/K7/8/R6R w - - 0 1", "a1d1", "Rad1");       /* the file is enough */
    one_move("4k3/8/8/R7/8/8/8/R3K3 w - - 0 1", "a1a3", "R1a3");      /* needs the rank     */
    one_move("8/8/k7/8/1Q5Q/8/K7/7Q w - - 0 1", "h4e1", "Qh4e1");     /* needs both         */
    one_move("4k3/4r3/8/8/8/2N1N3/8/4K3 w - - 0 1", "c3d5", "Nd5");   /* the other is pinned */
    one_move("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1", "a1a8", "Ra8#");
    CHECK(op_engine_set_position_fen("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1") == SIMON_OK);
    CHECK(simon_move_text(&m, out, sizeof out) == SIMON_E_MOVE);
    CHECK(simon_move_text(&m, out, 7) == SIMON_E_ARGUMENT);

    op_engine_new_game();
    meant("e4", "e2e4"); meant("e2e4", "e2e4"); meant("e2-e4", "e2e4"); meant("e4!?", "e2e4");
    meant("Nf3", "g1f3"); meant("Ng1f3", "g1f3"); meant("Ngf3", "g1f3"); meant("N1f3", "g1f3");
    meant("Nxf3+", "g1f3");
    meant("Nd2", NULL); meant("", NULL); meant("e", NULL); meant("e9", NULL); meant("Pe4", NULL);
    meant("Nf3x", "g1f3"); meant("e4 ", NULL); meant("O-O", NULL); meant("O-", NULL);
    meant("Nbf3", NULL); meant("e4=Q", NULL); meant("Ng1f3g5", NULL); meant("nf3", NULL);
    CHECK(op_engine_set_position_fen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1") == SIMON_OK);
    meant("O-O", "e1g1"); meant("0-0-0", "e1c1"); meant("o-o", "e1g1"); meant("Kg1", "e1g1");
    meant("0-0-0-0", NULL); meant("0-O", NULL);
    meant("Rd1", "a1d1"); meant("Rh1f1+", "h1f1");
    CHECK(op_engine_set_position_fen("4k3/8/8/8/8/K7/8/R6R w - - 0 1") == SIMON_OK);
    meant("Rd1", NULL); meant("Rhd1", "h1d1");                        /* not clear which    */
    CHECK(op_engine_set_position_fen("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1") == SIMON_OK);
    meant("a8", "a7a8q"); meant("a8=N", "a7a8n"); meant("a8R", "a7a8r"); meant("a8(B)", "a7a8b");
    meant("axb8=Q+", "a7b8q"); meant("ab8r", "a7b8r"); meant("a7a8q", "a7a8q");
    meant("a8=K", NULL);
}

/* ---- Whole texts ------------------------------------------------------------------------------- */

static void play(const char *moves)
{
    char word[6];
    int n;

    for (; sscanf(moves, "%5s%n", word, &n) == 1; moves += n) {
        op_move_t m = move_of(word);
        CHECK(simon_make_move(&m) == SIMON_OK);
    }
}

static void examples_of_games(void)
{
    static const simon_time_control_t blitz = { { { 180000, 2000, 0 } }, SIMON_TIME_INCREMENT };
    uint16_t seconds[8];
    simon_pgn_times_t times = { seconds, 8 };
    simon_pgn_tags_t tags = { .event = "At home", .date = "2026.12.23", .white = "Ann \"A\" \\ B",
                              .black = "Simon\n", .control = &blitz, .times = &times };

    op_engine_new_game();
    write_to(&paper, NULL);
    expect(&paper, "[Event \"?\"]\n[Site \"?\"]\n[Date \"????.??.??\"]\n[Round \"?\"]\n[White \"?\"]\n"
                   "[Black \"?\"]\n[Result \"*\"]\n\n*\n");

    simon_pgn_times_clear(&times);
    play("f2f3");
    CHECK(simon_pgn_time(&times, 180001) == SIMON_OK);
    play("e7e5 h2h4");                         /* Black's time is not known */
    CHECK(simon_pgn_time(&times, 7322000) == SIMON_OK);
    simon_undo_move();                         /* the time of the next move takes its place */
    play("g2g4");
    CHECK(simon_pgn_time(&times, 3601000) == SIMON_OK);
    play("d8h4");
    CHECK(simon_pgn_time(&times, SIMON_NO_LIMIT) == SIMON_OK);
    write_to(&paper, &tags);
    expect(&paper, "[Event \"At home\"]\n[Site \"?\"]\n[Date \"2026.12.23\"]\n[Round \"?\"]\n"
                   "[White \"Ann \\\"A\\\" \\\\ B\"]\n[Black \"Simon\"]\n[Result \"0-1\"]\n"
                   "[TimeControl \"180+2\"]\n\n"
                   "1. f3 {[%clk 0:03:01]} 1... e5 2. g4 {[%clk 1:00:01]} 2... Qh4# 0-1\n");

    /* an array for two half-moves keeps the last two */
    times.room = 2;
    op_engine_new_game();
    simon_pgn_times_clear(&times);
    play("e2e4"); simon_pgn_time(&times, 4000);
    play("e7e5"); simon_pgn_time(&times, 3000);
    play("g1f3"); simon_pgn_time(&times, 2000);
    memset(&tags, 0, sizeof tags);
    tags.times = &times;
    write_to(&paper, &tags);
    CHECK(strstr(paper.text, "\n\n1. e4 e5 {[%clk 0:00:03]} 2. Nf3 {[%clk 0:00:02]} *\n"));

    /* from a position, Black to move, won by time */
    CHECK(op_engine_set_position_fen("4k3/8/8/8/8/8/4p3/2K5 b - - 3 41") == SIMON_OK);
    play("e2e1q c1c2");
    memset(&tags, 0, sizeof tags);
    tags.result = SIMON_RESULT_BLACK;
    tags.termination = "time forfeit";
    write_to(&paper, &tags);
    expect(&paper, "[Event \"?\"]\n[Site \"?\"]\n[Date \"????.??.??\"]\n[Round \"?\"]\n[White \"?\"]\n"
                   "[Black \"?\"]\n[Result \"0-1\"]\n[Termination \"time forfeit\"]\n[SetUp \"1\"]\n"
                   "[FEN \"4k3/8/8/8/8/8/4p3/2K5 b - - 3 41\"]\n\n41... e1=Q+ 42. Kc2 0-1\n");

    CHECK(simon_pgn_write(&tags, NULL, NULL) == SIMON_E_ARGUMENT);
    tags.result = 5;
    CHECK(simon_pgn_write(&tags, put, &paper) == SIMON_E_ARGUMENT);
}

static void time_control(simon_time_control_t t, const char *text)
{
    simon_pgn_tags_t tags = { .control = &t };
    char line[80];

    write_to(&paper, &tags);
    sprintf(line, "\n[TimeControl \"%s\"]\n", text);
    if (!strstr(paper.text, line)) { puts(paper.text); fail(__LINE__, text); }
}

static void examples_of_time_controls(void)
{
#define CONTROL(...) (simon_time_control_t){ __VA_ARGS__ }
    op_engine_new_game();
    time_control(CONTROL({ { 0, 0, 0 } }, 0), "-");
    time_control(CONTROL({ { 300000, 0, 0 } }, SIMON_TIME_INCREMENT), "300");
    time_control(CONTROL({ { 7200000, 0, 40 }, { 3600000, 30000, 0 } }, SIMON_TIME_INCREMENT),
                 "40/7200:3600+30");
    time_control(CONTROL({ { 30000, 0, 0 } }, SIMON_TIME_PER_MOVE), "1/30");
    time_control(CONTROL({ { 300000, 5000, 0 } }, SIMON_TIME_DELAY), "?");
    time_control(CONTROL({ { 300500, 0, 0 } }, SIMON_TIME_INCREMENT), "?");
}

/* ---- Reading what others write -------------------------------------------------------------------- */

static char heard[2000];

static void hear(void *context, const char *name, const char *value)
{
    CHECK(context == heard);
    CHECK(strlen(heard) + strlen(name) + strlen(value) + 3 < sizeof heard);
    sprintf(heard + strlen(heard), "%s=%s;", name, value);
}

/* In pieces of `piece` characters; what the reader says at the end. */
static int read_all(simon_pgn_reader_t *r, simon_pgn_times_t *times, const char *text,
                    size_t piece, size_t *used)
{
    size_t at = 0, length = strlen(text);
    int result = 0;

    heard[0] = 0;
    simon_pgn_read_start(r, times, hear, heard);
    while (at < length && !result) {
        size_t n = piece ? piece : 1 + roll(40);
        char *copy;
        if (n > length - at) n = length - at;
        copy = malloc(n);                      /* reading beyond the piece would show */
        memcpy(copy, text + at, n);
        result = simon_pgn_read(r, copy, n);
        free(copy);
        at += r->used;
    }
    if (!result) result = simon_pgn_read(r, NULL, 0);
    if (used) *used = at;
    return result;
}

static void position_is(const char *fen)
{
    char now[100];
    CHECK(simon_get_fen(now, sizeof now) == SIMON_OK);
    if (strcmp(now, fen)) { printf("stands: %s\nshould: %s\n", now, fen); fail(__LINE__, "position"); }
}

static void examples_of_reading(void)
{
    static const char TWO[] =
        "\xEF\xBB\xBF[Event \"Club, \\\"A\\\"\"]\r\n[White \"Ann\"]\r\n[Result \"1-0\"]\r\n\r\n"
        "% a line for other programs e4 e5\r\n"
        "1.e4 {best [%eval 0.3] [%clk 1:02:03.5] (not a variation)} e5 $1 2. Nf3! ; Nc3 1-0\r\n"
        "(2. f4 exf4 (2... d5 {[%clk 0:00:09]} 3. exd5) 3. Nf3) 2... Nc6 {[%click 0:00:07]} 3.Bc4 {[%clk 0:59:00]}\r\n"
        "Bc5 4. O-O Nf6 5. d4!? exd4 6. e5 d5 7. exd6 e.p. 1-0\r\n\r\n"
        "[Event \"Second\"]\n\n1. d4 d5\n"      /* its result is missing */
        "[Event \"Third\"]\n1. c4 *";
    uint16_t seconds[40];
    simon_pgn_times_t times = { seconds, 40 };
    simon_pgn_reader_t r;
    size_t used, at;

    for (size_t piece = 0; piece < 200; piece += piece < 10 ? 1 : 37) {
        CHECK(read_all(&r, &times, TWO, piece, &used) == 1);
        CHECK(!strcmp(heard, "Event=Club, \"A\";White=Ann;Result=1-0;"));
        CHECK(r.moves == 13 && r.result == SIMON_RESULT_WHITE);
        position_is("r1bqk2r/ppp2ppp/2nP1n2/2b5/2Bp4/5N2/PPP2PPP/RNBQ1RK1 b kq - 0 7");
        CHECK(seconds[3] == 3723 && seconds[7] == 3540 && seconds[4] == 65535
              && seconds[5] == 65535 && seconds[6] == 65535);
        CHECK(simon_pgn_read(&r, "e4", 2) == SIMON_E_STATE);

        at = used;
        CHECK(read_all(&r, NULL, TWO + at, piece, &used) == 1);
        CHECK(!strcmp(heard, "Event=Second;") && r.moves == 2 && r.result == SIMON_RESULT_OPEN);
        at += used;
        CHECK(TWO[at] == '[');
        CHECK(read_all(&r, NULL, TWO + at, piece, &used) == 1);
        CHECK(!strcmp(heard, "Event=Third;") && r.moves == 1);
        CHECK(!TWO[at + used]);
        CHECK(read_all(&r, NULL, " \n", piece, NULL) == 0);         /* no fourth: the third stays */
        position_is("rnbqkbnr/pppppppp/8/8/2P5/8/PP1PPPPP/RNBQKBNR b KQkq - 0 1");
    }

    CHECK(read_all(&r, NULL, "1. e4 e5 2. Ke3 Nc6", 0, NULL) == SIMON_E_MOVE);
    CHECK(r.moves == 2 && !strcmp(r.text, "Ke3") && simon_side_to_move() == 0);
    CHECK(simon_pgn_read(&r, "Ke2", 3) == SIMON_E_STATE);
    CHECK(read_all(&r, NULL, "[FEN \"8/8/8 w - - 0 1\"] 1. e4", 0, NULL) == SIMON_E_FEN);
    CHECK(read_all(&r, NULL, "[FEN \"4k3/8/8/8/8/8/4P3/4K3 b - - 0 9\"]\n9... Kd7 10. e4", 0, NULL) == 1);
    CHECK(r.moves == 2);
    position_is("8/3k4/8/8/4P3/8/8/4K3 b - - 0 10");
    CHECK(read_all(&r, NULL, "0-1", 0, NULL) == 1 && r.result == SIMON_RESULT_BLACK);
    CHECK(read_all(&r, NULL, "1/2-1/2", 0, NULL) == 1 && r.result == SIMON_RESULT_DRAW);
    CHECK(read_all(&r, NULL, "[ANameThatIsMuchTooLong \"x\"]", 0, NULL) == 1);
    CHECK(!strcmp(heard, "ANameThatIsMuch=x;"));
}

/* ---- During a search --------------------------------------------------------------------------------- */

static void while_thinking(void)
{
    simon_limits_t lim = { .base = { .skill = 20 }, .max_nodes = 20000 };
    op_move_t alone, move, knight = move_of("b8c6");
    simon_info_t before, after;
    char text[SIMON_MOVE_TEXT_MAX];

    simon_set("seed", 5);
    for (int asking = 0; asking < 2; asking++) {
        op_engine_new_game();
        play("e2e4 e7e5 g1f3");
        write_to(&paper, NULL);
        CHECK(simon_begin(&lim) == 1);
        while (op_engine_step(300, &move) == 0) {
            if (!asking) continue;
            write_to(&second, NULL);
            expect(&second, paper.text);
            CHECK(simon_move_text(&knight, text, sizeof text) == SIMON_OK && !strcmp(text, "Nc6"));
            CHECK(simon_move_from_text("Nc6", &alone) == SIMON_OK);
        }
        simon_info(asking ? &after : &before);
    }
    /* the questions have changed nothing in the search */
    CHECK(before.nodes == after.nodes && before.score_cp == after.score_cp
          && same_move(&before.pv[0], &after.pv[0]));

    CHECK(simon_make_move(&move) == SIMON_OK);
    CHECK(simon_ponder(&lim, &alone) == 1);
    op_engine_step(3000, &move);
    write_to(&second, NULL);
    CHECK(!strncmp(second.text, paper.text, paper.length - 3));    /* up to the result */
    CHECK(strstr(second.text, "1. e4 e5 2. Nf3 N"));
    CHECK(simon_make_move(&alone) == SIMON_OK);                    /* guessed right     */
    write_to(&paper, NULL);
    CHECK(strstr(paper.text, " 3. "));
    simon_set("seed", 0);
}

/* ---- Random games --------------------------------------------------------------------------------------- */

static struct { long moves, texts, cut, longest; } seen;

static void random_game(int number)
{
    static const char *const STARTS[] = {
        "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
        "7k/PPPP4/8/8/8/8/pppp4/7K b - - 0 7",
        "qqq1k3/8/8/8/8/8/8/4KQQQ w - - 12 55",
        "n1n1k1n1/8/8/8/8/8/8/N1N1K1N1 w - - 0 1" };
    static uint16_t seconds[2][300];
    static char fen[2][100];
    simon_pgn_times_t times = { seconds[0], (uint16_t)(1 + roll(300)) };
    simon_pgn_times_t again = { seconds[1], times.room };
    simon_pgn_tags_t tags = { .white = "A", .black = "B", .times = &times,
                              .result = (uint8_t)roll(5) };
    simon_pgn_reader_t r;
    op_move_t list[218];
    int plies = 0, most = 20 + (int)roll(700), n, room = times.room;
    size_t column = 0;

    if (number % 3 == 0) CHECK(op_engine_set_position_fen(STARTS[roll(4)]) == SIMON_OK);
    else op_engine_new_game();
    simon_pgn_times_clear(&times);

    while (plies < most && (n = simon_legal_moves(NULL, list, 218)) > 0) {
        int from = (int)roll((uint32_t)n), quiet = 0;
        for (int i = 0; i < n; i++) {
            char one[SIMON_MOVE_TEXT_MAX], two[20];
            op_move_t back;
            if (i != from && plies % 4) continue;
            CHECK(simon_move_text(&list[i], one, sizeof one) == SIMON_OK);
            by_trying(&list[i], list, n, two);
            if (strcmp(one, two)) { printf("%s, should be %s\n", one, two); fail(__LINE__, "text"); }
            CHECK(simon_move_from_text(one, &back) == SIMON_OK && same_move(&back, &list[i]));
            seen.texts++;
        }
        /* mostly quiet moves, or no game would become long */
        for (int i = 0; i < 6 && !quiet; i++) {
            char one[SIMON_MOVE_TEXT_MAX];
            from = (int)roll((uint32_t)n);
            simon_move_text(&list[from], one, sizeof one);
            quiet = !strchr(one, 'x') && !strchr(one, '=');
        }
        CHECK(simon_make_move(&list[from]) == SIMON_OK);
        CHECK(simon_pgn_time(&times, roll(4) ? roll(20000000) : SIMON_NO_LIMIT) == SIMON_OK);
        plies++;
        if (!roll(30)) { simon_undo_move(); plies--; }
    }
    seen.moves += plies;
    if (plies > seen.longest) seen.longest = plies;

    CHECK(simon_get_fen(fen[0], sizeof fen[0]) == SIMON_OK);
    write_to(&paper, &tags);
    CHECK(simon_get_fen(fen[1], sizeof fen[1]) == SIMON_OK && !strcmp(fen[0], fen[1]));
    for (size_t i = 0; i < paper.length; i++) {
        column = paper.text[i] == '\n' ? 0 : column + 1;
        CHECK(column < 80 || paper.text[i - column + 1] == '[');
    }

    CHECK(read_all(&r, &again, paper.text, 0, NULL) == 1);
    CHECK(r.result == tags.result
          || (tags.result == SIMON_RESULT_BOARD && r.result != SIMON_RESULT_BOARD));
    CHECK(simon_get_fen(fen[1], sizeof fen[1]) == SIMON_OK && !strcmp(fen[0], fen[1]));
    CHECK(r.moves == plies || (plies > 512 && r.moves >= 448));
    seen.cut += r.moves != plies;
    if (plies <= 512 && plies >= room) CHECK(!memcmp(seconds[0], seconds[1], (size_t)room * 2));
    tags.times = &again;
    write_to(&second, &tags);
    expect(&second, paper.text);

    /* the game read can be taken back like one that was played */
    for (n = 0; simon_undo_move() == SIMON_OK; n++) { }
    CHECK(n == r.moves);
}

/* Damaged text: any result will do, but no fault of memory and no hanging. */
static void damaged(int rounds)
{
    simon_pgn_reader_t r;

    while (rounds--) {
        op_engine_new_game();
        play("e2e4 e7e5 g1f3 b8c6 f1c4");
        write_to(&paper, NULL);
        for (int i = 0; i < 4; i++) paper.text[roll((uint32_t)paper.length)] = (char)(1 + roll(255));
        read_all(&r, NULL, paper.text, 0, NULL);
        CHECK(simon_state() >= 0);
    }
}

int main(int argc, char **argv)
{
    int games = argc > 1 ? atoi(argv[1]) : 100;
    op_move_t m = move_of("e2e4");
    char text[SIMON_MOVE_TEXT_MAX];

    if (argc > 2) dice = (uint32_t)strtoul(argv[2], NULL, 10) * 2 + 1;
    CHECK(simon_move_text(&m, text, sizeof text) == SIMON_E_STATE);
    CHECK(simon_move_from_text("e4", &m) == SIMON_E_STATE);
    CHECK(simon_pgn_write(NULL, put, &paper) == SIMON_E_STATE);
    CHECK(op_engine_init(arena, sizeof arena) == SIMON_OK);

    examples_of_moves();
    examples_of_games();
    examples_of_time_controls();
    examples_of_reading();
    while_thinking();
    for (int i = 0; i < games; i++) random_game(i);
    damaged(games * 20);
    printf("pgn: ok; %d games, %ld half-moves, the longest %ld, %ld moves written twice, "
           "%ld games longer than the engine keeps\n",
           games, seen.moves, seen.longest, seen.texts, seen.cut);
    return 0;
}
