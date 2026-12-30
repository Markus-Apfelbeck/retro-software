/*
 * mgagl.dll: OpenGL 1.1 for Windows with triangles by a Matrox Millennium (MGA-2064W): an installable client driver
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Mesa 2.6 does the geometry, light, clipping and everything the card cannot; mgadraw.sys gives the card's engine lists of
 * trapezoids. A frame has one home at a time, the card's memory or the program's:
 *
 *   card      after both colour and depth of the whole picture have been cleared. Untextured triangles go to the card.
 *   software  from the first request the card cannot carry out (a texture, blending, a line, reading a pixel ...). Colour
 *             and depth move over once, and the rest of the frame is Mesa's.
 *
 * So any program gets a right picture, and one that needs only shaded triangles never moves. The card's depth has 16 bits,
 * Mesa's 24: a frame that moves goes on with the lower eight bits zero.
 *
 * Not yet: exchange of the buffers inside the card (the picture is read back and given to Windows), lines on the card,
 * drawing into bitmaps (left to the system's own renderer).
 */
#include <windows.h>
#include <winioctl.h>
#include <stdlib.h>
#include <string.h>
#include <GL/gl.h>
#include "context.h"
#include "depth.h"
#include "lines.h"
#include "matrix.h"
#include "points.h"
#include "triangle.h"
#include "types.h"
#include "vb.h"
#include "cut.h"
#include "mgagl.h"

#define DEPTH_24_TO_16 (1.0 / 256)
#define MOST_SHAPES 1000                /* in one request to the kernel driver */

DECLARE_HANDLE(DHGLRC);

/* What a window is drawn into. */
typedef struct window {
    struct window *next;
    HWND window;
    int users;                          /* contexts that are current on it, and an exchange under way */
    GLframebuffer *buffer;
    UINT width, height;
    ULONG *back;                        /* the picture while it is in software; the top line first */
    ULONG one;                          /* `back`, when there is no memory for a picture */
    BOOL on_card, fits;                 /* where the frame is; whether the card has room for one of this size */
    BOOL clear_colour, clear_depth;     /* cleared as a whole, and nothing drawn since */
    MGADRAW_SURFACE surface;
} WINDOW;

typedef struct {
    GLcontext *gl;
    WINDOW *window;
    BOOL front;                         /* the program draws in the visible picture */
    ULONG clear_pixel, pixel;           /* 00RRGGBB */
    GLubyte colour[3];
    /* Mesa's depth functions of the moment, behind ours */
    GLuint (*test_span)(GLcontext *, GLuint, GLint, GLint, const GLdepth[], GLubyte[]);
    void (*test_pixels)(GLcontext *, GLuint, const GLint[], const GLint[], const GLdepth[], GLubyte[]);
} STATE;

static DWORD current;                   /* thread's STATE */
static WINDOW *windows;
static GLvisual *visual;                /* the one pixel format, for all windows */
static CRITICAL_SECTION lock;

/* The card has one place for a frame; the window that got it first keeps it until it is closed. */
static struct {
    HANDLE driver;
    WINDOW *owner;
    MGADRAW_ANSWER about;
    MGADRAW_LIST *list;
    MGAGL_COUNTS counts;
} card = {INVALID_HANDLE_VALUE, NULL, {0, 0, 0, 0}, NULL, {0, 0, 0, 0, 0}};

/* ---- the card ---- */

static BOOL open_card(void)
{
    DWORD got;

    if (card.list)
        return card.driver != INVALID_HANDLE_VALUE;
    card.list = malloc(sizeof *card.list + MOST_SHAPES * sizeof(MGADRAW_TRAPEZOID));
    if (!card.list)
        return FALSE;
    card.list->count = 0;
    card.driver = CreateFileA("\\\\.\\MgaDraw", GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_EXISTING, 0, NULL);
    if (card.driver == INVALID_HANDLE_VALUE)
        return FALSE;
    if (DeviceIoControl(card.driver, IOCTL_MGADRAW_ASK, NULL, 0, &card.about, sizeof card.about, &got, NULL) &&
        card.about.version == MGADRAW_VERSION)
        return TRUE;
    CloseHandle(card.driver);
    card.driver = INVALID_HANDLE_VALUE;
    return FALSE;
}

/* A closed window's number can come back as the window of another program. */
static BOOL is_closed(const WINDOW *w)
{
    DWORD process = 0;

    return !GetWindowThreadProcessId(w->window, &process) || process != GetCurrentProcessId();
}

/* With the lock held: takes the closed windows that no thread draws in off the list, and the card from the one that had it. */
static void forget_closed_windows(void)
{
    WINDOW **at = &windows, *w;

    while ((w = *at) != NULL) {
        if (w->users || !is_closed(w)) {
            at = &w->next;
            continue;
        }
        *at = w->next;
        if (card.owner == w) {
            card.owner = NULL;
            card.list->count = 0;
        }
        gl_destroy_framebuffer(w->buffer);
        if (w->back != &w->one)
            free(w->back);
        free(w);
    }
}

static void place_surface(WINDOW *w)
{
    static const UINT pitches[] = {640, 800, 1024, 1280, 1600};  /* those the engine multiplies with */
    ULONG room, pixels;
    int i = 0;

    w->fits = FALSE;
    EnterCriticalSection(&lock);
    forget_closed_windows();
    if (open_card() && (!card.owner || card.owner == w)) {
        while (i < 5 && pitches[i] < w->width)
            i++;
        room = card.about.memory - card.about.first_free;
        if (i < 5) {
            pixels = pitches[i] * w->height;
            w->surface.colour = card.about.first_free;
            w->surface.depth = card.about.first_free + ((4 * pixels + 511) & ~511);
            w->surface.pitch = pitches[i];
            w->surface.width = w->width;
            w->surface.height = w->height;
            w->fits = ((4 * pixels + 511) & ~511) + 2 * pixels <= room;
        }
        if (w->fits)
            card.owner = w;
    }
    LeaveCriticalSection(&lock);
}

static void send_list(WINDOW *w)
{
    DWORD got;

    if (!card.list->count)
        return;
    card.list->surface = w->surface;
    if (DeviceIoControl(card.driver, IOCTL_MGADRAW_DRAW, card.list,
                        FIELD_OFFSET(MGADRAW_LIST, trapezoid) + card.list->count * sizeof(MGADRAW_TRAPEZOID), NULL, 0,
                        &got, NULL))
        card.counts.shapes += card.list->count;
    else
        card.counts.refused += card.list->count;
    card.list->count = 0;
}

/* Room for `n` more shapes. */
static MGADRAW_TRAPEZOID *next_shapes(WINDOW *w, ULONG n)
{
    if (card.list->count + n > MOST_SHAPES)
        send_list(w);
    return card.list->trapezoid + card.list->count;
}

static BOOL read_card(WINDOW *w, ULONG address, ULONG size, void *to)
{
    MGADRAW_PIECE piece;
    DWORD got;

    piece.address = address;
    piece.bytes = (w->width * size + 3) & ~3;
    piece.step = w->surface.pitch * size;
    piece.lines = w->height;
    return DeviceIoControl(card.driver, IOCTL_MGADRAW_READ, &piece, sizeof piece, to, piece.bytes * piece.lines, &got,
                           NULL);
}

/* The frame moves to the program's memory, if it is not there. Whoever calls this is about to draw or read there. */
static void to_software(STATE *c)
{
    WINDOW *w = c->window;
    ULONG row = (w->width + 1) & ~1;    /* depths in a line as they come back */
    USHORT *depths;
    UINT x, y;

    w->clear_colour = w->clear_depth = FALSE;
    if (!w->on_card)
        return;
    send_list(w);
    w->on_card = FALSE;
    card.counts.moves++;
    read_card(w, w->surface.colour, 4, w->back);
    depths = malloc(row * w->height * sizeof *depths);
    if (depths && w->buffer->Depth && read_card(w, w->surface.depth, 2, depths))
        for (y = 0; y < w->height; y++)
            for (x = 0; x < w->width; x++)
                w->buffer->Depth[(w->height - 1 - y) * w->width + x] = depths[y * row + x] << 8;
    free(depths);
}

/* ---- clearing ---- */

/* Columns x1 to x2 - 1 of lines y1 to y2 - 1, counted from the top. */
static void clear_on_card(STATE *c, BOOL colour, BOOL depth, int x1, int y1, int x2, int y2)
{
    MGADRAW_TRAPEZOID *t = next_shapes(c->window, 1);

    if (x1 >= x2 || y1 >= y2)
        return;
    memset(t, 0, sizeof *t);
    t->y = y1;
    t->lines = y2 - y1;
    t->left.x = x1;
    t->right.x = x2;
    if (depth) {
        t->kind = MGADRAW_SHADE;
        t->compare = MGADRAW_ALWAYS;
        t->keep_colour = !colour;
        t->left.major = t->right.major = 1;
        t->start[0] = (LONG)(c->gl->Depth.Clear * DEPTH_SCALE * DEPTH_24_TO_16) << 15;
        t->start[1] = (c->clear_pixel >> 16 & 255) << 15;
        t->start[2] = (c->clear_pixel >> 8 & 255) << 15;
        t->start[3] = (c->clear_pixel & 255) << 15;
    } else {
        t->kind = MGADRAW_FILL;
        t->colour = c->clear_pixel;
    }
    card.list->count++;
}

/* With colour and depth of the whole picture cleared, the next frame can start on the card. */
static void maybe_to_card(STATE *c)
{
    WINDOW *w = c->window;

    if (!w->fits || c->front || !w->clear_colour || !w->clear_depth)
        return;
    w->on_card = TRUE;
    clear_on_card(c, TRUE, TRUE, 0, 0, w->width, w->height);
    c->gl->NewState |= NEW_RASTER_OPS;  /* the drawing functions are chosen anew */
}

static void clear_colour_pixel(GLcontext *gl, GLubyte r, GLubyte g, GLubyte b, GLubyte a)
{
    (void)a;
    ((STATE *)gl->DriverCtx)->clear_pixel = r << 16 | g << 8 | b;
}

static void clear_colour(GLcontext *gl, GLboolean all, GLint x, GLint y, GLint width, GLint height)
{
    STATE *c = gl->DriverCtx;
    WINDOW *w = c->window;
    int line, column;

    if (all)
        x = y = 0, width = w->width, height = w->height;
    y = w->height - y - height;
    if (c->front) {
        RECT r = {x, y, x + width, y + height};
        HBRUSH brush = CreateSolidBrush(RGB(c->clear_pixel >> 16, c->clear_pixel >> 8, c->clear_pixel));
        HDC dc = GetDC(w->window);

        FillRect(dc, &r, brush);
        ReleaseDC(w->window, dc);
        DeleteObject(brush);
        return;
    }
    if (w->on_card) {
        clear_on_card(c, TRUE, FALSE, x, y, x + width, y + height);
        return;
    }
    for (line = y; line < y + height; line++)
        for (column = x; column < x + width; column++)
            w->back[line * w->width + column] = c->clear_pixel;
    w->clear_colour = width == (int)w->width && height == (int)w->height;
    maybe_to_card(c);
}

static void clear_depth(GLcontext *gl)
{
    STATE *c = gl->DriverCtx;
    WINDOW *w = c->window;
    BOOL whole = !gl->Scissor.Enabled;

    if (!gl->Depth.Mask)
        return;
    if (w->on_card) {
        GLframebuffer *b = gl->Buffer;

        clear_on_card(c, FALSE, TRUE, b->Xmin, w->height - 1 - b->Ymax, b->Xmax + 1, w->height - b->Ymin);
        return;
    }
    gl_clear_depth_buffer(gl);
    w->clear_depth = whole;
    maybe_to_card(c);
}

/* ---- pixels, in software ---- */

static ULONG *place(STATE *c, GLint x, GLint y)
{
    return c->window->back + (c->window->height - 1 - y) * c->window->width + x;
}

static void put_front(STATE *c, HDC dc, GLint x, GLint y, ULONG pixel)
{
    SetPixelV(dc, x, c->window->height - 1 - y, RGB(pixel >> 16, pixel >> 8, pixel));
}

static void write_span(GLcontext *gl, GLuint n, GLint x, GLint y, const GLubyte r[], const GLubyte g[], const GLubyte b[],
                       const GLubyte a[], const GLubyte mask[])
{
    STATE *c = gl->DriverCtx;
    HDC dc = c->front ? GetDC(c->window->window) : NULL;
    ULONG *to;
    GLuint i;

    (void)a;
    to_software(c);
    to = place(c, x, y);
    for (i = 0; i < n; i++)
        if (!mask || mask[i]) {
            ULONG pixel = r[i] << 16 | g[i] << 8 | b[i];

            if (dc)
                put_front(c, dc, x + i, y, pixel);
            else
                to[i] = pixel;
        }
    if (dc)
        ReleaseDC(c->window->window, dc);
}

static void write_span_alike(GLcontext *gl, GLuint n, GLint x, GLint y, const GLubyte mask[])
{
    STATE *c = gl->DriverCtx;
    HDC dc = c->front ? GetDC(c->window->window) : NULL;
    ULONG *to;
    GLuint i;

    to_software(c);
    to = place(c, x, y);
    for (i = 0; i < n; i++)
        if (!mask || mask[i]) {
            if (dc)
                put_front(c, dc, x + i, y, c->pixel);
            else
                to[i] = c->pixel;
        }
    if (dc)
        ReleaseDC(c->window->window, dc);
}

static void write_pixels(GLcontext *gl, GLuint n, const GLint x[], const GLint y[], const GLubyte r[], const GLubyte g[],
                         const GLubyte b[], const GLubyte a[], const GLubyte mask[])
{
    STATE *c = gl->DriverCtx;
    HDC dc = c->front ? GetDC(c->window->window) : NULL;
    GLuint i;

    (void)a;
    to_software(c);
    for (i = 0; i < n; i++)
        if (!mask || mask[i]) {
            ULONG pixel = r[i] << 16 | g[i] << 8 | b[i];

            if (dc)
                put_front(c, dc, x[i], y[i], pixel);
            else
                *place(c, x[i], y[i]) = pixel;
        }
    if (dc)
        ReleaseDC(c->window->window, dc);
}

static void write_pixels_alike(GLcontext *gl, GLuint n, const GLint x[], const GLint y[], const GLubyte mask[])
{
    STATE *c = gl->DriverCtx;
    HDC dc = c->front ? GetDC(c->window->window) : NULL;
    GLuint i;

    to_software(c);
    for (i = 0; i < n; i++)
        if (!mask || mask[i]) {
            if (dc)
                put_front(c, dc, x[i], y[i], c->pixel);
            else
                *place(c, x[i], y[i]) = c->pixel;
        }
    if (dc)
        ReleaseDC(c->window->window, dc);
}

static ULONG get_pixel(STATE *c, HDC dc, GLint x, GLint y)
{
    COLORREF v;

    if (!dc)
        return *place(c, x, y);
    v = GetPixel(dc, x, c->window->height - 1 - y);
    return v == CLR_INVALID ? 0 : (ULONG)(GetRValue(v) << 16 | GetGValue(v) << 8 | GetBValue(v));
}

static void read_pixels(GLcontext *gl, GLuint n, const GLint x[], const GLint y[], GLubyte r[], GLubyte g[], GLubyte b[],
                        GLubyte a[], const GLubyte mask[])
{
    STATE *c = gl->DriverCtx;
    HDC dc = c->front ? GetDC(c->window->window) : NULL;
    GLuint i;

    to_software(c);
    for (i = 0; i < n; i++)
        if (!mask || mask[i]) {
            ULONG pixel = get_pixel(c, dc, x[i], y[i]);

            r[i] = pixel >> 16, g[i] = pixel >> 8, b[i] = pixel, a[i] = 255;
        }
    if (dc)
        ReleaseDC(c->window->window, dc);
}

static void read_span(GLcontext *gl, GLuint n, GLint x, GLint y, GLubyte r[], GLubyte g[], GLubyte b[], GLubyte a[])
{
    STATE *c = gl->DriverCtx;
    HDC dc = c->front ? GetDC(c->window->window) : NULL;
    GLuint i;

    to_software(c);
    for (i = 0; i < n; i++) {
        ULONG pixel = get_pixel(c, dc, x + i, y);

        r[i] = pixel >> 16, g[i] = pixel >> 8, b[i] = pixel, a[i] = 255;
    }
    if (dc)
        ReleaseDC(c->window->window, dc);
}

static GLuint test_span(GLcontext *gl, GLuint n, GLint x, GLint y, const GLdepth z[], GLubyte mask[])
{
    STATE *c = gl->DriverCtx;

    to_software(c);
    return c->window->buffer->Depth ? c->test_span(gl, n, x, y, z, mask) : n;  /* without memory for depths all pass */
}

static void test_pixels(GLcontext *gl, GLuint n, const GLint x[], const GLint y[], const GLdepth z[], GLubyte mask[])
{
    STATE *c = gl->DriverCtx;

    to_software(c);
    if (c->window->buffer->Depth)
        c->test_pixels(gl, n, x, y, z, mask);
}

static void read_depth_float(GLcontext *gl, GLuint n, GLint x, GLint y, GLfloat depth[])
{
    to_software(gl->DriverCtx);
    gl_read_depth_span_float(gl, n, x, y, depth);
}

static void read_depth_int(GLcontext *gl, GLuint n, GLint x, GLint y, GLdepth depth[])
{
    to_software(gl->DriverCtx);
    gl_read_depth_span_int(gl, n, x, y, depth);
}

/* ---- shapes ---- */

/* The first shape that is not the card's: the frame moves, and Mesa's own function takes this place until the next choice. */
static void first_points(GLcontext *gl, GLuint first, GLuint last)
{
    to_software(gl->DriverCtx);
    gl->Driver.PointsFunc = NULL;
    gl_set_point_function(gl);
    gl->Driver.PointsFunc(gl, first, last);
}

static void first_line(GLcontext *gl, GLuint a, GLuint b, GLuint pv)
{
    to_software(gl->DriverCtx);
    gl->Driver.LineFunc = NULL;
    gl_set_line_function(gl);
    gl->Driver.LineFunc(gl, a, b, pv);
}

static void first_triangle(GLcontext *gl, GLuint a, GLuint b, GLuint d, GLuint pv)
{
    to_software(gl->DriverCtx);
    gl->Driver.TriangleFunc = NULL;
    gl_set_triangle_function(gl);
    gl->Driver.TriangleFunc(gl, a, b, d, pv);
}

static ULONG comparison(const GLcontext *gl)
{
    if (!(gl->RasterMask & DEPTH_BIT))
        return MGADRAW_ALWAYS;
    switch (gl->Depth.Func) {
    case GL_LESS: return MGADRAW_LESS;
    case GL_LEQUAL: return MGADRAW_LESS_EQUAL;
    case GL_GREATER: return MGADRAW_GREATER;
    case GL_GEQUAL: return MGADRAW_GREATER_EQUAL;
    case GL_EQUAL: return MGADRAW_EQUAL;
    case GL_NOTEQUAL: return MGADRAW_NOT_EQUAL;
    default: return MGADRAW_ALWAYS;     /* GL_ALWAYS; GL_NEVER does not come here */
    }
}

/* A colour of 0 to 255 for the engine's counters: room below and above for the rounding of up to 2000 steps. */
static double shade(GLubyte v)
{
    return 0.05 + v * (255.9 / 255);
}

static void card_triangle(GLcontext *gl, GLuint a, GLuint b, GLuint d, GLuint pv)
{
    STATE *c = gl->DriverCtx;
    WINDOW *w = c->window;
    struct vertex_buffer *vb = gl->VB;
    GLuint v[3];
    CORNER corner[3];
    MGADRAW_TRAPEZOID *t;
    int i, k, n;

    v[0] = a, v[1] = b, v[2] = d;
    for (i = 0; i < 3; i++) {
        const GLubyte *colour = vb->MonoColor ? c->colour : vb->Color[gl->Light.ShadeModel == GL_SMOOTH ? v[i] : pv];
        double z = (vb->Win[v[i]][2] + gl->PolygonZoffset) * DEPTH_24_TO_16;

        corner[i].x = vb->Win[v[i]][0];
        corner[i].y = w->height - vb->Win[v[i]][1];
        /* a picture larger than its window can have corners out of the engine's reach */
        if (corner[i].x < -8 || corner[i].x > w->width + 8 || corner[i].y < -8 || corner[i].y > w->height + 8) {
            first_triangle(gl, a, b, d, pv);
            return;
        }
        corner[i].v[0] = z < 0 ? 0 : z > 65535.9 ? 65535.9 : z;
        for (k = 0; k < 3; k++)
            corner[i].v[k + 1] = shade(colour[k]);
    }
    t = next_shapes(w, 2);
    n = cut_triangle(corner, t);
    for (i = 0; i < n; i++) {
        t[i].compare = comparison(gl);
        t[i].keep_depth = !(gl->RasterMask & DEPTH_BIT) || !gl->Depth.Mask;
        t[i].keep_colour = FALSE;
        t[i].colour = 0;
    }
    card.list->count += n;
    card.counts.triangles++;
}

/* ---- what Mesa asks ---- */

static const char *name(void)
{
    return "CalcSim MGA-2064W";
}

static void set_colour(GLcontext *gl, GLubyte r, GLubyte g, GLubyte b, GLubyte a)
{
    STATE *c = gl->DriverCtx;

    (void)a;
    c->colour[0] = r, c->colour[1] = g, c->colour[2] = b;
    c->pixel = r << 16 | g << 8 | b;
}

static GLboolean set_buffer(GLcontext *gl, GLenum mode)
{
    STATE *c = gl->DriverCtx;

    if (mode != GL_FRONT && mode != GL_BACK)
        return GL_FALSE;
    c->front = mode == GL_FRONT;
    return GL_TRUE;
}

static void size(GLcontext *gl, GLuint *width, GLuint *height)
{
    STATE *c = gl->DriverCtx;
    WINDOW *w = c->window;
    RECT r = {0, 0, 0, 0};

    GetClientRect(w->window, &r);
    *width = r.right > 0 ? r.right : 1;
    *height = r.bottom > 0 ? r.bottom : 1;
    if (*width > MAX_WIDTH)
        *width = MAX_WIDTH;
    if (*height > MAX_HEIGHT)
        *height = MAX_HEIGHT;
    if (*width == w->width && *height == w->height)
        return;
    if (w->on_card)
        card.list->count = 0;           /* a new size starts with an undefined picture */
    w->on_card = w->clear_colour = w->clear_depth = FALSE;
    if (w->back != &w->one)
        free(w->back);
    w->back = calloc(*width * *height, 4);
    if (!w->back) {                     /* a picture of one pixel, until the size is asked for again */
        gl_error(gl, GL_OUT_OF_MEMORY, "back buffer");
        *width = *height = 1;
        w->back = &w->one;
    }
    w->width = *width;
    w->height = *height;
    place_surface(w);
}

static void flush(GLcontext *gl)
{
    STATE *c = gl->DriverCtx;

    if (c->window->on_card)
        send_list(c->window);
}

static void no_indices(GLcontext *gl, GLuint index)
{
    (void)gl, (void)index;              /* no format with a palette is offered */
}

static void update(GLcontext *gl)
{
    STATE *c = gl->DriverCtx;
    struct dd_function_table *d = &gl->Driver;

    d->RendererString = name;
    d->UpdateState = update;
    d->ClearIndex = no_indices;
    d->Index = no_indices;
    d->ClearColor = clear_colour_pixel;
    d->Clear = clear_colour;
    d->ClearDepthBuffer = clear_depth;
    d->Color = set_colour;
    d->SetBuffer = set_buffer;
    d->GetBufferSize = size;
    d->WriteColorSpan = write_span;
    d->WriteMonocolorSpan = write_span_alike;
    d->WriteMonoindexSpan = write_span_alike;
    d->WriteColorPixels = write_pixels;
    d->WriteMonocolorPixels = write_pixels_alike;
    d->WriteMonoindexPixels = write_pixels_alike;
    d->ReadColorSpan = read_span;
    d->ReadColorPixels = read_pixels;
    d->ReadDepthSpanFloat = read_depth_float;
    d->ReadDepthSpanInt = read_depth_int;
    d->Flush = flush;
    d->Finish = flush;
    if (d->DepthTestSpan != test_span) {
        c->test_span = d->DepthTestSpan;
        d->DepthTestSpan = test_span;
    }
    if (d->DepthTestPixels != test_pixels) {
        c->test_pixels = d->DepthTestPixels;
        d->DepthTestPixels = test_pixels;
    }
    if (!c->window || !c->window->on_card)
        return;                         /* Mesa's own functions */
    d->PointsFunc = first_points;
    d->LineFunc = first_line;
    if (gl->RasterMask & ~(DEPTH_BIT | WINCLIP_BIT) || gl->Texture.Enabled || gl->Polygon.StippleFlag || c->front ||
        (gl->RasterMask & DEPTH_BIT && gl->Depth.Func == GL_NEVER))
        d->TriangleFunc = first_triangle;
    else
        d->TriangleFunc = card_triangle;
}

GLcontext *gl_get_thread_context(void)
{
    STATE *c = TlsGetValue(current);

    return c ? c->gl : NULL;
}

/* ---- what opengl32 asks ---- */

/* Mesa's functions have the types of the public ones. */
#define F(name) extern __typeof__(gl##name) _mesa_##name;
#include "functions.h"
#undef F

#define F(name) (const void *)_mesa_##name,
static const void *const function_list[] = {
#include "functions.h"
};
#undef F

/* What opengl32 takes from a client driver: a count and the functions of OpenGL 1.1 in a fixed order. */
static struct {
    int count;
    const void *function[336];
} functions;
typedef char all_functions[sizeof function_list == sizeof functions.function ? 1 : -1];

/* The one pixel format: a back buffer of 32 bits, 16 bits of depth. All others are the system's. */
static const PIXELFORMATDESCRIPTOR format = {
    sizeof(PIXELFORMATDESCRIPTOR), 1,
    PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER | PFD_SWAP_COPY,
    PFD_TYPE_RGBA, 32, 8, 16, 8, 8, 8, 0, 0, 0, 64, 16, 16, 16, 16, 16, 8, 0, PFD_MAIN_PLANE, 0, 0, 0, 0
};

/*
 * The entry of the window behind `dc`, made if there is none: opengl32 names a window's pixel format to a driver only once,
 * and a new window can have the number of a closed one. It stays until let_go().
 */
static WINDOW *hold_window(HDC dc)
{
    HWND window = WindowFromDC(dc);
    WINDOW *w;

    if (!window)
        return NULL;
    EnterCriticalSection(&lock);
    forget_closed_windows();
    for (w = windows; w && w->window != window; w = w->next)
        ;
    if (!w && (w = calloc(1, sizeof *w)) != NULL) {
        w->window = window;
        if (!visual)
            visual = gl_create_visual(GL_TRUE, GL_FALSE, GL_TRUE, 16, 8, 16, 0, 255, 255, 255, 255, 8, 8, 8, 0);
        w->buffer = visual ? gl_create_framebuffer(visual) : NULL;
        if (w->buffer) {
            w->next = windows;
            windows = w;
        } else {
            free(w);
            w = NULL;
        }
    }
    if (w)
        w->users++;
    LeaveCriticalSection(&lock);
    return w;
}

static void let_go(WINDOW *w)
{
    EnterCriticalSection(&lock);
    w->users--;
    LeaveCriticalSection(&lock);
}

int WINAPI DrvDescribePixelFormat(HDC dc, int number, UINT bytes, PIXELFORMATDESCRIPTOR *to)
{
    /* the frame lies in the upper 4 MB, behind the visible picture */
    if (GetDeviceCaps(dc, BITSPIXEL) != 32 || GetDeviceCaps(dc, HORZRES) * GetDeviceCaps(dc, VERTRES) > 1 << 20)
        return 0;
    if (to && (number != 1 || bytes < sizeof format))
        return 0;
    if (to)
        *to = format;
    return 1;
}

BOOL WINAPI DrvSetPixelFormat(HDC dc, int number)
{
    WINDOW *w = number == 1 ? hold_window(dc) : NULL;

    if (!w)
        return FALSE;
    let_go(w);
    return TRUE;
}

DHGLRC WINAPI DrvCreateLayerContext(HDC dc, int plane)
{
    WINDOW *w = plane ? NULL : hold_window(dc);
    STATE *c;

    if (!w)
        return NULL;
    let_go(w);                          /* a context belongs to a window only while it is current */
    c = calloc(1, sizeof *c);
    if (!c)
        return NULL;
    c->gl = gl_create_context(visual, NULL, c);
    if (!c->gl) {
        free(c);
        return NULL;
    }
    return (DHGLRC)c;
}

DHGLRC WINAPI DrvCreateContext(HDC dc)
{
    return DrvCreateLayerContext(dc, 0);
}

void WINAPI DrvReleaseContext(DHGLRC context)
{
    STATE *c = (STATE *)context;

    if (c->window) {
        flush(c->gl);
        let_go(c->window);
        c->window = NULL;
    }
    if (TlsGetValue(current) == c)
        TlsSetValue(current, NULL);
}

BOOL WINAPI DrvDeleteContext(DHGLRC context)
{
    STATE *c = (STATE *)context;

    DrvReleaseContext(context);
    gl_destroy_context(c->gl);
    free(c);
    return TRUE;
}

const void *WINAPI DrvSetContext(HDC dc, DHGLRC context, void *callback)
{
    STATE *c = (STATE *)context;
    WINDOW *w = hold_window(dc);

    (void)callback;
    if (!w)
        return NULL;
    DrvReleaseContext(context);
    c->window = w;
    TlsSetValue(current, c);
    gl_make_current(c->gl, w->buffer);
    update(c->gl);
    gl_ResizeBuffersMESA(c->gl);
    if (!c->gl->Viewport.Width && !c->gl->Viewport.Height)
        gl_Viewport(c->gl, 0, 0, w->width, w->height);
    return &functions;
}

static BOOL show(HDC dc, WINDOW *w)
{
    BITMAPINFO b;

    if (!w->back)
        return FALSE;
    if (w->on_card) {
        send_list(w);
        read_card(w, w->surface.colour, 4, w->back);
    } else if (!w->fits)
        place_surface(w);               /* the window that had the card may be closed by now */
    card.counts.pictures++;
    memset(&b, 0, sizeof b);
    b.bmiHeader.biSize = sizeof b.bmiHeader;
    b.bmiHeader.biWidth = w->width;
    b.bmiHeader.biHeight = -(LONG)w->height;
    b.bmiHeader.biPlanes = 1;
    b.bmiHeader.biBitCount = 32;
    return SetDIBitsToDevice(dc, 0, 0, w->width, w->height, 0, 0, 0, w->height, w->back, &b, DIB_RGB_COLORS) != 0;
}

BOOL WINAPI DrvSwapBuffers(HDC dc)
{
    WINDOW *w = hold_window(dc);
    BOOL shown;

    if (!w)
        return FALSE;
    shown = show(dc, w);
    let_go(w);
    return shown;
}

BOOL WINAPI DrvSwapLayerBuffers(HDC dc, UINT planes)
{
    return planes & WGL_SWAP_MAIN_PLANE ? DrvSwapBuffers(dc) : FALSE;
}

/* For test programs: how much the card did. */
static void WINAPI counts(MGAGL_COUNTS *to)
{
    *to = card.counts;
}

PROC WINAPI DrvGetProcAddress(LPCSTR function)
{
    return strcmp(function, MGAGL_COUNTS_NAME) ? NULL : (PROC)(void *)counts;
}

BOOL WINAPI DrvCopyContext(DHGLRC from, DHGLRC to, UINT mask)
{
    (void)from, (void)to, (void)mask;
    return FALSE;
}

BOOL WINAPI DrvShareLists(DHGLRC a, DHGLRC b)
{
    (void)a, (void)b;
    return FALSE;
}

BOOL WINAPI DrvDescribeLayerPlane(HDC dc, int number, int plane, UINT bytes, LAYERPLANEDESCRIPTOR *to)
{
    (void)dc, (void)number, (void)plane, (void)bytes, (void)to;
    return FALSE;
}

int WINAPI DrvGetLayerPaletteEntries(HDC dc, int plane, int start, int n, COLORREF *to)
{
    (void)dc, (void)plane, (void)start, (void)n, (void)to;
    return 0;
}

int WINAPI DrvSetLayerPaletteEntries(HDC dc, int plane, int start, int n, const COLORREF *from)
{
    (void)dc, (void)plane, (void)start, (void)n, (void)from;
    return 0;
}

BOOL WINAPI DrvRealizeLayerPalette(HDC dc, int plane, BOOL realize)
{
    (void)dc, (void)plane, (void)realize;
    return FALSE;
}

BOOL WINAPI DllMain(HINSTANCE instance, DWORD reason, void *reserved)
{
    (void)instance, (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) {
        current = TlsAlloc();
        InitializeCriticalSection(&lock);
        functions.count = sizeof function_list / sizeof *function_list;
        memcpy(functions.function, function_list, sizeof function_list);
    }
    if (reason == DLL_PROCESS_DETACH && card.driver != INVALID_HANDLE_VALUE)
        CloseHandle(card.driver);
    return TRUE;
}
