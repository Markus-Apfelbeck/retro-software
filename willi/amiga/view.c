/*
 * view.c -- the drawn board of the A500 program: 320 x 256 points in 16 colours on a PAL machine, 320 x 200 with lower squares on
 * an NTSC one. The board stands at the left; names, times, captured men, the moves and the score at the right; the opening's name and
 * one line of text below. It keeps what stands on the screen and draws only what differs.
 *
 * A move glides: the moving piece is put together with its background in a small picture in memory, which is copied to the screen
 * in one go just after the beam has begun its picture, so nothing flickers. This happens before the engine starts to think or after it
 * has answered, never while it thinks.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "view.h"

#define SQ_W MAN_WIDTH
#define BOARD_X 12
#define BOARD_Y 3
#define FRAME_W (BOARD_X + 8 * SQ_W + 3)
#define SIDE_X 245                      /* the column at the right */
#define SIDE_W 72
#define SIDE_END (SIDE_X + SIDE_W)
#define PANEL_Y 26
#define ROW_H 10
#define BUTTON_X 282
#define BUTTON_W 38

static int square_h = 28;               /* 28 or 22 */
#define BOTTOM (BOARD_Y + 8 * square_h + 10)        /* where the board's frame and the side column end */
#define PANEL_END (BOTTOM - 23)
#define TALL (square_h == 28)

static const char pieces[] = "PNBRQK";  /* the order of the shapes */
static const char offered[] = "QRBN";   /* a promotion's pieces, on four squares in the board's middle */
#define OFFER_COLUMN 2
#define OFFER_ROW 3

/* 4 bits each of red, green and blue, by ink (gfx.h) */
static const unsigned short palettes[2][16] = {
    { 0x112, 0xbcd, 0x579, 0x001, 0xfff, 0xedb, 0xba9, 0x776, 0x99b, 0x446, 0x223, 0x224, 0x89b, 0xfb3, 0xe54, 0x4b7 },
    { 0x210, 0xeca, 0xa75, 0x100, 0xfff, 0xfdb, 0xcb8, 0x875, 0xaa9, 0x555, 0x222, 0x321, 0xb97, 0xfc4, 0xe43, 0x7b4 }
};

static const Canvas *screen;
static View shown;                      /* what stands on the screen */
static unsigned short square_shown[64]; /* by screen row and column: the piece and its marks; 1 to 8: a piece on offer; 0: nothing yet */
#define FRAME_OF(ink) ((ink) << 8)
#define DOTTED 0x1000
static int fresh;                       /* nothing is drawn yet */
static int panel_rows;                  /* a list lies over the board: its rows, their height */
static int panel_h, panel_chosen;
static const char *panel_title, *panel_first;

/* ---- text ---- */

static void draw_field(int ground, int ink, int x, int y, int w, const char *s)
{
    gfx_fill(screen, ground, x, y, w, TEXT_ROWS);
    gfx_text(screen, ink, x, y, s);
}

static void draw_right(int ink, int end, int y, const char *s)
{
    gfx_text(screen, ink, end - gfx_text_width(s), y, s);
}

/* The next line of a text that fits a width: copied to out; returns what follows, or 0 at the end. */
static const char *wrap(const char *s, int width, char out[40])
{
    int n = 0, cut = 0;
    while (*s == ' ')
        s++;
    if (!*s)
        return 0;
    while (s[n] && n < 39) {
        out[n] = s[n];
        out[++n] = 0;
        if (s[n] == ' ' || !s[n]) {
            if (gfx_text_width(out) > width)
                break;
            cut = n;
        }
    }
    if (!cut)
        cut = n;                        /* one word longer than the line */
    out[cut] = 0;
    return s + cut;
}

static int wrapped_lines(const char *s, int width)
{
    char line[40];
    int n = 0;
    while ((s = wrap(s, width, line)) != 0)
        n++;
    return n;
}

/* ---- the board ---- */

/* The square of the board that stands in a column and a row of the screen, and back: the same turn. */
static int turned(int column, int row, int flip)
{
    return flip ? 8 * row + 7 - column : 8 * (7 - row) + column;
}

static void draw_man(const Canvas *c, char piece, int x, int y)
{
    int black = piece >= 'a';
    gfx_man(c, black, (int)(strchr(pieces, black ? piece - 'a' + 'A' : piece) - pieces), square_h, x, y);
}

static void draw_square(int column, int row, int ground, int frame, int dotted, char piece)
{
    int x = BOARD_X + SQ_W * column, y = BOARD_Y + square_h * row;
    if (frame) {
        gfx_fill(screen, frame, x, y, SQ_W, 2);
        gfx_fill(screen, frame, x, y + square_h - 2, SQ_W, 2);
        gfx_fill(screen, frame, x, y + 2, 2, square_h - 4);
        gfx_fill(screen, frame, x + SQ_W - 2, y + 2, 2, square_h - 4);
        gfx_fill(screen, ground, x + 2, y + 2, SQ_W - 4, square_h - 4);
    } else
        gfx_fill(screen, ground, x, y, SQ_W, square_h);
    if (piece != ' ')
        draw_man(screen, piece, x, y);
    else if (dotted)
        gfx_dot(screen, INK_GREEN, x + SQ_W / 2 - 4, y + square_h / 2 - 4);
}

static int ground_of(int column, int row)
{
    return (row + column) & 1 ? INK_DARK : INK_LIGHT;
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
            int sq = turned(column, row, v->flip), frame = 0, dotted = 0;
            unsigned short *old = &square_shown[8 * row + column], now;
            char piece = v->piece[sq];
            if (is_offer(v, column, row)) {
                int i = column - OFFER_COLUMN, black = v->choice == 'b';
                now = (unsigned short)(1 + i + 4 * black);
                if (now != *old)
                    draw_square(column, row, INK_GOLD, 0, 0, (char)(black ? offered[i] - 'A' + 'a' : offered[i]));
            } else {
                /* one frame a square: what the player has chosen goes before the check, that before the last move */
                if (sq == v->chosen || (v->legal[sq] && piece != ' '))
                    frame = INK_GREEN;
                else if (sq == v->check)
                    frame = INK_RED;
                else if (sq == v->mark[0] || sq == v->mark[1])
                    frame = INK_GOLD;
                dotted = v->legal[sq] && piece == ' ';
                now = (unsigned short)(piece | FRAME_OF(frame) | (dotted ? DOTTED : 0));
                if (now != *old)
                    draw_square(column, row, ground_of(column, row), frame, dotted, piece);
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
        draw_field(INK_PANEL, INK_DIM, 4, BOARD_Y + square_h * i + square_h / 2 - 4, 6, s);
        s[0] = (char)(flip ? 'h' - i : 'a' + i);
        draw_field(INK_PANEL, INK_DIM, BOARD_X + SQ_W * i + SQ_W / 2 - 2, BOARD_Y + 8 * square_h, 6, s);
    }
}

/* ---- a piece that glides ---- */

#define PATCH_WORDS 5                   /* the piece's place before and after a step, together */
#define PATCH_ROWS 48
#define STEP 14                         /* the farthest that it moves in one picture, in points */
#define UNDER_WORDS 3

static void canvas_of(Canvas *c, unsigned short *bits, int words, int rows)
{
    int p;
    for (p = 0; p < 4; p++)
        c->plane[p] = (unsigned char *)(bits + p * words * rows);
    c->row_bytes = 2 * words;
    c->height = rows;
}

static void slide(const View *v)
{
    unsigned short patch_bits[4][PATCH_ROWS][PATCH_WORDS], under_bits[4][28][UNDER_WORDS];     /* on the stack, which is the search's when it runs */
    Canvas patch, under;
    int from = turned(v->slide_from & 7, 7 - (v->slide_from >> 3), v->flip), to = turned(v->slide_to & 7, 7 - (v->slide_to >> 3), v->flip);
    int c0 = from & 7, r0 = 7 - (from >> 3), c1 = to & 7, r1 = 7 - (to >> 3);
    int x0 = BOARD_X + SQ_W * c0, y0 = BOARD_Y + square_h * r0, dx = SQ_W * (c1 - c0), dy = square_h * (r1 - r0);
    int far = dx < 0 ? -dx : dx, down = dy < 0 ? -dy : dy, x = x0, y = y0, k, steps;
    char piece = v->piece[v->slide_to];
    canvas_of(&patch, &patch_bits[0][0][0], PATCH_WORDS, PATCH_ROWS);
    canvas_of(&under, &under_bits[0][0][0], UNDER_WORDS, 28);
    if (down > far)
        far = down;
    /* the middle steps are half as long again as the mean: slow at both ends */
    steps = far * 3 / 2 / STEP + 5;
    draw_square(c0, r0, ground_of(c0, r0), 0, 0, ' ');
    gfx_copy(&under, 0, 0, screen, x >> 4, y, UNDER_WORDS, square_h);
    for (k = 1; k <= steps; k++) {
        /* 3 t^2 - 2 t^3 */
        long t = (long)k * 256 / steps, ease = (t * t * (768 - 2 * t)) >> 16;
        int nx = x0 + (int)((dx * ease) >> 8), ny = y0 + (int)((dy * ease) >> 8);
        int wx = (nx < x ? nx : x) >> 4, wy = ny < y ? ny : y, rows = (ny < y ? y - ny : ny - y) + square_h;
        if (screen_key_waits()) {           /* the player types already: the clock runs, the board stands at once */
            gfx_copy(screen, x >> 4, y, &under, 0, 0, UNDER_WORDS, square_h);
            break;
        }
        gfx_copy(&patch, 0, 0, screen, wx, wy, PATCH_WORDS, rows);
        gfx_copy(&patch, (x >> 4) - wx, y - wy, &under, 0, 0, UNDER_WORDS, square_h);
        gfx_copy(&under, 0, 0, &patch, (nx >> 4) - wx, ny - wy, UNDER_WORDS, square_h);
        draw_man(&patch, piece, nx - 16 * wx, ny - wy);
        screen_field();
        gfx_copy(screen, wx, wy, &patch, 0, 0, PATCH_WORDS, rows);
        x = nx;
        y = ny;
    }
    square_shown[8 * r0 + c0] = square_shown[8 * r1 + c1] = 0;      /* drawn whole with the rest */
}

/* ---- the column at the right ---- */

static void draw_lost(const View *v, int colour, int y)
{
    const char *s = v->lost[colour];
    int n = (int)strlen(s), step = n > 8 ? 4 : 7, x = SIDE_X;
    gfx_fill(screen, INK_GROUND, SIDE_X, y - 1, SIDE_W + 2, ICON_ROWS > TEXT_ROWS ? ICON_ROWS + 1 : TEXT_ROWS + 1);
    for (; *s; s++, x += step)
        gfx_icon(screen, (int)(strchr(pieces, *s) - pieces), colour ? INK_EBONY : INK_BONE, colour ? INK_EBONY2 : INK_BONE3, x, y);
    draw_right(INK_DIM, SIDE_END, y - 1, v->ahead[colour ^ 1]);
}

/* The rows for moves above a gambit's text of so many lines, and the first of v's that stands there. */
static int rows_shown(const View *v, int text_rows, int *first)
{
    int rows = (PANEL_END - 17 - PANEL_Y - 3) / ROW_H - (text_rows ? text_rows + 1 : 0);
    if (rows > VIEW_ROWS)
        rows = VIEW_ROWS;
    *first = v->rows > rows ? v->rows - rows : 0;
    return v->rows - *first;
}

static void draw_row(const View *v, int i, int y)
{
    const ViewMoves *m = &v->move[i];
    int last = i == v->rows - 1;
    draw_right(INK_DIM, SIDE_X + 11, y, m->number);
    gfx_text(screen, last ? m->black[0] ? INK_WHITE : INK_GOLD : INK_BONE2, SIDE_X + 15, y, m->white);
    gfx_text(screen, last ? INK_GOLD : INK_BONE2, SIDE_X + 44, y, m->black);
}

/* A move more, with nothing else new in the panel: the rows go up by one when they are full, and only those that differ are
 * drawn. The engine waits for this picture before it thinks. 0: the panel has to be drawn whole. */
static int draw_next_move(const View *v, int text_rows)
{
    int first, was_first, n = rows_shown(v, text_rows, &first), was = rows_shown(&shown, text_rows, &was_first), up = 0, k;
    if (fresh || v->page || shown.page || v->side_text != shown.side_text || !was)
        return 0;
    if (strcmp(v->move[first].number, shown.move[was_first].number) != 0)
        up = 1;
    if (n < was || n > was + 1 || (up && n > was))
        return 0;
    for (k = 0; k < was - up; k++)
        if (strcmp(v->move[first + k].number, shown.move[was_first + up + k].number) != 0)
            return 0;
    if (up)
        gfx_copy(screen, SIDE_X >> 4, PANEL_Y + 3, screen, SIDE_X >> 4, PANEL_Y + 3 + ROW_H, 20 - (SIDE_X >> 4), (was - 1) * ROW_H);
    for (k = 0; k < n; k++) {
        int i = first + k, o = was_first + up + k, y = PANEL_Y + 3 + ROW_H * k;
        if (o < shown.rows && (i == v->rows - 1) == (o == shown.rows - 1) && memcmp(&v->move[i], &shown.move[o], sizeof v->move[i]) == 0)
            continue;
        gfx_fill(screen, INK_PANEL, SIDE_X - 3, y, SIDE_W + 6, ROW_H);
        draw_row(v, i, y);
    }
    return 1;
}

static void draw_moves(const View *v)
{
    int y = PANEL_Y + 3, end = PANEL_END - (v->page ? 2 : 17), text_rows = 0, first, n;
    char line[40];
    if (v->side_text)
        text_rows = wrapped_lines(v->side_text, SIDE_W);
    if (draw_next_move(v, text_rows))
        return;
    gfx_fill(screen, INK_PANEL, SIDE_X - 3, PANEL_Y, SIDE_W + 6, end - PANEL_Y);
    if (!v->page) {
        n = rows_shown(v, text_rows, &first);
        for (; n > 0; n--, first++, y += ROW_H)
            draw_row(v, first, y);
        y = end - ROW_H * text_rows;
    }
    if (v->side_text) {
        const char *s = v->side_text;
        while ((s = wrap(s, SIDE_W, line)) != 0 && y + TEXT_ROWS <= end) {
            gfx_text(screen, v->page ? INK_WHITE : INK_DIM, SIDE_X, y, line);
            y += ROW_H;
        }
    }
}

static int moves_differ(const View *a, const View *b)
{
    return a->rows != b->rows || a->page != b->page || a->side_text != b->side_text || memcmp(a->move, b->move, sizeof a->move) != 0;
}

static void draw_value(const View *v)
{
    int y = PANEL_END - 17;
    if (v->page)
        return;
    gfx_fill(screen, INK_PANEL, SIDE_X - 3, y, SIDE_W + 6, 17);
    if (v->balance >= 0) {
        gfx_fill(screen, INK_GROUND, SIDE_X, y + 2, SIDE_W, 2);
        gfx_fill(screen, INK_GREEN, SIDE_X, y + 2, v->balance, 2);
    }
    gfx_text(screen, INK_BONE2, SIDE_X, y + 6, v->value);
    draw_right(INK_DIM, SIDE_END, y + 6, v->depth);
}

/* ---- the whole ---- */

void view_redraw(void)
{
    fresh = 1;
}

static void draw_bottom(const View *v)
{
    int y = BOTTOM + 1, w = BUTTON_X - 8;
    if (TALL) {
        if (fresh || strcmp(v->opening, shown.opening) != 0)
            draw_field(INK_GROUND, INK_GOLD, 4, y, w, v->opening);
        y += 9;
    }
    if (fresh || strcmp(v->line, shown.line) != 0 || v->idle != shown.idle || (!TALL && v->opening != shown.opening)) {
        static int stood;               /* a line stands there */
        static int from;                /* the first character drawn */
        const char *s = v->line;
        int width = gfx_text_width(s), x = 4, old = from, i = 0;
        while (width > w)               /* of a line too long, its end */
            width -= gfx_width(*s++);
        from = (int)(s - v->line);
        if (!fresh && TALL && stood && old == from)  /* what is typed at its end costs its own characters alone */
            while (s[i] && s[i] == shown.line[from + i])
                x += gfx_width(s[i++]);
        stood = 1;
        if (!TALL && v->idle && v->opening[0])
            draw_field(INK_GROUND, INK_GOLD, 4, y, w, v->opening);
        else
            draw_field(INK_GROUND, INK_WHITE, x, y, w + 4 - x, s + i);
        screen_drawn(v->line);
    }
    if (fresh || strcmp(v->button, shown.button) != 0) {
        int h = TALL ? 14 : 10, top = TALL ? BOTTOM + 3 : BOTTOM;
        gfx_fill(screen, INK_PANEL, BUTTON_X, top, BUTTON_W, h);
        gfx_text(screen, INK_WHITE, BUTTON_X + (BUTTON_W - gfx_text_width(v->button)) / 2, top + (TALL ? 3 : 1), v->button);
    }
}

/* While a line is typed nothing else changes. */
void view_typed(const View *v)
{
    draw_bottom(v);
    strcpy(shown.line, v->line);
    shown.idle = v->idle;
}

/* A page is left for the menu, which covers the board: its text beside the board and below goes as well. */
void view_page_ends(const char *button)
{
    View v = shown;
    v.side_text = 0;
    v.opening = "";
    v.button = button;
    v.line[0] = 0;
    draw_moves(&v);
    draw_bottom(&v);
    shown = v;
}

void view_show(const View *v)
{
    int i, turn = fresh || v->flip != shown.flip;
    screen_raw_keys(v->page);
    if (panel_rows) {                   /* a list lay over the board: the frame is whole, the squares are not */
        memset(square_shown, 0, sizeof square_shown);
        panel_rows = 0;
        turn = 1;
    }
    if (fresh) {
        gfx_fill(screen, INK_GROUND, 0, 0, 320, screen->height);
        gfx_fill(screen, INK_PANEL, 0, 0, FRAME_W, BOTTOM);
    }
    if (turn) {
        memset(square_shown, 0, sizeof square_shown);
        if (!fresh)
            gfx_fill(screen, INK_PANEL, 0, 0, FRAME_W, BOTTOM);
        draw_labels(v->flip);
    }
    if (!turn && v->slide_from >= 0 && shown.piece[v->slide_from] != ' ' && v->piece[v->slide_to] != ' ')
        slide(v);
    draw_squares(v);
    if (v->sound)
        screen_sound(v->sound);
    for (i = 0; i < 2; i++) {               /* the player at the bottom has the lower corner */
        int low = i == v->flip, y = low ? BOTTOM - 9 : 3, moves = v->to_move == i;
        if (turn || strcmp(v->name[i], shown.name[i]) != 0)
            draw_field(INK_GROUND, INK_WHITE, SIDE_X, y, 36, v->name[i]);
        if (turn || strcmp(v->time[i], shown.time[i]) != 0 || moves != (shown.to_move == i)) {
            gfx_fill(screen, INK_GROUND, SIDE_X + 36, y, SIDE_W - 36, TEXT_ROWS);
            draw_right(moves ? INK_GOLD : INK_DIM, SIDE_END, y, v->time[i]);
        }
        /* beside each player, the men that player has taken */
        if (turn || strcmp(v->lost[i ^ 1], shown.lost[i ^ 1]) != 0 || strcmp(v->ahead[i], shown.ahead[i]) != 0)
            draw_lost(v, i ^ 1, low ? BOTTOM - 20 : 15);
    }
    if (fresh || moves_differ(v, &shown))
        draw_moves(v);
    if (fresh || v->page != shown.page || v->balance != shown.balance || strcmp(v->value, shown.value) != 0 || strcmp(v->depth, shown.depth) != 0)
        draw_value(v);
    draw_bottom(v);
    if (fresh)
        view_colours(0);
    shown = *v;
    fresh = 0;
}

/* ---- a list over the board ---- */

static int row_y(int row)
{
    return BOARD_Y + 18 + row * panel_h;
}

void view_panel(const Panel *p)
{
    int i, whole = !panel_rows || p->title != panel_title || p->rows != panel_rows || p->label[0] != panel_first;
    if (whole) {
        screen_raw_keys(1);
        gfx_fill(screen, INK_PANEL, 0, 0, FRAME_W, BOTTOM);
        gfx_text(screen, INK_GOLD, BOARD_X, BOARD_Y + 3, p->title);
        gfx_fill(screen, INK_DIM, BOARD_X, BOARD_Y + 14, 8 * SQ_W - 9, 1);
        panel_h = (BOTTOM - 4 - row_y(0)) / p->rows;
        if (panel_h > 13)
            panel_h = 13;
        panel_rows = p->rows;
        panel_title = p->title;
        panel_first = p->label[0];
        screen_drawn(p->title);
    }
    for (i = 0; i < p->rows; i++) {
        int y = row_y(i), here = i == p->chosen, ink = here ? INK_WHITE : INK_BONE2, top = (panel_h - 9) / 2;
        static char stood[PANEL_ROWS][20];
        if (!whole && here == (i == panel_chosen) && strcmp(p->value[i] ? p->value[i] : "", stood[i]) == 0)
            continue;                   /* it stands there: drawn at every tick it would flicker */
        strcpy(stood[i], p->value[i] ? p->value[i] : "");     /* the longest value: "15 on average" */
        gfx_fill(screen, here ? INK_EBONY2 : INK_PANEL, BOARD_X - 4, y, 8 * SQ_W - 1, panel_h);
        if (p->label[i])
            gfx_text(screen, ink, BOARD_X, y + top, p->label[i]);
        if (p->value[i])
            draw_right(INK_GOLD, BOARD_X + 8 * SQ_W - 10, y + top, p->value[i]);
    }
    panel_chosen = p->chosen;
}

/* ---- the player ---- */

int view_open(int rows)
{
    screen = screen_open(rows);
    if (!screen)
        return 0;
    square_h = screen->height >= 256 ? 28 : 22;
    fresh = 1;                          /* the first picture brings the colours, when it is whole */
    return 1;
}

void view_colours(int palette)
{
    screen_colours(palettes[palette & 1]);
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
    int x = 0, y = 0, key = screen_wait(&x, &y);
    e->value = key;
    e->kind = key > 0 ? EV_KEY : key == HAND_END ? EV_END : key == HAND_MENU ? EV_MENU : key == HAND_TICK ? EV_TICK : EV_ELSEWHERE;
    if (key != HAND_CLICK)
        return;
    if (x >= BUTTON_X && y >= BOTTOM) {
        e->kind = EV_BUTTON;
    } else if (panel_rows) {
        if (x < FRAME_W && y >= row_y(0) && y < row_y(panel_rows)) {
            e->kind = EV_ROW;
            e->value = (y - row_y(0)) / panel_h;
        }
    } else if (x >= BOARD_X && x < BOARD_X + 8 * SQ_W && y >= BOARD_Y && y < BOARD_Y + 8 * square_h) {
        int column = (x - BOARD_X) / SQ_W, row = (y - BOARD_Y) / square_h;
        if (is_offer(&shown, column, row)) {
            e->kind = EV_CHOICE;
            e->value = offered[column - OFFER_COLUMN] - 'A' + 'a';
        } else {
            e->kind = EV_SQUARE;
            e->value = turned(column, row, shown.flip);
        }
    }
}
