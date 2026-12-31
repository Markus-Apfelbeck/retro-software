/*
 * window.h -- CalcSim Chess for Windows NT 4.0: what its files share, and the numbers of its menu (window.rc).
 *
 * Our own code, MIT licence.
 */
#ifndef WINDOW_H
#define WINDOW_H

#define ID_ICON 1
#define ID_KEYS 1

#define CM_NEW 100
#define CM_OPEN 101
#define CM_SAVE 102
#define CM_EXIT 103
#define CM_COPY_GAME 104
#define CM_COPY_POSITION 105
#define CM_PASTE 106
#define CM_BACK 110
#define CM_NOW 111
#define CM_SIDE_WHITE 120
#define CM_SIDE_BLACK 121
#define CM_SIDE_BOTH 122
#define CM_LEVEL 130                    /* and the next numbers */
#define CM_FLIP 140
#define CM_THINKING 141
#define CM_BOOK 142
#define CM_LETTERS 148
#define CM_SIGNS 149
#define CM_LANGUAGE 144                 /* + the language (texts.h) */
#define CM_ABOUT 150
#define CM_PROMOTE 160                  /* + the kind */
#define CM_SKILL 170                    /* + how much weaker Karl plays: 0 full strength, SKILLS the weakest */
#define SKILLS 8                        /* as in uci/skill.h */

#ifndef RC_INVOKED
void draw_piece(HDC dc, int piece, int x, int y, int square);
void draw_sign(HDC dc, int kind, int x, int y, int size);

/* Moves as text or with the pieces' signs in place of the letters (moves.c). They come with English letters. */
int moves_width(HDC dc, const char *moves, int signs);
void moves_draw(HDC dc, const char *moves, int signs, int x, int y);
void moves_wrapped(HDC dc, const char *moves, int signs, const RECT *r);        /* as many lines as fit */
#define MOVES_LINE 16                   /* the height of a line with signs, in dots */

extern const char board_class[];       /* the board's window class (boardwin.c) */
void board_register(HINSTANCE instance);
void board_flip(HWND board, int black_below);
int board_flipped(void);
void board_lock(int on);                /* while it is on, the board takes no moves */
void board_changed(HWND board);         /* the game has changed: draw it anew */
#define WM_BOARD_MOVE (WM_USER + 1)     /* to the parent: wParam is the move played on the board by hand */

/* Karl, a program of its own at the other end of two pipes (engine.c). Each line it writes comes as a message; lParam is the line,
 * to be given back with HeapFree(GetProcessHeap()). lParam 0: Karl has ended. */
#define WM_ENGINE (WM_USER + 2)
int engine_start(HWND window);          /* 0: karl.exe is not there or does not start */
void engine_say(const char *line);
void engine_end(void);

/* Games as files and on the clipboard (files.c). They return 0 if nothing came of it, and have then said why. */
int file_open(HWND window, char *text, int size);
int file_save(HWND window, const char *text, int size);
int file_read(const WCHAR *path, char *text, int size);   /* without the dialogue and without a message */
int file_write(const WCHAR *path, const char *text, int size);
int clipboard_put(HWND window, const char *text);
int clipboard_get(HWND window, char *text, int size);

/* The options, one key under HKEY_CURRENT_USER (settings.c). */
typedef struct {
    int x, y, width, height, largest;   /* the window */
    int player;                         /* WHITE, BLACK, or 2: two players */
    int level, thinking, skill, book[2];         /* book: at full strength, and with a weaker Karl */
    int language;                       /* 1 + the language chosen, or 0: that of Windows */
    int signs;                          /* moves with the pieces' signs instead of letters */
    int set;                            /* the place is known; not in the registry */
} Settings;
void settings_default(Settings *s);
void settings_read(Settings *s);
void settings_write(const Settings *s);
#endif

#endif
