/*
 * gltest: scenes through opengl32, whichever driver it loads; each picture goes to a file, so that two drivers can be
 * compared: `gltest NAME` writes NAME1.bmp ... and NAME.txt
 * `gltest windows` opens and closes several windows and says which of them the card drew (windows.txt)
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <windows.h>
#include <GL/gl.h>
#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <io.h>
#include "mgagl.h"

#define SIZE 240
#define TURNS 20

static FILE *report;
static HDC dc;
static MGAGL_COUNTS_FUNCTION counts;

static void say(const char *format, ...)
{
    va_list a;

    va_start(a, format);
    vprintf(format, a);
    va_end(a);
    va_start(a, format);
    vfprintf(report, format, a);
    va_end(a);
    fflush(report);
    _commit(_fileno(report));
}

static void view(void)
{
    static const GLfloat lamp[] = {2, 3, 4, 0};

    glViewport(0, 0, SIZE, SIZE);
    glMatrixMode(GL_PROJECTION);
    glLoadIdentity();
    glFrustum(-1, 1, -1, 1, 2, 12);
    glMatrixMode(GL_MODELVIEW);
    glLoadIdentity();
    glTranslatef(0, 0, -5);
    glLightfv(GL_LIGHT0, GL_POSITION, lamp);
    glEnable(GL_DEPTH_TEST);
    glClearColor(0.1f, 0.1f, 0.25f, 1);
}

static void clear(void)
{
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
}

/* A cube with a colour at each corner. */
static void cube(void)
{
    static const signed char face[6][4] = {{0, 1, 3, 2}, {4, 6, 7, 5}, {0, 4, 5, 1}, {2, 3, 7, 6}, {0, 2, 6, 4}, {1, 5, 7, 3}};
    int i, k;

    glBegin(GL_QUADS);
    for (i = 0; i < 6; i++)
        for (k = 0; k < 4; k++) {
            int v = face[i][k];

            glColor3ub(v & 1 ? 250 : 20, v & 2 ? 250 : 20, v & 4 ? 250 : 20);
            glVertex3f(v & 1 ? 1 : -1, v & 2 ? 1 : -1, v & 4 ? 1 : -1);
        }
    glEnd();
}

/* A ring of round thickness, with a normal at each corner. */
static void ring(double wide, double thick, int around, int across)
{
    int i, k, n;

    for (i = 0; i < around; i++) {
        glBegin(GL_TRIANGLE_STRIP);
        for (k = 0; k <= across; k++)
            for (n = 0; n < 2; n++) {
                double a = 6.283185307 * (i + n) / around, b = 6.283185307 * k / across;

                glNormal3d(cos(a) * cos(b), sin(a) * cos(b), sin(b));
                glVertex3d(cos(a) * (wide + thick * cos(b)), sin(a) * (wide + thick * cos(b)), thick * sin(b));
            }
        glEnd();
    }
}

static void lit_rings(double turn)
{
    static const GLfloat gold[] = {0.9f, 0.7f, 0.2f, 1}, blue[] = {0.2f, 0.4f, 0.9f, 1};

    glEnable(GL_LIGHTING);
    glEnable(GL_LIGHT0);
    glPushMatrix();
    glRotated(turn, 1, 1, 0);
    glMaterialfv(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE, gold);
    ring(1.2, 0.4, 24, 12);
    glRotated(90, 1, 0, 0);
    glTranslated(1.2, 0, 0);
    glMaterialfv(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE, blue);
    ring(1.2, 0.3, 24, 12);
    glPopMatrix();
    glDisable(GL_LIGHTING);
}

/* 1: a cube; 2: rings that go through each other, lit; 3: flat colours, a comparison without writing depth, a depth
   that lets through what is behind; 4: rings, then lines and a glass pane, which only software draws */
static void scene(int number)
{
    clear();
    glPushMatrix();
    switch (number) {
    case 1:
        glRotatef(30, 1, 0.6f, 0.2f);
        cube();
        break;
    case 2:
        lit_rings(40);
        break;
    case 3:
        glShadeModel(GL_FLAT);
        glRotatef(30, 1, 0.6f, 0.2f);
        cube();
        glDepthMask(GL_FALSE);
        glRotatef(45, 0, 0, 1);
        cube();
        glDepthMask(GL_TRUE);
        glDepthFunc(GL_GREATER);
        glScalef(0.6f, 0.6f, 1.6f);
        cube();
        glDepthFunc(GL_LESS);
        glShadeModel(GL_SMOOTH);
        break;
    case 4:
        lit_rings(40);
        glColor3f(1, 1, 1);
        glBegin(GL_LINES);
        glVertex3f(-2, -2, -1), glVertex3f(2, 2, 1);
        glEnd();
        glEnable(GL_BLEND);
        glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
        glColor4f(0.2f, 1, 0.4f, 0.5f);
        glRectf(-1, -1, 0.5f, 0.5f);
        glDisable(GL_BLEND);
        break;
    }
    glPopMatrix();
}

static void keep(const char *name, int number)
{
    static GLubyte pixels[SIZE][SIZE][4];
    BITMAPFILEHEADER f = {0x4d42, sizeof f + sizeof(BITMAPINFOHEADER) + sizeof pixels, 0, 0, sizeof f + sizeof(BITMAPINFOHEADER)};
    BITMAPINFOHEADER b = {sizeof b, SIZE, SIZE, 1, 32, BI_RGB, 0, 0, 0, 0, 0};
    char path[64];
    FILE *to;
    int x, y;

    glReadPixels(0, 0, SIZE, SIZE, GL_RGBA, GL_UNSIGNED_BYTE, pixels);
    for (y = 0; y < SIZE; y++)
        for (x = 0; x < SIZE; x++) {
            GLubyte red = pixels[y][x][0];

            pixels[y][x][0] = pixels[y][x][2], pixels[y][x][2] = red, pixels[y][x][3] = 0;
        }
    sprintf(path, "%s%d.bmp", name, number);
    to = fopen(path, "wb");
    if (!to)
        return;
    fwrite(&f, sizeof f, 1, to), fwrite(&b, sizeof b, 1, to), fwrite(pixels, sizeof pixels, 1, to);
    fflush(to);
    _commit(_fileno(to));
    fclose(to);
}

/* A window of its own with a context that is current; its device context goes to `dc`. */
static HWND open_window(const char *name, int x, int y, PIXELFORMATDESCRIPTOR *p, int *format)
{
    RECT r = {0, 0, SIZE, SIZE};
    HWND w;

    AdjustWindowRect(&r, WS_CAPTION, FALSE);
    w = CreateWindowA("STATIC", name, WS_CAPTION | WS_VISIBLE | WS_CLIPSIBLINGS, x, y, r.right - r.left, r.bottom - r.top, NULL, NULL,
                      GetModuleHandleA(NULL), NULL);
    SetWindowPos(w, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
    dc = GetDC(w);
    *format = ChoosePixelFormat(dc, p);
    if (!*format || !SetPixelFormat(dc, *format, p) || !wglMakeCurrent(dc, wglCreateContext(dc))) {
        say("no OpenGL: format %d, error %lu\n", *format, GetLastError());
        return NULL;
    }
    counts = (MGAGL_COUNTS_FUNCTION)(void *)wglGetProcAddress(MGAGL_COUNTS_NAME);
    return w;
}

/* Two pictures in the current window; the second one tells who draws there. */
static int check(const char *what, BOOL by_card)
{
    MGAGL_COUNTS before, after;
    BOOL right;

    clear(), lit_rings(40), SwapBuffers(dc);
    counts(&before);
    clear(), lit_rings(40), SwapBuffers(dc);
    counts(&after);
    right = (after.triangles > before.triangles) == by_card && after.refused == before.refused && !glGetError();
    say("%s: %lu triangles by the card, %s\n", what, after.triangles - before.triangles, right ? "right" : "WRONG");
    return !right;
}

/* The card has one place: the first window has it until it is closed. */
static int windows(PIXELFORMATDESCRIPTOR *p)
{
    HWND first, second;
    HGLRC context, other;
    HDC first_dc;
    int format, wrong, i;

    first = open_window("first", 460, 40, p, &format);
    if (!first || !counts) {
        say("the card's driver is not in use\n");
        return 1;
    }
    view();
    wrong = check("first window", TRUE);
    context = wglGetCurrentContext();
    first_dc = dc;
    second = open_window("second", 460, 310, p, &format);
    if (!second)
        return 1;
    view();
    wrong += check("second window beside it", FALSE);
    other = wglGetCurrentContext();
    wglDeleteContext(context);
    ReleaseDC(first, first_dc);
    DestroyWindow(first);
    wrong += check("second window, the first closed", TRUE);
    for (i = 0; i < 8; i++) {           /* the context stays current while its window goes */
        DestroyWindow(second);
        second = open_window("another", 460, 40, p, &format);
        if (!second)
            return 1;
        wglDeleteContext(other);
        other = wglGetCurrentContext();
        view();
        wrong += check("another window", TRUE);
    }
    say("%d wrong\nend\n", wrong);
    return wrong != 0;
}

int main(int argc, char **argv)
{
    PIXELFORMATDESCRIPTOR p = {sizeof p, 1, PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER, PFD_TYPE_RGBA, 32,
                               0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0};
    const char *name = argc > 1 ? argv[1] : "gl";
    MGAGL_COUNTS before = {0, 0, 0, 0, 0}, after = before;
    LARGE_INTEGER rate, from, to;
    char path[64];
    int i, format;
    MSG m;

    sprintf(path, "%s.txt", name);
    report = fopen(path, "w");
    if (!report)
        return 1;
    if (!strcmp(name, "windows"))
        return windows(&p);
    if (!open_window(name, 500, 60 + (argc > 2 ? 280 : 0), &p, &format))
        return 1;
    DescribePixelFormat(dc, format, sizeof p, &p);
    say("format %d (flags %lx, depth %d): %s\n", format, p.dwFlags, p.cDepthBits, glGetString(GL_RENDERER));
    view();
    for (i = 1; i <= 4; i++) {
        if (counts) counts(&before);
        scene(i);
        glFlush();
        if (counts) counts(&after);
        say("scene %d: error %x, card: %lu triangles, %lu shapes, %lu refused, %lu moves\n", i, glGetError(),
            after.triangles - before.triangles, after.shapes - before.shapes, after.refused - before.refused,
            after.moves - before.moves);
        keep(name, i);
        SwapBuffers(dc);
    }
    if (counts) counts(&before);
    QueryPerformanceFrequency(&rate);
    QueryPerformanceCounter(&from);
    for (i = 0; i < TURNS; i++) {
        clear();
        lit_rings(6 * i);
        SwapBuffers(dc);
        while (PeekMessageA(&m, NULL, 0, 0, PM_REMOVE))
            DispatchMessageA(&m);
    }
    glFinish();
    QueryPerformanceCounter(&to);
    if (counts) counts(&after);
    say("%d turns of the rings in %ld ms; card: %lu triangles, %lu moves\n", TURNS,
        (long)((to.QuadPart - from.QuadPart) * 1000 / rate.QuadPart), after.triangles - before.triangles,
        after.moves - before.moves);
    say("end\n");
    while (argc > 2 && GetMessageA(&m, NULL, 0, 0) > 0)
        DispatchMessageA(&m);
    return 0;
}
