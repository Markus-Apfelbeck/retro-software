/*
 * regis.c -- dchess: the ReGIS streams for the VT340 (see regis.h).
 *
 * References: VT330/VT340 Graphics Programming, EK-VT3XX-GP-002 (May 1988): ch. 2 Screen control
 * (colour map, erase), ch. 3 Write control (W(I n), overlay), ch. 4 Position, ch. 6 Fill,
 * ch. 7 Text, ch. 8 Load (alphabets), ch. 15 Report (graphics input).
 *
 * The piece patterns are drawn for this project (tools/regis.py has the same pictures as text);
 * nothing is copied from another chess program.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "regis.h"

#define REGIS_IN "\033P0p"      /* DCS 0 p: enter ReGIS (GP ch. 1) */
#define REGIS_OUT "\033\\"      /* ST */

#define PIECE_W 48
#define PIECE_H 40

/* colour-map entries (GP ch. 2, HLS: hue 0 blue, 120 red, 240 green) */
#define C_BG 0
#define C_LIGHT 1
#define C_DARK 2
#define C_WHITE 3
#define C_BLACK 4
#define C_MARK 5
#define C_FRAME 6
#define C_TEXT 7

static const char *const colour_map =
    "S(M0(AH0L8S0)1(AH180L72S45)2(AH150L38S50)3(AH0L96S0)4(AH0L12S0)5(AH240L45S60)6(AH0L55S0)7(AH0L82S0))";

static const char *const text_setup = "T(A1,U[16,20],S[16,20])T[16,0]";

/* 24 x 20 silhouettes in the order k q r b n p: '#' body, 'o' an inner line in the outline
 * colour. The outline layer is every pixel next to the body (8 neighbours) plus the 'o'. */
static const char *const art[6][20] = {
    {   "...........##...........", "..........####..........", "...........##...........",
        ".........######.........", "...###....####....###...", "..#####...####...#####..",
        ".#######.######.#######.", ".######################.", ".#####o####oo####o#####.",
        "..#####o##oooo##o#####..", "...#####o######o#####...", "....################....",
        ".....##############.....", ".....oooooooooooooo.....", ".....##############.....",
        "....################....", "...##################...", "...##################...",
        "........................", "........................" },
    {   ".##........##........##.", ".##...##...##...##...##.", "..#...##...##...##...#..",
        "..##..##..####..##..##..", "..##..###.####.###..##..", "..###.############.###..",
        "...################.#...", "...##################...", "...##################...",
        "....################....", "....################....", ".....oooooooooooooo.....",
        ".....##############.....", "......############......", ".....##############.....",
        "....################....", "...##################...", "...##################...",
        "........................", "........................" },
    {   "........................", "....###..####..###......", "....###..####..###......",
        "....##############......", "....##############......", ".....############.......",
        ".....oooooooooooo.......", "......##########........", "......##########........",
        "......##########........", "......##########........", "......##########........",
        "......##########........", ".....oooooooooooo.......", ".....############.......",
        "....##############......", "...################.....", "...################.....",
        "........................", "........................" },
    {   "...........##...........", "..........####..........", "...........##...........",
        "..........####..........", ".........######.........", "........###o####........",
        ".......###o######.......", ".......##o#######.......", ".......##########.......",
        "........########........", ".........######.........", "........oooooooo........",
        ".........######.........", "........########........", ".......##########.......",
        "....################....", "...######......######...", "...#####........#####...",
        "........................", "........................" },
    {   "..........#..#..........", ".........######.........", "........#########.......",
        ".......###o#######......", "......#############.....", ".....###############....",
        "....#######.########....", "...######....########...", "...#####.....########...",
        "....###.....#########...", "...........#########....", "..........##########....",
        ".........##########.....", "........###########.....", ".......############.....",
        "......oooooooooooooo....", "......##############....", ".....################...",
        ".....################...", "........................" },
    {   "........................", "........................", "........................",
        "..........####..........", ".........######.........", "........########........",
        "........########........", ".........######.........", "..........####..........",
        ".........######.........", "..........####..........", "..........####..........",
        ".........######.........", "........########........", ".......##########.......",
        "......############......", ".....##############.....", ".....##############.....",
        "........................", "........................" }
};

static const char kinds[] = "kqrbnp";

void out_flush(Out *o)
{
    if (o->n > 0)
        o->flush(o->buf, o->n);
    o->n = 0;
}

void out_str(Out *o, const char *s)
{
    int len = (int)strlen(s);
    while (len > 0) {
        int room = OUT_SIZE - o->n, k = len < room ? len : room;
        memcpy(o->buf + o->n, s, (unsigned)k);
        o->n += k;
        s += k;
        len -= k;
        if (o->n == OUT_SIZE)
            out_flush(o);
    }
}

/* The call letter of kind k (0-5), layer l (0 body, 1 line), cell c (0-5): 72 of the printable
 * characters from '!' on, skipping the two quotes, which delimit ReGIS strings. */
static int letter(int k, int l, int c)
{
    int i = (k * 2 + l) * 6 + c, ch;
    for (ch = 0x21; ch < 0x7f; ch++) {
        if (ch == '\'' || ch == '"')
            continue;
        if (i-- == 0)
            return ch;
    }
    return '?';
}

/* Pixel (x, y) of layer l of kind k: 1 if set. */
static int layer_pixel(int k, int l, int x, int y)
{
    int c = art[k][y][x], dx, dy;
    if (l == 0)
        return c == '#';
    if (c == 'o')
        return 1;
    if (c == '#')
        return 0;
    for (dy = -1; dy <= 1; dy++)
        for (dx = -1; dx <= 1; dx++) {
            int yy = y + dy, xx = x + dx;
            if (yy >= 0 && yy < 20 && xx >= 0 && xx < 24 && art[k][yy][xx] != '.')
                return 1;
        }
    return 0;
}

void rg_load(Out *o)
{
    char t[40];
    int k, l, c, y, x;
    out_str(o, REGIS_IN);
    out_str(o, "L(A1\"CHESS\")");
    for (k = 0; k < 6; k++)
        for (l = 0; l < 2; l++)
            for (c = 0; c < 6; c++) {
                int cx = c % 3, cy = c / 3;
                sprintf(t, "\"%c\"", letter(k, l, c));
                out_str(o, t);
                for (y = 0; y < 10; y++) {
                    int v = 0;
                    for (x = 0; x < 8; x++)
                        if (layer_pixel(k, l, cx * 8 + x, cy * 10 + y))
                            v |= 0x80 >> x;
                    sprintf(t, "%02X", v);
                    out_str(o, t);
                }
            }
    out_str(o, REGIS_OUT);
}

static void sq_xy(int sq, int *x, int *y)
{
    *x = BOARD_X + (sq % 8) * SQ_W;
    *y = BOARD_Y + (7 - sq / 8) * SQ_H;
}

static void square(Out *o, int sq, int mark)
{
    char t[80];
    int x, y, colour = mark ? C_MARK : ((sq % 8 + sq / 8) % 2 ? C_LIGHT : C_DARK);
    sq_xy(sq, &x, &y);
    sprintf(t, "W(I%d)P[%d,%d]F(V[+%d][,+%d][-%d][,-%d])", colour, x, y,
            SQ_W - 1, SQ_H - 1, SQ_W - 1, SQ_H - 1);
    out_str(o, t);
}

static void piece(Out *o, int sq, int p)
{
    char t[80];
    const char *kp = strchr(kinds, p >= 'a' ? p : p - 'A' + 'a');
    int k = kp ? (int)(kp - kinds) : 5, white = p < 'a', x, y, l;
    sq_xy(sq, &x, &y);
    x += (SQ_W - PIECE_W) / 2;
    y += (SQ_H - PIECE_H) / 2;
    for (l = 0; l < 2; l++) {
        int colour = (l == 0) == white ? C_WHITE : C_BLACK;
        sprintf(t, "W(I%d)P[%d,%d]T\"%c%c%c\"P[%d,%d]T\"%c%c%c\"", colour, x, y,
                letter(k, l, 0), letter(k, l, 1), letter(k, l, 2), x, y + 20,
                letter(k, l, 3), letter(k, l, 4), letter(k, l, 5));
        out_str(o, t);
    }
}

/* One square redrawn: its colour (or the mark), then its piece, if any. */
static void redraw(Out *o, const char *board, int sq, int mark)
{
    square(o, sq, mark);
    if (board[sq])
        piece(o, sq, board[sq]);
}

void rg_full(Out *o, const char *board)
{
    char t[96];
    int sq, f, r;
    out_str(o, REGIS_IN);
    out_str(o, colour_map);
    out_str(o, "S(I0)S(E)");
    /* the board: one light fill, then the 32 dark squares */
    sprintf(t, "W(I%d)P[%d,%d]F(V[+%d][,+%d][-%d][,-%d])", C_LIGHT, BOARD_X, BOARD_Y,
            8 * SQ_W - 1, 8 * SQ_H - 1, 8 * SQ_W - 1, 8 * SQ_H - 1);
    out_str(o, t);
    for (sq = 0; sq < 64; sq++)
        if ((sq % 8 + sq / 8) % 2 == 0)
            square(o, sq, 0);
    /* coordinates in the built-in alphabet, size 1 */
    sprintf(t, "W(I%d)T(A0,S1)", C_FRAME);
    out_str(o, t);
    for (f = 0; f < 8; f++) {
        sprintf(t, "P[%d,%d]T\"%c\"", BOARD_X + f * SQ_W + 26, BOARD_Y + 8 * SQ_H + 4, 'a' + f);
        out_str(o, t);
    }
    for (r = 0; r < 8; r++) {
        sprintf(t, "P[%d,%d]T\"%d\"", BOARD_X + 8 * SQ_W + 6, BOARD_Y + (7 - r) * SQ_H + 14, r + 1);
        out_str(o, t);
    }
    out_str(o, text_setup);
    for (sq = 0; sq < 64; sq++)
        if (board[sq])
            piece(o, sq, board[sq]);
    out_str(o, REGIS_OUT);
}

void rg_move(Out *o, const char *after, int from, int to, int castle, int ep,
             int old_from, int old_to)
{
    int list[4], n = 0, i, j;
    list[n++] = from;
    list[n++] = to;
    if (castle) {
        list[n++] = to > from ? from + 3 : from - 4;    /* the rook's square before ... */
        list[n++] = to > from ? from + 1 : from - 1;    /* ... and after */
    }
    if (ep)
        list[n++] = after[to] == 'P' ? to - 8 : to + 8; /* the pawn taken en passant */
    out_str(o, REGIS_IN);
    out_str(o, text_setup);
    for (j = 0; j < 2; j++) {
        int sq = j ? old_to : old_from, seen = 0;
        if (sq < 0)
            continue;
        for (i = 0; i < n; i++)
            seen |= list[i] == sq;
        if (!seen)
            redraw(o, after, sq, 0);
    }
    for (i = 0; i < n; i++)
        redraw(o, after, list[i], list[i] == from || list[i] == to);
    out_str(o, REGIS_OUT);
}

void rg_diff(Out *o, const char *before, const char *after,
             int old_from, int old_to, int new_from, int new_to)
{
    int sq, any = 0;
    for (sq = 0; sq < 64; sq++) {
        int was = sq == old_from || sq == old_to, now = sq == new_from || sq == new_to;
        if (before[sq] == after[sq] && was == now)
            continue;
        if (!any) {
            out_str(o, REGIS_IN);
            out_str(o, text_setup);
            any = 1;
        }
        redraw(o, after, sq, now);
    }
    if (any)
        out_str(o, REGIS_OUT);
}

void rg_mark(Out *o, const char *board, int sq, int mark)
{
    out_str(o, REGIS_IN);
    out_str(o, text_setup);
    redraw(o, board, sq, mark);
    out_str(o, REGIS_OUT);
}

/* Text for a ReGIS string: a quote would end it, so quotes become apostrophes; at most 26
 * characters fit a panel line, 70 the status line. */
static void text(Out *o, const char *s, int max)
{
    char t[80];
    int i;
    for (i = 0; s[i] && i < max && i < (int)sizeof t - 1; i++)
        t[i] = s[i] == '"' ? '\'' : (s[i] < ' ' || s[i] > '~' ? ' ' : s[i]);
    t[i] = 0;
    out_str(o, "T\"");
    out_str(o, t);
    out_str(o, "\"");
}

void rg_panel_clear(Out *o)
{
    char t[80];
    out_str(o, REGIS_IN);
    sprintf(t, "W(I%d)P[%d,%d]F(V[+%d][,+%d][-%d][,-%d])", C_BG, PANEL_X - 4, PANEL_Y,
            243, PANEL_LINES * LINE_H - 1, 243, PANEL_LINES * LINE_H - 1);
    out_str(o, t);
    out_str(o, REGIS_OUT);
}

void rg_panel_line(Out *o, int line, const char *s)
{
    char t[80];
    int y = PANEL_Y + LINE_H * line;
    out_str(o, REGIS_IN);
    sprintf(t, "W(I%d)P[%d,%d]F(V[+%d][,+%d][-%d][,-%d])", C_BG, PANEL_X - 4, y,
            243, LINE_H - 1, 243, LINE_H - 1);
    out_str(o, t);
    sprintf(t, "W(I%d)T(A0,S1)P[%d,%d]", C_TEXT, PANEL_X, y);
    out_str(o, t);
    text(o, s, 26);
    out_str(o, REGIS_OUT);
}

void rg_status(Out *o, const char *s)
{
    char t[80];
    out_str(o, REGIS_IN);
    sprintf(t, "W(I%d)P[0,10]F(V[+799][,+23][-799][,-23])", C_BG);
    out_str(o, t);
    sprintf(t, "W(I%d)T(A0,S1)P[%d,12]", C_TEXT, BOARD_X);
    out_str(o, t);
    text(o, s, STATUS_COLS);
    out_str(o, REGIS_OUT);
}

#define STATUS_CW 9

void rg_screen(Out *o)
{
    out_str(o, "\033[?25l\033[0$~");
}

void rg_screen_end(Out *o)
{
    out_str(o, "\033[?25h\033[1$~");
}

void rg_status_char(Out *o, int col, int c)
{
    char t[48];
    out_str(o, REGIS_IN);
    sprintf(t, "W(I%d)T(A0,S1)P[%d,12]T\"%c\"", C_TEXT, BOARD_X + STATUS_CW * col,
            c == '"' ? '\'' : c);
    out_str(o, t);
    out_str(o, REGIS_OUT);
}

void rg_status_erase(Out *o, int col)
{
    char t[64];
    out_str(o, REGIS_IN);
    sprintf(t, "W(I%d)P[%d,10]F(V[+%d][,+23][-%d][,-23])", C_BG, BOARD_X + STATUS_CW * col,
            STATUS_CW - 1, STATUS_CW - 1);
    out_str(o, t);
    out_str(o, REGIS_OUT);
}

void rg_point(Out *o, int sq)
{
    char t[48];
    int x, y;
    sq_xy(sq, &x, &y);
    sprintf(t, "P[%d,%d]R(P(I))", x + SQ_W / 2, y + SQ_H / 2);
    out_str(o, REGIS_IN);
    out_str(o, t);
    out_str(o, REGIS_OUT);
}

void rg_point_xy(Out *o, int x, int y)
{
    char t[48];
    sprintf(t, "P[%d,%d]R(P(I))", x, y);
    out_str(o, REGIS_IN);
    out_str(o, t);
    out_str(o, REGIS_OUT);
}

int rg_square_at(int x, int y)
{
    int f, r;
    if (x < BOARD_X || y < BOARD_Y || x >= BOARD_X + 8 * SQ_W || y >= BOARD_Y + 8 * SQ_H)
        return -1;
    f = (x - BOARD_X) / SQ_W;
    r = 7 - (y - BOARD_Y) / SQ_H;
    return r * 8 + f;
}

/*
 * The report parser. States: 0 outside the brackets, 1 in x, 2 in y. A byte outside the
 * brackets that is not the CR after them is the key (only the first one counts). Complete when
 * the position, its CR and a key have all been seen, in whichever order the terminal sent them.
 */
void report_init(Report *r)
{
    memset(r, 0, sizeof *r);
}

int report_feed(Report *r, int c)
{
    c &= 0x7f;                  /* 7-bit line, parity stripped */
    switch (r->state) {
    case 1:
        if (c >= '0' && c <= '9')
            r->x = r->x * 10 + (c - '0');
        else if (c == ',')
            r->state = 2;
        return 0;
    case 2:
        if (c >= '0' && c <= '9')
            r->y = r->y * 10 + (c - '0');
        else if (c == ']') {
            r->state = 0;
            r->have_pos = 1;
        }
        return 0;
    case 3:                     /* after ESC: a button's CSI, or ESC itself as the key */
        if (c == '[') {
            r->state = 4;
            r->num = 0;
            return 0;
        }
        r->state = 0;
        if (!r->have_key) {
            r->key = 27;
            r->have_key = 1;
        }
        break;                  /* and c is taken below */
    case 4:                     /* ESC [ digits ~ */
        if (c >= '0' && c <= '9') {
            r->num = r->num * 10 + (c - '0');
            return 0;
        }
        r->state = 0;
        if (!r->have_key) {
            r->key = c == '~' ? KEY_BUTTON + r->num : 0;
            r->have_key = 1;
        }
        return r->have_pos && r->got_cr && r->have_key;
    }
    if (c == 27) {
        r->state = 3;
        if (r->have_key && !r->have_pos) {   /* a key typed outside input, then a button or ESC */
            r->stray = r->key;
            r->have_key = 0;
            return 2;
        }
        return 0;
    }
    if (c == '[' && !r->have_pos) {
        r->state = 1;
        r->x = r->y = 0;
    } else if (c == '\r' && r->have_pos && !r->got_cr)
        r->got_cr = 1;
    else if (!r->have_key) {
        r->key = c;
        r->have_key = 1;
    } else if (!r->have_pos && r->state == 0) {
        r->stray = r->key;
        r->key = c;
        return 2;
    }
    return r->have_pos && r->got_cr && r->have_key;
}
