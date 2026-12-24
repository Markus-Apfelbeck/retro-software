/*
 * front.h -- what every drawn front end of Willi can share: names of openings, gambits with their ideas, a lesson,
 * moves in algebraic notation, the men captured. No machine's calls, no memory taken, nothing that the search uses.
 *
 * Our own code, MIT licence.
 */
#ifndef WILLI_FRONT_H
#define WILLI_FRONT_H

#include "board.h"
#include "text.h"

/* A position's key in the tables: the low half of the engine's key, with the en-passant square only where a pawn
 * stands ready to take there (the opening book's rule), so that the order of the moves does not matter. */
u32 front_key(const Board *b);

/* The name of the position: a number above 0, or 0 for one without a name. front_name() tells the text;
 * front_gambit_of() the gambit that it is the offer of, or -1. */
int front_find(const Board *b);
const char *front_name(int found);
int front_gambit_of(int found);

/* A move of the tables: from and to as 8 x rank + file, from in bits 10-15, to in bits 4-9; the low four bits a
 * weight (the opening book's form of a move). */
#define FROM16(m) ((int)((m) >> 10) & 63)
#define TO16(m) ((int)((m) >> 4) & 63)

typedef struct {
    const char *name;
    unsigned char black, moves;         /* Black gives; the plies up to the offer */
    unsigned short first;               /* the first ply in front_plies[] */
} Gambit;
/* A gambit's other texts and the lesson's are packed: front_long() writes one to `to`, FRONT_LONGEST bytes. */
#define FRONT_LONGEST 200
enum { LONG_LINE, LONG_GIVES, LONG_GETS, LONG_IDEA, LONG_EACH };      /* the line: "d4 d5 c4" */
#define LONG_GAMBIT(g, which) (LONG_EACH * (g) + (which))
#define LONG_LESSON(step) (LONG_EACH * front_gambit_count + (step))
char *front_long(int text, char *to);

extern const Gambit front_gambits[];
extern const int front_gambit_count;
extern const unsigned short front_plies[];

/* A legal move that leads to one of the gambits for the side to move, chosen by a random number, or 0. */
u32 front_gambit_move(Board *b, u32 random);

/* The lesson: the plies shown with each step's text. */
typedef struct { int plies; unsigned short ply[2]; } LessonStep;
extern const LessonStep front_lesson[];
extern const int front_lesson_steps;

/* 64 squares (a1, b1, ... h8, letters or blanks) after a move of the tables; castling moves the rook as well. */
void front_apply(char piece[64], unsigned int move);

/* The legal move m, not yet made, as "Nbxd7+" (at most 8 bytes with the end). */
void front_san(Board *b, u32 m, char *out);

/* The men that a colour has lost, "PPN": at most 15 and the end. The value is what the colour is short of in
 * pawns (negative: it is ahead). */
int front_lost(const Board *b, const unsigned char began[16], int colour, char out[16]);

#endif
