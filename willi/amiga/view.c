/*
 * view.c -- the drawn board: 8 x 8 squares of 28 pixels at the left, names, times and the last moves at the
 * right, one line of text below. It keeps what stands on the screen and draws only what differs, for on the
 * Amiga 500 the whole board takes 0.2 to 0.3 s and a square 4 to 6 ms (22 Dec 2026).
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "view.h"

#define SQ_SIZE 28
#define BOARD_X 14
#define BOARD_Y 3
#define SIDE_X 244                      /* the column at the right */
#define SIDE_COLUMNS 9
#define MOVES_Y 58
#define BUTTON_Y 150
#define BUTTON_H 15
#define PONDER_Y 172                    /* the switch below it, a box and its name */
#define LINE_Y 250

static const char pieces[] = "PNBRQK";  /* the order of pieces.h */
static const char offered[] = "QRBN";   /* a promotion's pieces, on four squares in the board's middle */
#define OFFER_COLUMN 2
#define OFFER_ROW 3

static View shown;                      /* what stands on the screen */
static unsigned char square_shown[64];  /* by screen row and column: the piece, FRAMED or not; 1 to 8: a piece on
                                         * offer; 0: nothing yet */
#define FRAMED 0x80
static int fresh;                       /* nothing is drawn yet */

static void draw_piece(char piece, int x, int y)
{
    /* the inks of the body, its shade, its edge and its inner lines */
    static const unsigned char inks[2][4] = {
        { INK_WHITE, INK_GREY, INK_EDGE, INK_EDGE }, { INK_BLACK, INK_EDGE, INK_EDGE, INK_GREY }
    };
    int black = piece >= 'a', mask;
    int kind = (int)(strchr(pieces, black ? piece - 'a' + 'A' : piece) - pieces);
    for (mask = 0; mask < 4; mask++)
        screen_shape(inks[black][mask], kind, mask, x + 2, y + 2);
}

static void draw_frame(int x, int y)
{
    screen_fill(INK_MARK, x, y, SQ_SIZE, 2);
    screen_fill(INK_MARK, x, y + SQ_SIZE - 2, SQ_SIZE, 2);
    screen_fill(INK_MARK, x, y, 2, SQ_SIZE);
    screen_fill(INK_MARK, x + SQ_SIZE - 2, y, 2, SQ_SIZE);
}

/* Text in a field of n characters: the field is cleared first, for the text is drawn without a ground. */
static void draw_field(int ink, int x, int y, int n, const char *s)
{
    screen_fill(INK_GROUND, x, y - 7, 8 * n, 10);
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
        draw_piece(piece, x, y);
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
        draw_field(INK_GREY, 3, BOARD_Y + SQ_SIZE * i + 17, 1, s);
        s[0] = (char)(flip ? 'h' - i : 'a' + i);
        draw_field(INK_GREY, BOARD_X + SQ_SIZE * i + 10, BOARD_Y + 8 * SQ_SIZE + 9, 1, s);
    }
}

void view_redraw(void)
{
    fresh = 1;
}

void view_show(const View *v)
{
    int i, turn = fresh || v->flip != shown.flip;
    if (fresh) {
        screen_fill(INK_GROUND, 0, 0, 320, 256);
        screen_fill(INK_BLACK, SIDE_X - 2, BUTTON_Y, 8 * 8 + 6, BUTTON_H);
        screen_text(INK_WHITE, SIDE_X + 1, BUTTON_Y + 10, "New game");
    }
    if (fresh || v->ponder != shown.ponder) {
        screen_fill(INK_GREY, SIDE_X, PONDER_Y + 2, 11, 11);
        screen_fill(INK_GROUND, SIDE_X + 1, PONDER_Y + 3, 9, 9);
        if (v->ponder)
            screen_fill(INK_MARK, SIDE_X + 3, PONDER_Y + 5, 5, 5);
        draw_field(v->ponder ? INK_WHITE : INK_GREY, SIDE_X + 16, PONDER_Y + 10, 6, "Ponder");
    }
    if (turn) {
        memset(square_shown, 0, sizeof square_shown);
        draw_labels(v->flip);
    }
    draw_squares(v);
    for (i = 0; i < 2; i++) {               /* the player at the bottom has the lower corner */
        int y = i == v->flip ? 210 : 14;
        if (turn || strcmp(v->name[i], shown.name[i]) != 0)
            draw_field(INK_GREY, SIDE_X, y, SIDE_COLUMNS, v->name[i]);
        if (turn || strcmp(v->time[i], shown.time[i]) != 0)
            draw_field(INK_WHITE, SIDE_X, y + 12, SIDE_COLUMNS, v->time[i]);
    }
    for (i = 0; i < VIEW_ROWS; i++)
        if (fresh || strcmp(v->move[i], shown.move[i]) != 0)
            draw_field(i == VIEW_ROWS - 1 ? INK_WHITE : INK_GREY, SIDE_X, MOVES_Y + 12 * i, SIDE_COLUMNS, v->move[i]);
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
    if (x >= SIDE_X - 2 && y >= BUTTON_Y && y < BUTTON_Y + BUTTON_H) {
        e->kind = EV_NEW;
    } else if (x >= SIDE_X - 2 && y >= PONDER_Y && y < PONDER_Y + BUTTON_H) {
        e->kind = EV_PONDER;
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
