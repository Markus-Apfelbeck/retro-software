/*
 * A triangle as trapezoids for the drawing engine
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#ifndef CUT_H
#define CUT_H

#include <windows.h>
#include "mgadraw.h"

/* x to the right and y down, in pixels from the picture's corner; depth 0 to below 65536; red, green, blue 0 to 255 */
typedef struct {
    float x, y;
    double v[4];
} CORNER;

/*
 * Puts the shapes that cover the triangle to `to` (room for two) and returns how many: none if no pixel's centre lies in it.
 * Triangles that share an edge share no pixel and leave none out.
 */
int cut_triangle(const CORNER c[3], MGADRAW_TRAPEZOID *to);

#endif
