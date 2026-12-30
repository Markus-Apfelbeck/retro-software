/*
 * wide.c -- the window's texts on both lines of Windows (wide.h).
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <commdlg.h>
#include "wide.h"

#define LONGEST 2048                    /* bytes; the longest text has 1,024 characters (texts.c), of two bytes each in Japanese */

static int narrow;

void wide_start(int wanted)
{
    narrow = wanted || (GetVersion() & 0x80000000) != 0;        /* the highest bit marks the line of Windows 95 */
}

int wide_is_narrow(void) { return narrow; }

/* Windows' own three (lstrcpyW and its kind) are among the empty shells. */
void wide_copy(WCHAR *to, const WCHAR *from)
{
    while ((*to++ = *from++) != 0)
        ;
}

void wide_append(WCHAR *to, const WCHAR *from)
{
    while (*to)
        to++;
    wide_copy(to, from);
}

int wide_differ(const WCHAR *a, const WCHAR *b)
{
    while (*a && *a == *b)
        a++, b++;
    return *a != *b;
}

static const char *to_narrow(const WCHAR *s, char *to)
{
    if (!s)
        return NULL;
    if (!WideCharToMultiByte(CP_ACP, 0, s, -1, to, LONGEST, NULL, NULL))
        *to = 0;
    return to;
}

HWND wide_child(const char *class, DWORD style, DWORD outside, HWND parent, int id, HINSTANCE instance)
{
    WCHAR wide[40];
    int i = 0;
    if (narrow)
        return CreateWindowExA(outside, class, "", style, 0, 0, 0, 0, parent, (HMENU)(INT_PTR)id, instance, NULL);
    while ((wide[i] = (WCHAR)class[i]) != 0)
        i++;
    return CreateWindowExW(outside, wide, L"", style, 0, 0, 0, 0, parent, (HMENU)(INT_PTR)id, instance, NULL);
}

void wide_get_text(HWND w, WCHAR *s, int size)
{
    char t[LONGEST];
    *s = 0;
    if (!narrow)
        GetWindowTextW(w, s, size);
    else {
        GetWindowTextA(w, t, sizeof t);
        if (!MultiByteToWideChar(CP_ACP, 0, t, -1, s, size))
            *s = 0;
    }
}

void wide_set_text(HWND w, const WCHAR *s)
{
    char t[LONGEST];
    if (narrow)
        SetWindowTextA(w, to_narrow(s, t));
    else
        SetWindowTextW(w, s);
}

void wide_draw(HDC dc, const WCHAR *s, RECT *r, UINT how)
{
    char t[LONGEST];
    if (narrow)
        DrawTextA(dc, to_narrow(s, t), -1, r, how);
    else
        DrawTextW(dc, s, -1, r, how);
}

void wide_menu(HMENU m, UINT how, UINT_PTR id, const WCHAR *s)
{
    char t[LONGEST];
    if (narrow)
        AppendMenuA(m, how, id, to_narrow(s, t));
    else
        AppendMenuW(m, how, id, s);
}

void wide_message(HWND w, const WCHAR *s, const WCHAR *title, UINT how)
{
    char t[LONGEST], u[LONGEST];
    if (narrow)
        MessageBoxA(w, to_narrow(s, t), to_narrow(title, u), how);
    else
        MessageBoxW(w, s, title, how);
}

void wide_about(HWND w, HINSTANCE instance, int icon, const WCHAR *s, const WCHAR *title)
{
    char t[LONGEST], u[LONGEST];
    if (narrow) {
        MSGBOXPARAMSA m;
        ZeroMemory(&m, sizeof m);
        m.cbSize = sizeof m;
        m.hwndOwner = w;
        m.hInstance = instance;
        m.lpszText = to_narrow(s, t);
        m.lpszCaption = to_narrow(title, u);
        m.dwStyle = MB_OK | MB_USERICON;
        m.lpszIcon = MAKEINTRESOURCEA(icon);
        MessageBoxIndirectA(&m);
    } else {
        MSGBOXPARAMSW m;
        ZeroMemory(&m, sizeof m);
        m.cbSize = sizeof m;
        m.hwndOwner = w;
        m.hInstance = instance;
        m.lpszText = s;
        m.lpszCaption = title;
        m.dwStyle = MB_OK | MB_USERICON;
        m.lpszIcon = MAKEINTRESOURCEW(icon);
        MessageBoxIndirectW(&m);
    }
}

HANDLE wide_create_file(const WCHAR *path, DWORD access, DWORD share, DWORD how)
{
    char t[LONGEST];
    return narrow ? CreateFileA(to_narrow(path, t), access, share, NULL, how, FILE_ATTRIBUTE_NORMAL, NULL)
                  : CreateFileW(path, access, share, NULL, how, FILE_ATTRIBUTE_NORMAL, NULL);
}

/* The two structures differ in the width of their texts only, but the compiler does not know that. The size is that of NT 4.0's and
 * Windows 95's: later versions made it larger, and the old ones refuse that. */
#define FILL(o, size_, filter_, path_, ending_) \
    ZeroMemory(&o, sizeof o); \
    o.lStructSize = size_; \
    o.hwndOwner = w; \
    o.lpstrFilter = filter_; \
    o.lpstrFile = path_; \
    o.nMaxFile = MAX_PATH; \
    o.lpstrDefExt = ending_; \
    o.Flags = OFN_HIDEREADONLY | OFN_PATHMUSTEXIST | (save ? OFN_OVERWRITEPROMPT : OFN_FILEMUSTEXIST)

int wide_choose_file(HWND w, WCHAR *path, const WCHAR *filter, int filter_size, int save)
{
    *path = 0;
    if (narrow) {
        OPENFILENAMEA o;
        char f[LONGEST], p[MAX_PATH];
        if (!WideCharToMultiByte(CP_ACP, 0, filter, filter_size, f, sizeof f, NULL, NULL))
            return 0;
        *p = 0;
        FILL(o, OPENFILENAME_SIZE_VERSION_400A, f, p, "pgn");
        return (save ? GetSaveFileNameA(&o) : GetOpenFileNameA(&o)) && MultiByteToWideChar(CP_ACP, 0, p, -1, path, MAX_PATH);
    } else {
        OPENFILENAMEW o;
        FILL(o, OPENFILENAME_SIZE_VERSION_400W, filter, path, L"pgn");
        return save ? GetSaveFileNameW(&o) : GetOpenFileNameW(&o);
    }
}
