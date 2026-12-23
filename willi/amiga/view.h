/*
 * view.h -- the drawn board of CalcSim Chess Amiga 500 ("willi board"): what stands on it and what the
 * player does to it (view.c), and the few drawing calls it is made of, which screen.c answers on the
 * Amiga and screen_script.c for the tests. Our own code, MIT licence.
 */
#ifndef WILLI_VIEW_H
#define WILLI_VIEW_H

/* ---- view.c ---- */

#define VIEW_ROWS 6                     /* pairs of moves the list shows */
#define VIEW_COLUMNS 38                 /* characters the bottom line holds */

typedef struct {
    char piece[64];                     /* a1, b1, ... h8: PNBRQK, pnbrqk, or a blank */
    int mark[2];                        /* framed squares, or -1 */
    int choice;                         /* 0, or the colour ('w', 'b') of the four pieces offered to a promoted pawn */
    int flip;                           /* Black at the bottom */
    int ponder;                         /* the engine thinks on the player's time as well */
    const char *name[2];                /* White's and Black's name and time used */
    char time[2][10];
    char move[VIEW_ROWS][12];           /* the last pairs of moves, the newest last */
    char line[VIEW_COLUMNS + 1];
} View;

enum { EV_KEY, EV_SQUARE, EV_CHOICE, EV_NEW, EV_PONDER, EV_NONE, EV_END };
typedef struct { int kind, value; } ViewEvent;  /* the key, the square, or the piece chosen: 'q', 'r', 'b', 'n' */

int view_open(void);                    /* 0: no screen to be had */
void view_close(void);
void view_show(const View *v);          /* draws what has changed since the last call */
void view_redraw(void);                 /* the next view_show() draws everything */
void view_wait(ViewEvent *e);           /* the player's next key or click */
void view_forget_clicks(void);          /* drops the clicks made while the engine was thinking */

/* ---- screen.c, screen_script.c: a screen of 320 x 256 in eight colours ---- */

enum { INK_GROUND, INK_WHITE, INK_LIGHT, INK_DARK, INK_EDGE, INK_MARK, INK_BLACK, INK_GREY };

int screen_open(void);
void screen_close(void);
void screen_fill(int ink, int x, int y, int w, int h);
void screen_shape(int ink, int piece, int mask, int x, int y);  /* one mask of pieces.h */
void screen_text(int ink, int x, int y, const char *s);         /* y is the baseline; 8 pixels a character */
int screen_wait(int *x, int *y);        /* a key's character; 0: a click at x, y; -1: no more input */
void screen_forget_clicks(void);

#endif
