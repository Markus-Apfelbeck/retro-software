/*
 * What a test program can ask mgagl.dll: wglGetProcAddress(MGAGL_COUNTS_NAME) gives a MGAGL_COUNTS_FUNCTION.
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#ifndef MGAGL_H
#define MGAGL_H
#define MGAGL_COUNTS_NAME "mgaglCounts"
typedef struct {
    ULONG triangles;                    /* given to the card */
    ULONG shapes, refused;              /* trapezoids and fills: carried out, turned down by the kernel driver */
    ULONG moves;                        /* frames that left the card half-way */
    ULONG pictures;                     /* shown */
} MGAGL_COUNTS;
typedef void (WINAPI *MGAGL_COUNTS_FUNCTION)(MGAGL_COUNTS *);
#endif
