/*
 * shapes.c -- the pieces of the flat board: outlines in shapes.def, drawn as smooth pictures of any size.
 *
 * GDI of Windows NT 4.0 and of ReactOS draws without smooth edges, and the two do not agree on wide pens. So the program draws the
 * pieces itself. A dot's cover is taken from the distance between its middle and the outline: half covered on the line, fully
 * from half a dot inside on. Only dots near a line need their distance, so the work grows with the length of the outline.
 *
 * Our own code, MIT licence.
 */
#include <math.h>
#include <string.h>
#include "board.h"
#include "shapes.h"

enum { LAST, BODY, LINE };              /* a filled part with its edge; a line inside */
#include "shapes.def"

static const short *const shapes[] = { 0, pawn_lines, knight_lines, bishop_lines, rook_lines, queen_lines, king_lines };

static const unsigned char ink[3] = { 31, 24, 20 }, paper[3] = { 250, 252, 255 };       /* blue, green, red */

static void lay(unsigned char *d, const unsigned char colour[3], float cover)
{
    int c = cover >= 1 ? 255 : (int)(255 * cover), i;
    if (c <= 0)
        return;
    for (i = 0; i < 3; i++)
        d[i] = (unsigned char)((colour[i] * c + d[i] * (255 - c) + 127) / 255);
    d[3] = (unsigned char)(c + (d[3] * (255 - c) + 127) / 255);
}

/* The square of each dot's distance from the lines, where it is less than reach; far stays elsewhere. */
#define FAR 1e9f
static void distances(float *work, int size, const short *p, int n, int closed, float reach)
{
    int i, x, y;
    float s = size / 10000.f;
    for (i = 0; i < size * size; i++)
        work[i] = FAR;
    for (i = 0; i < n - !closed; i++) {
        const short *q = p + 2 * i, *r = p + 2 * ((i + 1) % n);
        float ax = q[0] * s - .5f, ay = q[1] * s - .5f, bx = r[0] * s - .5f, by = r[1] * s - .5f, ux = bx - ax, uy = by - ay;
        float l = ux * ux + uy * uy;
        int x0 = (int)ceil((ax < bx ? ax : bx) - reach), x1 = (int)floor((ax > bx ? ax : bx) + reach);
        int y0 = (int)ceil((ay < by ? ay : by) - reach), y1 = (int)floor((ay > by ? ay : by) + reach);
        for (y = y0 < 0 ? 0 : y0; y <= y1 && y < size; y++)
            for (x = x0 < 0 ? 0 : x0; x <= x1 && x < size; x++) {
                float dx = x - ax, dy = y - ay, t = l > 0 ? (dx * ux + dy * uy) / l : 0;
                t = t < 0 ? 0 : t > 1 ? 1 : t;
                dx -= t * ux, dy -= t * uy;
                dx = dx * dx + dy * dy;
                if (dx < work[y * size + x])
                    work[y * size + x] = dx;
            }
    }
}

/* Makes the distances within the outline negative: a dot is inside if a line to its left end crosses the outline an odd number of
 * times. Every crossing turns the rest of its row. */
static void inside(float *work, int size, const short *p, int n)
{
    int i, x, y;
    float s = size / 10000.f;
    for (i = 0; i < size * size; i++)
        work[i] = work[i] >= FAR ? FAR : (float)sqrt(work[i]);
    for (i = 0; i < n; i++) {
        const short *q = p + 2 * i, *r = p + 2 * ((i + 1) % n);
        float ax = q[0] * s - .5f, ay = q[1] * s - .5f, bx = r[0] * s - .5f, by = r[1] * s - .5f;
        int y0, y1;
        if (ay > by) {
            float t = ay;
            ay = by, by = t;
            t = ax, ax = bx, bx = t;
        }
        y0 = (int)ceil(ay), y1 = (int)ceil(by);         /* ay <= y < by: a corner counts once */
        for (y = y0 < 0 ? 0 : y0; y < y1 && y < size; y++) {
            x = (int)ceil(ax + (y - ay) * (bx - ax) / (by - ay));
            for (x = x < 0 ? 0 : x; x < size; x++)
                work[y * size + x] = -work[y * size + x];
        }
    }
}

void shape_picture(unsigned char *dots, float *work, int size, int kind, int black)
{
    const unsigned char *body = black ? ink : paper, *line = black ? paper : ink;
    const short *p;
    float edge = EDGE * size / 20000.f, inner = INNER * size / 20000.f;
    float least = size < 24 ? .5f : .75f;       /* a line is never thinner than a dot and a half, in a move's small sign than one */
    int i;
    if (edge < least)
        edge = least;
    if (inner < .5f)
        inner = .5f;
    memset(dots, 0, 4 * size * size);
    for (p = shapes[kind]; *p != LAST; p += 2 + 2 * p[1]) {
        distances(work, size, p + 2, p[1], *p != LINE, edge + 1);
        if (*p == LINE) {
            for (i = 0; i < size * size; i++)
                if (work[i] < FAR)
                    lay(dots + 4 * i, line, inner + .5f - (float)sqrt(work[i]));
            continue;
        }
        inside(work, size, p + 2, p[1]);
        for (i = 0; i < size * size; i++) {
            float d = work[i];
            lay(dots + 4 * i, body, .5f - d);
            lay(dots + 4 * i, ink, edge + .5f - (float)fabs(d));
        }
    }
}
