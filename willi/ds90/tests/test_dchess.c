/*
 * test_dchess.c -- host unit tests for dchess (run by tests/run.sh; never on the DS90).
 *
 * The engine is the port's C (port/src, -DDNIX, so u64 is 32 bits as on D-NIX); the terminal is
 * memory: get_byte() reads a script, flush() appends to a capture buffer. Each test prints one
 * line, "ok" or "FAIL" with what differed; the exit status is the number of failures.
 *
 *   test_dchess          the tests
 *   test_dchess emit DIR the streams regis.py also writes, for run.sh to compare byte by byte
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "search.h"
#include "regis.h"
#include "san.h"
#include "game.h"

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static int failures;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok)
        failures++;
}

/* --- the memory terminal ------------------------------------------------------------------ */

static char cap[1 << 20];
static int ncap;
static const char *script;

static void cap_flush(const char *p, int n)
{
    if (ncap + n < (int)sizeof cap) {
        memcpy(cap + ncap, p, (unsigned)n);
        ncap += n;
    }
}

static int script_byte(void)
{
    return *script ? (unsigned char)*script++ : -1;
}

static Out out;

static void reset_capture(void)
{
    ncap = 0;
    out.n = 0;
    out.flush = cap_flush;
}

static int contains(const char *needle)
{
    int k = (int)strlen(needle), i;
    for (i = 0; i + k <= ncap; i++)
        if (memcmp(cap + i, needle, (unsigned)k) == 0)
            return 1;
    return 0;
}

/* --- the streams regis.py also writes ------------------------------------------------------- */

static Board b;

static void write_file(const char *dir, const char *name)
{
    char path[512];
    FILE *f;
    sprintf(path, "%s/%s", dir, name);
    f = fopen(path, "wb");
    if (!f) {
        perror(path);
        exit(2);
    }
    fwrite(cap, 1, (unsigned)ncap, f);
    fclose(f);
}

/* the update for move uci on fen, as play() makes it (no previous marks) */
static void emit_move(const char *dir, const char *name, const char *fen, const char *uci)
{
    char after[64];
    u32 m;
    set_fen(&b, fen);
    m = parse_move(&b, uci);
    if (!m) {
        fprintf(stderr, "emit: %s is not legal in %s\n", uci, fen);
        exit(2);
    }
    make_move(&b, m);
    board_letters(&b, after);
    reset_capture();
    rg_move(&out, after, RANK_OF(M_FROM(m)) * 8 + FILE_OF(M_FROM(m)),
            RANK_OF(M_TO(m)) * 8 + FILE_OF(M_TO(m)), (M_FLAGS(m) & F_CASTLE) != 0,
            (M_FLAGS(m) & F_EP) != 0, -1, -1);
    out_flush(&out);
    write_file(dir, name);
}

static void emit(const char *dir)
{
    char shown[64];
    reset_capture();
    rg_load(&out);
    out_flush(&out);
    write_file(dir, "load.rg");
    set_fen(&b, START_FEN);
    board_letters(&b, shown);
    reset_capture();
    rg_full(&out, shown);
    out_flush(&out);
    write_file(dir, "full.rg");
    emit_move(dir, "move-e2e4.rg", START_FEN, "e2e4");
    emit_move(dir, "move-e7e5.rg", "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1", "e7e5");
    emit_move(dir, "move-castle-k.rg", "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1");
    emit_move(dir, "move-castle-q.rg", "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8");
    emit_move(dir, "move-ep.rg", "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6");
    emit_move(dir, "move-ep-black.rg", "4k3/8/8/8/3pP3/8/8/4K3 b - e3 0 1", "d4e3");
    emit_move(dir, "move-promo.rg", "4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8q");
    emit_move(dir, "move-capture.rg", "rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 2", "e4d5");
}

/* --- tests ------------------------------------------------------------------------------------ */

static void test_report(void)
{
    Report r;
    const char *a = "a[303,202]\r", *c = "[303,202]\ra", *d = "\r[64,96]\r", *p;
    int done = 0;
    report_init(&r);
    for (p = a; *p; p++)
        done = report_feed(&r, *p);
    check(done && r.key == 'a' && r.x == 303 && r.y == 202, "report: key first (19200 order)");
    report_init(&r);
    for (p = c; *p; p++)
        done = report_feed(&r, *p);
    check(done && r.key == 'a' && r.x == 303 && r.y == 202, "report: key after the CR (the order at 9600)");
    report_init(&r);
    for (p = d; *p; p++)
        done = report_feed(&r, *p);
    check(done && r.key == '\r' && r.x == 64 && r.y == 96, "report: Return as the key");
    report_init(&r);
    done = 0;
    for (p = "[303,202]"; *p; p++)
        done |= report_feed(&r, *p);
    check(!done, "report: not complete before CR and key");
    report_init(&r);
    for (p = "a[303,202]\r"; *p; p++)
        done = report_feed(&r, *p | 0x80);
    check(done && r.key == 'a' && r.x == 303, "report: parity bit stripped");
    report_init(&r);
    for (p = "\033[241~[437,320]\r"; *p; p++)
        done = report_feed(&r, *p);
    check(done && r.key == KEY_LEFT && r.x == 437 && r.y == 320, "report: the left mouse button (ESC[241~ first)");
    report_init(&r);
    for (p = "\033[245~[16,48]\r"; *p; p++)
        done = report_feed(&r, *p);
    check(done && r.key == KEY_RIGHT && r.x == 16 && r.y == 48, "report: the right mouse button");
}

static void test_geometry(void)
{
    int sq, ok = 1;
    for (sq = 0; sq < 64; sq++) {
        int x = BOARD_X + (sq % 8) * SQ_W, y = BOARD_Y + (7 - sq / 8) * SQ_H;
        ok &= rg_square_at(x, y) == sq && rg_square_at(x + SQ_W - 1, y + SQ_H - 1) == sq
            && rg_square_at(x + SQ_W / 2, y + SQ_H / 2) == sq;
    }
    check(ok, "geometry: every pixel corner and centre maps to its square");
    check(rg_square_at(BOARD_X - 1, 200) < 0 && rg_square_at(300, BOARD_Y + 8 * SQ_H) < 0
          && rg_square_at(BOARD_X + 8 * SQ_W, 100) < 0 && rg_square_at(100, BOARD_Y - 1) < 0,
          "geometry: outside the board is -1");
}

static void san_case(const char *fen, const char *uci, const char *want)
{
    char got[16], what[120];
    u32 m;
    set_fen(&b, fen);
    m = parse_move(&b, uci);
    got[0] = 0;
    if (m)
        san_of(&b, m, got);
    sprintf(what, "san: %s in %s is %s (got %s)", uci, fen, want, got);
    check(m && strcmp(got, want) == 0, what);
}

static void test_san(void)
{
    static const char *const fens[] = {
        START_FEN,
        "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",    /* "Kiwipete" */
        "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
        "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
        "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
        "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1"
    };
    u32 moves[MAX_MOVES];
    char name[16], what[160];
    int i, k, n, ok;
    san_case(START_FEN, "g1f3", "Nf3");
    san_case(START_FEN, "e2e4", "e4");
    san_case("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1", "O-O");
    san_case("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8", "O-O-O");
    san_case("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6", "exd6");
    san_case("4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8q", "a8=Q+");
    san_case("4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8n", "a8=N");
    san_case("rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2", "d8h4", "Qh4#");
    /* disambiguation: knights on b1 and f3 both reach d2 (file); rooks on a1 and a5 both reach
     * a3 (rank); queens on a1, a3 and c1 all reach b2 (a1 needs both) */
    san_case("4k3/8/8/8/8/5N2/8/1N2K3 w - - 0 1", "b1d2", "Nbd2");
    san_case("4k3/8/8/R7/8/8/8/R3K3 w - - 0 1", "a1a3", "R1a3");
    san_case("8/8/8/7k/8/Q7/8/Q1Q1K3 w - - 0 1", "a1b2", "Qa1b2");
    /* every legal move of six positions: SAN and UCI both parse back to the same move */
    ok = 1;
    for (i = 0; i < 6; i++) {
        set_fen(&b, fens[i]);
        n = gen_legal(&b, moves);
        for (k = 0; k < n; k++) {
            san_of(&b, moves[k], name);
            if (parse_move(&b, name) != moves[k]) {
                sprintf(what, "san: %s does not parse back in %s", name, fens[i]);
                check(0, what);
                ok = 0;
            }
            move_to_uci(moves[k], name);
            if (parse_move(&b, name) != moves[k])
                ok = 0;
        }
    }
    check(ok, "san: every legal move of six positions parses back, as SAN and as UCI");
    set_fen(&b, START_FEN);
    check(parse_move(&b, "e2e5") == 0 && parse_move(&b, "Ke2") == 0 && parse_move(&b, "") == 0
          && parse_move(&b, "hello") == 0, "san: illegal input is refused");
    set_fen(&b, "4k3/P7/8/8/8/8/8/4K3 w - - 0 1");
    check(M_PROMO(parse_move(&b, "a7a8")) == QUEEN, "san: a7a8 promotes to a queen");
    set_fen(&b, "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1");
    check(parse_move(&b, "0-0") != 0 && parse_move(&b, "O-O-O") != 0, "san: 0-0 and O-O-O accepted");
}

static Game g;

static void feed(const char *s)
{
    while (*s)
        game_input(&g, (unsigned char)*s++);
}

static int shown_matches_board(void)
{
    char now[64];
    board_letters(&g.b, now);
    return memcmp(now, g.shown, 64) == 0;
}

static void test_game(void)
{
    char what[120];
    int before;

    /* engine Black at depth 2: the player's e4, the engine's reply, an undo */
    reset_capture();
    game_init(&g, &out, script_byte, BLACK, 0, 2);
    game_start(&g);
    check(contains("L(A1\"CHESS\")") && contains("S(E)"), "game: the alphabet and the full board at the start");
    check(g.nply == 0 && !g.over, "game: the engine waits for White");
    reset_capture();
    feed("e2e4\r");
    check(g.nply == 2 && strcmp(g.san[0], "e4") == 0 && shown_matches_board(),
          "game: e2e4, then the engine's reply; the terminal's board is the engine's");
    sprintf(what, "game: the move list shows move 1 (\"  1. e4       %s\")", g.san[1]);
    {
        char line[40];
        sprintf(line, "T\"  1. e4       %s\"", g.san[1]);
        check(contains(line), what);
    }
    check(!contains("S(E)"), "game: a move does not redraw the whole board");
    check(g.mark_from >= 0 && g.shown[g.mark_to] != 0, "game: the engine's move is marked");
    reset_capture();
    feed("undo\r");
    check(g.nply == 0 && g.mark_from == -1 && shown_matches_board(), "game: undo takes back both moves");
    check(ncap < 2000, "game: an undo redraws only the squares that changed");

    /* typing: backspace, ^U, cursor keys swallowed */
    reset_capture();
    feed("e2e5\x7f" "4\r");
    check(g.nply == 2 && strcmp(g.san[0], "e4") == 0, "game: backspace edits the line");
    feed("Nf\x15" "d7d5\r");
    check(g.nply == 2, "game: ^U clears the line, d7d5 (Black's) is refused");
    check(contains("Not a legal move here: d7d5"), "game: an illegal move is reported");
    feed("\033[A\033OB" "Nf3\r");
    check(g.nply == 4 && strcmp(g.san[2], "Nf3") == 0, "game: cursor keys are swallowed, Nf3 played");
    feed("help\r");
    check(contains("Moves: e2e4"), "game: help");
    feed("new\r");
    check(g.nply == 0 && shown_matches_board(), "game: new");
    check(g.prompt_col == 38 && contains("White to move. Your move"), "game: new ends with the prompt");
    reset_capture();
    feed("e");
    {
        char what[80];
        sprintf(what, "key: a typed character is %d bytes, its own cell only (<= 40)", ncap);
        check(ncap <= 40 && contains("P[358,12]T\"e\""), what);
    }
    reset_capture();
    feed("\x7f");
    check(ncap <= 50 && contains("P[358,10]F(") && g.len == 0, "key: a backspace erases its cell only");
    feed("Nf3\r");
    check(g.nply == 2 && strcmp(g.san[0], "Nf3") == 0, "key: a move typed cell by cell is played");
    reset_capture();
    feed("xx\r");
    check(g.prompt_col == -1, "key: after a message the line is not the prompt");
    reset_capture();
    feed("e");
    check(contains("Your move (or 'help'): e"), "key: the first key after a message redraws the prompt");

    /* two players: Fool's mate */
    reset_capture();
    game_init(&g, &out, script_byte, -1, 0, 2);
    game_start(&g);
    feed("f3\re5\rg4\rQh4\r");
    check(g.nply == 4 && g.over && strcmp(game_result(&g), "Checkmate. 0-1") == 0
          && strcmp(g.san[3], "Qh4#") == 0, "game: Fool's mate, two players: Checkmate. 0-1");
    before = g.nply;
    feed("a3\r");
    check(g.nply == before, "game: no move after the end");
    feed("undo\r");
    check(g.nply == 3 && !g.over, "game: undo after mate, one ply with two players");

    /* swap: the engine takes the side to move */
    feed("swap\r");
    check(g.nply == 4 && g.engine_side == BLACK, "game: swap, the engine (Black) moves at once");

    /* pointing: '.', then reports for e2 and e4 in both orders */
    reset_capture();
    game_init(&g, &out, script_byte, -1, 0, 2);
    game_start(&g);
    reset_capture();
    feed(".\r");
    check(g.pointing == 1 && contains("R(P(I))"), "game: '.' asks the terminal for the input cursor");
    feed(" [286,360]\r");           /* e2's centre: x 16+4*60+30, y 48+6*48+24; Space first */
    check(g.pointing == 2 && g.pick_from == 12, "game: the from-square picked (key, then position)");
    feed("[286,264]\r ");           /* e4's centre, the key after the CR */
    check(g.nply == 1 && strcmp(g.san[0], "e4") == 0, "game: the to-square picked, e4 played");
    feed(".\r[286,360]\rq");         /* 'q' cancels */
    check(g.pointing == 0 && g.nply == 1, "game: another key cancels pointing");

    /* a visitor walks away: idle resets, ^L and 'redraw', kiosk 'quit' */
    reset_capture();
    game_init(&g, &out, script_byte, BLACK, 0, 2);
    game_start(&g);
    reset_capture();
    for (before = 0; before < 400 * TICKS; before++)
        game_tick(&g);
    check(g.nply == 0 && ncap == 0, "idle: an untouched new game is left alone (no bytes)");
    feed("e2e4\r");
    reset_capture();
    for (before = 0; before < 300 * TICKS - 1; before++)
        game_tick(&g);
    check(g.nply == 2 && ncap == 0, "idle: 299 s without a key keep the game");
    game_tick(&g);
    check(g.nply == 0 && contains("L(A1\"CHESS\")") && contains("S(E)") && shown_matches_board(),
          "idle: after 300 s a new game, the alphabet loaded again");
    feed("e2e4\r");
    feed("swap\r");
    reset_capture();
    feed("\x0c");
    check(g.nply == 3 && contains("L(A1\"CHESS\")") && contains("S(E)") && contains("T\"  1. e4"),
          "redraw: ^L sends the alphabet, the board and the move list again");
    reset_capture();
    feed("redraw\r");
    check(g.nply == 3 && contains("S(E)"), "redraw: the command 'redraw' does the same");
    for (before = 0; before < 300 * TICKS; before++)
        game_tick(&g);
    check(g.nply == 0 && g.engine_side == BLACK, "idle: the reset also ends a 'swap'");
    reset_capture();
    game_init(&g, &out, script_byte, -1, 0, 2);
    game_start(&g);
    feed("f3\re5\rg4\rQh4\r");
    check(g.over && contains("A new game in 60 s"), "over: the result says when the next game starts");
    for (before = 0; before < 60 * TICKS - 1; before++)
        game_tick(&g);
    check(g.nply == 4, "over: a finished game stays 59 s");
    game_tick(&g);
    check(g.nply == 0 && !g.over, "over: after 60 s a new game");
    g.kiosk = 1;
    feed("e4\rquit\r");
    check(!g.quit && g.nply == 0, "kiosk: 'quit' starts a new game and does not end the program");
    g.kiosk = 0;
    feed("quit\r");
    check(g.quit, "quit: ends the program outside the kiosk");

    /* hybrid input: one-shot graphics input armed while waiting; keys come back as
     * reports, in either order, clicks as ESC[24n~ before the position */
    reset_capture();
    game_init(&g, &out, script_byte, BLACK, 0, 1);
    g.hybrid = 1;
    game_start(&g);
    reset_capture();
    game_ready(&g);
    check(g.armed && contains("P[286,360]R(P(I))"), "hybrid: armed at e2's centre");
    reset_capture();
    feed("e[286,360]\r");
    check(!g.armed && g.len == 1 && contains("T\"e\""), "hybrid: a key report is typed text, its cell drawn");
    game_ready(&g);
    check(!g.armed, "hybrid: not armed again while keys may follow quickly");
    reset_capture();
    feed("2");
    check(!g.armed && g.len == 2 && contains("T\"2\""), "hybrid: a key typed quickly is a plain key, drawn at once");
    feed("\x7f");
    game_ready(&g);
    check(!g.armed && g.len == 1, "hybrid: DEL typed quickly edits the line, still not armed");
    game_tick(&g);
    reset_capture();
    game_ready(&g);
    {
        char what[80];
        sprintf(what, "hybrid: after a tick without a key armed again, %d bytes (<= 30)", ncap);
        check(g.armed && ncap <= 30 && contains("P[286,360]R(P(I))"), what);
    }
    feed("[286,360]\r2");          /* the key after the CR (seen on the firmware at 9600) */
    game_tick(&g);
    game_ready(&g);
    feed("x[286,360]\r");
    game_tick(&g);
    game_ready(&g);
    feed("\x7f[286,360]\r");
    check(g.len == 2 && strcmp(g.line, "e2") == 0, "hybrid: key after CR, and DEL reported, edit the line");
    game_tick(&g);
    game_ready(&g);
    feed("e[286,360]\r");
    game_tick(&g);
    game_ready(&g);
    feed("4[286,360]\r");
    game_tick(&g);
    game_ready(&g);
    feed("[286,360]\r\r");        /* Return, after the CR */
    check(g.nply == 2 && strcmp(g.san[0], "e4") == 0, "hybrid: e2e4 typed as reports, the engine replied");
    /* clicks: d2 then d4 */
    game_tick(&g);
    game_ready(&g);
    feed("\033[241~[226,360]\r");
    check(g.pick_from == 11, "hybrid: a left click on d2 picks the pawn");
    game_tick(&g);
    game_ready(&g);
    feed("\033[245~[226,264]\r");
    check(g.pick_from == -1 && g.nply == 2, "hybrid: the right button drops the pick");
    game_tick(&g);
    game_ready(&g);
    feed("\033[241~[226,360]\r");
    game_tick(&g);
    game_ready(&g);
    feed("\033[241~[200,250]\r");  /* d4 (x 196-255, y 240-287) */
    check(g.nply == 4 && strcmp(g.san[2], "d4") == 0 && g.cx == 200 && g.cy == 250,
          "hybrid: two clicks play d4; the cursor stays where it was");
    reset_capture();
    game_ready(&g);
    check(contains("P[200,250]R(P(I))"), "hybrid: re-armed where the cursor was");
    game_tick(&g);
    game_ready(&g);
    feed("\033[241~[46,264]\r");   /* a4: empty */
    check(g.pick_from == -1 && contains("Click one of your pieces"), "hybrid: a click on an empty square says what to do");
    /* typed on a line without graphics input (a socket): keys only, the last after a second */
    game_tick(&g);
    game_ready(&g);
    feed("g1f3\r");
    game_tick(&g);
    check(g.nply == 6 && strcmp(g.san[4], "Nf3") == 0, "hybrid: plain typing (no reports) still plays");
    /* the idle reset waits for a key; a finished game gives way to any key */
    game_ready(&g);
    reset_capture();
    for (before = 0; before < 300 * TICKS; before++)
        game_tick(&g);
    check(g.reset_due && ncap == 0 && g.nply == 6, "hybrid: no output while armed; the reset is due");
    feed("q[10,10]\r");
    check(g.nply == 0 && contains("S(E)") && !g.reset_due, "hybrid: the next key brings the new game");
    reset_capture();
    game_init(&g, &out, script_byte, -1, 0, 1);
    g.hybrid = 1;
    game_start(&g);
    feed("f3\re5\rg4\rQh4\r");     /* typed plainly before any arming */
    check(g.over && contains("Any key or click: a new game."), "hybrid: the result invites a key or click");
    game_tick(&g);
    game_ready(&g);
    feed("\033[241~[300,200]\r");
    check(g.nply == 0 && !g.over, "hybrid: a click after the end starts a new game");

    /* the DS90 gate's scripted game (scripts/s28), two players: en passant, a promotion with
     * capture and check, castling; then 'new' and Scholar's mate */
    reset_capture();
    game_init(&g, &out, script_byte, -1, 0, 2);
    game_start(&g);
    feed("e2e4\ra6\re5\rd5\rexd6\rNf6\rd6c7\rNc6\rc7d8\rKxd8\rNf3\rBg4\rf1c4\re6\rO-O\r");
    check(g.nply == 15 && strcmp(g.san[4], "exd6") == 0 && (M_FLAGS(g.moves[4]) & F_EP)
          && strcmp(g.san[8], "cxd8=Q+") == 0 && strcmp(g.san[14], "O-O") == 0 && shown_matches_board(),
          "gate game: exd6 e.p., cxd8=Q+, O-O as typed");
    feed("new\re4\re5\rBc4\rNc6\rQh5\rNf6\rQxf7\r");
    check(g.over && strcmp(g.san[6], "Qxf7#") == 0 && strcmp(game_result(&g), "Checkmate. 1-0") == 0,
          "gate game: Scholar's mate after 'new'");

    /* a game to the end, the engine against itself at depth 1, records the moves it shows */
    reset_capture();
    game_init(&g, &out, script_byte, WHITE, 0, 1);
    game_start(&g);
    {
        int guard = 0;
        while (!g.over && g.nply < 300 && guard++ < 400) {
            g.engine_side = g.b.side;
            game_engine_move(&g);
        }
        check(g.over || g.nply >= 300, "game: self-play at depth 1 ends or reaches 300 plies");
        check(shown_matches_board(), "game: after a long game the terminal's board is the engine's");
        sprintf(what, "game: self-play %d plies, %s", g.nply, *game_result(&g) ? game_result(&g) : "unfinished");
        check(1, what);
    }
}

static void test_sizes(void)
{
    char after[64];
    u32 m;
    int n;
    set_fen(&b, START_FEN);
    m = parse_move(&b, "g1f3");
    make_move(&b, m);
    board_letters(&b, after);
    reset_capture();
    rg_move(&out, after, 6, 21, 0, 0, 52, 36);
    out_flush(&out);
    n = ncap;
    {
        char what[80];
        sprintf(what, "size: a move with the previous marks cleared is %d bytes (<= 400)", n);
        check(n <= 400, what);
    }
    reset_capture();
    rg_status(&out, "White to move. Your move (e2e4, Nf3; '.' points; 'help'): e2e4");
    out_flush(&out);
    check(ncap <= 160, "size: a status line is at most 160 bytes");
    reset_capture();
    rg_panel_line(&out, 3, "  4. Bxc6     dxc6");
    out_flush(&out);
    check(ncap <= 100, "size: a move-list line is at most 100 bytes");
}

int main(int argc, char **argv)
{
    init_tables();
    eval_init();
    search_init();
    if (argc == 3 && strcmp(argv[1], "emit") == 0) {
        emit(argv[2]);
        return 0;
    }
    test_report();
    test_geometry();
    test_san();
    test_sizes();
    test_game();
    printf("%d failure%s\n", failures, failures == 1 ? "" : "s");
    return failures;
}
