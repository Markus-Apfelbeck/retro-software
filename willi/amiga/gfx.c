/*
 * gfx.c -- drawing into four bit planes (gfx.h). The processor draws and not the blitter: the pieces of a chess board are small, the
 * ROM's drawing calls cost more than the points themselves (a square with its man took 4 to 6 ms through them),
 * and the picture is the same on every ROM. Nothing here runs while the engine thinks.
 *
 * Our own code, MIT licence.
 */
#include "gfx.h"
#include "art.h"

typedef unsigned long ULong;            /* at least 32 bits */

/* A 68000 word or long in the picture; both lie on even addresses. A host may keep its bytes the other way round. */
#ifdef __m68k__
#define GET16(p) (*(const unsigned short *)(const void *)(p))
#define PUT16(p, v) (*(unsigned short *)(void *)(p) = (unsigned short)(v))
#define GET32(p) (*(const ULong *)(const void *)(p))
#define PUT32(p, v) (*(ULong *)(void *)(p) = (v))
#else
static ULong get16(const unsigned char *p) { return ((ULong)p[0] << 8) | p[1]; }
static void put16(unsigned char *p, ULong v) { p[0] = (unsigned char)(v >> 8); p[1] = (unsigned char)v; }
#define GET16(p) get16(p)
#define PUT16(p, v) put16(p, v)
#define GET32(p) (get16(p) << 16 | get16((p) + 2))
#define PUT32(p, v) (put16(p, ((v) >> 16) & 0xffff), put16((p) + 2, (v) & 0xffff))
#endif

void gfx_fill(const Canvas *c, int ink, int x, int y, int w, int h)
{
    int first = x >> 4, last = (x + w - 1) >> 4, i, p, j;
    unsigned int left = 0xffffu >> (x & 15), right = (0xffffu << (15 - ((x + w - 1) & 15))) & 0xffffu;
    if (w <= 0 || h <= 0)
        return;
    if (first == last)
        left &= right;
    for (p = 0; p < 4; p++) {
        unsigned char *row = c->plane[p] + y * c->row_bytes + 2 * first;
        unsigned int on = ink >> p & 1 ? 0xffffu : 0;
        for (j = 0; j < h; j++, row += c->row_bytes) {
            unsigned char *q = row;
            PUT16(q, (GET16(q) & ~left) | (on & left));
            if (first != last) {
                q += 2;
                for (i = last - first - 1; i > 0; i--, q += 2)
                    PUT16(q, on);
                PUT16(q, (GET16(q) & ~right) | (on & right));
            }
        }
    }
}

/* A row of up to 32 points, highest bit first, at x: a long and the word behind it. */
void gfx_man(const Canvas *c, int black, int kind, int rows, int x, int y)
{
    const art_row *a = rows == 28 ? art_men28[kind] : art_men22[kind];
    int shift = x & 15, at = y * c->row_bytes + (x >> 4) * 2, j, p;
    for (j = 0; j < rows; j++, a++, at += c->row_bytes) {
        ULong ink[4], mask = a->plane[0] | a->plane[1] | a->plane[2], keep = ~(mask >> shift), tail = 0;
        if (!mask)
            continue;
        ink[0] = a->plane[0];
        ink[1] = a->plane[1];
        ink[2] = a->plane[2];
        ink[3] = 0;
        if (black) {                    /* 7 and 6 become 10, 5 becomes 9, 4 becomes 8; 3, the line, stays */
            ink[0] &= ~(a->plane[1] & a->plane[2]);
            ink[3] = a->plane[2];
            ink[2] = 0;
        }
        if (shift > 4)                  /* the points beyond the long */
            tail = (mask << (16 - shift)) & 0xffff;
        for (p = 0; p < 4; p++) {
            unsigned char *q = c->plane[p] + at;
            PUT32(q, (GET32(q) & keep) | (ink[p] >> shift));
            if (tail)
                PUT16(q + 4, (GET16(q + 4) & ~tail) | ((ink[p] << (16 - shift)) & 0xffff));
        }
    }
}

/* Rows of up to 16 points in one ink; bits holds the points from bit 15 down. */
static void points(const Canvas *c, int ink, int x, int y, const unsigned short *bits, int rows)
{
    long at = (long)y * c->row_bytes + (x >> 4) * 2;
    int shift = x & 15, step = c->row_bytes, on[4], j, p;
    for (p = 0; p < 4; p++)
        on[p] = ink >> p & 1;
    for (j = 0; j < rows; j++, at += step) {    /* the shift, the 68000's dear part, once for the four planes */
        ULong v;
        if (!bits[j])
            continue;
        v = (ULong)bits[j] << 16 >> shift;
        if (!(v & 0xffff)) {            /* most: within one word */
            unsigned short w = (unsigned short)(v >> 16);
            for (p = 0; p < 4; p++) {
                unsigned char *q = c->plane[p] + at;
                PUT16(q, on[p] ? GET16(q) | w : GET16(q) & ~w);
            }
        } else
            for (p = 0; p < 4; p++) {
                unsigned char *q = c->plane[p] + at;
                PUT32(q, on[p] ? GET32(q) | v : GET32(q) & ~v);
            }
    }
}

void gfx_dot(const Canvas *c, int ink, int x, int y)
{
    static const unsigned short dot[8] = { 0x3c00, 0x7e00, 0xff00, 0xff00, 0xff00, 0xff00, 0x7e00, 0x3c00 };
    points(c, ink, x, y, dot, 8);
}

void gfx_icon(const Canvas *c, int kind, int body, int edge, int x, int y)
{
    points(c, body, x, y, art_icons[kind][0], ICON_ROWS);
    points(c, edge, x, y, art_icons[kind][1], ICON_ROWS);
}

static const art_glyph *glyph(char ch)
{
    int i = (unsigned char)ch - 32;
    return &art_font[i >= 0 && i < ART_GLYPHS && art_font[i].width ? i : '?' - 32];
}

int gfx_text(const Canvas *c, int ink, int x, int y, const char *s)
{
    for (; *s; s++) {
        const art_glyph *g = glyph(*s);
        unsigned short rows[TEXT_ROWS];
        int j;
        for (j = 0; j < TEXT_ROWS; j++)
            rows[j] = (unsigned short)(g->rows[j] << 8);
        points(c, ink, x, y, rows, TEXT_ROWS);
        x += g->width + 1;
    }
    return x;
}

int gfx_width(char ch)
{
    return glyph(ch)->width + 1;
}

int gfx_text_width(const char *s)
{
    int w = 0;
    for (; *s; s++)
        w += glyph(*s)->width + 1;
    return w ? w - 1 : 0;
}

void gfx_copy(const Canvas *to, int to_word, int to_y, const Canvas *from, int from_word, int from_y, int words, int rows)
{
    int p, i, j;
    for (p = 0; p < 4; p++) {
        unsigned char *d = to->plane[p] + to_y * to->row_bytes + 2 * to_word;
        const unsigned char *s = from->plane[p] + from_y * from->row_bytes + 2 * from_word;
        for (j = 0; j < rows; j++, d += to->row_bytes, s += from->row_bytes)
            for (i = 0; i < 2 * words; i += 2)
                PUT16(d + i, GET16(s + i));
    }
}
