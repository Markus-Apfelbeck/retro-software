/*
 * game.c -- CalcSim Chess with a drawn board of 640 x 480 in 16 colours, for the 68000 family's machines
 * that can show one (x68000/, falcon/): the game, its commands and its board, the same source for every
 * machine. A machine adds its screen (view.h), its system calls (machine.h, sys.c) and its build.py. The
 * program is the Amiga 500's (amiga/a500.c, release 2026.9) with a larger board.
 *
 * The engine is the tree's own (c/) in the light profile with five defaults of this program, set in main():
 * Willi II.4 light, as on the Amiga 500. With the same 256 KB table it searches the same nodes there, here
 * and on a host: "bench" and "benchnodes" print the signatures of tests/signatures.json on every machine.
 *
 *   chess                      a game on the drawn board, by mouse or by the commands below, typed on the
 *                              board's bottom line
 *   chess board [-t SECS] [-d DEPTH] [-c white|black|none] [-H KB]
 *                              the same with settings (default 15 s a move, the engine Black)
 *   chess play [the same]      the same game with a printed board
 *   chess bench D [HashKB=N]   the bench positions to depth D (tests/signatures.json):
 *                              "bench total dD nodes N signature S", then the searches' time
 *   chess benchnodes N [HashKB=N]  the same, each position stopped after N nodes ("nN")
 *   chess nps SECS [HashKB=N]  one search of the start position for SECS seconds
 *
 * In a game, one command a line:
 *   e2e4, e7e8q ...   the player's move (coordinates, the promotion piece as a letter); the
 *                     engine replies when it is its turn
 *   go                the engine takes the side to move and moves
 *   new               a new game, the engine Black
 *   fen FEN           the position FEN, the engine the side not to move (unless it plays
 *                     neither side: then neither)
 *   engine C          the engine plays white, black or none (two players); it moves at once
 *                     if it is to move
 *   time S, depth D   seconds a move (depth 0), or a fixed depth
 *   position          the position as FEN
 *   board, quit
 *
 * The mailbox. A driver that reads the machine's RAM from outside and types at its keyboard can play this
 * program without reading its screen: the game's state is kept in one record whose first eight bytes are
 * "WILLIMBX" (assembled at run time, so that the string is nowhere else in the program) and whose seq
 * changes last, after everything else of a change has been written and printed:
 *
 *   0  magic "WILLIMBX"        20 ply (u16, plies played)    36 lines (u32, commands read)
 *   8  version (u16, 1)        22 score (s16, centipawns, the engine's view)
 *  10  seq (u16)               24 nodes (u32)                40 fen (88 bytes, NUL-terminated)
 *  12  state (u8): 0 start, 1 thinking, 2 the player's turn, 3 game over, 4 a result line of
 *      bench or nps in fen, 5 the program has ended (the record stays where it was)
 *  13  engine (u8): 0 White, 1 Black, 2 neither      28 ms (u32, the search's time)
 *  14  move (6 bytes): the engine's last move, UCI    32 depth (u8)
 *  33  result (u8): 0 none, 1 1-0, 2 0-1, 3 1/2-1/2   34 reason (u8): 1 mate, 2 stalemate,
 *      3 fifty moves, 4 threefold repetition, 5 insufficient material
 *  35  input (u8): the last command 0 done, 1 an illegal move, 2 not understood
 * 128  stamp (u32): the program's start on the machine's clock: a record left by an earlier run is older
 * 132  "WEND"
 * All numbers big-endian, as the 68000 stores them.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include "board.h"
#include "movegen.h"
#include "perft.h"
#include "search.h"
#include "eval.h"
#include "tt.h"
#include "view.h"
#include "machine.h"

int asm68k_layout_ok(void);

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
#define MAX_GAME (MAX_HIST - MAX_PLY - 8)  /* plies a game may have: the search's history must fit */

/* The bench positions and signature of uci/main.c (and tests/m68k/identity.c), so that the
 * numbers of tests/signatures.json judge this program too. */
static const char *const bench_fens[] = {
    START_FEN,
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
    "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10",
    "r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4",
    "r2q1rk1/ppp2ppp/2n1bn2/2bpp3/4P3/2PP1NN1/PP2BPPP/R1BQ1RK1 w - - 0 9",
    "8/8/4k3/3p4/3P4/4K3/8/8 w - - 0 1",
    "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1",
    0
};

/* One board, as every program of the tree has one (the 512 KB machines). */
static Board board;

/* ---- time ---- */

static struct timeval t0;

static long now_ms(void)
{
    struct timeval t;
    gettimeofday(&t, NULL);
    return (t.tv_sec - t0.tv_sec) * 1000L + (t.tv_usec - t0.tv_usec) / 1000L;
}

/* nodes a second from nodes and milliseconds, in integers (no floating point on the 68000) */
static unsigned long per_second(unsigned long nodes, long ms)
{
    if (ms <= 0)
        return 0;
    return nodes / (unsigned long)ms * 1000ul + nodes % (unsigned long)ms * 1000ul / (unsigned long)ms;
}

/* Small letters in the first N characters of S: arguments, commands and moves count the same in capitals, which a machine's
 * CAPS key makes the usual case. */
static void small_letters(char *s, size_t n)
{
    for (; n && *s; n--, s++)
        if (*s >= 'A' && *s <= 'Z')
            *s = (char)(*s - 'A' + 'a');
}

/* "HashKB=N" among the arguments: the table's size for bench and nps */
static void table_from_args(int argc, char **argv, int from)
{
    int i;
    for (i = from; i < argc; i++)
        if (strncmp(argv[i], "hashkb=", 7) == 0 && atol(argv[i] + 7) >= 32)
            tt_init_kb(atol(argv[i] + 7));
}

/* ---- the mailbox ---- */

#define ST_START 0
#define ST_THINKING 1
#define ST_PLAYER 2
#define ST_OVER 3
#define ST_REPORT 4                   /* bench, nps: the result line is in fen */
#define ST_EXITED 5                   /* the program has ended; the memory is the system's again */

typedef struct {
    char magic[8];
    unsigned short version, seq;
    unsigned char state, engine;
    char move[6];
    unsigned short ply;
    short score;
    unsigned long nodes, ms;
    unsigned char depth, result, reason, input;
    unsigned long lines;
    char fen[88];
    unsigned long stamp;
    char end[4];
} Mailbox;

static Mailbox mb;

static void mb_init(void)
{
    static const char tag[] = "XBMILLIW";  /* the magic backwards */
    int i;
    memset(&mb, 0, sizeof mb);
    for (i = 0; i < 8; i++)
        mb.magic[i] = tag[7 - i];
    mb.version = 1;
    mb.stamp = machine_start_stamp();
    memcpy(mb.end, "WEND", 4);
}

/* A result line of bench or nps: printed, and kept in the mailbox (state 4, the line in
 * fen) for a driver that does not read the screen. */
static void report(const char *line)
{
    size_t n = strlen(line);
    printf("%s\n", line);
    if (n > sizeof mb.fen - 1)
        n = sizeof mb.fen - 1;
    memset(mb.fen, 0, sizeof mb.fen);
    memcpy(mb.fen, line, n);
    mb.state = ST_REPORT;
    mb.lines++;
    mb.seq++;
}

/* ---- bench, nps ---- */

/* The bench positions to depth D, or (depth 0) each until it has spent max_nodes nodes: as uci/main.c's
 * bench and benchnodes, whose signatures (tests/signatures.json) the program must reproduce. */
static int cmd_bench(int depth, u64 max_nodes)
{
    char line[120], tag[24];
    SearchLimits lim;
    SearchResult res;
    u64 total = 0;
    u32 sig = 0;
    long ms = 0, t;
    char num[24];
    int i;

    memset(&lim, 0, sizeof lim);
    lim.max_depth = depth;
    lim.max_nodes = max_nodes;
    lim.quiet = 1;
    if (max_nodes) {
        tag[0] = 'n';
        u64_to_str(max_nodes, tag + 1);
    } else
        sprintf(tag, "d%d", depth);
    for (i = 0; bench_fens[i]; i++) {
        set_fen(&board, bench_fens[i]);
        search_clear();
        t = now_ms();
        think(&board, &lim, &res);
        ms += now_ms() - t;
        total += res.nodes;
        sig = sig * 31u + (u32)res.nodes;
        sig = sig * 31u + res.best;
        sig = sig * 31u + (u32)res.score;
    }
    u64_to_str(total, num);
    sprintf(line, "bench total %s nodes %s signature %08lx", tag, num, (unsigned long)sig);
    sprintf(line + strlen(line), " search %ld ms %lu nodes/s", ms, per_second((unsigned long)total, ms));
    report(line);
    return 0;
}

static int cmd_nps(long seconds)
{
    char line[160];
    SearchLimits lim;
    SearchResult res;
    char mv[6], num[24];
    long t;

    memset(&lim, 0, sizeof lim);
    lim.movetime_ms = seconds * 1000L;
    lim.quiet = 1;
    set_fen(&board, START_FEN);
    search_clear();
    t = now_ms();
    think(&board, &lim, &res);
    t = now_ms() - t;
    move_to_uci(res.best, mv);
    u64_to_str(res.nodes, num);
    sprintf(line, "nps %ld s: nodes %s depth %d best %s time %ld ms %lu nodes/s", seconds,
            num, res.depth, mv, t, per_second((unsigned long)res.nodes, t));
    report(line);
    return 0;
}

/* ---- the game ---- */


#define COLUMNS 78                     /* of a console of 80 or more */

static int engine_side = BLACK;        /* WHITE, BLACK, or 2: neither */
static long move_ms = 15000;
static int fixed_depth = 0;
static int over = 0;

/* What the drawn board shows besides the position. */
static int drawn = 0;                  /* the board is drawn (view.c), not printed */
static char note[100];                 /* an answer to a command, on the bottom line until the next key or click */
static char recent[2 * VIEW_ROWS][6];  /* the last moves; move n of the game stands at n % (2 * VIEW_ROWS) */
static int moves_made;
static int black_began;                /* the position set up had Black to move */
static long used_ms[2], turn_began;    /* White's and Black's thinking time; since when the player has the move */

/* An answer of one line: printed, or on the drawn board's bottom line. */
static void say(const char *text)
{
    if (drawn) {
        size_t n = strlen(text);
        if (n > sizeof note - 1)
            n = sizeof note - 1;
        memcpy(note, text, n);
        note[n] = 0;
    } else
        printf("%s\n", text);
}

static void play_move(u32 m, long ms)
{
    char mv[6];
    move_to_uci(m, mv);
    strcpy(recent[moves_made++ % (2 * VIEW_ROWS)], mv);
    used_ms[board.side] += ms;
    make_move(&board, m);
    turn_began = now_ms();
}

static void mb_publish(void)
{
    char fen[100];
    get_fen(&board, fen);
    memset(mb.fen, 0, sizeof mb.fen);
    memcpy(mb.fen, fen, strlen(fen) < sizeof mb.fen ? strlen(fen) : sizeof mb.fen - 1);
    mb.ply = (unsigned short)board.ply;
    mb.engine = (unsigned char)engine_side;
    mb.seq++;                           /* last: a reader that sees it sees the rest */
}


/* Threefold repetition (FIDE 9.2.3): the position now and two more since the last
 * irreversible move, counted as uci.c's "state" counts them: an en-passant square belongs to a
 * position's key only where a capture there is possible (the engine's own key carries it after
 * every double step). Within the window no pawn moves, so the pawns on the board now tell. */
static void fide_key(const Board *b, u32 klo, u32 khi, int ep, int side, u32 *lo, u32 *hi)
{
    *lo = klo;
    *hi = khi;
    if (ep != NO_SQ) {
        int pawn = MAKE_PIECE(side, PAWN), back = side == WHITE ? -16 : 16;
        if (SQUARES(b)[ep + back - 1] != pawn && SQUARES(b)[ep + back + 1] != pawn) {
            *lo ^= z_ep_lo[FILE_OF(ep)];
            *hi ^= z_ep_hi[FILE_OF(ep)];
        }
    }
}

static int repetitions(const Board *b)
{
    int i, n = 1, stop = b->ply - b->fifty;
    u32 lo, hi, klo, khi;
    if (stop < 0)
        stop = 0;
    fide_key(b, b->key_lo, b->key_hi, b->ep, b->side, &lo, &hi);
    for (i = b->ply - 2; i >= stop; i -= 2) {
        fide_key(b, b->hist[i].key_lo, b->hist[i].key_hi, b->hist[i].ep, b->side, &klo, &khi);
        if (klo == lo && khi == hi)
            n++;
    }
    return n;
}

/* 0, or the reason the game is over (mb.reason), with mb.result set */
static int game_over(Board *b)
{
    u32 moves[MAX_MOVES];
    int n = gen_legal(b, moves);
    if (n == 0) {
        if (in_check(b)) {
            mb.result = b->side == WHITE ? 2 : 1;
            return 1;
        }
        mb.result = 3;
        return 2;
    }
    mb.result = 3;
    if (b->fifty >= 100)
        return 3;
    if (repetitions(b) >= 3)
        return 4;
    if (insufficient_material(b))
        return 5;
    mb.result = 0;
    return 0;
}

static const char *const reason_text[] = {
    "", "checkmate", "stalemate", "fifty moves", "threefold repetition", "insufficient material"
};
static const char *const result_text[] = { "", "1-0", "0-1", "1/2-1/2" };

/*
 * The printed board as one block of text, written by one call: a console call a square took longer than a
 * quick move on the Amiga 500. Black's pieces stand in inverse video (the VT100 sequences ESC[7m and ESC[0m,
 * where the machine's console knows them) as well as in small letters. The text holds 250 characters, and 8
 * more for each marked piece.
 */
static void show_board(void)
{
    char text[24 * 11 + 64 * 8], *o = text;
    int r, f;
    if (drawn)                          /* show_view() draws what has changed */
        return;
    o += sprintf(o, "\n   +-----------------+\n");
    for (r = 7; r >= 0; r--) {
        *o++ = ' ';
        *o++ = (char)('1' + r);
        *o++ = ' ';
        *o++ = '|';
        for (f = 0; f < 8; f++) {
            int p = SQUARES(&board)[SQ(f, r)];
            char c = (char)(p == EMPTY ? ((r + f) & 1 ? ' ' : '.') : " PNBRQK"[KIND(p)]);
            if (p != EMPTY && COLOUR(p) == BLACK)
                o += sprintf(o, MACHINE_INVERSE " %c" MACHINE_NORMAL, c - 'A' + 'a');
            else {
                *o++ = ' ';
                *o++ = c;
            }
        }
        o += sprintf(o, " |\n");
    }
    sprintf(o, "   +-----------------+\n     a b c d e f g h\n");
    fputs(text, stdout);
}

static void prompt(void)
{
    if (drawn)
        return;
    if (over)
        printf("Game over: %s, %s.\n'new' starts a new game.\n", result_text[mb.result],
               reason_text[mb.reason]);
    else
        printf("%s to move. Your move: ", board.side == WHITE ? "White" : "Black");
    fflush(stdout);
}

/* After a move: the end of the game, if it has come. */
static void after_move(void)
{
    int r = game_over(&board);
    if (r) {
        over = 1;
        mb.reason = (unsigned char)r;
    }
}

static void show_view(const char *typed, int selected, int promoting);

static void engine_move(void)
{
    SearchLimits lim;
    SearchResult res;
    char mv[6], num[24], line[100];
    long t;

    mb.state = ST_THINKING;
    mb_publish();
    memset(&lim, 0, sizeof lim);
    lim.quiet = 1;
    if (fixed_depth > 0)
        lim.max_depth = fixed_depth;
    else
        lim.movetime_ms = move_ms;
    if (drawn) {
        say("Willi is thinking.");
        show_view("", NO_SQ, 0);
        note[0] = 0;
    }
    t = now_ms();
    think(&board, &lim, &res);
    t = now_ms() - t;
    if (drawn)
        view_forget_clicks();
    if (!res.best) {                    /* not reached: game_over() saw no legal move first */
        over = 1;
        return;
    }
    move_to_uci(res.best, mv);
    play_move(res.best, t);
    memset(mb.move, 0, sizeof mb.move);
    memcpy(mb.move, mv, strlen(mv));
    mb.score = (short)res.score;
    mb.nodes = (unsigned long)res.nodes;
    mb.ms = (unsigned long)t;
    mb.depth = (unsigned char)res.depth;
    u64_to_str(res.nodes, num);
    show_board();
    sprintf(line, "Willi plays %s (depth %d, score %d, %s nodes, %ld.%02ld s)", mv, res.depth, res.score,
            num, t / 1000, t % 1000 / 10);
    if (strlen(line) > COLUMNS)
        *(strchr(line, '(') - 1) = '\n';  /* the figures on a line of their own */
    if (!drawn)
        printf("%s\n", line);
    after_move();
}

static void new_game(const char *fen, int engine)
{
    char before[100], text[180];
    get_fen(&board, before);
    if (set_fen(&board, fen) != 0) {
        /* a FEN that set_fen() refuses leaves the board undefined: the position before it
         * comes back (without its history, which only the repetition count misses) */
        set_fen(&board, before);
        mb.input = 2;
        sprintf(text, "not a position: %.150s", fen);
        say(text);
        return;
    }
    search_clear();
    engine_side = engine;
    over = 0;
    moves_made = 0;
    black_began = board.side == BLACK;
    used_ms[WHITE] = used_ms[BLACK] = 0;
    turn_began = now_ms();
    mb.result = mb.reason = 0;
    memset(mb.move, 0, sizeof mb.move);
    after_move();
    show_board();
}

/* One command from the player; the engine's reply when it is due. */
static int command(char *line)
{
    char text[200];
    size_t n = strlen(line);
    u32 m;
    while (n && (line[n - 1] == '\n' || line[n - 1] == '\r' || line[n - 1] == ' '))
        line[--n] = 0;
    while (*line == ' ')
        line++;
    small_letters(line, 4);
    if (strncmp(line, "fen ", 4) != 0)      /* a FEN tells White from Black by the letters' case */
        small_letters(line, strlen(line));
    mb.lines++;
    mb.input = 0;
    if (strcmp(line, "quit") == 0)
        return 1;
    if (*line == 0 || strcmp(line, "board") == 0) {
        if (drawn)
            view_redraw();
        show_board();
    } else if (strcmp(line, "position") == 0) {
        char fen[100];
        get_fen(&board, fen);
        if (drawn)
            say(fen);
        else
            printf("position %s\n", fen);
    } else if (strcmp(line, "new") == 0) {
        new_game(START_FEN, BLACK);
    } else if (strncmp(line, "fen ", 4) == 0) {
        /* the engine takes the side not to move: the FEN's second field */
        const char *f = strchr(line + 4, ' ');
        int side = f && f[1] == 'b' ? BLACK : WHITE;
        new_game(line + 4, engine_side == 2 ? 2 : side ^ 1);
    } else if (strncmp(line, "engine ", 7) == 0) {
        engine_side = strcmp(line + 7, "white") == 0 ? WHITE : strcmp(line + 7, "black") == 0 ? BLACK : 2;
        if (!over && board.side == engine_side)
            engine_move();
    } else if (strncmp(line, "time ", 5) == 0 && atol(line + 5) > 0) {
        move_ms = atol(line + 5) * 1000L;
        fixed_depth = 0;
    } else if (strncmp(line, "depth ", 6) == 0 && atoi(line + 6) > 0) {
        fixed_depth = atoi(line + 6);
    } else if (strcmp(line, "go") == 0) {
        if (!over) {
            engine_side = board.side;
            engine_move();
        }
    } else {
        n = strlen(line);
        m = (n >= 4 && n <= 5 && !over) ? parse_uci_move(&board, line) : 0;
        if (!m || board.ply >= MAX_GAME) {
            mb.input = (unsigned char)(n >= 4 && n <= 5 ? 1 : 2);
            sprintf(text, "%.160s: %s", line, mb.input == 1 ? "not a legal move here" : "not understood");
            say(text);
        } else {
            play_move(m, now_ms() - turn_began);
            after_move();
            if (!over && board.side == engine_side)
                engine_move();
            else
                show_board();
        }
    }
    mb.state = over ? ST_OVER : ST_PLAYER;
    mb_publish();
    prompt();
    return 0;
}

/* ---- the drawn board ---- */

/* Hours, minutes and seconds, "0:02:15"; the hours stop at 9. */
static void time_text(char *out, long ms)
{
    static const char form[] = "0:00:00";
    static const int unit[] = { 3600, 0, 600, 60, 0, 10, 1 };
    long s = ms > 0 ? ms / 1000 : 0;
    int i;
    if (s > 9 * 3600L + 3599)
        s = 9 * 3600L + 3599;
    strcpy(out, form);
    for (i = 0; form[i]; i++)
        if (unit[i]) {
            out[i] = (char)('0' + s / unit[i]);
            s %= unit[i];
        }
}

/* The last pairs of moves, White's at the left, the newest on the lowest row; a game that Black began starts
 * with a gap. */
static void move_list(View *v)
{
    int i, n = 2 * ((moves_made + black_began + 1) / 2 - VIEW_ROWS) - black_began;
    for (i = 0; i < VIEW_ROWS; i++, n += 2) {
        const char *white = n >= 0 ? recent[n % (2 * VIEW_ROWS)] : "...";
        const char *black = n + 1 < moves_made ? recent[(n + 1) % (2 * VIEW_ROWS)] : "";
        v->move[i][0] = 0;
        if (n >= -1 && moves_made)
            sprintf(v->move[i], "%s%s%s", white, strlen(white) == 5 ? "" : " ", black);
    }
}

static void bottom_line(char *out, const char *typed)
{
    char text[200];
    const char *from = text;
    size_t n;
    if (note[0])
        sprintf(text, "%s", note);
    else if (over && !typed[0])
        sprintf(text, "%s, %s.", result_text[mb.result], reason_text[mb.reason]);
    else if (strlen(typed) > 5)
        sprintf(text, "%s_", typed);
    else if (mb.move[0] && moves_made && engine_side != 2 && board.side != engine_side)
        sprintf(text, "Willi plays %s.  Your move: %s_", mb.move, typed);
    else
        sprintf(text, "%s to move. Your move: %s_", board.side == WHITE ? "White" : "Black", typed);
    n = strlen(text);
    if (n > VIEW_COLUMNS) {             /* the beginning of an answer, the end of what is being typed */
        if (!note[0])
            from += n - VIEW_COLUMNS;
        n = VIEW_COLUMNS;
    }
    memcpy(out, from, n);
    out[n] = 0;
}

static void show_view(const char *typed, int selected, int promoting)
{
    static View v;
    int i, c;
    for (i = 0; i < 64; i++) {
        int p = SQUARES(&board)[SQ(i & 7, i >> 3)];
        v.piece[i] = (char)(p == EMPTY ? ' ' : (COLOUR(p) == WHITE ? " PNBRQK" : " pnbrqk")[KIND(p)]);
    }
    v.mark[0] = v.mark[1] = -1;
    if (selected != NO_SQ)
        v.mark[0] = 8 * RANK_OF(selected) + FILE_OF(selected);
    else if (moves_made) {
        const char *last = recent[(moves_made - 1) % (2 * VIEW_ROWS)];
        v.mark[0] = 8 * (last[1] - '1') + last[0] - 'a';
        v.mark[1] = 8 * (last[3] - '1') + last[2] - 'a';
    }
    v.choice = !promoting ? 0 : board.side == WHITE ? 'w' : 'b';
    v.flip = engine_side == WHITE;
    for (c = 0; c < 2; c++) {
        v.name[c] = engine_side == 2 ? (c == WHITE ? "White" : "Black") : c == engine_side ? "Willi" : "You";
        time_text(v.time[c], used_ms[c]);
    }
    if (fixed_depth)
        sprintf(v.level, "Depth %d", fixed_depth);
    else
        sprintf(v.level, "%ld s a move", move_ms / 1000);
    move_list(&v);
    bottom_line(v.line, typed);
    view_show(&v);
}

/* The next of the times that the button offers; after a time typed the next longer one, after a depth
 * the first. */
static void next_level(void)
{
    static const int seconds[] = { 5, 15, 30, 60, 180 };
    int i, n = (int)(sizeof seconds / sizeof seconds[0]);
    if (fixed_depth)
        move_ms = 0;
    for (i = 0; i < n && seconds[i] * 1000L <= move_ms; i++)
        ;
    move_ms = seconds[i % n] * 1000L;
    fixed_depth = 0;
}

/* The player's clicks and keys become the lines that command() reads: a piece and its target the move,
 * a promotion after its choice of a piece. A click never plays an illegal move, for command() checks it as
 * it checks a typed one. */
static void board_loop(void)
{
    char typed[100], move[8];
    int n = 0, selected = NO_SQ, promoting = 0, asked = 0;
    typed[0] = 0;
    for (;;) {
        ViewEvent e;
        int again = asked;
        show_view(typed, selected, promoting);
        view_wait(&e);
        if (e.kind == EV_NONE)
            continue;
        note[0] = 0;
        asked = 0;
        if (e.kind == EV_END)
            return;
        if (promoting) {
            int c = e.kind == EV_KEY && e.value >= 'A' && e.value <= 'Z' ? e.value - 'A' + 'a' : e.value;
            promoting = 0;
            selected = NO_SQ;
            if ((e.kind == EV_KEY || e.kind == EV_CHOICE) && strchr("qrbn", c)) {
                move[4] = (char)c;
                move[5] = 0;
                command(move);
            }
        } else if (e.kind == EV_NEW || e.kind == EV_QUIT) {     /* asked once more in a running game */
            selected = NO_SQ;
            if (over || !moves_made || again == e.kind) {
                if (command(strcpy(typed, e.kind == EV_NEW ? "new" : "quit")))
                    return;
            } else {
                asked = e.kind;
                say(e.kind == EV_NEW ? "Click again for a new game." : "Click again to leave the game.");
            }
            typed[n = 0] = 0;
        } else if (e.kind == EV_LEVEL) {
            next_level();
        } else if (e.kind == EV_SQUARE) {
            int sq = SQ(e.value & 7, e.value >> 3), p = SQUARES(&board)[sq];
            int own = !over && p != EMPTY && COLOUR(p) == board.side;
            if (selected == NO_SQ && !own)
                continue;                       /* a click that chooses nothing leaves the typed line alone */
            typed[n = 0] = 0;
            if (over || sq == selected)
                selected = NO_SQ;
            else if (own)
                selected = sq;
            else {
                move[0] = (char)('a' + FILE_OF(selected));
                move[1] = (char)('1' + RANK_OF(selected));
                move[2] = (char)('a' + FILE_OF(sq));
                move[3] = (char)('1' + RANK_OF(sq));
                strcpy(move + 4, "q");
                if (KIND(SQUARES(&board)[selected]) == PAWN && parse_uci_move(&board, move)) {
                    promoting = 1;
                    say("Promote to: click a piece.");
                } else {
                    move[4] = 0;
                    selected = NO_SQ;
                    command(move);
                }
            }
        } else if (e.kind == EV_KEY) {
            selected = NO_SQ;
            if (e.value == 13) {
                n = 0;
                if (command(typed))
                    return;
                typed[0] = 0;
            } else if (e.value == 27)
                typed[n = 0] = 0;
            else if (e.value == 8 || e.value == 127)
                typed[n ? --n : 0] = 0;
            else if (e.value >= ' ' && e.value < 127 && n < (int)sizeof typed - 1) {
                typed[n++] = (char)e.value;
                typed[n] = 0;
            }
        }
    }
}

/* "chess play" and "chess board": the same game and commands, printed or drawn. Without memory for the
 * drawn board's screen the game is printed. */
static int cmd_play(int argc, char **argv)
{
    char line[160];
    int i, engine = BLACK;
    for (i = 2; i < argc; i++) {
        if (strcmp(argv[i], "-t") == 0 && i + 1 < argc)
            move_ms = atol(argv[++i]) * 1000L;
        else if (strcmp(argv[i], "-d") == 0 && i + 1 < argc)
            fixed_depth = atoi(argv[++i]);
        else if (strcmp(argv[i], "-h") == 0 && i + 1 < argc)
            tt_init_kb(atol(argv[++i]));
        else if (strcmp(argv[i], "-c") == 0 && i + 1 < argc) {
            i++;
            engine = strcmp(argv[i], "white") == 0 ? WHITE : strcmp(argv[i], "none") == 0 ? 2 : BLACK;
        }
    }
    drawn = (argc < 2 || strcmp(argv[1], "board") == 0) && view_open();
    if (!drawn)
        printf(MACHINE_PROGRAM ", engine Willi II.4 light\n"
               "White: capital letters. Black: small letters.\n"
               "Moves: e2e4, e7e8q. Also: go, new, fen F, time S, depth D,\n"
               "engine white|black|none, position, board, quit.\n");
    new_game(START_FEN, engine);
    if (engine == WHITE)
        engine_move();
    mb.state = over ? ST_OVER : ST_PLAYER;
    mb_publish();
    if (drawn) {
        if (!moves_made && !over)
            say("Click a piece and its target, or type: e2e4, go, new, time 8, quit.");
        board_loop();
        view_close();
        return 0;
    }
    prompt();
    while (fgets(line, sizeof line, stdin))
        if (command(line))
            break;
    return 0;
}

static int dispatch(int argc, char **argv)
{
    int i;
    for (i = 1; i < argc; i++)
        small_letters(argv[i], strlen(argv[i]));
    if (argc >= 3 && strcmp(argv[1], "bench") == 0) {
        table_from_args(argc, argv, 3);
        return cmd_bench(atoi(argv[2]), 0);
    }
    if (argc >= 3 && strcmp(argv[1], "benchnodes") == 0 && atol(argv[2]) > 0) {
        table_from_args(argc, argv, 3);
        return cmd_bench(0, (u64)atol(argv[2]));
    }
    if (argc >= 3 && strcmp(argv[1], "nps") == 0) {
        table_from_args(argc, argv, 3);
        return cmd_nps(atol(argv[2]));
    }
    if (argc < 2 || strcmp(argv[1], "play") == 0 || strcmp(argv[1], "board") == 0)
        return cmd_play(argc, argv);
    printf("usage: chess [board|play [-t S] [-d D] [-c white|black|none] [-H KB]]\n"
           "       chess bench D | benchnodes N | nps SECS [HashKB=N]\n");
    return 5;
}

/* How far the search's frames may go below main's (search.c, search_stack_floor). A machine gives the
 * program a stack of at least 96 KB (machine.h, MACHINE_STACK); the 24 KB under the floor take the quiescence
 * and the evaluation below the deepest search frame. */
#define SEARCH_STACK (72L * 1024)
#if MACHINE_STACK < 96L * 1024
#error "game.c needs a stack of 96 KB"
#endif

int main(int argc, char **argv)
{
    char here;
    int r;
    search_stack_floor = (char *)((unsigned long)&here - SEARCH_STACK);
    search_stack_low = search_stack_floor - SEARCH_QUIET;
    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {
        fprintf(stderr, "chess: the assembly routines' structure offsets do not match this build\n");
        return 20;
    }
    gettimeofday(&t0, NULL);
    mb_init();
    init_tables();
    eval_init();
    search_init();
    /* Willi II.4 light (21 Dec 2026), the Amiga 500's defaults: against Willi II.2 light in self-play at
     * equal 68000 time and this table +96.8 Elo [+92.4, +101.3] (CHANGELOG.md, Willi II.4 light). */
    search_options.qs_tt = 1;
    search_options.tt_eval = search_options.graded_threats = 1;
    search_options.razoring = 1;
    eval_second_fit = 1;
    eval_use_tuned(1);              /* builds the tables of the second fit */
    r = dispatch(argc, argv);
    mb.state = ST_EXITED;
    mb.seq++;
    return r;
}
