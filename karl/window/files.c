/*
 * files.c -- games as files and on the clipboard (window.h).
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <commdlg.h>
#include "window.h"
#include "texts.h"

/* One pair of the dialogue's filter, a text and a pattern, each with its zero; returns the place behind it. */
static WCHAR *pair(WCHAR *to, const WCHAR *what, const WCHAR *pattern)
{
    lstrcpyW(to, what);
    to += lstrlenW(to) + 1;
    lstrcpyW(to, pattern);
    return to + lstrlenW(to) + 1;
}

static int choose(HWND w, WCHAR *path, int save)
{
    OPENFILENAMEW o;
    WCHAR filter[160];
    *pair(pair(filter, words(T_CHESS_GAMES), L"*.pgn"), words(T_ALL_FILES), L"*.*") = 0;
    ZeroMemory(&o, sizeof o);
    o.lStructSize = OPENFILENAME_SIZE_VERSION_400W;     /* later Windows versions made it larger, and NT 4.0 refuses that */
    o.hwndOwner = w;
    o.lpstrFilter = filter;
    o.lpstrFile = path;
    o.nMaxFile = MAX_PATH;
    o.lpstrDefExt = L"pgn";
    o.Flags = OFN_HIDEREADONLY | OFN_PATHMUSTEXIST | (save ? OFN_OVERWRITEPROMPT : OFN_FILEMUSTEXIST);
    *path = 0;
    return save ? GetSaveFileNameW(&o) : GetOpenFileNameW(&o);
}

static int failed(HWND w, int what, const WCHAR *path)
{
    WCHAR t[MAX_PATH + 100];
    lstrcpyW(t, words(what));
    lstrcatW(t, L"\n");
    lstrcatW(t, path);
    MessageBoxW(w, t, words(T_NAME), MB_OK | MB_ICONEXCLAMATION);
    return 0;
}

int file_open(HWND w, char *text, int size)
{
    WCHAR path[MAX_PATH];
    HANDLE f;
    DWORD n = 0;
    int good;
    if (!choose(w, path, 0))
        return 0;
    f = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
    good = f != INVALID_HANDLE_VALUE && ReadFile(f, text, (DWORD)size - 1, &n, NULL);
    if (f != INVALID_HANDLE_VALUE)
        CloseHandle(f);
    text[n] = 0;
    return good ? 1 : failed(w, T_CANNOT_READ, path);
}

int file_save(HWND w, const char *text, int size)
{
    WCHAR path[MAX_PATH];
    HANDLE f;
    DWORD n = 0;
    int good;
    if (!choose(w, path, 1))
        return 0;
    f = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    good = f != INVALID_HANDLE_VALUE && WriteFile(f, text, (DWORD)size, &n, NULL) && n == (DWORD)size;
    if (f != INVALID_HANDLE_VALUE)
        CloseHandle(f);
    return good ? 1 : failed(w, T_CANNOT_WRITE, path);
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
