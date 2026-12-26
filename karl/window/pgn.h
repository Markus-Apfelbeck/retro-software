/*
 * pgn.h -- a game as text: the Portable Game Notation (S. J. Edwards, "Standard: Portable Game Notation Specification and
 * Implementation Guide", 1994), export format as far as one game needs it, and reading what others write.
 *
 * Our own code, MIT licence.
 */
#ifndef PGN_H
#define PGN_H

#define PGN_SIZE 16384          /* room for the longest game of GAME_MOVES */

typedef struct {
    char white[64], black[64], date[12];        /* date: 1996.12.24, or ????.??.?? */
} PgnNames;

int pgn_write(char *out, const PgnNames *names, const char *newline);   /* the bytes written; out has PGN_SIZE */
/* Reads the first game of a text and makes it the game on the board. 0: good; -1: no game, or a position that cannot be; both leave
 * the game alone. Otherwise the number of the half-move that could not be read: the game goes up to there. */
int pgn_read(const char *text, PgnNames *names);
const char *pgn_result(void);

#endif
