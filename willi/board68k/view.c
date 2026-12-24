/*
 * view.c -- the drawn board: 8 x 8 squares of 54 pixels at the left, names, times and the last moves at the
 * right, one line of text below. It keeps what stands on the screen and draws only what differs, for a whole
 * board takes a 68000 a good part of a second.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "view.h"

#define SQ_SIZE 54
#define BOARD_X 24
#define BOARD_Y 6
#define FRAME 3                         /* the width of a marked square's frame */
#define SIDE_X 476                      /* the column at the right */
#define SIDE_COLUMNS 18
#define MOVES_Y 62
#define MOVE_H 18
#define BUTTON_Y 328
#define BUTTON_W 72
#define BUTTON_H 26
#define QUIT_X (SIDE_X + 80)
#define LEVEL_Y (BUTTON_Y + 34)
#define LEVEL_W (QUIT_X + BUTTON_W - SIDE_X)
#define LINE_Y 460

static const char pieces[] = "PNBRQK";  /* the order of pieces.h */
static const char offered[] = "QRBN";   /* a promotion's pieces, on four squares in the board's middle */
#define OFFER_COLUMN 2
#define OFFER_ROW 3

static View shown;                      /* what stands on the screen */
static unsigned char square_shown[64];  /* by screen row and column: the piece, FRAMED or not; 1 to 8: a piece on
                                         * offer; 0: nothing yet */
#define FRAMED 0x80
static int fresh;                       /* nothing is drawn yet */

/* The masks of pieces.h: the half-covered pixels around the piece, which take a mean of its edge and the
 * square under it, its body, the light along its left side, the shade along its right, its edge and its lines. */
enum { RIM, BODY, SHINE, SHADE, EDGE, LINES, MASKS };

static void draw_piece(char piece, int ground, int x, int y)
{
    static const unsigned char inks[2][MASKS] = {
        { 0, INK_CREAM, INK_WHITE, INK_GREY, INK_EDGE, INK_EDGE },
        { 0, INK_BLACK, INK_SHINE, INK_EDGE, INK_EDGE, INK_GREY }
    };
    int black = piece >= 'a', mask;
    int kind = (int)(strchr(pieces, black ? piece - 'a' + 'A' : piece) - pieces);
    int rim = ground == INK_LIGHT ? INK_ON_LIGHT : ground == INK_DARK ? INK_ON_DARK : INK_ON_MARK;
    for (mask = 0; mask < MASKS; mask++)
        screen_shape(mask == RIM ? rim : inks[black][mask], kind, mask, x + (SQ_SIZE - PIECE_SIZE) / 2,
                     y + (SQ_SIZE - PIECE_SIZE) / 2);
}

static void draw_frame(int x, int y)
{
    screen_fill(INK_MARK, x, y, SQ_SIZE, FRAME);
    screen_fill(INK_MARK, x, y + SQ_SIZE - FRAME, SQ_SIZE, FRAME);
    screen_fill(INK_MARK, x, y + FRAME, FRAME, SQ_SIZE - 2 * FRAME);
    screen_fill(INK_MARK, x + SQ_SIZE - FRAME, y + FRAME, FRAME, SQ_SIZE - 2 * FRAME);
}

/* Text in a field of n characters: the field is cleared first, for the text is drawn without a ground. */
static void draw_field(int ink, int x, int y, int n, const char *s)
{
    screen_fill(INK_GROUND, x, y, 8 * n, 16);
    screen_text(ink, x, y, s);
}

/* The square of the board that stands in a column and a row of the screen, and back: the same turn. */
static int turned(int column, int row, int flip)
{
    return flip ? 8 * row + 7 - column : 8 * (7 - row) + column;
}

static void draw_square(int column, int row, int ground, int framed, char piece)
{
    int x = BOARD_X + SQ_SIZE * column, y = BOARD_Y + SQ_SIZE * row;
    screen_fill(ground, x, y, SQ_SIZE, SQ_SIZE);
    if (framed)
        draw_frame(x, y);
    if (piece != ' ')
        draw_piece(piece, ground, x, y);
}

static int is_offer(const View *v, int column, int row)
{
    return v->choice && row == OFFER_ROW && column >= OFFER_COLUMN && column < OFFER_COLUMN + 4;
}

static void draw_squares(const View *v)
{
    int row, column;
    for (row = 0; row < 8; row++)
        for (column = 0; column < 8; column++) {
            int sq = turned(column, row, v->flip), framed = sq == v->mark[0] || sq == v->mark[1];
            unsigned char *old = &square_shown[8 * row + column], now;
            if (is_offer(v, column, row)) {
                int i = column - OFFER_COLUMN, black = v->choice == 'b';
                now = (unsigned char)(1 + i + 4 * black);
                if (now != *old)
                    draw_square(column, row, INK_MARK, 0, (char)(black ? offered[i] - 'A' + 'a' : offered[i]));
            } else {
                now = (unsigned char)(v->piece[sq] | (framed ? FRAMED : 0));
                if (now != *old)
                    draw_square(column, row, (row + column) & 1 ? INK_DARK : INK_LIGHT, framed, v->piece[sq]);
            }
            *old = now;
        }
}

static void draw_labels(int flip)
{
    char s[2];
    int i;
    s[1] = 0;
    for (i = 0; i < 8; i++) {
        s[0] = (char)(flip ? '1' + i : '8' - i);
        draw_field(INK_GREY, 8, BOARD_Y + SQ_SIZE * i + 19, 1, s);
        s[0] = (char)(flip ? 'h' - i : 'a' + i);
        draw_field(INK_GREY, BOARD_X + SQ_SIZE * i + 23, BOARD_Y + 8 * SQ_SIZE + 2, 1, s);
    }
}

static void draw_button(int x, int y, int w, const char *s)
{
    screen_fill(INK_BUTTON, x, y, w, BUTTON_H);
    screen_text(INK_WHITE, x + (w - 8 * (int)strlen(s)) / 2, y + 5, s);
}

void view_redraw(void)
{
    fresh = 1;
}

void view_show(const View *v)
{
    int i, turn = fresh || v->flip != shown.flip;
    if (fresh) {
        screen_fill(INK_GROUND, 0, 0, SCREEN_W, SCREEN_H);
        draw_button(SIDE_X, BUTTON_Y, BUTTON_W, "New game");
        draw_button(QUIT_X, BUTTON_Y, BUTTON_W, "Quit");
    }
    if (fresh || strcmp(v->level, shown.level) != 0)
        draw_button(SIDE_X, LEVEL_Y, LEVEL_W, v->level);
    if (turn) {
        memset(square_shown, 0, sizeof square_shown);
        draw_labels(v->flip);
    }
    draw_squares(v);
    for (i = 0; i < 2; i++) {               /* the player at the bottom has the lower corner */
        int y = i == v->flip ? BOARD_Y + 8 * SQ_SIZE - 38 : BOARD_Y;
        if (turn || strcmp(v->name[i], shown.name[i]) != 0)
            draw_field(INK_GREY, SIDE_X, y, SIDE_COLUMNS, v->name[i]);
        if (turn || strcmp(v->time[i], shown.time[i]) != 0)
            draw_field(INK_WHITE, SIDE_X, y + 20, SIDE_COLUMNS, v->time[i]);
    }
    for (i = 0; i < VIEW_ROWS; i++)
        if (fresh || strcmp(v->move[i], shown.move[i]) != 0)
            draw_field(i == VIEW_ROWS - 1 ? INK_WHITE : INK_GREY, SIDE_X, MOVES_Y + MOVE_H * i, SIDE_COLUMNS, v->move[i]);
    if (fresh || strcmp(v->line, shown.line) != 0)
        draw_field(INK_WHITE, BOARD_X, LINE_Y, VIEW_COLUMNS, v->line);
    shown = *v;
    fresh = 0;
}

int view_open(void)
{
    if (!screen_open())
        return 0;
    fresh = 1;
    return 1;
}

void view_close(void)
{
    screen_close();
}

void view_forget_clicks(void)
{
    screen_forget_clicks();
}

void view_wait(ViewEvent *e)
{
    int x, y, key = screen_wait(&x, &y);
    e->value = key;
    e->kind = key < 0 ? EV_END : key > 0 ? EV_KEY : EV_NONE;
    if (key)
        return;
    if (y >= BUTTON_Y && y < BUTTON_Y + BUTTON_H && x >= SIDE_X && x < SIDE_X + BUTTON_W) {
        e->kind = EV_NEW;
    } else if (y >= BUTTON_Y && y < BUTTON_Y + BUTTON_H && x >= QUIT_X && x < QUIT_X + BUTTON_W) {
        e->kind = EV_QUIT;
    } else if (y >= LEVEL_Y && y < LEVEL_Y + BUTTON_H && x >= SIDE_X && x < SIDE_X + LEVEL_W) {
        e->kind = EV_LEVEL;
    } else if (x >= BOARD_X && x < BOARD_X + 8 * SQ_SIZE && y >= BOARD_Y && y < BOARD_Y + 8 * SQ_SIZE) {
        int column = (x - BOARD_X) / SQ_SIZE, row = (y - BOARD_Y) / SQ_SIZE;
        if (is_offer(&shown, column, row)) {
            e->kind = EV_CHOICE;
            e->value = offered[column - OFFER_COLUMN] - 'A' + 'a';
        } else {
            e->kind = EV_SQUARE;
            e->value = turned(column, row, shown.flip);
        }
    }
}
