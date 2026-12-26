/*
 * texts.c -- the window's texts (texts.h).
 *
 * The texts are UTF-8 here and UTF-16 for Windows: the wide functions of Windows NT 4.0 do not depend on its code page, so that German
 * and French come out right on every one of them.
 *
 * Our own code, MIT licence.
 */
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include "texts.h"

#define LONGEST 1024

#define T(id, english, german, french, japanese) { english, german, french, japanese },
static const char *const texts[TEXTS][LANGUAGES] = {
#include "texts.def"
};
#undef T

static int now = ENGLISH;

/* Japanese needs a font that has the characters. Menus and messages are drawn in the system's own fonts, and Windows NT 4.0 looks for
 * a missing character in no other font: only a Japanese one can show them. Windows 2000 and later do look further. */
int language_known(int l)
{
    return l >= 0 && l < LANGUAGES && (l != JAPANESE || GetACP() == 932 || (GetVersion() & 0xff) >= 5);
}

int language_of_windows(void)
{
    int l;
    switch (PRIMARYLANGID(GetUserDefaultLangID())) {
    case LANG_GERMAN: l = GERMAN; break;
    case LANG_FRENCH: l = FRENCH; break;
    case LANG_JAPANESE: l = JAPANESE; break;
    default: l = ENGLISH;
    }
    return language_known(l) ? l : ENGLISH;
}

void language_set(int l)
{
    now = l;
}

int language(void)
{
    return now;
}

const WCHAR *words(int id, ...)
{
    static WCHAR wide[4][LONGEST];
    static int next;
    char s[LONGEST];
    WCHAR *w = wide[next++ & 3];
    va_list a;
    va_start(a, id);
    vsprintf(s, texts[id][now], a);             /* the longest: a message and a path, or two lines of moves */
    va_end(a);
    if (!MultiByteToWideChar(CP_UTF8, 0, s, -1, w, LONGEST))
        *w = 0;
    return w;
}

void own_letters(char *moves)
{
    const char *english = texts[T_LETTERS][ENGLISH], *own = texts[T_LETTERS][now], *p;
    for (; *moves; moves++)
        if ((p = strchr(english, *moves)) != NULL)
            *moves = own[p - english];
}
