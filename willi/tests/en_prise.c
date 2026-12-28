/*
 * en_prise.c -- pieces_en_prise() and best_en_prise() beside en_prise_c(), asked piece by piece, for both sides; and the
 * squares round the king, found in one pass over the enemy's men, beside legal() for each king move (movegen.c).
 *
 * Built with -DEN_PRISE_CHECK -DNEAR_KING_CHECK (host) or -DASM68K -DASM68K_CHECK (a 680x0 model, tests/m68k/run.py): every answer is
 * compared, and the program ends at a difference. The positions are those of random games from five starts, two of them rich in
 * promotions and in en passant, and boards set at random with up to 30 men besides the kings. The last line counts what the
 * positions held, so that a case that was never met shows.
 *
 *   en_prise GAMES BOARDS
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "see.h"
#include "eval.h"

static unsigned long rng = 2463534242UL;
static unsigned long positions, found, doubles, pinned, behind, ep, promotions, castlings, checks, listed;

/* Marsaglia's xorshift, 32 bits */
static unsigned rnd(unsigned n)
{
    rng ^= (rng << 13) & 0xffffffffUL;
    rng ^= rng >> 17;
    rng ^= (rng << 5) & 0xffffffffUL;
    return (unsigned)((rng >> 8) % n);
}

/* does p move along direction i of steps[]? */
static int moves_along(int p, int i)
{
    int k = KIND(p);
    return k == QUEEN || (k == ROOK && i < 4) || (k == BISHOP && i >= 4);
}

/* What the board holds for the man of side c on s: enemies on two lines, one behind another, a man pinned before the king. */
static void count(const Board *b, int c, int s)
{
    static const int steps[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };
    const int *sq = SQUARES(b);
    int i, t, u, attackers = 0;
    for (i = 0; i < 8; i++) {
        int second;
        for (t = s + steps[i]; sq[t] == EMPTY; t += steps[i])
            ;
        if (sq[t] == OFF)
            continue;
        for (u = t + steps[i]; sq[u] == EMPTY; u += steps[i])
            ;
        second = sq[u] != OFF && COLOUR(sq[u]) != c && moves_along(sq[u], i);
        if (COLOUR(sq[t]) == c)
            pinned += second && KIND(sq[s]) == KING;
        else if (moves_along(sq[t], i)) {
            attackers++;
            behind += second;
        }
    }
    doubles += attackers > 1;
}

static void ask(Board *b)
{
    int c, i, n, squares[16];
    positions++;
    for (c = 0; c < 2; c++) {
        n = pieces_en_prise(b, c, squares);
        if ((n > 0) != (best_en_prise(b, c) > 0))
            abort();
        found += n;
        for (i = 0; i < b->pcount[c]; i++)
            count(b, c, b->plist[c][i]);
    }
}

static void random_fen(char *o)
{
    char sq[64];
    int i, n, rank, empty;
    memset(sq, 0, sizeof sq);
    sq[rnd(64)] = 'K';
    do
        i = (int)rnd(64);
    while (sq[i]);
    sq[i] = 'k';
    for (n = (int)rnd(31); n > 0; n--) {
        char c = "pnbrqPNBRQ"[rnd(10)];
        i = (int)rnd(64);
        if (!sq[i] && ((c != 'p' && c != 'P') || (i > 7 && i < 56)))
            sq[i] = c;
    }
    for (rank = 0; rank < 8; rank++) {
        for (empty = i = 0; i < 8; i++) {
            if (!sq[8 * rank + i]) {
                empty++;
                continue;
            }
            if (empty)
                *o++ = (char)('0' + empty);
            empty = 0;
            *o++ = sq[8 * rank + i];
        }
        if (empty)
            *o++ = (char)('0' + empty);
        if (rank < 7)
            *o++ = '/';
    }
    strcpy(o, rnd(2) ? " w - - 0 1" : " b - - 0 1");
}

int main(int argc, char **argv)
{
    static const char *const start[] = {
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
        "8/PPPPk3/8/8/8/8/3Kpppp/8 w - - 0 1",
        "4k3/8/8/pPpPpPpP/PpPpPpPp/8/8/4K3 w - a6 0 1",
        "r1b1k2r/ppppqppp/2n2n2/2b1p3/2B1P3/2N2N2/PPPPQPPP/R1B1K2R w KQkq - 0 1"
    };
    static Board b;
    static u32 moves[MAX_MOVES];
    long games = argc > 1 ? atol(argv[1]) : 1000, boards = argc > 2 ? atol(argv[2]) : 50000, g;
    init_tables();
    eval_init();
    for (g = 0; g < games; g++) {
        int n, k;
        set_fen(&b, start[rnd(5)]);
        for (k = 0; k < 160 && b.fifty < 100; k++) {
            u32 m;
            ask(&b);
            n = gen_legal(&b, moves);
            if (n == 0)
                break;
            m = moves[rnd((unsigned)n)];
            ep += (M_FLAGS(m) & F_EP) != 0;
            castlings += (M_FLAGS(m) & F_CASTLE) != 0;
            promotions += M_PROMO(m) != 0;
            make_move(&b, m);
            checks += in_check(&b);
        }
    }
    for (g = 0; g < boards; g++) {
        char fen[100];
        random_fen(fen);
        if (set_fen(&b, fen) == 0) {
            ask(&b);
            listed += gen_legal(&b, moves);
        }
    }
    printf("en_prise: %lu positions, all equal; %lu pieces en prise, %lu men attacked on two lines, %lu pinned, "
           "%lu attackers behind another; the games had %lu en passant, %lu promotions, %lu castlings, %lu checks; "
           "%lu legal moves on the boards\n",
           positions, found, doubles, pinned, behind, ep, promotions, castlings, checks, listed);
    return 0;
}
