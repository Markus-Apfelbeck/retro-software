/*
 * pieces.c -- the pieces on the screen: smooth pictures (shapes.c), laid over whatever is there. Those of the board and the small ones in
 * the moves have a size each, and each set is drawn once for its size.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include "board.h"
#include "shapes.h"
#include "window.h"

typedef struct {
    int side;                           /* of a picture in dots, 0 when there are none */
    unsigned char *pictures;            /* sixteen, by the piece's number; then room for the work */
    unsigned char made[16];
    HDC memory;
    HBITMAP bitmap;
    HGDIOBJ empty;                      /* what the memory held before the bitmap */
    unsigned char *ground;              /* the bitmap's dots, four bytes each, the first row on top */
} Set;

/* Room for pictures of this size; 0 if Windows has none. */
static int prepare(Set *s, HDC dc, int size)
{
    BITMAPINFO b;
    if (size == s->side)
        return 1;
    if (!s->memory && (s->memory = CreateCompatibleDC(dc)) == NULL)
        return 0;
    ZeroMemory(&b, sizeof b);
    b.bmiHeader.biSize = sizeof b.bmiHeader;
    b.bmiHeader.biWidth = size;
    b.bmiHeader.biHeight = -size;
    b.bmiHeader.biPlanes = 1;
    b.bmiHeader.biBitCount = 32;
    if (s->bitmap) {                    /* a bitmap in use can't be deleted */
        SelectObject(s->memory, s->empty);
        DeleteObject(s->bitmap);
    }
    s->bitmap = NULL;
    s->side = 0;
    if (s->pictures)
        HeapFree(GetProcessHeap(), 0, s->pictures);
    s->pictures = HeapAlloc(GetProcessHeap(), 0, 17 * 4 * size * size);
    if (!s->pictures)
        return 0;
    s->bitmap = CreateDIBSection(dc, &b, DIB_RGB_COLORS, (void **)&s->ground, NULL, 0);
    if (!s->bitmap)
        return 0;
    s->empty = SelectObject(s->memory, s->bitmap);
    ZeroMemory(s->made, sizeof s->made);
    s->side = size;
    return 1;
}

static void lay(Set *s, HDC dc, int piece, int x, int y, int size)
{
    unsigned char *p, *g;
    int i, n = 4 * size * size;
    if (!prepare(s, dc, size))
        return;
    p = s->pictures + piece * n;
    if (!s->made[piece])
        shape_picture(p, (float *)(s->pictures + 16 * n), size, KIND(piece), COLOUR(piece) == BLACK);
    s->made[piece] = 1;
    BitBlt(s->memory, 0, 0, size, size, dc, x, y, SRCCOPY);
    GdiFlush();                         /* the dots are read and written here without GDI */
    for (g = s->ground, i = 0; i < n; i += 4, g += 4, p += 4)
        if (p[3]) {
            g[0] = SHAPE_OVER(g[0], p[0], p[3]);
            g[1] = SHAPE_OVER(g[1], p[1], p[3]);
            g[2] = SHAPE_OVER(g[2], p[2], p[3]);
        }
    BitBlt(dc, x, y, size, size, s->memory, 0, 0, SRCCOPY);
}

/* The piece in the square whose upper left corner is x, y. */
void draw_piece(HDC dc, int piece, int x, int y, int square)
{
    static Set board;
    lay(&board, dc, piece, x, y, square);
}

/* The sign of a piece within a move, as books have it: in outline for both sides. */
void draw_sign(HDC dc, int kind, int x, int y, int size)
{
    static Set signs;
    lay(&signs, dc, MAKE_PIECE(WHITE, kind), x, y, size);
}
