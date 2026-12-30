/*
 * mgadraw: triangles by the drawing engine of a Matrox Millennium (MGA-2064W)
 * What a program and the kernel driver say to each other.
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#ifndef MGADRAW_H
#define MGADRAW_H

#define MGADRAW_VERSION 2
#define MGADRAW_CODE(n, access) CTL_CODE(0x8000 /* the range for private devices */, 0x800 + (n), METHOD_BUFFERED, access)
#define IOCTL_MGADRAW_ASK MGADRAW_CODE(0, FILE_ANY_ACCESS)
#define IOCTL_MGADRAW_DRAW MGADRAW_CODE(1, FILE_WRITE_ACCESS)
#define IOCTL_MGADRAW_READ MGADRAW_CODE(2, FILE_READ_ACCESS)

typedef struct {
    ULONG version;
    ULONG memory;      /* bytes of picture memory */
    ULONG first_free;  /* the first byte a surface may use */
    ULONG operations;  /* carried out since the driver was started */
} MGADRAW_ANSWER;

/* A picture of 32-bit pixels and its 16-bit depths, both in the memory behind the visible picture. */
typedef struct {
    ULONG colour;      /* byte address, a multiple of 512 */
    ULONG depth;       /* byte address, a multiple of 512 */
    ULONG pitch;       /* pixels: 640, 800, 1024, 1280 or 1600 */
    ULONG width, height;
} MGADRAW_SURFACE;

enum { MGADRAW_FILL, MGADRAW_SHADE };
enum { MGADRAW_ALWAYS = 0, MGADRAW_EQUAL = 2, MGADRAW_NOT_EQUAL, MGADRAW_LESS, MGADRAW_LESS_EQUAL, MGADRAW_GREATER,
       MGADRAW_GREATER_EQUAL };

/*
 * An edge that is at column x on the first line. The engine keeps an error term: below a line, while it is negative, the
 * edge moves a column (to the left if minor is negative) and major is added; then |minor| is taken off.
 */
typedef struct {
    LONG x, minor, major, error;
} MGADRAW_EDGE;

/*
 * Lines y to y + lines - 1, on each the pixels from the left edge up to, not including, the right one.
 * MGADRAW_FILL: colour is the pixel; the edges are upright (left.x and right.x alone count) and the depth stays.
 * MGADRAW_SHADE: start, along (a column to the right) and down (a line further) are depth, red, green and blue at the
 * left edge of the first line, with 15 bits behind the point. keep_colour and keep_depth leave that part unwritten.
 */
typedef struct {
    ULONG kind, compare, colour, keep_colour, keep_depth;
    LONG y, lines;
    MGADRAW_EDGE left, right;
    LONG start[4], along[4], down[4];
} MGADRAW_TRAPEZOID;

typedef struct {
    MGADRAW_SURFACE surface;
    ULONG count;
    MGADRAW_TRAPEZOID trapezoid[1];
} MGADRAW_LIST;

/* IOCTL_MGADRAW_READ: `lines` pieces of `bytes`, `step` apart, the first at `address`; they come back without gaps. */
typedef struct {
    ULONG address, bytes, step, lines;
} MGADRAW_PIECE;

#endif
