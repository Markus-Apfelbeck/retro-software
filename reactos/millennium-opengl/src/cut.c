/*
 * A triangle as trapezoids for the drawing engine
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Corners are taken to an eighth of a pixel; from there on the edges are exact, in whole numbers. Which pixels belong to
 * a triangle follows Mesa: a centre on the left edge does not, one on the right edge does; on the upper edge not, on the
 * lower one yes (Mesa counts lines from the bottom, tritemp.h). So a picture drawn here and one drawn by Mesa agree
 * apart from the eighths.
 */
#include <math.h>
#include "cut.h"

#define PART 8                          /* parts of a pixel */
#define ONE 32768.0                     /* 15 bits behind the point */

typedef struct {
    int x, y;
} PLACE;

static int floor_div(int a, int b)
{
    return a / b - (a % b < 0);         /* b > 0 */
}

/* The first line whose centre lies below y. */
static int line_below(int y)
{
    return floor_div(y - PART / 2, PART) + 1;
}

/*
 * The edge from a down to b, from `line` on. With the line's centre at s, the first pixel right of the edge is
 * ceil(n / major), n = (a.x - 1/2) (b.y - a.y) + (s - a.y) (b.x - a.x) + the smallest step, all in parts.
 */
static MGADRAW_EDGE edge(PLACE a, PLACE b, int line)
{
    MGADRAW_EDGE e;
    int down = b.y - a.y, right = b.x - a.x, rest;
    int n = (a.x - PART / 2) * down + (line * PART + PART / 2 - a.y) * right + 1;

    e.major = PART * down;
    e.minor = PART * right;
    e.x = -floor_div(-n, e.major);
    rest = n - e.x * e.major;           /* above -major, at most 0 */
    e.error = e.minor < 0 ? e.minor + rest + e.major - 1 : -e.minor - rest;
    return e;
}

static LONG counter(double v)
{
    return (LONG)(ULONG)(LONGLONG)floor(v * ONE + 0.5);  /* the counters go round, and so may this */
}

int cut_triangle(const CORNER c[3], MGADRAW_TRAPEZOID *to)
{
    PLACE p[3], swap;
    double x1, y1, x2, y2, area, along[4], down[4];
    int i, n = 0, half, long_edge_left;

    for (i = 0; i < 3; i++) {
        p[i].x = (int)floor(c[i].x * PART + 0.5);
        p[i].y = (int)floor(c[i].y * PART + 0.5);
    }
    x1 = p[1].x - p[0].x, y1 = p[1].y - p[0].y, x2 = p[2].x - p[0].x, y2 = p[2].y - p[0].y;
    area = x1 * y2 - x2 * y1;
    if (area == 0)
        return 0;
    for (i = 0; i < 4; i++) {
        double v1 = c[1].v[i] - c[0].v[i], v2 = c[2].v[i] - c[0].v[i];

        along[i] = PART * (v1 * y2 - v2 * y1) / area;
        down[i] = PART * (v2 * x1 - v1 * x2) / area;
    }
    swap = p[0];                        /* the corner the planes start from */
    x1 = swap.x, y1 = swap.y;
#define ORDER(a, b) if (p[a].y > p[b].y) swap = p[a], p[a] = p[b], p[b] = swap
    ORDER(0, 1);
    ORDER(1, 2);
    ORDER(0, 1);
#undef ORDER
    long_edge_left = (p[1].x - p[0].x) * (p[2].y - p[0].y) > (p[2].x - p[0].x) * (p[1].y - p[0].y);
    for (half = 0; half < 2; half++) {
        int line = line_below(p[half].y), lines = line_below(p[half + 1].y) - line;
        MGADRAW_TRAPEZOID *t = to + n;

        if (lines <= 0)
            continue;
        t->kind = MGADRAW_SHADE;
        t->y = line;
        t->lines = lines;
        t->left = long_edge_left ? edge(p[0], p[2], line) : edge(p[half], p[half + 1], line);
        t->right = long_edge_left ? edge(p[half], p[half + 1], line) : edge(p[0], p[2], line);
        for (i = 0; i < 4; i++) {
            double x = t->left.x + 0.5 - x1 / PART, y = line + 0.5 - y1 / PART;

            t->start[i] = counter(c[0].v[i] + along[i] * x + down[i] * y);
            t->along[i] = counter(along[i]);
            t->down[i] = counter(down[i]);
        }
        n++;
    }
    return n;
}
