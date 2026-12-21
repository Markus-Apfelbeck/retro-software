/*
 * game.c -- dchess: the game loop (see game.h).
 *
 * What goes to the terminal is kept small, because the line is slow: 9600 baud on the project's
 * exhibit, 19200 on a real DS90-10 and VT340. The costs, measured on an emulated VT340 that runs
 * DEC's firmware: the piece alphabet 1,674 bytes once, a full board
 * 4,023 bytes (4.4 s at 9600), one move 192 bytes (0.2 s). So the board is drawn whole only at
 * the start of a game; after that each move redraws its own squares (rg_move), and an undo the
 * squares that differ (rg_diff). The move list is written a line at a time, and starts a new
 * page after 20 full moves rather than scrolling.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "search.h"
#include "san.h"
#include "game.h"

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static const char piece_letters[] = ".PNBRQK";

void board_letters(const Board *b, char *shown)
{
    int sq;
    for (sq = 0; sq < 64; sq++) {
        int p = SQUARES(b)[SQ(sq % 8, sq / 8)];
        if (p == EMPTY)
            shown[sq] = 0;
        else {
            int c = piece_letters[KIND(p)];
            shown[sq] = (char)(COLOUR(p) == WHITE ? c : c - 'A' + 'a');
        }
    }
}

static int sq64(int s)          /* 0x88 square -> 0..63 */
{
    return RANK_OF(s) * 8 + FILE_OF(s);
}

void game_init(Game *g, Out *o, int (*get_byte)(void), int engine_side, long move_ms, int depth)
{
    memset(g, 0, sizeof *g);
    g->o = o;
    g->get_byte = get_byte;
    g->engine_side = engine_side;
    g->engine_start = engine_side;
    g->move_ms = move_ms;
    g->depth = depth;
    g->idle_limit = 300;
    g->prompt_col = -1;
    g->pick_from = -1;
    g->cx = BOARD_X + 4 * SQ_W + SQ_W / 2;     /* e2's centre: where a player starts */
    g->cy = BOARD_Y + 6 * SQ_H + SQ_H / 2;
}

static void status(Game *g, const char *s)
{
    g->prompt_col = -1;
    rg_status(g->o, s);
    out_flush(g->o);
}

/* The prompt for the side to move, or the result. */
static void prompt(Game *g)
{
    char t[100];
    const char *r = game_result(g);
    int col = -1;
    if (*r && g->hybrid)
        sprintf(t, "%s  Any key or click: a new game.", r);
    else if (*r)
        sprintf(t, "%s  A new game in %d s, or type 'new'.", r, OVER_WAIT);
    else {
        sprintf(t, "%s to move%s. Your move (or 'help'): ",
                g->b.side == WHITE ? "White" : "Black", in_check(&g->b) ? ", in check" : "");
        col = (int)strlen(t);
        strcat(t, g->line);
    }
    status(g, t);
    g->prompt_col = col;
}

/* Threefold repetition: the position after the last move has stood twice before, the same
 * side to move (the engine's history keeps the key before each move). */
static int threefold(const Board *b)
{
    int i, seen = 0, stop = b->ply - b->fifty;
    if (stop < 0)
        stop = 0;
    for (i = b->ply - 2; i >= stop; i -= 2)
        if (b->hist[i].key_lo == b->key_lo && b->hist[i].key_hi == b->key_hi)
            seen++;
    return seen >= 2;
}

const char *game_result(Game *g)
{
    u32 moves[MAX_MOVES];
    if (gen_legal(&g->b, moves) == 0) {
        if (!in_check(&g->b))
            return "Stalemate. 1/2-1/2";
        return g->b.side == WHITE ? "Checkmate. 0-1" : "Checkmate. 1-0";
    }
    if (g->b.fifty >= 100)
        return "Draw by the fifty-move rule. 1/2-1/2";
    if (threefold(&g->b))
        return "Draw by threefold repetition. 1/2-1/2";
    if (insufficient_material(&g->b))
        return "Draw: neither side can mate. 1/2-1/2";
    if (g->nply >= MAX_GAME)
        return "The game record is full. Type 'new'.";
    return "";
}

/* Line i of the move list: full move i + 1 of the game, White's and Black's moves. */
static void panel_line(Game *g, int i)
{
    char t[40];
    int w = 2 * i, bl = 2 * i + 1;
    if (bl < g->nply)
        sprintf(t, "%3d. %-8s %s", i + 1, g->san[w], g->san[bl]);
    else
        sprintf(t, "%3d. %s", i + 1, w < g->nply ? g->san[w] : "");
    rg_panel_line(g->o, i % PANEL_LINES, t);
}

/* The whole page holding the last move (after an undo, or a new game). */
static void panel_page(Game *g)
{
    int last = g->nply ? (g->nply - 1) / 2 : 0, first = last - last % PANEL_LINES, i;
    rg_panel_clear(g->o);
    for (i = first; i <= last && 2 * i < g->nply; i++)
        panel_line(g, i);
}

static void new_game(Game *g)
{
    set_fen(&g->b, START_FEN);
    search_clear();
    g->nply = 0;
    g->over = 0;
    g->len = 0;
    g->line[0] = 0;
    g->pointing = 0;
    g->pick_from = -1;
    g->reset_due = 0;
    g->arm_wait = 0;
    g->mark_from = g->mark_to = -1;
    g->idle = 0;
    g->fresh = 1;
    g->prompt_col = -1;
    board_letters(&g->b, g->shown);
    rg_full(g->o, g->shown);
    rg_panel_clear(g->o);
    out_flush(g->o);
}

static void play(Game *g, u32 m)
{
    int from = sq64(M_FROM(m)), to = sq64(M_TO(m));
    san_of(&g->b, m, g->san[g->nply]);
    g->moves[g->nply++] = m;
    make_move(&g->b, m);
    board_letters(&g->b, g->shown);
    rg_move(g->o, g->shown, from, to, (M_FLAGS(m) & F_CASTLE) != 0, (M_FLAGS(m) & F_EP) != 0,
            g->mark_from, g->mark_to);
    g->mark_from = from;
    g->mark_to = to;
    if (g->nply % (2 * PANEL_LINES) == 1 && g->nply > 1)
        rg_panel_clear(g->o);       /* a new page of the move list */
    panel_line(g, (g->nply - 1) / 2);
    g->over = *game_result(g) != 0;
    out_flush(g->o);
}

void game_engine_move(Game *g)
{
    SearchLimits lim;
    SearchResult res;
    char t[80];
    if (g->over)
        return;
    memset(&lim, 0, sizeof lim);
    lim.quiet = 1;
    if (g->depth > 0)
        lim.max_depth = g->depth;
    else
        lim.movetime_ms = g->move_ms;
    if (g->depth > 0)
        sprintf(t, "Thinking (depth %d) ...", g->depth);
    else
        sprintf(t, "Thinking (%ld s a move) ...", g->move_ms / 1000);
    status(g, t);
    think(&g->b, &lim, &res);
    if (res.best)
        play(g, res.best);
    g->arm_wait = 0;            /* armed again as soon as the reply is drawn */
}

static void undo(Game *g)
{
    char before[64];
    int n = g->engine_side >= 0 ? 2 : 1, old_from = g->mark_from, old_to = g->mark_to;
    if (g->nply < n)
        n = g->nply;            /* the engine had the first move: undo that one only */
    if (n == 0)
        return;
    memcpy(before, g->shown, 64);
    while (n-- > 0) {
        unmake_move(&g->b);
        g->nply--;
    }
    board_letters(&g->b, g->shown);
    if (g->nply > 0) {
        u32 m = g->moves[g->nply - 1];
        g->mark_from = sq64(M_FROM(m));
        g->mark_to = sq64(M_TO(m));
    } else
        g->mark_from = g->mark_to = -1;
    rg_diff(g->o, before, g->shown, old_from, old_to, g->mark_from, g->mark_to);
    panel_page(g);
    g->over = *game_result(g) != 0;
    out_flush(g->o);
}

static void start_pointing(Game *g)
{
    int ksq = sq64(g->b.king[g->b.side]);
    g->pointing = 1;
    report_init(&g->rep);
    status(g, "Point at the piece with the arrow keys (Shift: faster), then press Space.");
    rg_point(g->o, g->mark_to >= 0 ? g->mark_to : ksq);
    out_flush(g->o);
}

/* A position report came in while pointing. */
static void pointed(Game *g)
{
    int sq = rg_square_at(g->rep.x, g->rep.y), key = g->rep.key;
    if ((key != ' ' && key != '\r' && key != '.') || sq < 0) {
        if (g->pointing == 2)
            rg_mark(g->o, g->shown, g->pick_from,
                    g->pick_from == g->mark_from || g->pick_from == g->mark_to);
        g->pointing = 0;
        prompt(g);
        return;
    }
    if (g->pointing == 1) {
        int p = g->shown[sq];
        if (!p || (p < 'a') != (g->b.side == WHITE)) {
            status(g, "Not one of your pieces: point again.");
            report_init(&g->rep);
            rg_point(g->o, sq);
            out_flush(g->o);
            return;
        }
        g->pick_from = sq;
        g->pointing = 2;
        rg_mark(g->o, g->shown, sq, 1);
        status(g, "Now point at the square to move to, then press Space.");
        report_init(&g->rep);
        rg_point(g->o, sq);
        out_flush(g->o);
        return;
    }
    /* the move from pick_from to sq (a pawn reaching the last rank becomes a queen) */
    sprintf(g->line, "%c%c%c%c", 'a' + g->pick_from % 8, '1' + g->pick_from / 8, 'a' + sq % 8,
            '1' + sq / 8);
    g->len = 4;
    g->pointing = 0;
    rg_mark(g->o, g->shown, g->pick_from,
            g->pick_from == g->mark_from || g->pick_from == g->mark_to);
}

static void command(Game *g)
{
    char *s = g->line;
    u32 m;
    if (strcmp(s, "quit") == 0 && !g->kiosk) {
        g->quit = 1;
        return;
    }
    if (strcmp(s, "redraw") == 0) {
        g->len = 0;
        g->line[0] = 0;
        game_redraw(g);
        return;
    }
    if (strcmp(s, "new") == 0 || strcmp(s, "quit") == 0) {   /* quit: kiosk only, see above */
        new_game(g);
        if (g->engine_side == g->b.side)
            game_engine_move(g);
        prompt(g);
        return;
    }
    if (strcmp(s, "undo") == 0)
        undo(g);
    else if (strcmp(s, "swap") == 0)
        g->engine_side = g->b.side;     /* the engine takes the side to move, and moves now */
    else if (strncmp(s, "time ", 5) == 0) {
        long t = 0;
        for (s += 5; *s >= '0' && *s <= '9'; s++)
            t = t * 10 + (*s - '0');
        if (t >= 1 && t <= 3600) {
            g->move_ms = t * 1000;
            g->depth = 0;
        }
    } else if (strcmp(s, "help") == 0) {
        g->len = 0;
        g->line[0] = 0;
        if (g->hybrid)
            status(g, g->kiosk ? "Click a piece, then its square; or type e2e4 Nf3 O-O. Also: undo new"
                               : "Click a piece, then its square; or type e2e4 Nf3 O-O. Also: undo quit");
        else
            status(g, g->kiosk ? "Moves: e2e4 e7e8q Nf3 O-O. Also: . (point) undo swap new time N redraw"
                               : "Moves: e2e4 e7e8q Nf3 O-O. Also: . (point) undo swap new time N quit");
        return;
    } else if (strcmp(s, ".") == 0) {
        g->len = 0;
        g->line[0] = 0;
        if (!g->over && !g->hybrid)
            start_pointing(g);
        else if (g->hybrid)
            prompt(g);
        return;
    } else if (*s) {
        if (g->over)
            m = 0;
        else
            m = parse_move(&g->b, s);
        if (!m) {
            char t[80];
            sprintf(t, "Not a legal move here: %s. ('help' lists the commands.)", s);
            g->len = 0;
            g->line[0] = 0;
            status(g, t);
            return;
        }
        g->len = 0;
        g->line[0] = 0;
        play(g, m);
    }
    g->len = 0;
    g->line[0] = 0;
    if (!g->over && g->engine_side == g->b.side)
        game_engine_move(g);
    prompt(g);
}

static int type_key(Game *g, int c);
static int reported(Game *g, int key, int x, int y);

int game_input(Game *g, int c)
{
    c &= 0x7f;
    g->idle = 0;
    g->fresh = 0;
    if (g->armed) {
        int r = report_feed(&g->rep, c);
        if (r == 2)                 /* typed while the terminal was not in input (or no VT340) */
            return type_key(g, g->rep.stray);
        if (r == 1) {
            Report rp = g->rep;
            g->armed = 0;
            report_init(&g->rep);
            return reported(g, rp.key, rp.x, rp.y);
        }
        return 0;
    }
    if (g->pointing) {
        if (report_feed(&g->rep, c) == 1) {
            pointed(g);
            if (g->pointing == 0 && g->len == 4) {
                command(g);
                return 1;
            }
        }
        return 0;
    }
    return type_key(g, c);
}

/* A key as typed text: the move or command being typed, its editing keys, ^L. */
static int type_key(Game *g, int c)
{
    /* While keys come quickly the input stays unarmed, so each is a plain key on the line and its
     * echo is drawn at once: a key pressed while an R(P(I)) is on its way can come plainly, and the
     * VT340 then sits in input holding back its echo until the next key. game_tick arms
     * again after a tick without a key. */
    g->arm_wait = 1;
    /* A cursor or function key arrives as ESC [ ... or ESC O ... (ANSI, or application
     * mode): swallowed up to its final byte (0x40-0x7e). */
    if (g->esc == 1) {
        g->esc = (c == '[' || c == 'O') ? 2 : 0;
        return 0;
    }
    if (g->esc == 2) {
        if (c >= 0x40 && c <= 0x7e)
            g->esc = 0;
        return 0;
    }
    if (c == 27) {
        g->esc = 1;
        return 0;
    }
    if (c == '\r' || c == '\n') {
        command(g);
        return 1;
    }
    if (c == 12) {                  /* ^L: a terminal that lost its picture (switched off and on) */
        game_redraw(g);
        return 0;
    }
    /* A key that edits the line draws only its own cell while the prompt is on the screen (the
     * whole status line again otherwise, e.g. after a message). */
    if (c == 8 || c == 127) {
        if (g->len == 0)
            return 0;
        g->line[--g->len] = 0;
        if (g->prompt_col >= 0 && g->prompt_col + g->len < STATUS_COLS) {
            rg_status_erase(g->o, g->prompt_col + g->len);
            out_flush(g->o);
            return 0;
        }
    } else if (c == 21) {           /* ^U: the whole line */
        g->len = 0;
        g->line[0] = 0;
    } else if (c >= ' ' && c <= '~' && g->len < (int)sizeof g->line - 1) {
        g->line[g->len++] = (char)c;
        g->line[g->len] = 0;
        if (g->prompt_col >= 0) {
            if (g->prompt_col + g->len <= STATUS_COLS)
                rg_status_char(g->o, g->prompt_col + g->len - 1, c);
            out_flush(g->o);
            return 0;
        }
    } else
        return 0;                   /* other control characters: ignored */
    prompt(g);
    return 0;
}

/* The picked square drawn as it was (marked only if it is one of the last move's). */
static void unpick(Game *g)
{
    if (g->pick_from < 0)
        return;
    rg_mark(g->o, g->shown, g->pick_from,
            g->pick_from == g->mark_from || g->pick_from == g->mark_to);
    g->pick_from = -1;
    out_flush(g->o);
}

/* A click (or Space) on square sq: the first on one of the player's pieces picks it, the
 * second, on the square to go to, makes the move (a pawn reaching the last rank becomes a
 * queen); a click on another of one's pieces picks that one instead, on the picked one drops it. */
static int click(Game *g, int sq)
{
    int p, own, from = g->pick_from;
    if (sq < 0 || g->over)
        return 0;
    p = g->shown[sq];
    own = p && ((p < 'a') == (g->b.side == WHITE));
    if (from < 0 || own) {
        unpick(g);
        if (!own) {
            status(g, "Click one of your pieces, then the square it goes to (or type the move).");
            return 0;
        }
        if (sq != from) {
            g->pick_from = sq;
            rg_mark(g->o, g->shown, sq, 1);
            out_flush(g->o);
        }
        return 0;
    }
    unpick(g);
    sprintf(g->line, "%c%c%c%c", 'a' + from % 8, '1' + from / 8, 'a' + sq % 8, '1' + sq / 8);
    g->len = 4;
    command(g);
    return 1;
}

/* A one-shot report: a click or Space picks or moves, the right button drops the pick, any
 * other key is typed text. A finished game, or one left long enough for the idle reset (which
 * cannot be drawn while the terminal waits in input: it holds the host's output until a key),
 * makes way for a new game at the first key or click. */
static int reported(Game *g, int key, int x, int y)
{
    g->cx = x;
    g->cy = y;
    if (g->reset_due || (g->over && key != 12)) {
        g->reset_due = 0;
        g->engine_side = g->engine_start;
        rg_load(g->o);
        new_game(g);
        if (g->engine_side == g->b.side)
            game_engine_move(g);
        prompt(g);
        return 1;
    }
    if (key == KEY_LEFT || key == ' ')
        return click(g, rg_square_at(x, y));
    if (key == KEY_RIGHT) {
        unpick(g);
        return 0;
    }
    if (key >= KEY_BUTTON || key == 27)
        return 0;
    return type_key(g, key);
}

void game_ready(Game *g)
{
    if (!g->hybrid || g->armed || g->quit || g->arm_wait)
        return;
    report_init(&g->rep);
    rg_point_xy(g->o, g->cx, g->cy);
    out_flush(g->o);
    g->armed = 1;
}

void game_start(Game *g)
{
    rg_screen(g->o);
    rg_load(g->o);
    new_game(g);
    if (g->engine_side == g->b.side)
        game_engine_move(g);
    prompt(g);
}

/* Everything again, for a terminal that was switched off and on (its alphabet is gone too). */
void game_redraw(Game *g)
{
    rg_screen(g->o);
    rg_load(g->o);
    rg_full(g->o, g->shown);
    if (g->mark_from >= 0)
        rg_mark(g->o, g->shown, g->mark_from, 1);
    if (g->mark_to >= 0)
        rg_mark(g->o, g->shown, g->mark_to, 1);
    panel_page(g);
    if (g->pick_from >= 0)
        rg_mark(g->o, g->shown, g->pick_from, 1);   /* still picked (pointing, or a click) */
    out_flush(g->o);
    prompt(g);
}

/* A visitor who walks away: a finished game stays on the screen for OVER_WAIT seconds, a game
 * in progress (or a half-typed move) for idle_limit seconds, then a new game starts, the
 * alphabet loaded again with it, so that a terminal switched off and on in the meantime gets
 * everything back. An untouched new game is left alone: nothing to reset, and no traffic. */
void game_tick(Game *g)
{
    long limit = (g->over ? OVER_WAIT : g->idle_limit) * TICKS;
    g->idle++;
    g->arm_wait = 0;            /* the typing has paused: the input may be armed again */
    if (g->armed && g->rep.have_key && !g->rep.have_pos && g->rep.state == 0) {
        /* a key with no position after a second: typed on a line with no graphics input (a
         * plain terminal, or a socket) */
        int k = g->rep.key;
        report_init(&g->rep);
        type_key(g, k);
        return;
    }
    if (g->fresh || limit <= 0 || g->idle < limit)
        return;
    if (g->armed) {
        g->reset_due = 1;       /* drawn at the next key: see reported() */
        return;
    }
    g->engine_side = g->engine_start;   /* a 'swap' ends with the game */
    rg_load(g->o);
    new_game(g);
    if (g->engine_side == g->b.side)
        game_engine_move(g);
    prompt(g);
}

void game_run(Game *g)
{
    int c;
    while (!g->quit) {
        game_ready(g);
        if ((c = g->get_byte()) == -1)
            break;
        if (c == -2)
            game_tick(g);
        else
            game_input(g, c);
    }
}
