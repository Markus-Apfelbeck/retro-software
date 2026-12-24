/*
 * view.h -- the drawn board of CalcSim Chess Amiga 500 ("willi board"): what stands on it and what the
 * player does to it (view.c), and the few calls it makes to the machine, which screen.c answers on the
 * Amiga and screen_script.c for the tests. Our own code, MIT licence.
 */
#ifndef WILLI_VIEW_H
#define WILLI_VIEW_H

#include "gfx.h"

/* ---- view.c ---- */

#define VIEW_ROWS 16                    /* pairs of moves the list can show; a side text takes the room of some */
#define VIEW_LINE 95                    /* characters of the bottom line that are kept */
#define PANEL_ROWS 17

typedef struct { char number[4], white[10], black[10]; } ViewMoves;

typedef struct {
    char piece[64];                     /* a1, b1, ... h8: PNBRQK, pnbrqk, or a blank */
    char legal[64];                     /* 1: the chosen piece can go there */
    int mark[2];                        /* the last move's squares, or -1 */
    int chosen, check;                  /* the chosen piece's square, a king in check, or -1 */
    int choice;                         /* 0, or the colour ('w', 'b') of the four pieces offered to a promoted pawn */
    int flip;                           /* Black at the bottom */
    int slide_from, slide_to;           /* a piece that glides to its place before the rest is drawn, or -1 */
    int sound;                          /* begun when the piece arrives: SOUND_..., 0 none; taken once */
    const char *name[2];                /* White's and Black's name and time used */
    char time[2][10];
    int to_move;                        /* 0 White, 1 Black, 2 neither */
    char lost[2][16];                   /* the men that White and Black have lost */
    char ahead[2][5];                   /* "+3" beside the colour that is ahead */
    int rows;                           /* rows used in move[], the newest last */
    ViewMoves move[VIEW_ROWS];
    const char *side_text;              /* under the moves, wrapped; 0: none */
    int page;                           /* the side text stands alone: a page of a lesson */
    const char *button;                 /* the button's word */
    int balance;                        /* White's part of the bar, 0 to 72; -1: no bar */
    char value[24], depth[24];
    const char *opening;                /* above the bottom line */
    char line[VIEW_LINE + 1];
    int idle;                           /* the line asks for a move and nothing is typed yet */
} View;

/* A list over the board. A row without a label is a gap; chosen -1: a text without a choice. */
typedef struct {
    const char *title;
    int rows, chosen;
    const char *label[PANEL_ROWS], *value[PANEL_ROWS];
} Panel;

enum { EV_KEY, EV_SQUARE, EV_CHOICE, EV_ROW, EV_BUTTON, EV_MENU, EV_TICK, EV_ELSEWHERE, EV_END };
typedef struct { int kind, value; } ViewEvent;  /* the key, the square, the piece chosen ('q', 'r', 'b', 'n'), the row */

int view_open(int rows);                /* rows: 256, 200 or 0, the machine's own; result 0: no screen to be had */
void view_close(void);
void view_typed(const View *v);         /* as view_show(), when nothing but the line below differs */
void view_page_ends(const char *button);        /* its texts go, the menu comes back */
void view_show(const View *v);          /* draws what has changed since the last call */
void view_redraw(void);                 /* the next view_show() draws everything */
void view_panel(const Panel *p);        /* draws the list, or what has changed in it; view_show() takes it away */
void view_colours(int palette);         /* 0 midnight, 1 walnut */
void view_wait(ViewEvent *e);           /* the player's next key or click */
void view_forget_clicks(void);          /* drops the clicks made while the engine was thinking */

/* ---- screen.c, screen_script.c ---- */

enum { KEY_UP = 0x101, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_HELP };
enum { HAND_CLICK = 0, HAND_END = -1, HAND_MENU = -2, HAND_TICK = -3 };
enum { SOUND_NONE, SOUND_MOVE, SOUND_CAPTURE, SOUND_CASTLE, SOUND_PROMOTE, SOUND_CHECK, SOUND_MATE, SOUND_MENU, SOUND_COUNT };

const Canvas *screen_open(int rows);    /* the picture, 320 points wide, or 0 */
void screen_close(void);
void screen_colours(const unsigned short rgb[16]);
void screen_raw_keys(int on);           /* in a menu: the cursor keys count and letters do not */
int screen_key_waits(void);             /* a typed key has not been read yet */
void screen_field(void);                /* waits for the beam to begin its next picture */
void screen_tune(int on);               /* only while the program waits in a menu */
void screen_sound(int sound);           /* begins it and returns at once */
void screen_drawn(const char *line);    /* the bottom line that now stands there (for the tests) */
int screen_wait(int *x, int *y);        /* a key's character or KEY_..., or HAND_... */
void screen_forget_clicks(void);

#endif
