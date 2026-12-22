/*
 * view.h -- the drawn board of CalcSim Chess on a screen of 640 x 480 in 16 colours: what stands on it and what
 * the player does to it (view.c), and the few drawing calls it is made of, which a machine's screen.c answers,
 * and screen_script.c for the tests. Our own code, MIT licence.
 */
#ifndef WILLI_VIEW_H
#define WILLI_VIEW_H

/* ---- view.c ---- */

#define VIEW_ROWS 14                    /* pairs of moves the list shows */
#define VIEW_COLUMNS 75                 /* characters the bottom line holds */

typedef struct {
    char piece[64];                     /* a1, b1, ... h8: PNBRQK, pnbrqk, or a blank */
    int mark[2];                        /* framed squares, or -1 */
    int choice;                         /* 0, or the colour ('w', 'b') of the four pieces offered to a promoted pawn */
    int flip;                           /* Black at the bottom */
    const char *name[2];                /* White's and Black's name and time used */
    char time[2][10];
    char move[VIEW_ROWS][12];           /* the last pairs of moves, the newest last */
    char level[32];                     /* the engine's time a move, on a button */
    char line[VIEW_COLUMNS + 1];
} View;

enum { EV_KEY, EV_SQUARE, EV_CHOICE, EV_NEW, EV_NONE, EV_END, EV_QUIT, EV_LEVEL };
typedef struct { int kind, value; } ViewEvent;  /* the key, the square, or the piece chosen: 'q', 'r', 'b', 'n' */

int view_open(void);                    /* 0: no screen to be had */
void view_close(void);
void view_show(const View *v);          /* draws what has changed since the last call */
void view_redraw(void);                 /* the next view_show() draws everything */
void view_wait(ViewEvent *e);           /* the player's next key or click */
void view_forget_clicks(void);          /* drops the clicks made while the engine was thinking */

/* ---- a machine's screen.c, screen_script.c ---- */

#define SCREEN_W 640
#define SCREEN_H 480
#define PIECE_SIZE 48                   /* a mask of pieces.h: 48 rows of three 16-bit words, the leftmost pixel first */

enum {
    INK_GROUND, INK_WHITE, INK_LIGHT, INK_DARK, INK_EDGE, INK_MARK, INK_BLACK, INK_GREY,
    INK_CREAM, INK_SHINE, INK_ON_LIGHT, INK_ON_DARK, INK_ON_MARK, INK_BUTTON, INK_COUNT
};

/* The inks' colours, red, green and blue of 0 to 255; a machine rounds them to what it has. */
#define VIEW_COLOURS { \
    { 34, 50, 54 }, { 255, 255, 240 }, { 224, 206, 172 }, { 136, 154, 118 }, \
    { 20, 20, 24 }, { 238, 200, 84 }, { 66, 66, 74 }, { 188, 190, 178 }, \
    { 222, 214, 190 }, { 124, 124, 134 }, { 122, 113, 98 }, { 78, 87, 71 }, \
    { 129, 110, 54 }, { 62, 88, 94 } }

int screen_open(void);
void screen_close(void);
void screen_fill(int ink, int x, int y, int w, int h);
void screen_shape(int ink, int piece, int mask, int x, int y);  /* one mask of pieces.h, the rest left as it is */
void screen_text(int ink, int x, int y, const char *s);  /* characters of 8 x 16, x, y the top left corner; no ground */
int screen_wait(int *x, int *y);        /* a key's character; 0: a click at x, y; -1: no more input */
void screen_forget_clicks(void);

#endif
