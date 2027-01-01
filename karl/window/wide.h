/*
 * wide.h -- the window's texts on both lines of Windows.
 *
 * The program's texts are UTF-16. The NT line takes them as they are; Windows 95 and 98 have most of the wide functions only as empty
 * shells that return an error. There the text goes through the code page of Windows to the narrow function of the same name. What the
 * code page lacks becomes a question mark; German and French are whole in the western one, and Japanese is offered only on a Japanese
 * Windows (texts.c).
 *
 * Our own code, MIT licence.
 */
#ifndef WIDE_H
#define WIDE_H
#include <windows.h>

void wide_start(int narrow);            /* narrow: use the narrow functions on every Windows, to try them; 0: only where they are needed */
int wide_is_narrow(void);

void wide_copy(WCHAR *to, const WCHAR *from);
void wide_append(WCHAR *to, const WCHAR *from);
int wide_differ(const WCHAR *a, const WCHAR *b);

HWND wide_child(const char *class, DWORD style, DWORD outside, HWND parent, int id, HINSTANCE instance);
void wide_get_text(HWND w, WCHAR *s, int size);
void wide_set_text(HWND w, const WCHAR *s);
void wide_draw(HDC dc, const WCHAR *s, RECT *r, UINT how);
void wide_menu(HMENU m, UINT how, UINT_PTR id, const WCHAR *s);         /* s may be NULL */
void wide_message(HWND w, const WCHAR *s, const WCHAR *title, UINT how);
void wide_about(HWND w, HINSTANCE instance, int icon, const WCHAR *s, const WCHAR *title);
HANDLE wide_create_file(const WCHAR *path, DWORD access, DWORD share, DWORD how);
int wide_choose_file(HWND w, WCHAR *path, const WCHAR *filter, int filter_size, int save);      /* path: MAX_PATH places */
#endif
