/*
 * boardwin.c -- the board as a window of its own: squares, pieces, the mouse and the keys.
 *
 * A move is made by drawing a piece to its square, or by a click on each of the two; with the keys the arrows move a frame, and
 * Enter does what a click does. The board is drawn into a bitmap and copied, so that nothing flickers, and only the squares that
 * changed are drawn.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <windowsx.h>
#include "texts.h"
#include "window.h"
#include "game.h"

const WCHAR board_class[] = L"CalcSimChessBoard";

/* Colours of the 20 that Windows keeps at 256 colours, so that every display shows them without dots; but for the last move's frame, a
 * warm green, darker on the dark squares. */
#define LIGHT RGB(255, 251, 240)
#define DARK RGB(192, 192, 192)
#define MARK RGB(0, 0, 128)
#define LAST_LIGHT RGB(143, 160, 80)
#define LAST_DARK RGB(110, 127, 58)

static int flipped, square = 1, left, top;      /* of the picture: a square's side, the board's corner */
static int picked = NO_SQ;                      /* the piece that waits for its target */
static int frame = SQ(4, 1), frame_shown;       /* the keys' frame */
static int dragging, moved;
static int locked;                              /* no moves by hand now */
static POINT hand, begun;                       /* the mouse while a piece is drawn along */

static void corner(int s, int *x, int *y)
{
    *x = left + square * (flipped ? 7 - FILE_OF(s) : FILE_OF(s));
    *y = top + square * (flipped ? RANK_OF(s) : 7 - RANK_OF(s));
}

static int square_at(int x, int y)
{
    int f = x - left, r = y - top;
    if (f < 0 || r < 0 || f >= 8 * square || r >= 8 * square)
        return NO_SQ;
    f /= square;
    r /= square;
    return flipped ? SQ(7 - f, r) : SQ(f, 7 - r);
}

static void measure(HWND w)
{
    RECT r;
    int margin;
    GetClientRect(w, &r);
    square = (min(r.right, r.bottom) * 16 / 17) / 8;
    if (square < 12)
        square = 12;
    margin = square * 3 / 8;                    /* for the letters and numbers */
    if (margin < 12)
        margin = 12;
    while (square > 12 && 8 * square + margin > min(r.right, r.bottom))
        square--;
    left = margin + (r.right - margin - 8 * square) / 2;
    top = (r.bottom - margin - 8 * square) / 2;
    if (left < margin)
        left = margin;
    if (top < 0)
        top = 0;
}

static void border(HDC dc, int x, int y, COLORREF colour, int width)
{
    HBRUSH brush = CreateSolidBrush(colour);
    RECT r;
    while (width--) {
        SetRect(&r, x + width, y + width, x + square - width, y + square - width);
        FrameRect(dc, &r, brush);
    }
    DeleteObject(brush);
}

static void draw_square(HDC dc, int s, const u32 *targets, int n)
{
    const Board *b = game_board();
    int light = (FILE_OF(s) + RANK_OF(s)) & 1;
    HBRUSH ground = CreateSolidBrush(light ? LIGHT : DARK);
    int x, y, i, piece = SQUARES(b)[s], width = square / 20 + 1;
    RECT r;

    corner(s, &x, &y);
    SetRect(&r, x, y, x + square, y + square);
    FillRect(dc, &r, ground);
    DeleteObject(ground);
    if (game_count()) {
        u32 m = game_move(game_count() - 1);
        if (M_FROM(m) == s || M_TO(m) == s)
            border(dc, x, y, light ? LAST_LIGHT : LAST_DARK, width);
    }
    if (piece != EMPTY && !(dragging && moved && s == picked))
        draw_piece(dc, piece, x, y, square);
    if (s == picked)
        border(dc, x, y, MARK, width);
    for (i = 0; i < n; i++)
        if (M_TO(targets[i]) == s) {
            HBRUSH mark = CreateSolidBrush(MARK);
            HGDIOBJ old = SelectObject(dc, mark), pen = SelectObject(dc, GetStockObject(WHITE_PEN));
            int d = square / 9 + 1, cx = piece == EMPTY ? x + square / 2 : x + square - d - 2, cy = piece == EMPTY ? y + square / 2 : y + d + 1;
            Ellipse(dc, cx - d, cy - d, cx + d, cy + d);
            SelectObject(dc, old);
            SelectObject(dc, pen);
            DeleteObject(mark);
        }
    if (frame_shown && s == frame) {
        SetRect(&r, x + width + 1, y + width + 1, x + square - width - 1, y + square - width - 1);
        DrawFocusRect(dc, &r);
    }
}

static void letters(HDC dc)
{
    HFONT font = CreateFontA(-max(9, min(16, square / 3)), 0, 0, 0, FW_NORMAL, 0, 0, 0, ANSI_CHARSET, OUT_DEFAULT_PRECIS,
                             CLIP_DEFAULT_PRECIS, DEFAULT_QUALITY, VARIABLE_PITCH | FF_SWISS, "MS Sans Serif");
    HGDIOBJ old = SelectObject(dc, font);
    int i;
    SetBkMode(dc, TRANSPARENT);
    SetTextColor(dc, GetSysColor(COLOR_BTNTEXT));
    for (i = 0; i < 8; i++) {
        char t = (char)('1' + (flipped ? i : 7 - i));
        RECT r;
        SetRect(&r, left - max(12, square * 3 / 8), top + i * square, left - 2, top + (i + 1) * square);
        DrawTextA(dc, &t, 1, &r, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
        t = (char)('a' + (flipped ? 7 - i : i));
        SetRect(&r, left + i * square, top + 8 * square + 1, left + (i + 1) * square, top + 8 * square + max(12, square * 3 / 8));
        DrawTextA(dc, &t, 1, &r, DT_CENTER | DT_TOP | DT_SINGLELINE | DT_NOCLIP);
    }
    SelectObject(dc, old);
    DeleteObject(font);
}

static void paint(HWND w)
{
    PAINTSTRUCT p;
    HDC dc = BeginPaint(w, &p), m = CreateCompatibleDC(dc);
    int width = p.rcPaint.right - p.rcPaint.left, height = p.rcPaint.bottom - p.rcPaint.top, s, n = 0;
    HBITMAP bits = CreateCompatibleBitmap(dc, max(1, width), max(1, height));
    HGDIOBJ old = SelectObject(m, bits);
    u32 targets[64];
    RECT r, both;

    SetWindowOrgEx(m, p.rcPaint.left, p.rcPaint.top, NULL);
    FillRect(m, &p.rcPaint, GetSysColorBrush(COLOR_BTNFACE));
    SetRect(&r, left - 1, top - 1, left + 8 * square + 1, top + 8 * square + 1);
    FrameRect(m, &r, GetStockObject(BLACK_BRUSH));
    letters(m);
    if (picked != NO_SQ)
        n = game_targets(picked, targets);
    for (s = 0; s < 128; s++) {
        int x, y;
        if (OFFBOARD(s))
            continue;
        corner(s, &x, &y);
        SetRect(&r, x, y, x + square, y + square);
        if (IntersectRect(&both, &r, &p.rcPaint))
            draw_square(m, s, targets, n);
    }
    if (dragging && moved)
        draw_piece(m, SQUARES(game_board())[picked], hand.x - square / 2, hand.y - square / 2, square);
    BitBlt(dc, p.rcPaint.left, p.rcPaint.top, width, height, m, p.rcPaint.left, p.rcPaint.top, SRCCOPY);
    SelectObject(m, old);
    DeleteObject(bits);
    DeleteDC(m);
    EndPaint(w, &p);
}

static void again(HWND w, int s)
{
    RECT r;
    int x, y;
    if (s == NO_SQ)
        return;
    corner(s, &x, &y);
    SetRect(&r, x, y, x + square, y + square);
    InvalidateRect(w, &r, FALSE);
}

static void under_hand(HWND w)
{
    RECT r;
    SetRect(&r, hand.x - square / 2 - 2, hand.y - square / 2 - 2, hand.x + square / 2 + 3, hand.y + square / 2 + 3);
    InvalidateRect(w, &r, FALSE);
}

static void pick(HWND w, int s)
{
    picked = s;
    InvalidateRect(w, NULL, FALSE);
}

static int own_piece(int s)
{
    int piece = s == NO_SQ ? EMPTY : SQUARES(game_board())[s];
    return !locked && piece != EMPTY && COLOUR(piece) == game_board()->side && game_state() == GAME_ON;
}

/* The picked piece to square s, if it may go there. */
static int play(HWND w, int s)
{
    int from = picked, kind = 0;
    u32 m;
    if (s == NO_SQ || from == NO_SQ || s == from)
        return 0;
    if (game_promotes(from, s)) {
        HMENU all = menu_promotion();
        POINT at;
        int x, y;
        corner(s, &x, &y);
        at.x = x + square / 2;
        at.y = y + square / 2;
        ClientToScreen(w, &at);
        kind = (int)TrackPopupMenu(all, TPM_RETURNCMD | TPM_NONOTIFY | TPM_LEFTBUTTON, at.x, at.y, 0, w, NULL) - CM_PROMOTE;
        DestroyMenu(all);
        if (kind < KNIGHT || kind > QUEEN)
            return 0;
    }
    m = game_find(from, s, kind);
    if (!m)
        return 0;
    pick(w, NO_SQ);
    SendMessage(GetParent(w), WM_BOARD_MOVE, (WPARAM)m, 0);
    return 1;
}

/* A click, or Enter, on square s. */
static void choose(HWND w, int s)
{
    if (picked != NO_SQ && play(w, s))
        return;
    pick(w, own_piece(s) && s != picked ? s : NO_SQ);
}

static void key(HWND w, WPARAM k)
{
    int f = FILE_OF(frame), r = RANK_OF(frame), d = flipped ? -1 : 1;
    if (k == VK_RETURN || k == VK_SPACE) {
        frame_shown = 1;
        choose(w, frame);
        return;
    }
    if (k == VK_ESCAPE) {
        pick(w, NO_SQ);
        return;
    }
    if (frame_shown) {
        if (k == VK_LEFT) f -= d;
        if (k == VK_RIGHT) f += d;
        if (k == VK_UP) r += d;
        if (k == VK_DOWN) r -= d;
    }
    if (k < VK_LEFT || k > VK_DOWN || f < 0 || f > 7 || r < 0 || r > 7)
        return;
    again(w, frame);
    frame = SQ(f, r);
    frame_shown = 1;
    again(w, frame);
}

static LRESULT CALLBACK board_proc(HWND w, UINT message, WPARAM a, LPARAM b)
{
    int s;
    switch (message) {
    case WM_SIZE:
        measure(w);
        InvalidateRect(w, NULL, FALSE);
        return 0;
    case WM_ERASEBKGND:
        return 1;
    case WM_PAINT:
        paint(w);
        return 0;
    case WM_GETDLGCODE:
        return DLGC_WANTARROWS;
    case WM_KEYDOWN:
        key(w, a);
        return 0;
    case WM_LBUTTONDOWN:
        SetFocus(w);
        frame_shown = 0;
        again(w, frame);
        s = square_at(GET_X_LPARAM(b), GET_Y_LPARAM(b));
        if (picked != NO_SQ && s != picked && play(w, s))
            return 0;
        if (!own_piece(s)) {
            pick(w, NO_SQ);
            return 0;
        }
        moved = s == picked ? -1 : 0;           /* -1: a second click on it, which lets it go */
        pick(w, s);
        dragging = 1;
        begun.x = hand.x = GET_X_LPARAM(b);
        begun.y = hand.y = GET_Y_LPARAM(b);
        SetCapture(w);
        return 0;
    case WM_MOUSEMOVE:
        if (!dragging)
            return 0;
        if (moved != 1 && abs(GET_X_LPARAM(b) - begun.x) < 4 && abs(GET_Y_LPARAM(b) - begun.y) < 4)
            return 0;
        if (moved != 1)
            again(w, picked);
        moved = 1;
        under_hand(w);
        hand.x = GET_X_LPARAM(b);
        hand.y = GET_Y_LPARAM(b);
        under_hand(w);
        UpdateWindow(w);
        return 0;
    case WM_LBUTTONUP:
        if (!dragging)
            return 0;
        dragging = 0;
        ReleaseCapture();
        if (moved == 1) {
            if (!play(w, square_at(GET_X_LPARAM(b), GET_Y_LPARAM(b))))
                pick(w, NO_SQ);
        } else if (moved == -1) {
            pick(w, NO_SQ);
        }
        moved = 0;
        return 0;
    case WM_CAPTURECHANGED:
        if (dragging) {         /* taken away by the system; our own ReleaseCapture() comes here too, with dragging 0 */
            dragging = moved = 0;
            pick(w, NO_SQ);
        }
        return 0;
    }
    return DefWindowProcW(w, message, a, b);
}

void board_register(HINSTANCE instance)
{
    WNDCLASSW c;
    ZeroMemory(&c, sizeof c);
    c.lpfnWndProc = board_proc;
    c.hInstance = instance;
    c.hCursor = LoadCursor(NULL, IDC_ARROW);
    c.lpszClassName = board_class;
    RegisterClassW(&c);
}

void board_flip(HWND w, int black_below)
{
    flipped = black_below;
    InvalidateRect(w, NULL, FALSE);
}

int board_flipped(void) { return flipped; }
void board_lock(int on) { locked = on; }

void board_changed(HWND w)
{
    if (dragging)
        ReleaseCapture();
    pick(w, NO_SQ);
}
