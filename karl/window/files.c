/*
 * files.c -- games as files and on the clipboard (window.h).
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <commdlg.h>
#include "window.h"
#include "version.h"

static int choose(HWND w, char *path, int save)
{
    OPENFILENAMEA o;
    ZeroMemory(&o, sizeof o);
    o.lStructSize = OPENFILENAME_SIZE_VERSION_400A;     /* later Windows versions made it larger, and NT 4.0 refuses that */
    o.hwndOwner = w;
    o.lpstrFilter = "Chess games (*.pgn)\0*.pgn\0All files (*.*)\0*.*\0";
    o.lpstrFile = path;
    o.nMaxFile = MAX_PATH;
    o.lpstrDefExt = "pgn";
    o.Flags = OFN_HIDEREADONLY | OFN_PATHMUSTEXIST | (save ? OFN_OVERWRITEPROMPT : OFN_FILEMUSTEXIST);
    *path = 0;
    return save ? GetSaveFileNameA(&o) : GetOpenFileNameA(&o);
}

static int failed(HWND w, const char *what, const char *path)
{
    char t[MAX_PATH + 80];
    wsprintfA(t, "%s\n%s", what, path);
    MessageBoxA(w, t, NAME, MB_OK | MB_ICONEXCLAMATION);
    return 0;
}

int file_read(const char *path, char *text, int size)
{
    HANDLE f;
    DWORD n = 0;
    int good;
    f = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
    good = f != INVALID_HANDLE_VALUE && ReadFile(f, text, (DWORD)size - 1, &n, NULL);
    if (f != INVALID_HANDLE_VALUE)
        CloseHandle(f);
    text[n] = 0;
    return good;
}

int file_write(const char *path, const char *text, int size)
{
    HANDLE f;
    DWORD n = 0;
    int good;
    f = CreateFileA(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    good = f != INVALID_HANDLE_VALUE && WriteFile(f, text, (DWORD)size, &n, NULL) && n == (DWORD)size;
    if (f != INVALID_HANDLE_VALUE)
        CloseHandle(f);
    return good;
}

int file_open(HWND w, char *text, int size)
{
    char path[MAX_PATH];
    return choose(w, path, 0) && (file_read(path, text, size) || failed(w, "This file cannot be read:", path));
}

int file_save(HWND w, const char *text, int size)
{
    char path[MAX_PATH];
    return choose(w, path, 1) && (file_write(path, text, size) || failed(w, "The game could not be written to this file:", path));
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
