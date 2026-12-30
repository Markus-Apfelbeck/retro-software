/*
 * ringtest.c -- the ring of sums (c/net.c, net_ring[]) on paths longer than it, on a 68000 model.
 *
 * A place serves plies 32 apart. A path that goes on past ply 32 of its beginning takes the first plies' places; the way back finds
 * them named after other positions and has to make the sums anew. Here lines of 100 random legal moves are gone forwards and back, now and then
 * with a brother of the move tried and taken back. At a share of the positions the routine is asked; at once the same position is asked again with
 * the ring and the memo empty, which counts it from the board. The value and all sums must be the same.
 *
 *   ringtest LINES
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "net.h"
#include "search.h"
#include "a500_options.h"

int evaluate_68k(const Board *b);
extern u32 net_ring[];
#define PLACES 32
#define PLACE 64                        /* long words of a place: two of key, then the sums */
#define SUMS 48
static Board b;
static u32 kept[PLACES * PLACE];
static unsigned long rng = 2463534242UL, asked, held, deep;
static int far;

static unsigned rnd(unsigned n)
{
    rng ^= (rng << 13) & 0xffffffffUL;
    rng ^= rng >> 17;
    rng ^= (rng << 5) & 0xffffffffUL;
    return (unsigned)((rng >> 8) % n);
}

static void look(void)
{
    u32 *place = net_ring + (long)(b.ply & (PLACES - 1)) * PLACE, sums[SUMS];
    int v, w, was;
    if (!net_applies(&b))
        return;
    was = place[0] == b.key_lo && place[1] == b.key_hi;
    net_memo[NET_MEMO_AT(b.key_lo)].key = ~b.key_hi;
    v = evaluate_68k(&b);
    memcpy(sums, place + 2, sizeof sums);
    memcpy(kept, net_ring, sizeof kept);
    memset(net_ring, 0, sizeof kept);
    net_memo[NET_MEMO_AT(b.key_lo)].key = ~b.key_hi;
    w = evaluate_68k(&b);
    if (v != w || memcmp(sums, place + 2, sizeof sums)) {
        printf("ringtest: ply %d, %d ahead of the way back: value %d, from the board %d%s\n", b.ply, far - b.ply, v, w, v == w ? ", other sums" : "");
        exit(1);
    }
    memcpy(net_ring, kept, sizeof kept);
    asked++;
    held += was;
    deep += far - b.ply >= PLACES;
}

int main(int argc, char **argv)
{
    int lines = argc > 1 ? atoi(argv[1]) : 20, l, k, n, share;
    u32 m[MAX_MOVES], line[100];
    init_tables();
    eval_init();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    net_init();
    for (l = 0; l < lines; l++) {
        share = l % 4 + 1;              /* every position asked, or one in two, three, four */
        set_fen(&b, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
        far = 0;
        for (n = 0; n < 100 && (k = gen_legal(&b, m)) > 0; n++) {
            make_move(&b, line[n] = m[rnd((unsigned)k)]);
            far = b.ply;
            if (rnd((unsigned)share) == 0)
                look();
        }
        while (n-- > 0) {
            unmake_move(&b);
            if (rnd((unsigned)share) == 0)
                look();
            if (rnd(3) == 0 && (k = gen_legal(&b, m)) > 0) {
                u32 other = m[rnd((unsigned)k)];
                make_move(&b, other);
                look();
                unmake_move(&b);
            }
        }
    }
    printf("ringtest: %d lines, %lu positions asked, %lu of them with their place still named, %lu on the way back from 32 plies or more ahead: all equal\n",
           lines, asked, held, deep);
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    return 0;
}
