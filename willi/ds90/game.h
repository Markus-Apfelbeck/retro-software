/*
 * game.h -- dchess: one game between a player at the VT340 and Willi.
 *
 * The game knows nothing of the serial line: it reads the player's bytes through get_byte()
 * and writes everything for the terminal through an Out (regis.h). dchess.c connects both to
 * /dev/tty02 on D-NIX; the host tests connect them to memory.
 *
 * Our own code, MIT licence.
 */
#ifndef DCHESS_GAME_H
#define DCHESS_GAME_H

#include "board.h"
#include "regis.h"

#define MAX_GAME 600            /* plies in one game record (the engine's history holds 1024) */
#define OVER_WAIT 60            /* seconds a finished game stays on the screen before a new one */
#define TICKS 2                 /* get_byte's -2 (a tick) comes after 1/TICKS s without a byte */

typedef struct {
    Board b;                    /* the engine's board */
    char shown[64];             /* what the terminal shows */
    int mark_from, mark_to;     /* the last move's squares as marked on the terminal, or -1 */
    int engine_side;            /* WHITE, BLACK, or -1 for two players */
    int engine_start;           /* the side it was started with (an idle reset returns to it) */
    long move_ms;               /* the engine's fixed time per move (ms) ... */
    int depth;                  /* ... or a fixed depth (> 0; the tests use it: reproducible) */
    u32 moves[MAX_GAME];        /* the game so far */
    char san[MAX_GAME][10];
    int nply;
    char line[24];              /* what the player is typing */
    int len;
    int over;                   /* the game has ended (mate, stalemate, a draw) */
    int quit;
    int esc;                    /* inside an escape sequence from the keyboard (game_input) */
    int pointing;               /* 0, or 1/2 while picking the from/to square with the cursor */
    int pick_from;              /* the square picked to move from, or -1 (pointing, clicks) */
    int hybrid;                 /* graphics input kept armed while waiting: keys and clicks */
    int armed;                  /* a one-shot R(P(I)) is out and not yet answered */
    int arm_wait;               /* a key was typed: arm again only after a tick without one */
    int cx, cy;                 /* where the graphics cursor was last (it is armed there again) */
    int reset_due;              /* the idle reset waits for the next key: no output while armed */
    int kiosk;                  /* a public exhibit: 'quit' starts a new game instead */
    long idle_limit;            /* seconds without a key before a started game is reset (0: never) */
    long idle;                  /* seconds without a key so far (game_tick) */
    int prompt_col;             /* the status line's column for the next typed character, or -1
                                   when it shows something else (a message, the result) */
    int fresh;                  /* the screen shows a new game that nobody has touched */
    Report rep;
    Out *o;
    int (*get_byte)(void);      /* the next byte from the terminal; -2: a second without one;
                                   -1: no more (the end of the tests' script) */
} Game;

void game_init(Game *g, Out *o, int (*get_byte)(void), int engine_side, long move_ms, int depth);
void game_start(Game *g);       /* the piece alphabet, a new game, the first engine move if due */
void game_run(Game *g);         /* until "quit" or the end of input */
int game_input(Game *g, int c); /* one byte from the player; 1 if it ended a command */
void game_tick(Game *g);        /* one second without a byte from the player */
void game_ready(Game *g);       /* before a byte is awaited: arms graphics input (hybrid) */
void game_redraw(Game *g);      /* everything again: the alphabet, the board, the list, the prompt */
void game_engine_move(Game *g); /* the engine moves now */
void board_letters(const Board *b, char *shown);    /* the 64 squares as letters (regis.h) */
const char *game_result(Game *g);   /* "", or why the game is over: "Checkmate. 1-0" etc. */

#endif
