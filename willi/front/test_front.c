/*
 * test_front.c -- the shared front end's tables beside the engine's board: every gambit's line is legal, ends at its name and gives a pawn
 * or offers one, each of the giver's moves is found again by front_gambit_move(); algebraic notation in the cases that need care;
 * the lesson's moves are legal and front_apply() follows the board. Prints one line, or the first fault.
 *   cc -Ic -Ifront front/test_front.c front/front.c c/(the engine).c      Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "front.h"
#include "movegen.h"
#include "eval.h"

#define START "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
static Board b;
static char piece[64];

static void fault(const char *what, const char *where)
{
    printf("test_front: %s: %s\n", what, where);
    exit(1);
}

static u32 legal_move(unsigned int m)
{
    u32 moves[MAX_MOVES];
    int i, n = gen_legal(&b, moves);
    for (i = 0; i < n; i++)
        if (M_FROM(moves[i]) == SQ(FROM16(m) & 7, FROM16(m) >> 3) && M_TO(moves[i]) == SQ(TO16(m) & 7, TO16(m) >> 3))
            return moves[i];
    return 0;
}

static void start(void)
{
    int i;
    set_fen(&b, START);
    for (i = 0; i < 64; i++) {
        int p = SQUARES(&b)[SQ(i & 7, i >> 3)];
        piece[i] = (COLOUR(p) == WHITE ? " PNBRQK" : " pnbrqk")[KIND(p)];
    }
}

static void play(unsigned int m, const char *where)
{
    u32 move = legal_move(m);
    int i;
    if (!move)
        fault("an illegal move", where);
    make_move(&b, move);
    front_apply(piece, m);
    for (i = 0; i < 64; i++) {
        int p = SQUARES(&b)[SQ(i & 7, i >> 3)];
        if (piece[i] != (COLOUR(p) == WHITE ? " PNBRQK" : " pnbrqk")[KIND(p)])
            fault("front_apply() differs from the board", where);
    }
}

static const char *const sans[][3] = {
    { START, "g1f3", "Nf3" },
    { "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1", "O-O" },
    { "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8", "O-O-O" },
    { "4k3/8/8/8/8/5N2/8/1N2K3 w - - 0 1", "b1d2", "Nbd2" },
    { "7k/R7/8/8/8/8/8/R3K3 w - - 0 1", "a1a4", "R1a4" },
    { "k7/8/8/7Q/8/8/7Q/K7 w - - 0 1", "h5e5", "Q5e5" },
    { "7k/8/8/1Q3Q2/8/8/8/KQ6 w - - 0 1", "b5d3", "Qb5d3" },
    { "4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8q", "a8Q+" },
    { "rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3", "e5f6", "exf6" },
    { "rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2", "d8h4", "Qh4#" },
    { 0, 0, 0 }
};

static unsigned char all[16];

int main(void)
{
    int g, i, j;
    char out[16], text_out[FRONT_LONGEST];
    init_tables();
    eval_init();
    for (g = 0; g < front_gambit_count; g++) {
        const Gambit *t = &front_gambits[g];
        start();
        for (i = 0; i < t->moves; i++) {
            unsigned int m = front_plies[t->first + i];
            if ((i & 1) == t->black) {
                for (j = 0; j < 4096; j++) {
                    u32 r = front_gambit_move(&b, (u32)j * 16);
                    if (r && r == legal_move(m))
                        break;
                }
                if (j == 4096)
                    fault("a move that front_gambit_move() never plays", t->name);
            }
            play(m, t->name);
        }
        if (front_gambit_of(front_find(&b)) != g || strcmp(front_name(front_find(&b)), t->name) != 0)
            fault("not found by its position (front_data.h is older than the engine's keys?)", t->name);
    }
    start();
    for (i = 0; i < 16; i++)
        all[i] = (unsigned char)b.count[i];
    for (i = 0; i < front_lesson_steps; i++)
        for (j = 0; j < front_lesson[i].plies; j++)
            play(front_lesson[i].ply[j], "the lesson");
    for (i = 0; sans[i][0]; i++) {
        u32 m;
        set_fen(&b, sans[i][0]);
        m = parse_uci_move(&b, sans[i][1]);
        if (!m)
            fault("a test's move", sans[i][1]);
        front_san(&b, m, out);
        if (strcmp(out, sans[i][2]) != 0)
            fault(out, sans[i][2]);
    }
    set_fen(&b, "rnb1kbnr/ppp1pppp/8/8/8/8/PPPP1PPP/RNBQKB1R w KQkq - 0 1");
    if (front_lost(&b, all, WHITE, out) != 3 + 1 - 9 - 1 || strcmp(out, "PN") != 0 || front_lost(&b, all, BLACK, out) != 6 || strcmp(out, "PQ") != 0)
        fault("front_lost()", out);
    if (strncmp(front_long(LONG_GAMBIT(0, LONG_LINE), text_out), "d4 ", 3) != 0 || strncmp(front_long(LONG_LESSON(front_lesson_steps - 1), text_out), "Many ", 5) != 0)
        fault("front_long()", text_out);
    printf("test_front: %d gambits, the lesson and %d notations agree with the engine's board\n", front_gambit_count, i);
    return 0;
}
