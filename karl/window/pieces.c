/*
 * pieces.c -- the chess pieces, drawn at any size from circles and polygons.
 *
 * The shapes are those of CalcSim Chess MSX (msx/calcsim-chess-msx/program/tools/pieces.py, 10 Dec 2026), made for this project: a
 * box of 20 units, all shapes of a piece laid over one another. Drawn first with a thick black pen and then again filled
 * without one, they get one outline round the whole, and no line shows where two shapes meet.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include "board.h"
#include "window.h"

/* Tenths of a unit. A shape: its kind, the number of numbers that follow, the numbers. */
enum { END, OVAL, BLOCK, POLYGON_, LINE };      /* oval: middle and radii; block: a rounded foot; line: inside the piece */

#define FOOT BLOCK, 4, 35, 166, 165, 192, POLYGON_, 8, 50, 168, 62, 146, 138, 146, 150, 168

static const short pawn[] = {
    OVAL, 4, 100, 54, 31, 31, OVAL, 4, 100, 96, 39, 12, POLYGON_, 8, 76, 96, 124, 96, 146, 160, 54, 160, FOOT,
    LINE, 4, 64, 96, 136, 96, END };
static const short knight[] = {
    POLYGON_, 28, 56, 160, 62, 126, 84, 102, 70, 104, 46, 118, 30, 108, 30, 90, 74, 46, 80, 22, 96, 36, 118, 36, 148, 60, 164, 104,
    162, 160, FOOT, LINE, 6, 124, 50, 146, 84, 150, 130, LINE, 4, 86, 64, 92, 64, END };
static const short bishop[] = {
    OVAL, 4, 100, 19, 14, 14, POLYGON_, 14, 100, 26, 136, 68, 134, 96, 116, 114, 84, 114, 66, 96, 64, 68, OVAL, 4, 100, 120, 42, 12,
    POLYGON_, 8, 84, 120, 116, 120, 136, 156, 64, 156, FOOT, LINE, 4, 114, 52, 94, 84, LINE, 4, 62, 120, 138, 120, END };
static const short rook[] = {
    POLYGON_, 24, 46, 22, 70, 22, 70, 40, 88, 40, 88, 22, 112, 22, 112, 40, 130, 40, 130, 22, 154, 22, 154, 66, 46, 66,
    POLYGON_, 8, 60, 64, 140, 64, 144, 150, 56, 150, FOOT, LINE, 4, 54, 66, 146, 66, LINE, 4, 56, 148, 144, 148, END };
static const short queen[] = {
    OVAL, 4, 34, 42, 12, 12, OVAL, 4, 66, 26, 12, 12, OVAL, 4, 100, 20, 12, 12, OVAL, 4, 134, 26, 12, 12, OVAL, 4, 166, 42, 12, 12,
    POLYGON_, 22, 36, 46, 62, 106, 66, 32, 88, 96, 100, 24, 112, 96, 134, 32, 138, 106, 164, 46, 144, 122, 56, 122,
    OVAL, 4, 100, 124, 46, 12, POLYGON_, 8, 64, 124, 136, 124, 146, 160, 54, 160, FOOT, LINE, 4, 56, 122, 144, 122, END };
static const short king[] = {
    POLYGON_, 8, 91, 6, 109, 6, 109, 52, 91, 52, POLYGON_, 8, 76, 18, 124, 18, 124, 34, 76, 34,
    POLYGON_, 18, 100, 50, 126, 44, 164, 60, 162, 88, 136, 124, 64, 124, 38, 88, 36, 60, 74, 44,
    OVAL, 4, 100, 126, 46, 12, POLYGON_, 8, 64, 126, 136, 126, 146, 160, 54, 160, FOOT,
    LINE, 4, 100, 54, 100, 116, LINE, 4, 56, 124, 144, 124, END };
static const short *const shapes[] = { 0, pawn, knight, bishop, rook, queen, king };

static void shape(HDC dc, const short *s, int x, int y, int size, int lines)
{
    POINT p[16];
    int i, n;
    for (; *s != END; s += 2 + s[1]) {
        n = s[1] / 2;
        if ((*s == LINE) != lines)
            continue;
        for (i = 0; i < n; i++) {
            p[i].x = x + MulDiv(s[2 + 2 * i], size, 200);
            p[i].y = y + MulDiv(s[3 + 2 * i], size, 200);
        }
        if (*s == OVAL)
            Ellipse(dc, x + MulDiv(s[2] - s[4], size, 200), y + MulDiv(s[3] - s[5], size, 200),
                    x + MulDiv(s[2] + s[4], size, 200) + 1, y + MulDiv(s[3] + s[5], size, 200) + 1);
        else if (*s == BLOCK)
            RoundRect(dc, p[0].x, p[0].y, p[1].x + 1, p[1].y + 1, size / 12 + 1, size / 12 + 1);
        else if (*s == LINE)
            Polyline(dc, p, n);
        else
            Polygon(dc, p, n);
    }
}

/* The piece in the square whose upper left corner is x, y. */
void draw_piece(HDC dc, int piece, int x, int y, int square)
{
    const short *s = shapes[KIND(piece)];
    int white = COLOUR(piece) == WHITE, size = square * 9 / 10, line = square / 32 + 1;
    HPEN round = CreatePen(PS_SOLID, 2 * line + 1, RGB(0, 0, 0));
    HPEN inside = CreatePen(PS_SOLID, line, white ? RGB(0, 0, 0) : RGB(255, 255, 255));
    HGDIOBJ pen = SelectObject(dc, round), brush = SelectObject(dc, GetStockObject(BLACK_BRUSH));

    x += (square - size) / 2;
    y += (square - size) / 2;
    shape(dc, s, x, y, size, 0);
    SelectObject(dc, GetStockObject(NULL_PEN));
    SelectObject(dc, GetStockObject(white ? WHITE_BRUSH : BLACK_BRUSH));
    shape(dc, s, x, y, size, 0);
    SelectObject(dc, inside);
    shape(dc, s, x, y, size, 1);
    SelectObject(dc, pen);
    SelectObject(dc, brush);
    DeleteObject(round);
    DeleteObject(inside);
}
