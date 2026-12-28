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
#include "net.h"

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

/* Class 0: pawns on both sides and pieces; 1: one side without pawns; 2: no pawns; 3: kings and pawns; 4: a
 * king alone against pawns and, in every other board, pieces; 5: a king and up to two pawns against many queens and more. */
static void random_fen(int cls, char *fen)
{
    char sq[64];
    int c, k, r, f, bare = (int)rnd(2), pieces = cls == 4 && rnd(2);
    memset(sq, 0, sizeof sq);
    for (c = 0; c < 2; c++) {
        static const char men[2][7] = { "PNBRQK", "pnbrqk" };
        int pawns = cls == 2 || (cls == 1 && c == bare) ? 0 : 1 + (int)rnd(rnd(3) ? 4 : 8);
        put(sq, men[c][5], 1);
        if (cls == 5) {
            put(sq, men[c][0], c == bare ? (int)rnd(3) : (int)rnd(8));
            for (k = 1; k < 5 && c != bare; k++)
                put(sq, men[c][k], (int)rnd(k == 4 ? 7 : 3));
            continue;
        }
        if (cls == 4 && c == bare)
            continue;
        put(sq, men[c][0], pawns);
        if (cls != 3 && (cls != 4 || pieces))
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

/*
 * The routine with every scratch register full of ones and zeros: the C rarely leaves more than a small number in them, and
 * a routine that takes a word for a long word then passes (25 Dec 2026: an index in the counting of the sums).
 */
static int evaluate_68k_dirty(const Board *b)
{
    register int v __asm__("d0");
    __asm__ volatile ("movel %1,%%sp@-\n\tmovel #0x5a5aa5a5,%%d0\n\tmovel %%d0,%%d1\n\tmoveal %%d0,%%a0\n\tmoveal %%d0,%%a1\n\t"
                      "jsr _evaluate_68k\n\taddql #4,%%sp" : "=d" (v) : "a" (b) : "d1", "a0", "a1", "cc", "memory");
    return v;
}

#if WILLI_LATE_SUMS && defined(ASM68K_SET68000)
/* The positions the network leaves to the hand-set evaluation (net_applies()): its sums are counted by net.s, and are compared
 * themselves too, as evaluate.s hands sums that leave the word range to the C, which counts its own. And the positions of a search
 * whose root was far ahead, which takes no network at all (net_prepare()). */
static int net_left_out(int n)
{
    int i, far = 0;
    eval_net = eval_bare_pawns = 1;
    net_prepare(&board);
    for (i = 0; i < n; i++) {
        char fen[100];
        int a, c, mg, eg;
        random_fen(3 + i % 3, fen);
        if (set_fen(&board, fen) != 0) {
            i--;
            continue;
        }
        eval_net = 1;
        if (i % 3 == 2) {
            net_prepare(&board);
            if (eval_net > 0) {
                i--;
                continue;
            }
            far++;
        }
        net_memo[board.key_lo >> 3 & (NET_MEMO - 1)].key = ~board.key_hi;
        a = evaluate_68k_dirty(&board);
        c = evaluate_c(&board);
        if (evaluate_68k_dirty(&board) != c) {       /* from net_memo[] */
            printf("evaltest: with the network, another value from the memo, %s\n", fen);
            return 1;
        }
        hand_sums(&board, &mg, &eg);
        if (a != c || board.psq_mg != mg || board.psq_eg != eg) {
            printf("evaltest: with the network, 68k %d (%d %d), C %d (%d %d), %s\n", a, (int)board.psq_mg, (int)board.psq_eg,
                   c, mg, eg, fen);
            return 1;
        }
    }
    printf("evaltest with the network, kings and pawns, a king alone, or a root far ahead (%d): %d positions, the sums too\n", far, n);
    return 0;
}
#endif

int main(int argc, char **argv)
{
#if !(WILLI_LATE_SUMS && defined(ASM68K_SET68000))
    static int *const option[4] = { 0, &eval_passer_kings, &eval_pawn_endings, &eval_bishop_pair };
    static const char *const names[4] = { "pawns and pieces", "one side without pawns", "no pawns", "kings and pawns" };
    int cls, i, o, fit;
#endif
    int n = argc > 1 ? atoi(argv[1]) : 1000;
    if (!eval_asm_layout_ok())
        return 3;
    init_tables();
    eval_init();
#if !(WILLI_LATE_SUMS && defined(ASM68K_SET68000))      /* without the network the routine takes the sums make_move() keeps */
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
                a = evaluate_68k_dirty(&board);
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
#else
    if (net_left_out(8 * n))
        return 1;
#endif
    printf("evaltest: all equal\n");
    return 0;
}
