/*
 * gears: three wheels that turn into each other, an ordinary OpenGL 1.1 program
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * `gears` turns until its window is closed; `gears N FILE` draws N pictures, writes to FILE what the card did for them and ends.
 * It knows nothing of the driver: opengl32 gives it whichever is set.
 */
#include <windows.h>
#include <GL/gl.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <io.h>
#include <string.h>
#include "mgagl.h"

#define PI 3.14159265358979
#define SIZE 300

/* Teeth of module 0.2: a wheel's rolling radius is a tenth of its teeth, and two wheels touch there. */
typedef struct {
    int teeth;
    double hole, thick, x, y;
    GLfloat colour[4];
    GLuint list;
} WHEEL;

static WHEEL wheels[3] = {
    {20, 0.7, 0.8, -1.5, -1.0, {0.85f, 0.15f, 0.1f, 1}, 0},
    {10, 0.4, 1.2, 1.5, -1.0, {0.1f, 0.75f, 0.25f, 1}, 0},
    {10, 0.5, 0.6, -1.5, 2.0, {0.2f, 0.3f, 0.95f, 1}, 0},
};
static BOOL closed;

/* The outline at a quarter of a tooth: gap, rise, tip, fall. */
static double outline(const WHEEL *w, int quarter)
{
    double roll = w->teeth * 0.1;

    return quarter % 4 == 1 || quarter % 4 == 2 ? roll + 0.18 : roll - 0.22;
}

static double turn(const WHEEL *w, int quarter)
{
    static const double at[4] = {0.05, 0.32, 0.55, 0.82};  /* of a tooth: tips narrower than gaps */

    return 2 * PI * (quarter / 4 + at[quarter % 4] - 0.435) / w->teeth;
}

static void point(double radius, double angle, double z)
{
    glVertex3d(radius * cos(angle), radius * sin(angle), z);
}

static void build(WHEEL *w)
{
    int i, side, n = 4 * w->teeth;
    double z = w->thick / 2;

    w->list = glGenLists(1);
    glNewList(w->list, GL_COMPILE);
    glMaterialfv(GL_FRONT, GL_AMBIENT_AND_DIFFUSE, w->colour);
    glShadeModel(GL_FLAT);
    for (side = 1; side >= -1; side -= 2) {
        glNormal3d(0, 0, side);
        glBegin(GL_QUAD_STRIP);
        for (i = 0; i <= n; i++) {
            int k = side > 0 ? i : n - i;

            point(w->hole, turn(w, k), side * z);
            point(outline(w, k), turn(w, k), side * z);
        }
        glEnd();
    }
    glBegin(GL_QUADS);
    for (i = 0; i < n; i++) {
        double r1 = outline(w, i), r2 = outline(w, i + 1), a1 = turn(w, i), a2 = turn(w, i + 1);
        double dx = r2 * cos(a2) - r1 * cos(a1), dy = r2 * sin(a2) - r1 * sin(a1);

        glNormal3d(dy, -dx, 0);
        point(r1, a1, z), point(r1, a1, -z), point(r2, a2, -z), point(r2, a2, z);
    }
    glEnd();
    glShadeModel(GL_SMOOTH);
    glBegin(GL_QUAD_STRIP);
    for (i = 0; i <= n; i++) {
        glNormal3d(-cos(turn(w, i)), -sin(turn(w, i)), 0);
        point(w->hole, turn(w, i), -z), point(w->hole, turn(w, i), z);
    }
    glEnd();
    glEndList();
}

static void draw(double angle)
{
    int i;

    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glPushMatrix();
    glRotated(25, 1, 0, 0);
    glRotated(30, 0, 1, 0);
    for (i = 0; i < 3; i++) {
        /* half as many teeth turn twice as fast, the other way, a tip in a gap */
        double own = i == 0 ? angle : i == 1 ? 180 - 2 * angle + 18 : -90 - 2 * (angle - 90) + 18;

        glPushMatrix();
        glTranslated(wheels[i].x, wheels[i].y, 0);
        glRotated(own, 0, 0, 1);
        glCallList(wheels[i].list);
        glPopMatrix();
    }
    glPopMatrix();
}

static LRESULT CALLBACK procedure(HWND w, UINT m, WPARAM a, LPARAM b)
{
    if (m == WM_CLOSE || (m == WM_KEYDOWN && a == VK_ESCAPE)) {
        closed = TRUE;
        return 0;
    }
    return DefWindowProcA(w, m, a, b);
}

int main(int count, char **words)
{
    static const GLfloat lamp[] = {5, 5, 10, 0};
    PIXELFORMATDESCRIPTOR p = {sizeof p, 1, PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER, PFD_TYPE_RGBA, 32,
                               0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0};
    int pictures = count > 1 ? atoi(words[1]) : 0, i;
    RECT r = {0, 0, SIZE, SIZE};
    WNDCLASSA c = {0};
    char line[300];
    MGAGL_COUNTS_FUNCTION counts;
    MGAGL_COUNTS before;
    FILE *report;
    HWND w;
    HDC dc;
    MSG m;

    c.lpfnWndProc = procedure;
    c.hInstance = GetModuleHandleA(NULL);
    c.style = CS_OWNDC;
    c.hCursor = LoadCursor(NULL, IDC_ARROW);
    c.lpszClassName = "gears";
    RegisterClassA(&c);
    AdjustWindowRect(&r, WS_CAPTION | WS_SYSMENU, FALSE);
    w = CreateWindowA("gears", "Gears", WS_CAPTION | WS_SYSMENU | WS_CLIPSIBLINGS | WS_CLIPCHILDREN, 440, 40,
                      r.right - r.left, r.bottom - r.top, NULL, NULL, c.hInstance, NULL);
    dc = GetDC(w);
    i = ChoosePixelFormat(dc, &p);
    if (!i || !SetPixelFormat(dc, i, &p) || !wglMakeCurrent(dc, wglCreateContext(dc))) {
        printf("no OpenGL: error %lu\n", GetLastError());
        return 1;
    }
    sprintf(line, "Gears: %s", glGetString(GL_RENDERER));
    SetWindowTextA(w, line);
    ShowWindow(w, SW_SHOW);
    glViewport(0, 0, SIZE, SIZE);
    glMatrixMode(GL_PROJECTION);
    glFrustum(-1, 1, -1, 1, 5, 40);
    glMatrixMode(GL_MODELVIEW);
    glTranslated(0, 0, -21);
    glLightfv(GL_LIGHT0, GL_POSITION, lamp);
    glEnable(GL_LIGHTING);
    glEnable(GL_LIGHT0);
    glEnable(GL_CULL_FACE);
    glEnable(GL_DEPTH_TEST);
    glEnable(GL_NORMALIZE);
    for (i = 0; i < 3; i++)
        build(&wheels[i]);

    counts = (MGAGL_COUNTS_FUNCTION)(void *)wglGetProcAddress(MGAGL_COUNTS_NAME);
    if (counts)
        counts(&before);
    for (i = 0; !closed && (!pictures || i < pictures); i++) {
        draw(pictures ? 3.0 * i : GetTickCount() % 36000 * 0.05);
        SwapBuffers(dc);
        while (PeekMessageA(&m, NULL, 0, 0, PM_REMOVE))
            DispatchMessageA(&m);
    }
    glFinish();
    sprintf(line, "%s: %d pictures of %d x %d, error %x\n", glGetString(GL_RENDERER), i, SIZE, SIZE, glGetError());
    if (counts) {
        MGAGL_COUNTS after;

        counts(&after);
        sprintf(line + strlen(line), "card: %lu triangles, %lu refused, %lu moves\n", (unsigned long)(after.triangles - before.triangles),
                (unsigned long)(after.refused - before.refused), (unsigned long)(after.moves - before.moves));
    }
    printf("%s", line);
    if (count > 2 && (report = fopen(words[2], "w"))) {
        fputs(line, report);
        fflush(report);
        _commit(_fileno(report));
        fclose(report);
    }
    return 0;
}
