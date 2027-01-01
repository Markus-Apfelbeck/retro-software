/*
 * files.c -- games as files and on the clipboard (window.h).
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include "window.h"
#include "texts.h"
#include "wide.h"

/* One pair of the dialogue's filter, a text and a pattern, each with its zero; returns the place behind it. */
static WCHAR *pair(WCHAR *to, const WCHAR *what, const WCHAR *pattern)
{
    wide_copy(to, what);
    to += lstrlenW(to) + 1;
    wide_copy(to, pattern);
    return to + lstrlenW(to) + 1;
}

static int choose(HWND w, WCHAR *path, int save)
{
    WCHAR filter[160], *end = pair(pair(filter, words(T_CHESS_GAMES), L"*.pgn"), words(T_ALL_FILES), L"*.*");
    *end = 0;
    return wide_choose_file(w, path, filter, (int)(end + 1 - filter), save);
}

static int failed(HWND w, int what, const WCHAR *path)
{
    WCHAR t[MAX_PATH + 100];
    wide_copy(t, words(what));
    wide_append(t, L"\n");
    wide_append(t, path);
    wide_message(w, t, words(T_NAME), MB_OK | MB_ICONEXCLAMATION);
    return 0;
}

int file_read(const WCHAR *path, char *text, int size)
{
    HANDLE f;
    DWORD n = 0;
    int good;
    f = wide_create_file(path, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
    good = f != INVALID_HANDLE_VALUE && ReadFile(f, text, (DWORD)size - 1, &n, NULL);
    if (f != INVALID_HANDLE_VALUE)
        CloseHandle(f);
    text[n] = 0;
    return good;
}

int file_write(const WCHAR *path, const char *text, int size)
{
    HANDLE f;
    DWORD n = 0;
    int good;
    f = wide_create_file(path, GENERIC_WRITE, 0, CREATE_ALWAYS);
    good = f != INVALID_HANDLE_VALUE && WriteFile(f, text, (DWORD)size, &n, NULL) && n == (DWORD)size;
    if (f != INVALID_HANDLE_VALUE)
        CloseHandle(f);
    return good;
}

int file_open(HWND w, char *text, int size)
{
    WCHAR path[MAX_PATH];
    return choose(w, path, 0) && (file_read(path, text, size) || failed(w, T_CANNOT_READ, path));
}

int file_save(HWND w, const char *text, int size)
{
    WCHAR path[MAX_PATH];
    return choose(w, path, 1) && (file_write(path, text, size) || failed(w, T_CANNOT_WRITE, path));
}

int clipboard_put(HWND w, const char *text)
{
    HGLOBAL h = GlobalAlloc(GMEM_MOVEABLE, (DWORD)lstrlenA(text) + 1);
    if (!h)
        return 0;
    lstrcpyA(GlobalLock(h), text);
    GlobalUnlock(h);
    if (!OpenClipboard(w)) {
        GlobalFree(h);
        return 0;
    }
    EmptyClipboard();
    if (!SetClipboardData(CF_TEXT, h))          /* from here on it belongs to the system */
        GlobalFree(h);
    CloseClipboard();
    return 1;
}

int clipboard_get(HWND w, char *text, int size)
{
    HGLOBAL h;
    const char *p;
    int n = 0;
    if (!OpenClipboard(w))
        return 0;
    h = GetClipboardData(CF_TEXT);
    p = h ? GlobalLock(h) : NULL;
    if (p) {
        int most = min(size - 1, (int)GlobalSize(h));
        while (n < most && p[n])
            n++;
        CopyMemory(text, p, (DWORD)n);
        GlobalUnlock(h);
    }
    CloseClipboard();
    text[n] = 0;
    return n > 0;
}
