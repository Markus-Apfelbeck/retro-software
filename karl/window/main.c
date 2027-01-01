/*
 * main.c -- CalcSim Chess for Windows NT 4.0: the window, the clocks, the move list, and Karl as the other player.
 *
 * The game is in game.c, the board on the screen in boardwin.c, and Karl is a process of its own (engine.c). This file holds what
 * connects them: whose turn it is, who thinks, and how long.
 *
 * Only what Windows NT 4.0 has (win32/imports-window.txt). Our own code, MIT licence.
 */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#include "window.h"
#include "texts.h"
#include "wide.h"
#include "selftest.h"
#include "game.h"
#include "pgn.h"

#define TWO_PLAYERS 2

/* Sizes in dots. */
#define PANEL 188                       /* the right side */
#define GAP 4
#define CLOCK 26
#define THINKING 78                     /* five lines of text */
#define STATUS 20
#define LEAST_WIDTH 420
#define LEAST_HEIGHT 330

enum { ID_BOARD = 200, ID_CLOCK_ABOVE, ID_CLOCK_BELOW, ID_LIST, ID_THINKING, ID_STATUS };

static const struct { long move, game; } levels[] = {   /* milliseconds for a move, or for a whole game */
    { 2000, 0 }, { 5000, 0 }, { 15000, 0 }, { 60000, 0 }, { 180000, 0 }, { 0, 300000 }, { 0, 1800000 }, { 0, 7200000 } };
#define LEVELS (int)(sizeof levels / sizeof levels[0])

static HINSTANCE instance;
static HWND window, board, clocks[2], list, thinking_text, status;     /* clocks: above and below */
static HFONT font, bold;
static Settings options;
static PgnNames names;
static int loaded;                      /* the names are those of a file */

/* The time each side has used, after every half-move too, so that taking back gives it back. */
static long spent[2], spent_at[GAME_MOVES + 1][2];
static DWORD since;                     /* when the side to move began */
static int ticking;                     /* not before the first move of a game or of a loaded position */

static int thinking;                    /* Karl looks for a move */
static int unwanted;                    /* searches that were stopped and whose moves are still to come */
static char text[PGN_SIZE];

/* ---- The clocks ---- */

static void settle(void)
{
    DWORD now = GetTickCount();
    if (ticking && game_state() == GAME_ON)
        spent[game_board()->side] += (long)(now - since);
    since = now;
}

static void clear_clocks(void)
{
    ZeroMemory(spent, sizeof spent);
    ZeroMemory(spent_at, sizeof spent_at);
    ticking = 0;
}

/* The texts about one side stand in pairs, White's and then Black's. */
static int for_side(int id, int side)
{
    return side == WHITE ? id : id + 1;
}

static void draw_clock(const DRAWITEMSTRUCT *d)
{
    int side = (d->CtlID == ID_CLOCK_BELOW) == board_flipped() ? BLACK : WHITE, turn = game_board()->side == side && game_state() == GAME_ON;
    long t = levels[options.level].game ? levels[options.level].game - spent[side] + 999 : spent[side];
    RECT r = d->rcItem;
    char s[40];
    int who;

    if (t < 0)
        t = 0;
    t /= 1000;
    FillRect(d->hDC, &r, GetSysColorBrush(turn ? COLOR_WINDOW : COLOR_BTNFACE));
    DrawEdge(d->hDC, &r, BDR_SUNKENOUTER, BF_RECT);
    InflateRect(&r, -6, 0);
    SetBkMode(d->hDC, TRANSPARENT);
    SetTextColor(d->hDC, GetSysColor(turn ? COLOR_WINDOWTEXT : COLOR_BTNTEXT));
    SelectObject(d->hDC, turn ? bold : font);
    who = options.player == TWO_PLAYERS ? T_WHITE : side == options.player ? T_WHITE_YOU : T_WHITE_KARL;
    wide_draw(d->hDC, words(for_side(who, side)), &r, DT_SINGLELINE | DT_VCENTER | DT_LEFT);
    wsprintfA(s, "%d:%02d:%02d", (int)(t / 3600), (int)(t / 60 % 60), (int)(t % 60));
    DrawTextA(d->hDC, s, -1, &r, DT_SINGLELINE | DT_VCENTER | DT_RIGHT);
}

static void show_clocks(void)
{
    InvalidateRect(clocks[0], NULL, FALSE);
    InvalidateRect(clocks[1], NULL, FALSE);
}

/* ---- What the window says ---- */

static void say(HWND w, const WCHAR *s)
{
    WCHAR now[1024];
    wide_get_text(w, now, sizeof now / sizeof *now);
    if (wide_differ(now, s)) {
        wide_set_text(w, s);
        if (w == thinking_text)                 /* drawn by draw_thinking() */
            InvalidateRect(w, NULL, FALSE);
    }
}

static void show_status(void)
{
    int side = game_board()->side;
    WCHAR t[200];
    switch (game_state()) {
    case GAME_ON:
        *t = 0;
        if (game_check())
            wide_copy(t, words(T_CHECK));
        wide_append(t, words(thinking ? T_THINKS : for_side(T_WHITE_MOVES, side)));
        say(status, t);
        break;
    case GAME_MATE: say(status, words(for_side(T_WHITE_WINS, !side))); break;
    case GAME_TIME: say(status, words(for_side(game_can_mate(!side) ? T_WHITE_TIME : T_WHITE_TIME_DRAW, side))); break;
    case GAME_STALEMATE: say(status, words(T_STALEMATE)); break;
    case GAME_REPETITION: say(status, words(T_REPETITION)); break;
    case GAME_FIFTY: say(status, words(T_FIFTY)); break;
    case GAME_MATERIAL: say(status, words(T_MATERIAL)); break;
    case GAME_LONG: say(status, words(T_TOO_LONG)); break;
    }
}

/* A row of the list: the number, White's move and Black's, each from a line of its own. */
#define NUMBER 30                       /* dots for the number, set to the right */
static void draw_row(const DRAWITEMSTRUCT *d)
{
    char row[48], *white, *black;
    int half = (d->rcItem.right - d->rcItem.left - NUMBER - 6) / 2;
    SIZE size;
    if (d->itemID == (UINT)-1 || d->itemAction == ODA_FOCUS)
        return;
    FillRect(d->hDC, &d->rcItem, GetSysColorBrush(COLOR_WINDOW));
    if (SendMessageA(list, LB_GETTEXTLEN, d->itemID, 0) >= (LRESULT)sizeof row || SendMessageA(list, LB_GETTEXT, d->itemID, (LPARAM)row) <= 0)
        return;
    white = strchr(row, '\t');
    black = white ? strchr(white + 1, '\t') : NULL;
    if (!black)
        return;
    *white++ = 0, *black++ = 0;
    SetBkMode(d->hDC, TRANSPARENT);
    SetTextColor(d->hDC, GetSysColor(COLOR_WINDOWTEXT));
    GetTextExtentPoint32A(d->hDC, row, lstrlenA(row), &size);
    TextOutA(d->hDC, d->rcItem.left + NUMBER - size.cx, d->rcItem.top + 1, row, lstrlenA(row));
    moves_draw(d->hDC, white, options.signs, d->rcItem.left + NUMBER + 6, d->rcItem.top + 1);
    moves_draw(d->hDC, black, options.signs, d->rcItem.left + NUMBER + 6 + half, d->rcItem.top + 1);
}

/* What Karl thinks: a line of text, and the moves he expects below it. */
static void draw_thinking(const DRAWITEMSTRUCT *d)
{
    WCHAR all[400], *line;
    RECT r = d->rcItem;
    FillRect(d->hDC, &r, GetSysColorBrush(COLOR_BTNFACE));
    wide_get_text(thinking_text, all, sizeof all / sizeof *all);
    if ((line = wcschr(all, '\n')) != NULL)
        *line++ = 0;
    SelectObject(d->hDC, font);
    SetBkMode(d->hDC, TRANSPARENT);
    SetTextColor(d->hDC, GetSysColor(COLOR_BTNTEXT));
    InflateRect(&r, -1, 0);
    wide_draw(d->hDC, all, &r, DT_SINGLELINE | DT_NOPREFIX);
    r.top += MOVES_LINE - 1;
    if (line) {
        char moves[300];
        WideCharToMultiByte(CP_ACP, 0, line, -1, moves, sizeof moves, NULL, NULL);
        moves[sizeof moves - 1] = 0;
        moves_wrapped(d->hDC, moves, options.signs, &r);
    }
}

static void show_moves(void)
{
    int i = 0, n = game_first(), side = game_first_side(), rows;
    char row[48];

    SendMessage(list, WM_SETREDRAW, FALSE, 0);
    SendMessage(list, LB_RESETCONTENT, 0, 0);
    while (i < game_count()) {
        const char *white = side == WHITE ? game_text(i++) : "...", *black = i < game_count() ? game_text(i++) : "";
        side = WHITE;
        wsprintfA(row, "%d.\t%s\t%s", n++, white, black);
        SendMessageA(list, LB_ADDSTRING, 0, (LPARAM)row);
    }
    rows = (int)SendMessage(list, LB_GETCOUNT, 0, 0);
    if (rows > 0)
        SendMessage(list, LB_SETTOPINDEX, (WPARAM)rows - 1, 0);
    SendMessage(list, WM_SETREDRAW, TRUE, 0);
    InvalidateRect(list, NULL, TRUE);
}

/* An "info" line of Karl's: depth, score for White, the line it expects. */
static void show_thinking(const char *line)
{
    const char *pv = strstr(line, " pv "), *depth = strstr(line, " depth "), *cp = strstr(line, " score cp "), *mate = strstr(line, " score mate ");
    char moves[300];
    int sign = game_board()->side == WHITE ? 1 : -1, v;

    if (!strcmp(line, "info string book"))      /* these two moves come without a search to tell of */
        say(thinking_text, words(T_FROM_BOOK));
    else if (!strcmp(line, "info string skill"))
        say(thinking_text, words(T_WEAKER));
    if (!pv || !depth || (!cp && !mate))
        return;
    game_line(pv + 4, moves, sizeof moves);
    if (mate) {
        v = atoi(mate + 12) * sign;
        say(thinking_text, words(v > 0 ? T_WHITE_MATES_IN : T_BLACK_MATES_IN, atoi(depth + 7), abs(v), moves));
    } else {
        v = atoi(cp + 10) * sign;
        say(thinking_text, words(T_SCORE, atoi(depth + 7), v < 0 ? "-" : "+", abs(v) / 100, abs(v) % 100, moves));
    }
}

/* ---- Whose turn it is ---- */

static int karls_turn(void)
{
    return options.player != TWO_PLAYERS && game_state() == GAME_ON && game_board()->side != options.player;
}

static void stop_karl(void)
{
    if (!thinking)
        return;
    engine_say("stop");
    unwanted++;
    thinking = 0;
}

static int start_karl(void)             /* 0: he does not start */
{
    char *o = text, m[8], go[80];
    int i;

    RedrawWindow(window, NULL, NULL, RDW_UPDATENOW | RDW_ALLCHILDREN);  /* the player's move first: Karl may have to be loaded */
    if (!engine_start(window))
        return 0;
    if (game_start())
        o += sprintf(o, "position fen %s", game_start());
    else
        o += sprintf(o, "position startpos");
    for (i = 0; i < game_count(); i++) {
        move_to_uci(game_move(i), m);
        o += sprintf(o, "%s %s", i ? "" : " moves", m);
    }
    engine_say(text);
    wsprintfA(go, "setoption name Skill value %d", options.skill ? SKILLS + 1 - options.skill : 0);
    engine_say(go);
    engine_say(options.book[!!options.skill] ? "setoption name OwnBook value true" : "setoption name OwnBook value false");
    if (levels[options.level].move)
        wsprintfA(go, "go movetime %d", (int)levels[options.level].move);
    else
        wsprintfA(go, "go wtime %d btime %d", (int)max(1, levels[options.level].game - spent[WHITE]),
                  (int)max(1, levels[options.level].game - spent[BLACK]));
    engine_say(go);
    thinking = 1;
    ticking = 1;
    since = GetTickCount();
    return 1;
}

/* After every change of the game or of the players. */
static void turn(void)
{
    int missing = 0;
    if (thinking && !karls_turn())
        stop_karl();
    if (!thinking && karls_turn() && !start_karl()) {
        options.player = TWO_PLAYERS;
        missing = 1;
    }
    if (options.player == TWO_PLAYERS)
        say(thinking_text, L"");
    board_lock(karls_turn());
    show_status();
    show_clocks();
    /* last: while the message stands, the window behind it already tells how things are */
    if (missing)
        wide_message(window, words(T_NO_KARL), words(T_NAME), MB_OK | MB_ICONEXCLAMATION);
}

static void game_changed(void)
{
    show_moves();
    board_changed(board);
    turn();
}

static void play(u32 m)
{
    settle();
    if (!game_play(m))
        return;
    spent_at[game_count()][WHITE] = spent[WHITE];
    spent_at[game_count()][BLACK] = spent[BLACK];
    ticking = 1;
    game_changed();
}

static void take_back(void)
{
    if (!game_count()) {
        MessageBeep(MB_OK);
        return;
    }
    stop_karl();
    settle();
    /* Against Karl, back to a move of the player's; if that would leave nothing, Karl begins anew. */
    game_back();
    if (karls_turn() && game_count())
        game_back();
    CopyMemory(spent, spent_at[game_count()], sizeof spent);
    say(thinking_text, L"");
    game_changed();
}

static void new_game(void)
{
    stop_karl();
    game_new();
    clear_clocks();
    loaded = 0;
    say(thinking_text, L"");
    if (options.player != TWO_PLAYERS)
        engine_say("ucinewgame");
    game_changed();
}

static void flip_to_player(void)
{
    board_flip(board, options.player == BLACK);
}

/* ---- Games as text ---- */

static const char *game_as_text(void)
{
    SYSTEMTIME t;
    if (!loaded) {
        GetLocalTime(&t);
        lstrcpyA(names.white, options.player == TWO_PLAYERS ? "?" : options.player == WHITE ? "Player" : PLAYER);
        lstrcpyA(names.black, options.player == TWO_PLAYERS ? "?" : options.player == BLACK ? "Player" : PLAYER);
        wsprintfA(names.date, "%04d.%02d.%02d", t.wYear, t.wMonth, t.wDay);
    }
    pgn_write(text, &names, "\r\n");
    return text;
}

/* A game or a position that comes from outside. Two players then: Karl does not go on by itself in somebody's game. */
static void take_text(int position_too)
{
    char position[100];
    int bad = 0, n;

    stop_karl();
    for (n = 0; n < 99 && text[n] && text[n] != '\r' && text[n] != '\n'; n++)
        position[n] = text[n];
    position[n] = 0;
    if (!position_too || !game_set(position))
        bad = pgn_read(text, &names);
    if (bad < 0) {
        wide_message(window, words(position_too ? T_NOT_ON_CLIPBOARD : T_NOT_IN_FILE), words(T_NAME), MB_OK | MB_ICONEXCLAMATION);
        turn();
        return;
    }
    loaded = !position_too || strstr(text, "[") != NULL;
    options.player = TWO_PLAYERS;
    clear_clocks();
    say(thinking_text, L"");
    game_changed();
    if (bad > 0) {
        n = game_first_side() == WHITE ? bad - 1 : bad;
        wide_message(window, words(n & 1 ? T_BLACK_ILLEGAL : T_WHITE_ILLEGAL, game_first() + n / 2), words(T_NAME), MB_OK | MB_ICONEXCLAMATION);
    }
}

/* ---- The window ---- */

static void about(void)
{
    wide_about(window, instance, ID_ICON, words(T_ABOUT_TEXT), words(T_ABOUT_TITLE));
}

static void arrange(void)
{
    RECT r;
    int x, height, below;
    GetClientRect(window, &r);
    height = r.bottom - STATUS - GAP;
    x = r.right - PANEL;
    below = options.thinking ? THINKING + GAP : 0;
    MoveWindow(board, 0, GAP, x - GAP, height - GAP, TRUE);
    MoveWindow(clocks[0], x, GAP, PANEL - GAP, CLOCK, TRUE);
    MoveWindow(list, x, 2 * GAP + CLOCK, PANEL - GAP, height - 2 * CLOCK - 4 * GAP - below, TRUE);
    MoveWindow(clocks[1], x, height - below - CLOCK, PANEL - GAP, CLOCK, TRUE);
    MoveWindow(thinking_text, x, height - THINKING, PANEL - GAP, THINKING, TRUE);
    ShowWindow(thinking_text, options.thinking ? SW_SHOWNA : SW_HIDE);
    MoveWindow(status, GAP, r.bottom - STATUS - 1, r.right - 2 * GAP, STATUS - 1, TRUE);
    /* a moved window's old edge would stay as a line inside its new place */
    RedrawWindow(window, NULL, NULL, RDW_INVALIDATE | RDW_ERASE | RDW_FRAME | RDW_ALLCHILDREN);
}

static void menu_state(HMENU m)
{
    int l;
    for (l = 0; l < LANGUAGES; l++)
        EnableMenuItem(m, CM_LANGUAGE + l, language_known(l) ? MF_ENABLED : MF_GRAYED);
    CheckMenuRadioItem(m, CM_LANGUAGE, CM_LANGUAGE + LANGUAGES - 1, CM_LANGUAGE + language(), MF_BYCOMMAND);
    CheckMenuRadioItem(m, CM_SIDE_WHITE, CM_SIDE_BOTH, CM_SIDE_WHITE + options.player, MF_BYCOMMAND);
    CheckMenuRadioItem(m, CM_LEVEL, CM_LEVEL + LEVELS - 1, CM_LEVEL + options.level, MF_BYCOMMAND);
    CheckMenuRadioItem(m, CM_SKILL, CM_SKILL + SKILLS, CM_SKILL + options.skill, MF_BYCOMMAND);
    CheckMenuRadioItem(m, CM_LETTERS, CM_SIGNS, options.signs ? CM_SIGNS : CM_LETTERS, MF_BYCOMMAND);
    CheckMenuItem(m, CM_BOOK, options.book[!!options.skill] ? MF_CHECKED : MF_UNCHECKED);
    CheckMenuItem(m, CM_THINKING, options.thinking ? MF_CHECKED : MF_UNCHECKED);
    EnableMenuItem(m, CM_NOW, thinking ? MF_ENABLED : MF_GRAYED);
    EnableMenuItem(m, CM_BACK, game_count() ? MF_ENABLED : MF_GRAYED);
    EnableMenuItem(m, CM_PASTE, IsClipboardFormatAvailable(CF_TEXT) ? MF_ENABLED : MF_GRAYED);
}

static void change_language(int l)
{
    HMENU old = GetMenu(window);
    options.language = l + 1;
    language_set(l);
    SetMenu(window, menu_main());
    DestroyMenu(old);
    say(thinking_text, L"");                    /* Karl's next line fills it again */
    show_status();
    show_moves();
    show_clocks();
}

static void command(int c)
{
    char fen[100];
    if (c >= CM_LEVEL && c < CM_LEVEL + LEVELS) {
        options.level = c - CM_LEVEL;
        if (levels[options.level].game) {       /* both clocks start with the full time */
            ZeroMemory(spent, sizeof spent);
            ZeroMemory(spent_at, sizeof spent_at);
            since = GetTickCount();
        }
        show_clocks();
        return;
    }
    if (c >= CM_SKILL && c <= CM_SKILL + SKILLS) {
        options.skill = c - CM_SKILL;           /* from the next move on */
        return;
    }
    if (c >= CM_LANGUAGE && c < CM_LANGUAGE + LANGUAGES) {
        change_language(c - CM_LANGUAGE);
        return;
    }
    switch (c) {
    case CM_BOOK:                               /* for this strength; the other keeps its own */
        options.book[!!options.skill] = !options.book[!!options.skill];
        break;
    case CM_NEW: new_game(); break;
    case CM_OPEN:
        if (file_open(window, text, sizeof text))
            take_text(0);
        break;
    case CM_SAVE:
        game_as_text();
        file_save(window, text, lstrlenA(text));
        break;
    case CM_EXIT: SendMessage(window, WM_CLOSE, 0, 0); break;
    case CM_COPY_GAME: clipboard_put(window, game_as_text()); break;
    case CM_COPY_POSITION:
        get_fen(game_board(), fen);
        clipboard_put(window, fen);
        break;
    case CM_PASTE:
        if (clipboard_get(window, text, sizeof text))
            take_text(1);
        break;
    case CM_BACK: take_back(); break;
    case CM_NOW:
        if (thinking)
            engine_say("stop");
        break;
    case CM_SIDE_WHITE:
    case CM_SIDE_BLACK:
    case CM_SIDE_BOTH:
        settle();
        options.player = c - CM_SIDE_WHITE;
        if (options.player != TWO_PLAYERS)
            flip_to_player();
        turn();
        break;
    case CM_FLIP:
        board_flip(board, !board_flipped());
        show_clocks();
        break;
    case CM_THINKING:
        options.thinking = !options.thinking;
        arrange();
        break;
    case CM_LETTERS:
    case CM_SIGNS:
        options.signs = c == CM_SIGNS;
        InvalidateRect(list, NULL, FALSE);
        InvalidateRect(thinking_text, NULL, FALSE);
        break;
    case CM_ABOUT: about(); break;
    }
}

static void from_karl(char *line)
{
    if (!line) {                                /* Karl has ended without being asked to */
        engine_end();
        thinking = unwanted = 0;
        options.player = TWO_PLAYERS;
        turn();
        say(status, words(T_STOPPED));
        return;
    }
    if (!strncmp(line, "bestmove ", 9)) {
        if (unwanted) {
            unwanted--;
        } else if (thinking) {
            thinking = 0;
            play(game_read(strtok(line + 9, " ")));
        }
    } else if (thinking && !unwanted) {
        show_thinking(line);
    }
    HeapFree(GetProcessHeap(), 0, line);
}

static void tick(void)
{
    static long seconds[2];
    if (selftest_on() && !selftest_tick(window, play, game_as_text)) {
        SendMessage(window, WM_CLOSE, 0, 0);
        return;
    }
    settle();
    if (levels[options.level].game && game_state() == GAME_ON && spent[game_board()->side] >= levels[options.level].game) {
        game_time_over();
        turn();
    }
    if (seconds[0] != spent[0] / 1000 || seconds[1] != spent[1] / 1000)
        show_clocks();
    seconds[0] = spent[0] / 1000;
    seconds[1] = spent[1] / 1000;
}

/* A wide window where Windows has them: an ANSI one keeps its text in the code page, and Japanese would be question marks in any but its own. */
static HWND child(const char *class, DWORD style, DWORD outside, int id)
{
    HWND w = wide_child(class, WS_CHILD | WS_VISIBLE | style, outside, window, id, instance);
    SendMessage(w, WM_SETFONT, (WPARAM)font, 0);
    return w;
}

static int create(HWND w)
{
    LOGFONTA f;
    window = w;
    font = GetStockObject(DEFAULT_GUI_FONT);
    GetObjectA(font, sizeof f, &f);
    f.lfWeight = FW_BOLD;
    bold = CreateFontIndirectA(&f);
    board = child(board_class, 0, 0, ID_BOARD);
    clocks[0] = child("STATIC", SS_OWNERDRAW, 0, ID_CLOCK_ABOVE);
    clocks[1] = child("STATIC", SS_OWNERDRAW, 0, ID_CLOCK_BELOW);
    list = child("LISTBOX", WS_VSCROLL | LBS_OWNERDRAWFIXED | LBS_HASSTRINGS | LBS_NOINTEGRALHEIGHT | LBS_NOSEL | LBS_NOTIFY, WS_EX_CLIENTEDGE, ID_LIST);
    SendMessage(list, LB_SETITEMHEIGHT, 0, MOVES_LINE);
    thinking_text = child("STATIC", SS_OWNERDRAW, WS_EX_STATICEDGE, ID_THINKING);
    status = child("STATIC", SS_LEFTNOWORDWRAP | SS_NOPREFIX | SS_CENTERIMAGE, WS_EX_STATICEDGE, ID_STATUS);
    flip_to_player();
    SetTimer(w, 1, 200, NULL);
    PostMessage(w, WM_COMMAND, CM_NEW, 0);      /* when the window stands; Karl may begin */
    return board && list && status ? 0 : -1;
}

static void keep_options(void)
{
    WINDOWPLACEMENT p;
    p.length = sizeof p;
    if (GetWindowPlacement(window, &p)) {
        options.x = p.rcNormalPosition.left;
        options.y = p.rcNormalPosition.top;
        options.width = p.rcNormalPosition.right - p.rcNormalPosition.left;
        options.height = p.rcNormalPosition.bottom - p.rcNormalPosition.top;
        options.largest = p.showCmd == SW_SHOWMAXIMIZED || (p.flags & WPF_RESTORETOMAXIMIZED);
    }
    if (!selftest_on())
        settings_write(&options);
}

static LRESULT CALLBACK window_proc(HWND w, UINT message, WPARAM a, LPARAM b)
{
    switch (message) {
    case WM_CREATE:
        return create(w);
    case WM_SIZE:
        if (a != SIZE_MINIMIZED)
            arrange();
        return 0;
    case WM_GETMINMAXINFO:
        ((MINMAXINFO *)b)->ptMinTrackSize.x = LEAST_WIDTH;
        ((MINMAXINFO *)b)->ptMinTrackSize.y = LEAST_HEIGHT;
        return 0;
    case WM_SETFOCUS:
        SetFocus(board);
        return 0;
    case WM_DRAWITEM:
        if (a == ID_LIST)
            draw_row((const DRAWITEMSTRUCT *)b);
        else if (a == ID_THINKING)
            draw_thinking((const DRAWITEMSTRUCT *)b);
        else
            draw_clock((const DRAWITEMSTRUCT *)b);
        return TRUE;
    case WM_INITMENU:
        menu_state((HMENU)a);
        return 0;
    case WM_TIMER:
        tick();
        return 0;
    case WM_BOARD_MOVE:
        play((u32)a);
        return 0;
    case WM_ENGINE:
        from_karl((char *)b);
        return 0;
    case WM_COMMAND:
        if (LOWORD(a) == ID_LIST) {
            if (HIWORD(a) == LBN_SETFOCUS)      /* the keys belong to the board */
                SetFocus(board);
            return 0;
        }
        command(LOWORD(a));
        return 0;
    case WM_ENDSESSION:
        if (a)
            keep_options();
        return 0;
    case WM_CLOSE:
        keep_options();
        ShowWindow(w, SW_HIDE);
        engine_end();
        DestroyWindow(w);
        return 0;
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProc(w, message, a, b);
}

/* The window as it was; if there is no such place on this screen, the middle, with a board of 64 dots a square at most. */
static void place(RECT *r)
{
    RECT work, both;
    int height;
    SystemParametersInfo(SPI_GETWORKAREA, 0, &work, 0);
    SetRect(r, options.x, options.y, options.x + options.width, options.y + options.height);
    if (options.set && options.width >= LEAST_WIDTH && options.height >= LEAST_HEIGHT && IntersectRect(&both, r, &work)
        && both.right - both.left >= 100 && both.bottom - both.top >= 100)
        return;
    SetRect(r, 0, 0, 0, 0);
    AdjustWindowRect(r, WS_OVERLAPPEDWINDOW, TRUE);
    height = min(work.bottom - work.top - (r->bottom - r->top) - 4, 8 * 64 + 28 + STATUS + 2 * GAP);
    r->bottom += height;
    r->right += height - STATUS - GAP + PANEL;
    OffsetRect(r, (work.left + work.right - r->right - r->left) / 2, (work.top + work.bottom - r->bottom - r->top) / 2);
}

int WINAPI WinMain(HINSTANCE self, HINSTANCE before, LPSTR line, int show)
{
    WNDCLASSA c;
    HACCEL keys;
    HWND w;
    MSG m;
    RECT r;

    (void)before;
    instance = self;
    wide_start(strstr(line, "/narrow") != NULL);
    if (selftest_asked(line)) {
        settings_default(&options);             /* White for the player, the quickest level, and Karl thinks instead of looking into its book */
        options.level = options.book[0] = 0;
        show = SW_SHOWNORMAL;
        selftest_start();
    } else
        settings_read(&options);
    if (options.player < 0 || options.player > TWO_PLAYERS)
        options.player = WHITE;
    if (options.level < 0 || options.level >= LEVELS)
        options.level = 1;
    if (options.skill < 0 || options.skill > SKILLS)
        options.skill = 0;
    language_set(language_known(options.language - 1) ? options.language - 1 : language_of_windows());
    game_new();
    board_register(self);
    ZeroMemory(&c, sizeof c);
    c.lpfnWndProc = window_proc;
    c.hInstance = self;
    c.hIcon = LoadIcon(self, MAKEINTRESOURCE(ID_ICON));
    c.hCursor = LoadCursor(NULL, IDC_ARROW);
    c.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
    c.lpszClassName = "CalcSimChess";
    if (!RegisterClassA(&c))
        return 1;
    place(&r);
    w = CreateWindowA("CalcSimChess", NAME, WS_OVERLAPPEDWINDOW | WS_CLIPCHILDREN, r.left, r.top, r.right - r.left, r.bottom - r.top,
                      NULL, menu_main(), self, NULL);
    if (selftest_on())
        selftest_window(w);
    if (!w)
        return 1;
    ShowWindow(w, options.largest && (show == SW_SHOWNORMAL || show == SW_SHOWDEFAULT) ? SW_SHOWMAXIMIZED : show);
    UpdateWindow(w);
    keys = LoadAccelerators(self, MAKEINTRESOURCE(ID_KEYS));
    while (GetMessage(&m, NULL, 0, 0) > 0)
        if (!TranslateAccelerator(w, keys, &m)) {
            TranslateMessage(&m);
            DispatchMessage(&m);
        }
    return selftest_on() ? selftest_code() : (int)m.wParam;
}
