/*
 * moves.c -- moves in the list and in Karl's line, with the language's letters for the pieces or with small signs of them.
 *
 * Only what is seen is changed: files and the clipboard have English letters always (pgn.c).
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <string.h>
#include "board.h"
#include "texts.h"
#include "window.h"

/* A sign is drawn in a square of 18 dots, whose piece is some 14 high, beside a text of 13. The pieces are of different width and do not
 * stand in the middle of the square: before each lies this empty margin, less one dot, and it takes this much of the line, a dot free on
 * both sides. In the order of board.h. */
#define SQUARE 18
static const char margin[] = { 0, 0, 2, 3, 3, 2, 2 }, advance[] = { 0, 0, 13, 12, 12, 14, 14 };

static int kind_of(char c)
{
    static const char letters[] = "  NBRQK";            /* in the order of board.h */
    const char *p = c > ' ' ? strchr(letters, c) : NULL;
    return p ? (int)(p - letters) : 0;
}

/* Goes over the moves, draws them if asked to, and returns their width. */
static int go(HDC dc, const char *m, int n, int signs, int x, int y, int draw)
{
    char t[300];
    SIZE size;
    int i = 0, k, begin = x;
    if (n > (int)sizeof t - 1)
        n = sizeof t - 1;
    CopyMemory(t, m, n);
    t[n] = 0;
    if (!signs)
        own_letters(t);
    while (i < n) {
        int first = i;
        if (signs && (k = kind_of(t[i])) != 0) {
            if (draw)
                draw_sign(dc, k, x - margin[k], y - 3, SQUARE);
            x += advance[k];
            i++;
            continue;
        }
        while (i < n && !(signs && kind_of(t[i])))
            i++;
        if (draw)
            TextOutA(dc, x, y, t + first, i - first);
        GetTextExtentPoint32A(dc, t + first, i - first, &size);
        x += size.cx;
    }
    return x - begin;
}

int moves_width(HDC dc, const char *moves, int signs)
{
    return go(dc, moves, lstrlenA(moves), signs, 0, 0, 0);
}

void moves_draw(HDC dc, const char *moves, int signs, int x, int y)
{
    go(dc, moves, lstrlenA(moves), signs, x, y, 1);
}

void moves_wrapped(HDC dc, const char *m, int signs, const RECT *r)
{
    int x = r->left, y = r->top, line = signs ? MOVES_LINE : MOVES_LINE - 3, space = go(dc, " ", 1, 0, 0, 0, 0);
    while (*m) {
        int n = (int)strcspn(m, " "), width = go(dc, m, n, signs, 0, 0, 0);
        if (x > r->left && x + width > r->right) {
            x = r->left;
            y += line;
        }
        if (y + line > r->bottom + 2)
            return;
        go(dc, m, n, signs, x, y, 1);
        x += width + space;
        m += n;
        m += strspn(m, " ");
    }
}
