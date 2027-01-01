/*
 * menu.c -- the menus, made from the texts of the chosen language (texts.h).
 *
 * Our own code, MIT licence.
 */
#include "texts.h"
#include "wide.h"
#include "window.h"

/* A row with depth 0 is an entry of the bar, one with depth 1 stands under it, and so on; a row without a command holds those that
 * follow with a greater depth, or is a line between two groups if it has no text either. */
#define LINE (-1)
typedef struct {
    int depth, text, command;
} Entry;

static const Entry main_menu[] = {
    { 0, T_M_GAME, 0 },
    { 1, T_M_NEW, CM_NEW },
    { 1, T_M_OPEN, CM_OPEN },
    { 1, T_M_SAVE, CM_SAVE },
    { 1, LINE, 0 },
    { 1, T_M_EXIT, CM_EXIT },
    { 0, T_M_EDIT, 0 },
    { 1, T_M_COPY_GAME, CM_COPY_GAME },
    { 1, T_M_COPY_POSITION, CM_COPY_POSITION },
    { 1, T_M_PASTE, CM_PASTE },
    { 0, T_M_MOVE, 0 },
    { 1, T_M_BACK, CM_BACK },
    { 1, T_M_NOW, CM_NOW },
    { 1, LINE, 0 },
    { 1, T_M_SIDE_WHITE, CM_SIDE_WHITE },
    { 1, T_M_SIDE_BLACK, CM_SIDE_BLACK },
    { 1, T_M_SIDE_BOTH, CM_SIDE_BOTH },
    { 0, T_M_LEVEL, 0 },
    { 1, T_M_2_SECONDS, CM_LEVEL },
    { 1, T_M_5_SECONDS, CM_LEVEL + 1 },
    { 1, T_M_15_SECONDS, CM_LEVEL + 2 },
    { 1, T_M_1_MINUTE, CM_LEVEL + 3 },
    { 1, T_M_3_MINUTES, CM_LEVEL + 4 },
    { 1, LINE, 0 },
    { 1, T_M_5_MINUTES, CM_LEVEL + 5 },
    { 1, T_M_30_MINUTES, CM_LEVEL + 6 },
    { 1, T_M_2_HOURS, CM_LEVEL + 7 },
    { 1, LINE, 0 },
    { 1, T_M_WEAKER, 0 },
    { 2, T_M_FULL, CM_SKILL },
    { 2, T_M_WEAKER_1, CM_SKILL + 1 },
    { 2, T_M_WEAKER_N, CM_SKILL + 2 },
    { 2, T_M_WEAKER_N, CM_SKILL + 3 },
    { 2, T_M_WEAKER_N, CM_SKILL + 4 },
    { 2, T_M_WEAKER_N, CM_SKILL + 5 },
    { 2, T_M_WEAKER_N, CM_SKILL + 6 },
    { 2, T_M_WEAKER_N, CM_SKILL + 7 },
    { 2, T_M_WEAKEST, CM_SKILL + SKILLS },
    { 1, T_M_BOOK, CM_BOOK },
    { 0, T_M_VIEW, 0 },
    { 1, T_M_FLIP, CM_FLIP },
    { 1, T_M_THINKING, CM_THINKING },
    { 1, T_M_NOTATION, 0 },
    { 2, T_M_LETTERS, CM_LETTERS },
    { 2, T_M_SIGNS, CM_SIGNS },
    { 1, LINE, 0 },
    { 1, T_M_LANGUAGE, 0 },
    { 2, T_M_ENGLISH, CM_LANGUAGE + ENGLISH },
    { 2, T_M_GERMAN, CM_LANGUAGE + GERMAN },
    { 2, T_M_FRENCH, CM_LANGUAGE + FRENCH },
    { 2, T_M_JAPANESE, CM_LANGUAGE + JAPANESE },
    { 0, T_M_HELP, 0 },
    { 1, T_M_ABOUT, CM_ABOUT }
};

static const Entry promotion[] = {
    { 0, T_M_QUEEN, CM_PROMOTE + 5 },
    { 0, T_M_ROOK, CM_PROMOTE + 4 },
    { 0, T_M_BISHOP, CM_PROMOTE + 3 },
    { 0, T_M_KNIGHT, CM_PROMOTE + 2 }
};

/* Puts the rows from e on that have this depth, and what they hold, into the menu; returns the first row behind them. */
static const Entry *fill(HMENU m, const Entry *e, const Entry *end)
{
    int depth = e->depth;
    while (e < end && e->depth == depth) {
        const Entry *this = e++;
        if (this->text == LINE) {
            wide_menu(m, MF_SEPARATOR, 0, NULL);
        } else if (this->command) {             /* only the numbered levels have a placeholder, for their number */
            wide_menu(m, MF_STRING, (UINT)this->command, words(this->text, this->command - CM_SKILL));
        } else {
            HMENU below = CreatePopupMenu();
            e = fill(below, e, end);
            wide_menu(m, MF_POPUP, (UINT_PTR)below, words(this->text));
        }
    }
    return e;
}

HMENU menu_main(void)
{
    HMENU m = CreateMenu();
    fill(m, main_menu, main_menu + sizeof main_menu / sizeof *main_menu);
    return m;
}

HMENU menu_promotion(void)
{
    HMENU m = CreatePopupMenu();
    fill(m, promotion, promotion + sizeof promotion / sizeof *promotion);
    return m;
}
