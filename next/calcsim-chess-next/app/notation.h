/*
 * notation.h -- CalcSim Chess NeXT: standard algebraic notation and PGN for the app (and its host test).
 *
 * SAN as in the PGN standard (S. J. Edwards, 1994, section 8.2.3): piece letter, the least
 * disambiguation (file, else rank, else both), "x" for captures, "=Q" for promotions, "O-O"
 * and "O-O-O", and "+" or "#". Plain C on the engine core's board; our own code, MIT licence.
 */
#ifndef CHESS040_NOTATION_H
#define CHESS040_NOTATION_H

#include "board.h"

#define PGN_MAX_TAGS 24
#define PGN_TAG_LEN 96

typedef struct {
    int ntags;
    char tag[PGN_MAX_TAGS][2][PGN_TAG_LEN];   /* name, value */
    char fen[100];                            /* start position ("" = the initial one) */
    u32 moves[MAX_HIST];
    int nmoves;
    char result[8];                           /* "1-0", "0-1", "1/2-1/2" or "*" */
} PgnGame;

void san_of(Board *b, u32 m, char *out);            /* m legal in b; out >= 10 bytes */
u32 san_parse(Board *b, const char *s);             /* the legal move s (SAN, or UCI), or 0 */
void pv_to_san(Board *b, const char *uci_pv, char *out, int size);  /* "e2e4 e7e5" -> "e4 e5" */

/* game end by the rules, for the side to move: 0 none, else one of these */
#define END_MATE 1
#define END_STALEMATE 2
#define END_FIFTY 3
#define END_REPETITION 4
#define END_MATERIAL 5
int game_end(Board *b);
int material_can_mate(const Board *b, int side);    /* not a lone king / K+minor: for flag fall */

/* PGN: write the game played on b since its set_fen(start_fen), and read the first game of
 * a text. pgn_read returns 0 on success, else the 1-based index of the move it could not
 * play (or -1 for a malformed text); the moves before it are kept. */
const char *pgn_tag(const PgnGame *g, const char *name);
void pgn_set_tag(PgnGame *g, const char *name, const char *value);
int pgn_write(char *out, int size, const PgnGame *g);
int pgn_read(const char *text, PgnGame *g);

#endif
