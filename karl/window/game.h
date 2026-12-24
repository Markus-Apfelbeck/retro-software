/*
 * game.h -- the game on the window's board: its moves, its rules, its end. No system calls, so that it is tested on any host.
 *
 * Our own code, MIT licence.
 */
#ifndef GAME_H
#define GAME_H

#include "board.h"

enum { GAME_ON, GAME_MATE, GAME_STALEMATE, GAME_REPETITION, GAME_FIFTY, GAME_MATERIAL, GAME_LONG, GAME_TIME };

#define GAME_MOVES 800                  /* half-moves; the board's own record holds 1,024 */

void game_new(void);
int game_set(const char *fen);          /* a game from a position; 0: not a possible one, and the game stays as it was */
const char *game_start(void);           /* the position it began with, or 0 for the usual one */
int game_first(void);                   /* the number of the first move, */
int game_first_side(void);              /* and who made it */
Board *game_board(void);
int game_count(void);                   /* half-moves played */
u32 game_move(int i);
const char *game_text(int i);           /* in the short notation: Nf3, exd5, O-O, e8=Q+ */
int game_state(void);                   /* GAME_ON, or why the game has ended; at GAME_MATE the side to move has lost */
int game_targets(int from, u32 *moves); /* the legal moves of the piece on a square; at least 28 places */
u32 game_find(int from, int to, int promotion);  /* the legal move, or 0; promotion: a kind, or 0 for none */
int game_promotes(int from, int to);    /* does a legal move there promote? */
int game_play(u32 move);                /* 0: not legal, or the game has ended */
int game_back(void);                    /* takes one half-move back; 0: none to take */
void game_time_over(void);              /* the side to move has used up its time */
int game_can_mate(int side);            /* has this side anything to mate with? */
int game_check(void);                   /* is the side to move in check? */
u32 game_read(const char *text);        /* the legal move written in the short notation or as e2e4; 0: none, or more than one */
/* An engine's line (moves as e2e4) from here in the short notation, as much as fits into size bytes; the game stays as it is. */
void game_line(const char *moves, char *out, int size);

#endif
