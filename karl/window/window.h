/*
 * window.h -- CalcSim Chess for Windows NT 4.0: what its files share, and the numbers of its menu (window.rc).
 *
 * Our own code, MIT licence.
 */
#ifndef WINDOW_H
#define WINDOW_H

#define ID_ICON 1
#define ID_MENU 1
#define ID_KEYS 1
#define ID_PROMOTION 2

#define CM_NEW 100
#define CM_OPEN 101
#define CM_SAVE 102
#define CM_EXIT 103
#define CM_BACK 110
#define CM_NOW 111
#define CM_SIDE_WHITE 120
#define CM_SIDE_BLACK 121
#define CM_SIDE_BOTH 122
#define CM_LEVEL 130                    /* and the next numbers */
#define CM_FLIP 140
#define CM_ABOUT 150
#define CM_PROMOTE 160                  /* + the kind */

#ifndef RC_INVOKED
void draw_piece(HDC dc, int piece, int x, int y, int square);

extern const char board_class[];        /* the board's window class (boardwin.c) */
void board_register(HINSTANCE instance);
void board_flip(HWND board);
void board_changed(HWND board);         /* the game has changed: draw it anew */
#define WM_BOARD_MOVE (WM_USER + 1)     /* to the parent: wParam is the move played on the board by hand */
#endif

#endif
