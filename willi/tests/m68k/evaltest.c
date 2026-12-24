/*
 * evaltest.c -- evaluate_68k() beside evaluate_c() on random positions, on a 680x0 model.
 *
 * The searches of identity.c evaluate the positions a game reaches; the end games' own paths in
 * the routine (a side without pawns, kings and pawns only) have edges that few games touch.
 * Here random boards of four classes are evaluated by both, with both fits' weights, with the default options and with
 * PasserKings, PawnEndings and BishopPair each off, by either side to move. A difference ends
 * the run. Printed for each class: the positions, and the clocks a call of each.
 *
 *   evaltest N          N positions a class
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "eval.h"

int evaluate_68k(const Board *b);
void m68k_counters(unsigned long c[4]);     /* libc.c: the instruction and the clock counts */

static unsigned long rng = 2463534242UL;

/* Marsaglia's xorshift, 32 bits */
static unsigned rnd(unsigned n)
{
    rng ^= (rng << 13) & 0xffffffffUL;
    rng ^= rng >> 17;
    rng ^= (rng << 5) & 0xffffffffUL;
    return (unsigned)((rng >> 8) % n);
}

/* n men `c` on empty squares of the 8 x 8 board, pawns off the first and last rank */
static void put(char *sq, char c, int n)
{
    while (n > 0) {
        int s = (int)rnd(64);
        if (sq[s] || ((c == 'p' || c == 'P') && (s < 8 || s > 55)))
            continue;
        sq[s] = c;
        n--;
    }
}

/* Class 0: pawns on both sides and pieces; 1: one side without pawns; 2: no pawns; 3: kings and pawns. */
static void random_fen(int cls, char *fen)
{
    char sq[64];
    int c, k, r, f, bare = (int)rnd(2);
    memset(sq, 0, sizeof sq);
    for (c = 0; c < 2; c++) {
        static const char men[2][7] = { "PNBRQK", "pnbrqk" };
        int pawns = cls == 2 || (cls == 1 && c == bare) ? 0 : 1 + (int)rnd(rnd(3) ? 4 : 8);
        put(sq, men[c][5], 1);
        put(sq, men[c][0], pawns);
        if (cls != 3)
            for (k = 1; k < 5; k++)
                put(sq, men[c][k], rnd(2) ? 0 : (int)rnd(rnd(8) ? 3 : 4));
    }
    for (r = 7; r >= 0; r--) {
        int gap = 0;
        for (f = 0; f < 8; f++) {
            char p = sq[r * 8 + f];
            if (!p) {
                gap++;
                continue;
            }
            if (gap)
                *fen++ = (char)('0' + gap);
            gap = 0;
            *fen++ = p;
        }
        if (gap)
            *fen++ = (char)('0' + gap);
        if (r)
            *fen++ = '/';
    }
    strcpy(fen, rnd(2) ? " w - - 0 1" : " b - - 0 1");
}

static Board board;

int main(int argc, char **argv)
{
    static int *const option[4] = { 0, &eval_passer_kings, &eval_pawn_endings, &eval_bishop_pair };
    static const char *const names[4] = { "pawns and pieces", "one side without pawns", "no pawns", "kings and pawns" };
    int n = argc > 1 ? atoi(argv[1]) : 1000, cls, i, o, fit;
    if (!eval_asm_layout_ok())
        return 3;
    init_tables();
    eval_init();
    for (fit = 0; fit < 2; fit++)
    for (cls = 0; cls < 4; cls++) {
        unsigned long asm_clocks = 0, c_clocks = 0;
        if (cls == 0) {
            eval_second_fit = fit;              /* both fits' weights */
            eval_use_tuned(1);
        }
        for (i = 0; i < n; i++) {
            char fen[100];
            random_fen(cls, fen);
            if (set_fen(&board, fen) != 0) {    /* not a legal position: the side that moved in check */
                i--;
                continue;
            }
            for (o = 0; o < 4; o++) {
                unsigned long t0[4], t1[4], t2[4];
                int a, c, keep = 0;
                if (option[o]) {
                    keep = *option[o];
                    *option[o] = 0;
                }
                evaluate_c(&board);             /* the pawn table holds the entry for both */
                m68k_counters(t0);
                a = evaluate_68k(&board);
                m68k_counters(t1);
                c = evaluate_c(&board);
                m68k_counters(t2);
                if (option[o])
                    *option[o] = keep;
                else {
                    asm_clocks += t1[3] - t0[3];
                    c_clocks += t2[3] - t1[3];
                }
                if (a != c) {
                    printf("evaltest: 68k %d, C %d, option %d off, %s\n", a, c, o, fen);
                    return 1;
                }
            }
        }
        printf("evaltest fit %d, %s: %d positions, clocks a call: 68k %lu, C %lu\n", fit + 1, names[cls], n,
               asm_clocks / (unsigned long)n, c_clocks / (unsigned long)n);
    }
    printf("evaltest: all equal\n");
    return 0;
}
