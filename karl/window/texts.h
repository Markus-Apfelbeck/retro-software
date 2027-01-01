/*
 * texts.h -- the window's texts in four languages (texts.def), and the menu made of them.
 *
 * Our own code, MIT licence.
 */
#ifndef TEXTS_H
#define TEXTS_H
#include <windows.h>
#include "version.h"

enum { ENGLISH, GERMAN, FRENCH, JAPANESE, LANGUAGES };

#define T(id, english, german, french, japanese) T_##id,
enum {
#include "texts.def"
    TEXTS
};
#undef T

int language_known(int l);              /* can this Windows show it? */
int language_of_windows(void);          /* the user's, or English */
void language_set(int l);
int language(void);

/* The text with its placeholders filled in as by printf. It stays until the fourth call after this one. */
const WCHAR *words(int id, ...);
/* Moves are written with English letters everywhere inside; this puts the language's own in place, for the eye only. */
void own_letters(char *moves);

HMENU menu_main(void);
HMENU menu_promotion(void);
#endif
