/*
 * main.c -- CalcSim Chess for Windows NT 4.0: the window, its menu and what the commands do.
 *
 * Only what Windows NT 4.0 has (win32/imports-window.txt). Our own code, MIT licence.
 */
#include <windows.h>
#include "window.h"
#include "game.h"

#define TITLE "CalcSim Chess"
#define LEAST 260                       /* the smallest window that still shows a board */

static HINSTANCE instance;
static HWND board;

static void command(HWND w, int c)
{
    switch (c) {
    case CM_NEW:
        game_new();
        board_changed(board);
        break;
    case CM_BACK:
        if (!game_back())
            MessageBeep(MB_OK);
        board_changed(board);
        break;
    case CM_FLIP:
        board_flip(board);
        break;
    case CM_EXIT:
        SendMessage(w, WM_CLOSE, 0, 0);
        break;
    case CM_ABOUT:
        MessageBoxA(w, TITLE " for Windows NT 4.0\nEngine: Karl, for the Pentium Pro\n\n"
                    "The CalcSim project, 2026. MIT licence.", "About " TITLE, MB_OK | MB_ICONINFORMATION);
        break;
    }
}

static LRESULT CALLBACK window_proc(HWND w, UINT message, WPARAM a, LPARAM b)
{
    switch (message) {
    case WM_CREATE:
        board = CreateWindowA(board_class, "", WS_CHILD | WS_VISIBLE, 0, 0, 0, 0, w, NULL, instance, NULL);
        return board ? 0 : -1;
    case WM_SIZE:
        MoveWindow(board, 0, 0, LOWORD(b), HIWORD(b), TRUE);
        return 0;
    case WM_GETMINMAXINFO:
        ((MINMAXINFO *)b)->ptMinTrackSize.x = LEAST;
        ((MINMAXINFO *)b)->ptMinTrackSize.y = LEAST;
        return 0;
    case WM_SETFOCUS:
        SetFocus(board);
        return 0;
    case WM_BOARD_MOVE:
        game_play((u32)a);
        board_changed(board);
        return 0;
    case WM_COMMAND:
        command(w, LOWORD(a));
        return 0;
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProc(w, message, a, b);
}

int WINAPI WinMain(HINSTANCE self, HINSTANCE before, LPSTR line, int show)
{
    WNDCLASSA c;
    HACCEL keys;
    HWND w;
    MSG m;
    RECT work, r;

    (void)before, (void)line;
    instance = self;
    game_new();
    board_register(self);
    ZeroMemory(&c, sizeof c);
    c.lpfnWndProc = window_proc;
    c.hInstance = self;
    c.hIcon = LoadIcon(self, MAKEINTRESOURCE(ID_ICON));
    c.hCursor = LoadCursor(NULL, IDC_ARROW);
    c.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
    c.lpszMenuName = MAKEINTRESOURCE(ID_MENU);
    c.lpszClassName = "CalcSimChess";
    if (!RegisterClassA(&c))
        return 1;
    /* A board that fits above the taskbar of a small screen, and no larger than 64 dots a square on a large one. */
    SystemParametersInfo(SPI_GETWORKAREA, 0, &work, 0);
    r.left = r.top = 0;
    r.bottom = min(work.bottom - work.top - 60, 8 * 64 + 24);
    r.right = r.bottom;
    AdjustWindowRect(&r, WS_OVERLAPPEDWINDOW, TRUE);
    OffsetRect(&r, (work.left + work.right - r.right - r.left) / 2, (work.top + work.bottom - r.bottom - r.top) / 2);
    w = CreateWindowA("CalcSimChess", TITLE, WS_OVERLAPPEDWINDOW, r.left, r.top, r.right - r.left, r.bottom - r.top,
                      NULL, NULL, self, NULL);
    if (!w)
        return 1;
    ShowWindow(w, show);
    UpdateWindow(w);
    keys = LoadAccelerators(self, MAKEINTRESOURCE(ID_KEYS));
    while (GetMessage(&m, NULL, 0, 0) > 0)
        if (!TranslateAccelerator(w, keys, &m)) {
            TranslateMessage(&m);
            DispatchMessage(&m);
        }
    return (int)m.wParam;
}
