/*
 * settings.c -- the window's place and the options, in one key of the registry (window.h). Nothing else is written there.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include "window.h"
#include "version.h"

#define KEY "Software\\CalcSim\\" NAME

#define SETTINGS 13
static const char *const names[SETTINGS] = { "X", "Y", "Width", "Height", "Largest", "Player", "Level", "Thinking", "Weaker",
                                              "Book", "BookWeaker", "Language", "Signs" };

void settings_default(Settings *s)
{
    ZeroMemory(s, sizeof *s);
    s->level = 1;
    s->thinking = 1;
    s->book[0] = 0;                     /* it cost strength against the network of 32 sums (CHANGELOG.md) */
    s->book[1] = 1;                     /* a weaker Karl opens in more ways with it */
}

void settings_read(Settings *s)
{
    int *v = &s->x, i;
    HKEY k;
    settings_default(s);
    if (RegOpenKeyExA(HKEY_CURRENT_USER, KEY, 0, KEY_READ, &k) != ERROR_SUCCESS)
        return;
    s->set = 1;
    for (i = 0; i < SETTINGS; i++) {
        DWORD type, n = sizeof(DWORD), d;
        if (RegQueryValueExA(k, names[i], NULL, &type, (BYTE *)&d, &n) == ERROR_SUCCESS && type == REG_DWORD)
            v[i] = (int)d;
        else if (i < 4)
            s->set = 0;
    }
    RegCloseKey(k);
}

void settings_write(const Settings *s)
{
    const int *v = &s->x;
    DWORD how;
    HKEY k;
    int i;
    if (RegCreateKeyExA(HKEY_CURRENT_USER, KEY, 0, NULL, 0, KEY_WRITE, NULL, &k, &how) != ERROR_SUCCESS)
        return;
    for (i = 0; i < SETTINGS; i++)
        RegSetValueExA(k, names[i], 0, REG_DWORD, (const BYTE *)&v[i], sizeof(DWORD));
    RegCloseKey(k);
}
