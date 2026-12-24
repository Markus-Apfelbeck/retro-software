/*
 * game.h -- the game on the window's board: its moves, its rules, its end. No system calls, so that it is tested on any host.
 *
 * Our own code, MIT licence.
 */
#ifndef GAME_H
#define GAME_H

#include "board.h"

enum { GAME_ON, GAME_MATE, GAME_STALEMATE, GAME_REPETITION, GAME_FIFTY, GAME_MATERIAL, GAME_LONG };

#define GAME_MOVES 800                  /* half-moves; the board's own record holds 1,024 */

void game_new(void);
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

#endif
