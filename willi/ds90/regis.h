/*
 * regis.h -- dchess: the board, the move list and the status line on a DEC VT340, as ReGIS.
 *
 * The C form of tests/regis.py, whose byte streams were measured on an emulated VT340 that runs
 * DEC's firmware. The emitters that regis.py also has (the piece alphabet, the full board, the
 * update for one move) write exactly its bytes; the host tests (tests/run.sh) compare them, so
 * the measured times stay the times of this program. The move list, the status line, the
 * graphics input and the diff of two boards are in C only.
 *
 * Squares are numbered 0..63, a1 = 0, h8 = 63. A displayed board is char[64]: 'K'..'P' for
 * White, 'k'..'p' for Black, 0 for an empty square.
 *
 * Our own code, MIT licence.
 */
#ifndef DCHESS_REGIS_H
#define DCHESS_REGIS_H

/* An output buffer for one update. Everything for the terminal goes through it; flush() hands
 * the bytes to the line (the tty) or, in the tests, to memory. */
#define OUT_SIZE 2048
typedef struct {
    char buf[OUT_SIZE];
    int n;
    void (*flush)(const char *bytes, int n);
} Out;

void out_str(Out *o, const char *s);
void out_flush(Out *o);

/* Geometry (VT340 800 x 480, pixels 1.25 times as tall as wide: a 60 x 48 square looks square). */
#define SQ_W 60
#define SQ_H 48
#define BOARD_X 16
#define BOARD_Y 48
#define PANEL_X 560
#define PANEL_Y 48
#define PANEL_LINES 20
#define LINE_H 20

/* The terminal's own screen furniture off: the text cursor (DECTCEM, which would blink in the
 * top left corner) and the indicator status line (DECSSDT 0), so that only the game shows;
 * rg_screen_end puts both back. */
void rg_screen(Out *o);
void rg_screen_end(Out *o);
void rg_load(Out *o);                               /* the piece alphabet, once at the start */
void rg_full(Out *o, const char *board);            /* colour map, clear, board, coordinates, pieces */
/* The update for one move, in regis.py's order: from, to, then the rook's two squares for
 * castling or the taken pawn's for en passant; from and to marked. 'after' is the board after
 * the move. The squares old_from/old_to (the previous move's marks; -1 for none) are redrawn
 * unmarked first, unless the new move redraws them anyway. */
void rg_move(Out *o, const char *after, int from, int to, int castle, int ep,
             int old_from, int old_to);
/* Every square whose piece or mark differs between two boards (undo, a new game). */
void rg_diff(Out *o, const char *before, const char *after,
             int old_from, int old_to, int new_from, int new_to);
void rg_mark(Out *o, const char *board, int sq, int mark);   /* one square, with or without mark */

void rg_panel_clear(Out *o);
void rg_panel_line(Out *o, int line, const char *text);     /* line 0..PANEL_LINES-1, erased first */
void rg_status(Out *o, const char *text);                   /* the line above the board */
/* One typed character drawn into the status line at text column col (0 at BOARD_X; the
 * built-in alphabet at size 1 is 9 pixels a column, measured on the same VT340), or
 * the cell at col erased (a backspace): some 35 bytes for a key instead of the whole line's
 * 110 (0.2 s from the key to the picture at 9600). */
#define STATUS_COLS 70
void rg_status_char(Out *o, int col, int c);
void rg_status_erase(Out *o, int col);

/* Graphics input (GP pp. 177-178): the input cursor at the centre of square sq, one-shot. */
void rg_point(Out *o, int sq);
void rg_point_xy(Out *o, int x, int y);             /* the same at a pixel (where the cursor was) */
int rg_square_at(int x, int y);                     /* the square under pixel (x, y), or -1 */

/*
 * The position report the VT340 sends after R(P(I)): the key pressed (or a mouse button's
 * ESC [ 2 4 n ~) and "[x,y]" and a CR.
 * Its order differs on that VT340 with the speed ("a[303,202]\r" at 19200, "[303,202]\ra"
 * at 9600), so the parser takes either: feed it byte by byte until it returns 1.
 */
typedef struct {
    int state, key, x, y, have_key, have_pos, got_cr, num, stray;
} Report;
/* A mouse button as the report's key (GP Table 15-1: ESC [ 2 4 n ~ before the position; measured
 * for left and right on the firmware with its VSXXX-AA mouse): KEY_BUTTON + n. */
#define KEY_BUTTON 0x100
#define KEY_LEFT (KEY_BUTTON + 241)
#define KEY_MIDDLE (KEY_BUTTON + 243)
#define KEY_RIGHT (KEY_BUTTON + 245)
void report_init(Report *r);
/* 1 when key and position are complete; 2 when a second key came before any position: the
 * first was no report's key but a key typed while the terminal was not in graphics input (r->stray;
 * the new one is held) */
int report_feed(Report *r, int c);

#endif
