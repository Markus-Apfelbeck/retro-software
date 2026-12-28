/*
 * identity.c -- the engine on a 680x0 model, for the node-identity runs of tests/m68k/run.py.
 *
 * Built freestanding (libc.c, crt0.s, link.ld) and run by tools/m68k-run on its 68000, 68010,
 * 68030 and 68040 models, once in C alone, once with the assembly routines and each one's C
 * beside it on every call (-DASM68K_CHECK: the first difference stops the run), and once with
 * the routines alone. The output lines have the host program's form, so that the same numbers
 * of tests/signatures.json judge them:
 *
 *   identity bench D        the bench positions to depth D: "bench total dD nodes N signature S",
 *                           then "bench search clocks HHHHHHHHLLLLLLLL", the clocks of the
 *                           searches alone (hexadecimal, 64 bits): the tables' clears between
 *                           the positions, which a game does not repeat, are left out
 *   identity bench D mem    the same, then the memory the run took (see paint())
 *   identity verify D       the tree self-test (perft.c) to depth D on four perft positions:
 *                           "verify dD N sum 00000000" per position, or "verify dD FAILED: ..."
 *
 * The bench positions are the host program's (uci/main.c), and the signature is computed as it
 * computes it. Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "perft.h"
#include "search.h"
#include "eval.h"
#include "net.h"
#ifdef WILLI_A500_OPTIONS
#include "a500_options.h"
#endif

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static const char *const bench_fens[] = {
    START_FEN,
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
    "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10",
    "r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4",
    "r2q1rk1/ppp2ppp/2n1bn2/2bpp3/4P3/2PP1NN1/PP2BPPP/R1BQ1RK1 w - - 0 9",
    "8/8/4k3/3p4/3P4/4K3/8/8 w - - 0 1",
    "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1",
    0
};

/* The four perft positions of the tree self-test: Kiwipete and positions 3, 4 and 5 of the
 * Chess Programming Wiki's list, which between them have every special move. */
static const char *const verify_fens[] = {
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
    0
};

void m68k_counters(unsigned long c[4]);     /* libc.c: the runner's instruction and clock counts */

/* One board for both commands, as a game program has one (the light profile's 512 KB runs). */
static Board board;

/* (hi:lo) += the clocks between two counter readings */
static void add_clocks(unsigned long *hi, unsigned long *lo, const unsigned long *a, const unsigned long *b)
{
    unsigned long dlo = b[3] - a[3], dhi = b[2] - a[2] - (b[3] < a[3] ? 1 : 0);
    *lo += dlo;
    *hi += dhi + (*lo < dlo ? 1 : 0);
}

static int bench(int depth)
{
    unsigned long c0[4], c1[4], shi = 0, slo = 0;
    Board *b = &board;
    SearchLimits lim;
    SearchResult res;
    u64 total = 0;
    u32 sig = 0;
    char num[24];
    int i;

    memset(&lim, 0, sizeof lim);
    lim.max_depth = depth;
    lim.quiet = 1;
    for (i = 0; bench_fens[i]; i++) {
        set_fen(b, bench_fens[i]);
        search_clear();
        m68k_counters(c0);
        think(b, &lim, &res);
        m68k_counters(c1);
        add_clocks(&shi, &slo, c0, c1);
        total += res.nodes;
        sig = sig * 31u + (u32)res.nodes;
        sig = sig * 31u + res.best;
        sig = sig * 31u + (u32)res.score;
    }
    u64_to_str(total, num);
    printf("bench total d%d nodes %s signature %08x\n", depth, num, sig);
    printf("bench search clocks %08lx%08lx\n", shi, slo);
    return 0;
}

static int verify(int depth)
{
    Board *b = &board;
    const char *err = 0;
    char num[24];
    int i;

    for (i = 0; verify_fens[i]; i++) {
        u64 n;
        set_fen(b, verify_fens[i]);
        n = verify_tree(b, depth, &err);
        if (err) {
            printf("verify d%d FAILED: %s at position %d\n", depth, err, i + 1);
            return 1;
        }
        u64_to_str(n, num);
        printf("verify d%d %s sum %08x\n", depth, num, perft_sum);
    }
    return 0;
}

/*
 * "identity bench D mem": the memory the run took as well, for the light profile's runs in a
 * 512 KB machine. The RAM between the heap's end (the tables are allocated by then) and the
 * stack is painted before the search and read after it; the deepest byte the stack changed
 * gives its depth. One line: "memory image I heap H stack S" (bytes: the program's image from
 * address 0, the heap, the stack's deepest reach from main()'s frame).
 */
extern char _end[];
static unsigned char *paint_lo, *paint_hi, *stack_top;

static void paint(void)
{
    unsigned char here;
    stack_top = &here;
    paint_lo = (unsigned char *)malloc(16);
    paint_hi = &here - 256;
    if (paint_lo && paint_hi > paint_lo)
        memset(paint_lo, 0xa5, (size_t)(paint_hi - paint_lo));
}

static void memory_report(void)
{
    unsigned char *p = paint_lo;
    while (p < paint_hi && *p == 0xa5)
        p++;
    printf("memory image %lu heap %lu stack %lu\n", (unsigned long)_end,
           (unsigned long)(paint_lo - (unsigned char *)_end), (unsigned long)(stack_top - p));
}

int main(int argc, char **argv)
{
    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {
        fprintf(stderr, "identity: the assembly routines' structure offsets do not match this build\n");
        return 3;
    }
    init_tables();
#ifdef WILLI_A500_OPTIONS
    /* the options of the A500 program (amiga/a500.c): Willi II.4 light, the quiescence with the table */
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
#endif
    eval_init();
    search_init();
    if (argc == 3 && strcmp(argv[1], "bench") == 0) {
        int r = bench(atoi(argv[2]));
#ifdef WILLI_A500_OPTIONS
        if (a500_options(0)) {
            printf("? an option of amiga/a500.c is no longer on\n");
            return 6;
        }
#endif
        return r;
    }
    if (argc == 4 && strcmp(argv[1], "bench") == 0 && strcmp(argv[3], "mem") == 0) {
        int r;
        paint();
        r = bench(atoi(argv[2]));
        memory_report();
        return r;
    }
    if (argc == 3 && strcmp(argv[1], "verify") == 0)
        return verify(atoi(argv[2]));
    fprintf(stderr, "usage: identity bench D | verify D\n");
    return 2;
}
