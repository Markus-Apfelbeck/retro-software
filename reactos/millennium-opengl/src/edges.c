/*
 * edges: cut_triangle against the definition, on the host: every pixel of many random triangles, through a copy of the
 * engine's edge stepping
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "cut.h"

#define W 800
#define H 600

static unsigned char seen[H][W];
static long pixels, wrong, out_of_range, worst_error;

static int random_below(int n) { return (int)((((unsigned)rand() << 15) ^ rand()) % (unsigned)n); }

static void step(int *x, int *error, const MGADRAW_EDGE *e)
{
    while (*error < 0) {
        *x += e->minor < 0 ? -1 : 1;
        *error += e->major;
    }
    *error -= abs(e->minor);
}

static void check_edge(const MGADRAW_EDGE *e)
{
    long far = labs(e->error);

    if (far > worst_error)
        worst_error = far;
    if (e->major <= 0 || e->major >= 0x20000 || labs(e->minor) >= 0x20000 || far >= 0x20000)
        out_of_range++;
}

static void draw(const CORNER *c, int add)
{
    MGADRAW_TRAPEZOID t[2];
    int n = cut_triangle(c, t), i, k, line, x;

    for (i = 0; i < n; i++) {
        int left = t[i].left.x, right = t[i].right.x, el = t[i].left.error, er = t[i].right.error, from = left;
        unsigned row[4], v[4];

        check_edge(&t[i].left), check_edge(&t[i].right);
        for (k = 0; k < 4; k++)
            row[k] = t[i].start[k];
        for (line = 0; line < t[i].lines; line++) {
            for (k = 0; k < 4; k++)
                v[k] = row[k] + (unsigned)t[i].along[k] * (unsigned)(left - from);
            for (x = left; x < right; x++) {
                int y = t[i].y + line;

                if (x < 0 || y < 0 || x >= W || y >= H) { wrong++; continue; }
                seen[y][x] += add;
                pixels++;
                for (k = 0; k < 4; k++) {   /* inside the corners' range, to the rounding of the steps */
                    double lo = fmin(c[0].v[k], fmin(c[1].v[k], c[2].v[k])), hi = fmax(c[0].v[k], fmax(c[1].v[k], c[2].v[k]));
                    double got = k ? (int)(v[k] << 7) / 128 / 32768.0 : (int)v[k] / 32768.0;

                    if (got < lo - 0.05 || got > hi + 0.05)
                        wrong++;
                    v[k] += t[i].along[k];
                }
            }
            step(&left, &el, &t[i].left), step(&right, &er, &t[i].right);
            for (k = 0; k < 4; k++)
                row[k] += t[i].down[k];
        }
    }
}

/* Twice the area of a, b and the centre of the pixel: which side of the edge it is on. */
static long side(const long *a, const long *b, int x, int y)
{
    return (b[0] - a[0]) * (8L * y + 4 - a[1]) - (b[1] - a[1]) * (8L * x + 4 - a[0]);
}

/* Inside, or on a lower or right edge. */
static int belongs(long p[3][2], int x, int y)
{
    long area = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1]);
    int i;

    if (!area)
        return 0;
    for (i = 0; i < 3; i++) {
        long *a = p[i], *b = p[(i + 1) % 3], s = side(a, b, x, y), dx = b[0] - a[0], dy = b[1] - a[1];

        if (area < 0)
            s = -s, dx = -dx, dy = -dy;
        /* clockwise on the screen: the right edge goes down, the lower one to the left */
        if (s < 0 || (s == 0 && !(dy > 0 || (dy == 0 && dx < 0))))
            return 0;
    }
    return 1;
}

static CORNER corner(int size, int x, int y)
{
    CORNER c;

    c.x = fmin(W, fmax(0, x + random_below(size * 8) / 8.0f));
    c.y = fmin(H, fmax(0, y + random_below(size * 8) / 8.0f));
    c.v[0] = random_below(65536);
    c.v[1] = random_below(256), c.v[2] = random_below(256), c.v[3] = random_below(256);
    return c;
}

int main(void)
{
    static const int sizes[] = {2, 5, 20, 100, 800};
    int i, k, x, y, shared = 0;

    for (i = 0; i < 20000; i++) {
        int size = sizes[i % 5], x0 = random_below(W), y0 = random_below(H);
        CORNER c[3];
        long p[3][2];

        if (size == 800) {
            if (i % 100 != 4) continue;
            x0 = y0 = 0;
        }
        for (k = 0; k < 3; k++) {
            c[k] = corner(size, x0, y0);
            p[k][0] = lrint(c[k].x * 8), p[k][1] = lrint(c[k].y * 8);
        }
        draw(c, 1);
        for (y = size == 800 ? 0 : y0 - 1; y < H && y <= y0 + size + 1; y++)
            for (x = size == 800 ? 0 : x0 - 1; x < W && x <= x0 + size + 1; x++)
                if (x >= 0 && y >= 0) {
                    wrong += seen[y][x] != belongs(p, x, y);
                    seen[y][x] = 0;
                }
    }
    printf("alone: %ld pixels, %ld wrong, %ld edges out of range, largest error term %ld\n", pixels, wrong, out_of_range,
           worst_error);
    /* a fan round a point: its triangles share edges, and each pixel is drawn once */
    for (i = 0; i < 200; i++) {
        CORNER c[3], first;
        double turn = random_below(1000);

        memset(seen, 0, sizeof seen);
        c[0] = corner(1, 400, 300);
        for (k = 0; k <= 11; k++) {
            CORNER next = corner(1, 0, 0);

            next.x = 400 + 290 * cos(turn + k * 6.283185307 / 11), next.y = 300 + 290 * sin(turn + k * 6.283185307 / 11);
            if (k == 0) first = next;
            c[2] = k == 11 ? first : next;
            if (k) draw(c, 1);
            c[1] = c[2];
        }
        for (y = 0; y < H; y++)
            for (x = 0; x < W; x++)
                shared += hypot(x + 0.5 - 400, y + 0.5 - 300) < 270 ? seen[y][x] != 1 : seen[y][x] > 1;
    }
    printf("fans: %d pixels left out or drawn twice\n", shared);
    return wrong || out_of_range || shared;
}
