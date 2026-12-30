/*
 * eval.c -- Willi: static evaluation (the design of LEO, the project's 6502 engine,
 * and Xaver, its Z80 engine).
 *
 * Terms, all in centipawns, tapered between middle game (mg) and end game (eg) by the
 * non-pawn material on the board (phase 24 = all minor and major pieces present):
 *   - material and piece-square tables: Michniewski's "simplified evaluation function"
 *     tables, the base tables of LEO, with his separate king tables for the
 *     middle and the end game;[^simp]
 *   - pawn structure: doubled, isolated, and passed pawns by rank (larger in the end game);
 *   - bishop pair; rooks on open and half-open files;
 *   - king shield in the middle game (an own pawn one or two ranks in front of a castled
 *     king, on its file and the two beside it);
 *   - mop-up for a pawnless side far behind: drive its king to the edge and bring the other
 *     king near (as in LEO, after the mop-up idea of the chess programming
 *     literature);
 *   - a small bonus for the side to move (tempo);
 *   - Willi II (17 Dec 2026), each behind its check option while it is measured: mobility and
 *     the attack on the king (mobility_scan() below); connected and backward pawns
 *     (pawn_structure_counts()); rooks on the 7th, outposts and pawn threats
 *     (piece_term_counts()).
 * Every weight is in the table W below, so that a Texel tuning run can rewrite it in
 * one place.[^texel] Integer arithmetic only: the result is bit-identical on the host and on
 * the 68040, which the search identity gate relies on.
 *
 * [^simp]: Tomasz Michniewski, "Simplified evaluation function" (2005), as published on the
 *   chess programming wiki.
 * [^texel]: Peter Österlund, "Texel's tuning method" (2014), ibid.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include "eval.h"
#include "net.h"

/* Tables from White's side, rank 8 first, as Michniewski prints them; index by
 * (7 - rank) * 8 + file for White and rank * 8 + file for Black. A program with WILLI_LATE_SUMS has the second fit of the weights alone
 * (eval_use_tuned()): these tables and the first fit's would lie in its memory unread. */
#if !WILLI_LATE_SUMS
static const short hand_pawn[64] = {
      0,  0,  0,  0,  0,  0,  0,  0,
     50, 50, 50, 50, 50, 50, 50, 50,
     10, 10, 20, 30, 30, 20, 10, 10,
      5,  5, 10, 25, 25, 10,  5,  5,
      0,  0,  0, 20, 20,  0,  0,  0,
      5, -5,-10,  0,  0,-10, -5,  5,
      5, 10, 10,-20,-20, 10, 10,  5,
      0,  0,  0,  0,  0,  0,  0,  0 };
static const short hand_knight[64] = {
    -50,-40,-30,-30,-30,-30,-40,-50,
    -40,-20,  0,  0,  0,  0,-20,-40,
    -30,  0, 10, 15, 15, 10,  0,-30,
    -30,  5, 15, 20, 20, 15,  5,-30,
    -30,  0, 15, 20, 20, 15,  0,-30,
    -30,  5, 10, 15, 15, 10,  5,-30,
    -40,-20,  0,  5,  5,  0,-20,-40,
    -50,-40,-30,-30,-30,-30,-40,-50 };
static const short hand_bishop[64] = {
    -20,-10,-10,-10,-10,-10,-10,-20,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -10,  0,  5, 10, 10,  5,  0,-10,
    -10,  5,  5, 10, 10,  5,  5,-10,
    -10,  0, 10, 10, 10, 10,  0,-10,
    -10, 10, 10, 10, 10, 10, 10,-10,
    -10,  5,  0,  0,  0,  0,  5,-10,
    -20,-10,-10,-10,-10,-10,-10,-20 };
static const short hand_rook[64] = {
      0,  0,  0,  0,  0,  0,  0,  0,
      5, 10, 10, 10, 10, 10, 10,  5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
     -5,  0,  0,  0,  0,  0,  0, -5,
      0,  0,  0,  5,  5,  0,  0,  0 };
static const short hand_queen[64] = {
    -20,-10,-10, -5, -5,-10,-10,-20,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -10,  0,  5,  5,  5,  5,  0,-10,
     -5,  0,  5,  5,  5,  5,  0, -5,
      0,  0,  5,  5,  5,  5,  0, -5,
    -10,  5,  5,  5,  5,  5,  0,-10,
    -10,  0,  5,  0,  0,  0,  0,-10,
    -20,-10,-10, -5, -5,-10,-10,-20 };
static const short hand_king_mg[64] = {
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -20,-30,-30,-40,-40,-30,-30,-20,
    -10,-20,-20,-20,-20,-20,-20,-10,
     20, 20,  0,  0,  0,  0, 20, 20,
     20, 30, 10,  0,  0, 10, 30, 20 };
static const short hand_king_eg[64] = {
    -50,-40,-30,-20,-20,-30,-40,-50,
    -30,-20,-10,  0,  0,-10,-20,-30,
    -30,-10, 20, 30, 30, 20,-10,-30,
    -30,-10, 30, 40, 40, 30,-10,-30,
    -30,-10, 30, 40, 40, 30,-10,-30,
    -30,-10, 20, 30, 30, 20,-10,-30,
    -30,-30,  0,  0,  0,  0,-30,-30,
    -50,-30,-30,-30,-30,-30,-30,-50 };
#endif

/*
 * The tables in use: the hand tables above, or the Texel-tuned ones of eval_tuned.c when the
 * TunedEval option is on (eval_use_tuned()). Only eval_init() and the Texel code read them;
 * the evaluation itself reads piece_sq[], which eval_init() builds from them.
 *
 * Every piece has a middle-game and an end-game table (17 Dec 2026). Michniewski gives one
 * table per piece for both phases (the king excepted), and so the hand evaluation points both
 * pointers of a piece at the same table. The board already kept separate mg and eg sums
 * (piece_sq[].mg, .eg), so the split costs nothing at search time, on any processor; it
 * doubles the parameters a fit may move, and a fitted end game can value, say, a centralised
 * knight or an advanced pawn differently from the middle game, as the hand tables cannot.
 */
#if WILLI_LATE_SUMS
static const short *pst_mg[7], *pst_eg[7], *pst_king_mg, *pst_king_eg;      /* eval_use_tuned() sets them */
#else
static const short *pst_mg[7] = {
    0, hand_pawn, hand_knight, hand_bishop, hand_rook, hand_queen, 0 };
static const short *pst_eg[7] = {
    0, hand_pawn, hand_knight, hand_bishop, hand_rook, hand_queen, 0 };
static const short *pst_king_mg = hand_king_mg, *pst_king_eg = hand_king_eg;
#endif

EvalWeights W = {
    { 0, 100, 320, 330, 500, 900, 0 },              /* material */
    10, 20,                                          /* doubled mg, eg */
    10, 15,                                          /* isolated mg, eg */
    { 0, 5, 10, 20, 35, 60, 100, 0 },                /* passed mg by relative rank */
    { 0, 10, 20, 40, 70, 120, 200, 0 },              /* passed eg */
    30, 50,                                          /* bishop pair mg, eg */
    20, 10,                                          /* rook on open file mg, eg */
    10, 5,                                           /* rook on half-open file mg, eg */
    10, 20,                                          /* king shield: pawn two ahead, none */
    10, 4,                                           /* mop-up: centre distance, king distance */
    10,                                              /* tempo */
    /* Willi II (17 Dec 2026), each term behind its check option: */
    { 4, 5, 2, 1 }, { 4, 5, 4, 2 },                  /* mobility mg, eg: knight .. queen */
    { 4, 6, 7, 13 },                                 /* mobility base squares */
    { 2, 2, 3, 5 },                                  /* king attack units per zone square */
    16, 500,                                         /* king attack scale, cap */
    { 0, 4, 6, 8, 14, 24, 40, 0 },                   /* connected pawn mg by relative rank */
    { 0, 2, 4, 6, 12, 20, 32, 0 },                   /* connected pawn eg */
    8, 10,                                           /* backward pawn mg, eg */
    6,                                               /* backward pawn on a half-open file, mg */
    20, 30, 10, 15,                                  /* rook on the 7th mg, eg; queen mg, eg */
    { 15, 8 }, { 10, 4 },                            /* outpost mg, eg: knight, bishop */
    30, 20                                           /* a piece attacked by an enemy pawn */
};

/* Willi II (18 Dec 2026): the Texel fit and the end-game terms are on in both Willi II
 * profiles, mobility and the king attack in the full one (config.h); each was accepted in
 * self-play (CHANGELOG.md). Willi I had all of them off. Willi III (19 Dec 2026) has mobility
 * and the king attack off in the full profile too: they gain at a fixed number of nodes, but on
 * the 68040 their scan costs more time than that is worth. */
int eval_tuned = WILLI_PROFILE >= WILLI_PROFILE_LIGHT;
int eval_second_fit = WILLI_PROFILE == WILLI_PROFILE_FULL;
int eval_bishop_pair = 1;
int eval_passer_kings = WILLI_PROFILE >= WILLI_PROFILE_LIGHT;
int eval_pawn_endings = WILLI_PROFILE >= WILLI_PROFILE_LIGHT;
int eval_kpk = WILLI_PROFILE >= WILLI_PROFILE_LIGHT;
int eval_mobility = 0;
int eval_king_attack = 0;
int eval_pawn_structure = 0;
int eval_piece_terms = 0;

extern const unsigned char kpk_index[1792], kpk_strips[][8];

/* The wins of block n (kpk_data.c) with the defender's king on rank br and the other on rank wr: a byte for each file of that one. */
#define KPK_STRIP(n, br, wr) (kpk_strips[kpk_index[((n) * 8 + (br)) * 8 + (wr)]])

/*
 * The KPK bitbase (kpk_data.c; generator tools/kpkgen.py, the project's
 * retrograde analysis, also used by Xaver):
 * exact win/draw for king and pawn against king. The position is brought into the tables'
 * normal form: the pawn side White (a black pawn side mirrored by rank), the pawn on files
 * a-d (files e-h mirrored); squares counted 8 * rank + file.
 */
int kpk_probe(const Board *b)
{
    int c, s, pawn = -1, wk, bk, pf, pr, n, bit, f, k, r;
    const unsigned char *t;
    if (b->pcount[WHITE] + b->pcount[BLACK] != 3)
        return -1;
    c = b->pcount[WHITE] == 2 ? WHITE : BLACK;
    for (s = 0; s < b->pcount[c]; s++)
        if (KIND(SQUARES(b)[b->plist[c][s]]) == PAWN)
            pawn = b->plist[c][s];
    if (pawn < 0)
        return -1;
#define SQ64(x) (RANK_OF(x) * 8 + FILE_OF(x))
    wk = SQ64(b->king[c]);
    bk = SQ64(b->king[c ^ 1]);
    pawn = SQ64(pawn);
#undef SQ64
    if (c == BLACK) {
        wk ^= 56;
        bk ^= 56;
        pawn ^= 56;
    }
    if ((pawn & 7) > 3) {
        wk ^= 7;
        bk ^= 7;
        pawn ^= 7;
    }
    pf = pawn & 7;
    pr = pawn >> 3;
    n = pf * 6 + pr - 1;
    s = bk >> 3;
    f = wk & 7;
    k = wk >> 3;
    bit = 1 << (bk & 7);
    if (b->side != c)
        return (KPK_STRIP(n, s, k)[f] & bit) != 0;
    if (pr == 6)                    /* the pawn on the seventh rank */
        return (KPK_STRIP(24 + pf, s, k)[f] & bit) != 0;
    /* The pawn side to move wins if a step of its king or its pawn wins. The strips have no won position that is not legal, so nothing
     * else is asked, but whether the pawn's way over two squares is free. */
    if (KPK_STRIP(n + 1, s, k)[f] & bit)
        return 1;
    if (pr == 1 && pawn + 8 != wk && pawn + 8 != bk && (KPK_STRIP(n + 2, s, k)[f] & bit))
        return 1;
    for (r = k ? k - 1 : 0; r <= k + 1 && r < 8; r++) {
        t = KPK_STRIP(n, s, r);
        if (((r != k ? t[f] : 0) | (f > 0 ? t[f - 1] : 0) | (f < 7 ? t[f + 1] : 0)) & bit)
            return 1;
    }
    return 0;
}

static const int phase_weight[7] = { 0, 0, 1, 1, 2, 4, 0 };

/*
 * The tables the board's piece primitives add up (board.h): for each piece code and square,
 * material plus piece-square value, White's positive and Black's negative, so that the
 * running sums are White minus Black at once. Called once before the first position is set,
 * and again whenever W changes (a tuning run).
 */
/* file_nibbles[m]: 0xF in nibble f for every file f in the 8-bit mask m (filled by eval_init). */
u32 file_nibbles[256];             /* not static: m68k/evaluate.s reads it */

/* The sum of the eight 4-bit counts in x, when it is below 16 (at most ten rooks a side): the
 * partial sums never carry into the next nibble. */
static WILLI_INLINE int nibble_sum(u32 x)
{
    x += x >> 16;
    x += x >> 8;
    x += x >> 4;
    return (int)(x & 15);
}

/* king_dist[x - y + 119]: the king's distance (max of file and rank distance) between 0x88
 * squares x and y; for m68k/evaluate.s's kings-and-passers term (filled by eval_init). */
unsigned char king_dist[239];

/* The mop-up term's products for m68k/evaluate.s, which looks them up where eval_sums()
 * multiplies (22 Dec 2026; a 32-bit product is a library call on the 68000). Filled by
 * eval_init() from the weights: material[k] times a difference of counts d as
 * mop_material[k - KNIGHT][d + 16]; mop_centre times a square's distance from the centre; and
 * mop_kings times (14 - the kings' file and rank distances), by the difference of their squares. */
short mop_material[4][32], mop_edge[128], mop_kings[239];
static int centre_distance(int s);

void eval_init(void)
{
    static int first = 1;
    int c, k, s, df, dr;
    if (first) {
#if WILLI_NET
        net_init();
#endif
        /* Willi II (18 Dec 2026): TunedEval is on by default. The first call takes the fitted
         * tables through eval_use_tuned(), which keeps the hand set for the option's off state
         * and calls back here to build piece_sq[] from the fitted set. */
        first = 0;
        if (eval_tuned) {
            eval_use_tuned(1);
            return;
        }
    }
    for (df = -7; df <= 7; df++)
        for (dr = -7; dr <= 7; dr++)
            king_dist[dr * 16 + df + 119] = (unsigned char)((df < 0 ? -df : df) > (dr < 0 ? -dr : dr)
                                                            ? (df < 0 ? -df : df) : (dr < 0 ? -dr : dr));
    for (df = -7; df <= 7; df++)
        for (dr = -7; dr <= 7; dr++)
            mop_kings[dr * 16 + df + 119] =
                (short)(W.mop_kings * (14 - (df < 0 ? -df : df) - (dr < 0 ? -dr : dr)));
    for (s = 0; s < 128; s++)
        mop_edge[s] = (short)(OFFBOARD(s) ? 0 : W.mop_centre * centre_distance(s));
    for (k = KNIGHT; k <= QUEEN; k++)
        for (s = 0; s < 32; s++)
            mop_material[k - KNIGHT][s] = (short)(W.material[k] * (s - 16));
    for (s = 0; s < 256; s++)
        for (k = 0, file_nibbles[s] = 0; k < 8; k++)
            if (s & (1 << k))
                file_nibbles[s] |= (u32)15 << (4 * k);
    for (c = 0; c < 2; c++)
        for (k = PAWN; k <= KING; k++) {
            int p = MAKE_PIECE(c, k), sign = c == WHITE ? 1 : -1;
            phase_weight_of[p] = phase_weight[k];
            for (s = 0; s < 128; s++) {
                int rel, idx;
                if (OFFBOARD(s))
                    continue;
                rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
                idx = (7 - rel) * 8 + FILE_OF(s);
                if (k == KING) {
                    piece_sq[p][s].mg = sign * pst_king_mg[idx];
                    piece_sq[p][s].eg = sign * pst_king_eg[idx];
                } else {
                    piece_sq[p][s].mg = sign * (W.material[k] + pst_mg[k][idx]);
                    piece_sq[p][s].eg = sign * (W.material[k] + pst_eg[k][idx]);
                }
            }
        }
}

/*
 * The pawn table. Doubled, isolated and passed pawns depend on the pawns alone, which change
 * on few moves, so their sum is kept per pawn structure (the board's pawn key) together with
 * the files each side has pawns on, which the rook terms ask. A table of 16,384 entries hits in
 * about every probe of a search; a miss costs one walk over the pawns. Its size is the build's
 * (config.h, WILLI_PAWN_ENTRIES: 1,024 entries on the 68000 and 68010, 38,912 bytes instead
 * of 622,592); an entry holds what the pawns alone give, under all 64 bits of their key, so a
 * smaller table changes the time and never a value.
 */
typedef struct {
    u32 lo, hi;                 /* pawn key; valid only if 'used' */
    int mg, eg;                 /* pawn terms, White minus Black */
    unsigned char files[2];     /* bit f: the side has a pawn on file f */
    unsigned char used;
    unsigned char npass[2];     /* passed pawns per side ... */
    unsigned char passer[2][8]; /* ... and their squares (for the king terms, which the
                                 * pawn key cannot cover: they depend on the kings) */
} PawnEntry;

#define PAWN_TABLE WILLI_PAWN_ENTRIES
PawnEntry pawn_table[PAWN_TABLE];  /* not static: m68k/evaluate.s reads it */
unsigned short pawn_mask = PAWN_TABLE - 1;    /* and the index mask */

/* Fill pawn-table entry e for the board's pawns (a miss of pawn_entry()). */
static void pawn_fill_c(const Board *b, PawnEntry *e)
{
    int pawns[2][10];                   /* pawn count per file, files 0..7 at index 1..8 */
    int rearmost[2][10];                /* rank of the rearmost own pawn per file (relative) */
    int c, i, f, s, rel;

    for (c = 0; c < 2; c++)
        for (f = 0; f < 10; f++) {
            pawns[c][f] = 0;
            rearmost[c][f] = 8;
        }
    e->mg = e->eg = 0;
    e->files[WHITE] = e->files[BLACK] = 0;
    e->npass[WHITE] = e->npass[BLACK] = 0;
    for (c = 0; c < 2; c++)
        for (i = 0; i < b->pcount[c]; i++) {
            s = b->plist[c][i];
            if (KIND(SQUARES(b)[s]) != PAWN)
                continue;
            f = FILE_OF(s);
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            pawns[c][f + 1]++;
            if (rel < rearmost[c][f + 1])
                rearmost[c][f + 1] = rel;
            e->files[c] |= (unsigned char)(1 << f);
        }
    /* Each side's terms summed, then added for White and subtracted for Black (15 Dec
     * 2026), as evaluate_c() does; NeXT cc multiplied every term by the sign. */
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, smg = 0, seg = 0;
        for (i = 0; i < b->pcount[c]; i++) {
            int passed = 1, ff;
            s = b->plist[c][i];
            if (KIND(SQUARES(b)[s]) != PAWN)
                continue;
            f = FILE_OF(s) + 1;
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            if (pawns[c][f] > 1 && rel != rearmost[c][f]) {    /* charge each extra pawn once */
                smg -= W.doubled_mg;
                seg -= W.doubled_eg;
            }
            if (pawns[c][f - 1] == 0 && pawns[c][f + 1] == 0) {
                smg -= W.isolated_mg;
                seg -= W.isolated_eg;
            }
            /* Passed: no enemy pawn ahead on this file or the two beside it. The enemy pawn
             * nearest to its own back rank on a file is its rearmost one (relative rank ro,
             * absolute rank 7 - ro for an enemy of White, ro for an enemy of Black, with no
             * pawn as ro = 8); it is ahead of ours exactly when that rank lies beyond ours. */
            for (ff = f - 1; ff <= f + 1 && passed; ff++) {
                int ro = rearmost[o][ff];
                if (ro < 8 && (c == WHITE ? 7 - ro > RANK_OF(s) : ro < RANK_OF(s)))
                    passed = 0;
            }
            if (passed) {
                smg += W.passed_mg[rel];
                seg += W.passed_eg[rel];
                if (e->npass[c] < 8)
                    e->passer[c][e->npass[c]++] = (unsigned char)s;
            }
        }
        if (c == WHITE) {
            e->mg += smg;
            e->eg += seg;
        } else {
            e->mg -= smg;
            e->eg -= seg;
        }
    }
    e->lo = b->pkey_lo;
    e->hi = b->pkey_hi;
    e->used = 1;
}

/*
 * pawn_fill(): the C above or, with ASM68K_PAWNFILL, the routine of m68k/68000/pawnfill.s or
 * m68k/68020-040/pawnfill.s (17 Dec 2026, the first routine written for the 68000 baseline).
 * With ASM68K_CHECK both fill an entry on every call, the C a copy, and every field the C
 * writes must agree.
 */
#ifdef ASM68K_PAWNFILL
void pawn_fill_68k(const Board *b, PawnEntry *e);
#ifdef ASM68K_CHECK
static void pawn_fill(const Board *b, PawnEntry *e)
{
    PawnEntry c = *e;
    int s, i, same;
    pawn_fill_c(b, &c);
    pawn_fill_68k(b, e);
    same = c.lo == e->lo && c.hi == e->hi && c.mg == e->mg && c.eg == e->eg && c.used == e->used;
    for (s = 0; s < 2; s++) {
        same = same && c.files[s] == e->files[s] && c.npass[s] == e->npass[s];
        for (i = 0; same && i < c.npass[s]; i++)
            same = c.passer[s][i] == e->passer[s][i];
    }
    if (!same) {
        char fen[100];
        get_fen(b, fen);
        fprintf(stderr, "pawn_fill: 68k mg %d eg %d, C mg %d eg %d, %s\n", e->mg, e->eg, c.mg, c.eg, fen);
        abort();
    }
}
#else
#define pawn_fill pawn_fill_68k
#endif
#else
#define pawn_fill pawn_fill_c
#endif

/*
 * ---- Willi II: connected and backward pawns (17 Dec 2026) ----
 *
 * Two classical judgements of the pawn structure that Willi I lacked:[^pawns]
 *   - a connected pawn: one with an own pawn beside it on its rank (a phalanx) or defending
 *     it from a square diagonally behind. Such pawns guard each other's advance and are hard
 *     to attack; their worth grows as they advance (a bonus by relative rank, counted once a
 *     pawn whichever of the two holds);
 *   - a backward pawn: one that has own pawns on a neighbouring file, but none beside or
 *     behind it there that could come up to defend it, and whose stop square an enemy pawn
 *     guards, so that it cannot advance without loss. Its stop square is a hole for the
 *     enemy; on a file without enemy pawns it is also open to the enemy's rooks (a further
 *     middle-game penalty). Isolated pawns are left to the isolated term.
 * Both depend on the pawns alone and are added to the pawn table's entry when it is filled
 * (pawn_structure_counts() below, after pawn_fill() of the C or of the 68000), so that a probe
 * that hits costs nothing more; the 68k pawn_fill stays the C's twin.
 *
 * [^pawns]: A. Nimzowitsch, My System (1925; English edition London, 1929), on the
 *   phalanx and on the backward pawn and its hole; L. Pachman, Modern Chess Strategy
 *   (London, 1963), chapters on pawn structure.
 */
static void pawn_structure_counts(const Board *b, int conn[2][8], int back[2], int back_open[2])
{
    const int *sq = SQUARES(b);
    int rearmost[2][10], has[2][10];
    int c, i, f, s, rel;
    for (c = 0; c < 2; c++) {
        for (f = 0; f < 10; f++) {
            rearmost[c][f] = 8;
            has[c][f] = 0;
        }
        for (i = 0; i < 8; i++)
            conn[c][i] = 0;
        back[c] = back_open[c] = 0;
    }
    for (c = 0; c < 2; c++)
        for (i = 0; i < b->pcount[c]; i++) {
            s = b->plist[c][i];
            if (KIND(sq[s]) != PAWN)
                continue;
            f = FILE_OF(s) + 1;
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            has[c][f] = 1;
            if (rel < rearmost[c][f])
                rearmost[c][f] = rel;
        }
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, own = MAKE_PIECE(c, PAWN), their = MAKE_PIECE(o, PAWN);
        int fwd = c == WHITE ? 16 : -16;
        for (i = 0; i < b->pcount[c]; i++) {
            s = b->plist[c][i];
            if (sq[s] != own)
                continue;
            f = FILE_OF(s) + 1;
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            if (sq[s - 1] == own || sq[s + 1] == own || sq[s - fwd - 1] == own || sq[s - fwd + 1] == own) {
                conn[c][rel]++;
                continue;
            }
            if (!(has[c][f - 1] || has[c][f + 1]))
                continue;                   /* isolated: its own term */
            if (rearmost[c][f - 1] <= rel || rearmost[c][f + 1] <= rel)
                continue;                   /* a neighbour can still come up beside it */
            if (sq[s + 2 * fwd - 1] == their || sq[s + 2 * fwd + 1] == their) {
                back[c]++;
                if (!has[o][f])
                    back_open[c]++;
            }
        }
    }
}

/* The pawn table's fill: pawn_fill() (C or 68k), then the Willi II pawn terms when they are on. */
static void pawn_fill_all(const Board *b, PawnEntry *e)
{
    pawn_fill(b, e);
    if (eval_pawn_structure) {
        int conn[2][8], back[2], back_open[2], r;
        pawn_structure_counts(b, conn, back, back_open);
        for (r = 1; r < 7; r++) {
            e->mg += W.connected_mg[r] * (conn[WHITE][r] - conn[BLACK][r]);
            e->eg += W.connected_eg[r] * (conn[WHITE][r] - conn[BLACK][r]);
        }
        e->mg -= W.backward_mg * (back[WHITE] - back[BLACK]) + W.backward_open_mg * (back_open[WHITE] - back_open[BLACK]);
        e->eg -= W.backward_eg * (back[WHITE] - back[BLACK]);
    }
}

void eval_clear_pawn_table(void)
{
    memset(pawn_table, 0, sizeof pawn_table);
}

/* pawn_fill() for the 68040 evaluate (m68k/evaluate.s), which does the hit test itself. */
void eval_pawn_fill(const Board *b, PawnEntry *e)
{
    pawn_fill_all(b, e);
}

/* The layout m68k/evaluate.s and pawnfill.s assume (m68k/layout.h): checked at start-up. */
#if defined(ASM68K_EVALUATE) || defined(ASM68K_PAWNFILL)
#include <stddef.h>
#include "m68k/layout.h"
int eval_asm_layout_ok(void)
{
    return sizeof(PawnEntry) == ASM_PE_SIZE && offsetof(PawnEntry, mg) == ASM_PE_MG
        && offsetof(PawnEntry, eg) == ASM_PE_EG && offsetof(PawnEntry, files) == ASM_PE_FILES
        && offsetof(PawnEntry, used) == ASM_PE_USED && offsetof(PawnEntry, hi) == ASM_PE_HI
        && offsetof(EvalWeights, material[ROOK]) == 16
        && offsetof(EvalWeights, bishop_pair_mg) == ASM_W_BISHOP_PAIR_MG
        && offsetof(EvalWeights, rook_open_mg) == ASM_W_ROOK_OPEN_MG
        && offsetof(EvalWeights, rook_half_mg) == ASM_W_ROOK_HALF_MG
        && offsetof(EvalWeights, shield_two) == ASM_W_SHIELD_TWO
        && offsetof(EvalWeights, shield_none) == ASM_W_SHIELD_NONE
        && offsetof(EvalWeights, tempo) == ASM_W_TEMPO && PAWN_TABLE <= 65536 && pawn_mask == PAWN_TABLE - 1
        && offsetof(PawnEntry, npass) == ASM_PE_NPASS && offsetof(PawnEntry, passer) == ASM_PE_PASSER
        && offsetof(EvalWeights, doubled_mg) == ASM_W_DOUBLED_MG
        && offsetof(EvalWeights, doubled_eg) == ASM_W_DOUBLED_EG
        && offsetof(EvalWeights, isolated_mg) == ASM_W_ISOLATED_MG
        && offsetof(EvalWeights, isolated_eg) == ASM_W_ISOLATED_EG
        && offsetof(EvalWeights, passed_mg) == ASM_W_PASSED_MG
        && offsetof(EvalWeights, passed_eg) == ASM_W_PASSED_EG;
}
#else
int eval_asm_layout_ok(void)
{
    return 1;
}
#endif

/* The pawn table's entry for the board's pawns; a hit costs no call (15 Dec 2026). */
static WILLI_INLINE const PawnEntry *pawn_entry(const Board *b)
{
    PawnEntry *e = &pawn_table[b->pkey_lo & (PAWN_TABLE - 1)];
    if (!(e->used && e->lo == b->pkey_lo && e->hi == b->pkey_hi))
        pawn_fill_all(b, e);
    return e;
}

/* Manhattan distance of a square from the centre: 0 (d4-e5) .. 6 (corners). */
static int centre_distance(int s)
{
    int f = FILE_OF(s), r = RANK_OF(s);
    int df = f < 4 ? 3 - f : f - 4, dr = r < 4 ? 3 - r : r - 4;
    return df + dr;
}

/*
 * ---- Willi II: mobility and the attack on the king (17 Dec 2026) ----
 *
 * Mobility. A piece's worth depends on the squares it can reach: CHESS 4.5 counted them and
 * added a weight per square to its material,[^sa] and every strong program since has a
 * mobility term. Here a knight, bishop, rook or queen counts the squares it attacks that hold
 * no piece of its own side and are not attacked by an enemy pawn (a square a pawn guards is no
 * square for a piece to go to). The count less a base, the number of such squares a piece of
 * the kind has in an ordinary middle game, times a weight per kind for the middle and the end
 * game: linear, as Slate and Atkin's was, so that a Texel fit can set the weights
 * (eval_features()). With the base subtracted the term adds nothing on average, and the
 * material values keep their meaning.
 *
 * The attack on the king. The same scan notes which squares of the enemy king's zone (the
 * king's square and the eight around it) each piece attacks, own and enemy-guarded squares
 * included: an attack table in the sense of CHESS 4.5,[^sa] read the way the literature on
 * king safety describes it[^ln]: one attacker is no attack, several pieces bearing on the
 * king's surroundings are, and the danger grows faster than the number of attacks. So the
 * attacking side earns units, katt_weight[kind] per zone square a piece attacks; with at
 * least two attackers the middle game gains units^2 x min(attackers, 4) / katt_scale, at most
 * katt_cap. Not linear: the Texel form does not cover it (eval_features() returns -1).
 *
 * [^sa]: D. J. Slate and L. R. Atkin, "CHESS 4.5 -- The Northwestern University chess program",
 *   in P. W. Frey (ed.), Chess Skill in Man and Machine (New York, 1977), 82-118: the
 *   evaluation's mobility and the incrementally kept attack tables.
 * [^ln]: D. Levy and M. Newborn, How Computers Play Chess (New York, 1991), on king safety in
 *   the evaluation functions of the programs of the 1970s and 1980s.
 */
static const int mob_steps_n[8] = { 33, 31, 18, 14, -14, -18, -31, -33 };
static const int mob_steps_q[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };   /* rook's 0..3, bishop's 4..7 */

/* near_king[t - k + 119]: 1 when square t is the king's square k or touches it (0x88 differences).
 * Not static: m68k/mobscan.s reads it. */
unsigned char near_king[239];
static int near_king_ready = 0;

static void near_king_init(void)
{
    int df, dr;
    for (df = -1; df <= 1; df++)
        for (dr = -1; dr <= 1; dr++)
            near_king[dr * 16 + df + 119] = 1;
    near_king_ready = 1;
}

/*
 * The scan: mob[c][kind - KNIGHT] = the safe squares of side c's pieces of each kind, summed
 * (count less base, per piece); katt_units[c], katt_n[c] = the attack units and the attackers
 * of side c on the enemy king's zone. Every ray stops on its first piece (OFF included: the
 * board's margin, board.h), which it counts when it is an enemy one.
 *
 * The squares a piece of side c may not count (its own pieces' and those an enemy pawn guards)
 * are marked first, in unsafe[c], with a stamp that changes every call, so that the map needs
 * no clearing; each step of a ray then reads one mark where it compared a colour and two
 * squares (host bench d8 with Mobility: 1.54 to 1.65 M nodes a second, the same nodes).
 */
unsigned char unsafe_mark[2][SQ_MARGIN + 128 + SQ_MARGIN];    /* not static: mobscan.s writes it */
static unsigned char unsafe_stamp = 0;

/*
 * The scan's raw counts for the stamp st (MobRaw: per side and kind the safe squares and the
 * zone squares attacked, per side the pieces that attack the zone), in C: the twin of
 * m68k/mobscan.s (68000 instructions, the same in both sets; 18 Dec 2026). mobility_scan()
 * turns them into MobScan with the weights: the bases (W.mob_base) once per piece of the kind,
 * the attack units (W.katt_weight) per zone square, the same sums the scan once made piece by
 * piece.
 */
typedef struct {
    int n[2][4];                /* safe squares attacked, by side and kind (knight .. queen) */
    int z[2][4];                /* squares of the enemy king's zone attacked */
    int katt_n[2];              /* pieces that attack the zone */
} MobRaw;                       /* 72 bytes, as mobscan.s writes them */

static void mobility_raw_c(const Board *b, MobRaw *r, int st)
{
    const int *sq = SQUARES(b);
    int c, i, j;
    memset(r, 0, sizeof *r);
    for (c = 0; c < 2; c++) {
        unsigned char *u = unsafe_mark[c] + SQ_MARGIN, *v = unsafe_mark[c ^ 1] + SQ_MARGIN;
        /* own pieces, for c; c's pawns guard two squares diagonally ahead, for the other side */
        int pa = c == WHITE ? 15 : -15, pb = c == WHITE ? 17 : -17, pawn = MAKE_PIECE(c, PAWN);
        for (i = 0; i < b->pcount[c]; i++) {
            int s = b->plist[c][i];
            u[s] = (unsigned char)st;
            if (sq[s] == pawn) {
                v[s + pa] = (unsigned char)st;
                v[s + pb] = (unsigned char)st;
            }
        }
    }
    for (c = 0; c < 2; c++) {
        const unsigned char *u = unsafe_mark[c] + SQ_MARGIN;
        int ek = b->king[c ^ 1] - 119;
        for (i = 0; i < b->pcount[c]; i++) {
            int s = b->plist[c][i], k = KIND(sq[s]), n = 0, z = 0, t, p;
            if (k == PAWN || k == KING)
                continue;
            if (k == KNIGHT) {
                for (j = 0; j < 8; j++) {
                    t = s + mob_steps_n[j];
                    if (sq[t] == OFF)
                        continue;
                    z += near_king[t - ek];
                    if (u[t] != st)
                        n++;
                }
            } else {
                int j0 = k == BISHOP ? 4 : 0, j1 = k == ROOK ? 4 : 8;
                for (j = j0; j < j1; j++) {
                    int d = mob_steps_q[j];
                    for (t = s + d;; t += d) {
                        p = sq[t];
                        if (p == OFF)
                            break;
                        z += near_king[t - ek];
                        if (u[t] != st)
                            n++;
                        if (p != EMPTY)
                            break;
                    }
                }
            }
            r->n[c][k - KNIGHT] += n;
            if (z) {
                r->z[c][k - KNIGHT] += z;
                r->katt_n[c]++;
            }
        }
    }
}

#ifdef ASM68K_MOBSCAN
void mobility_scan_68k(const Board *b, MobRaw *r, int st);
#endif

/* mobility_scan(): the stamp, the raw counts (C, routine, or with ASM68K_CHECK both, compared
 * field for field), then the weights. */
static void mobility_scan(const Board *b, MobScan *r)
{
    MobRaw raw;
    int st, c, k;
    if (!near_king_ready)
        near_king_init();
    if (++unsafe_stamp == 0) {      /* a byte stamp: the map is cleared every 255 calls */
        memset(unsafe_mark, 0, sizeof unsafe_mark);
        unsafe_stamp = 1;
    }
    st = unsafe_stamp;
#if defined(ASM68K_MOBSCAN) && defined(ASM68K_CHECK)
    {
        MobRaw cr;
        mobility_raw_c(b, &cr, st);
        mobility_scan_68k(b, &raw, st);
        if (memcmp(&cr, &raw, sizeof cr) != 0) {
            fprintf(stderr, "mobility_scan: the 68k routine differs from its C\n");
            abort();
        }
    }
#elif defined(ASM68K_MOBSCAN)
    mobility_scan_68k(b, &raw, st);
#else
    mobility_raw_c(b, &raw, st);
#endif
    for (c = 0; c < 2; c++) {
        r->katt_units[c] = 0;
        r->katt_n[c] = raw.katt_n[c];
        for (k = 0; k < 4; k++) {
            /* small values: 16-bit products (one MULS on the 68000) */
            r->mob[c][k] = raw.n[c][k] - (short)b->count[MAKE_PIECE(c, k + KNIGHT)] * (short)W.mob_base[k];
            r->katt_units[c] += (short)raw.z[c][k] * (short)W.katt_weight[k];
        }
    }
}

/*
 * ---- Willi II: piece terms (17 Dec 2026) ----
 *
 * Three textbook judgements of the pieces:[^pieces]
 *   - a rook (or queen) on the 7th rank, while the enemy king is on its back rank or enemy
 *     pawns stand on the 7th: it attacks the pawns from the side and confines the king;
 *   - an outpost: a knight (less so a bishop) on the 4th to 6th rank of the enemy's side of the
 *     board, defended by an own pawn and out of reach of every enemy pawn (none on a
 *     neighbouring file ahead of it): it cannot be driven away but by a piece;
 *   - a pawn threat: an enemy knight, bishop, rook or queen attacked by a pawn. At the depths
 *     Willi searches at a few thousand nodes a move such a threat is often seen only at the
 *     horizon; the static term credits it.
 * piece_term_counts() writes the counts per side, White and Black, for eval_sums() and for
 * the Texel form alike.
 *
 * [^pieces]: A. Nimzowitsch, My System (1925; English edition London, 1929), on the
 *   7th rank and on outposts; L. Pachman, Modern Chess Strategy (London, 1963).
 */
static void piece_term_counts(const Board *b, int r7[2], int q7[2], int outpost[2][2], int threat[2])
{
    const int *sq = SQUARES(b);
    int c, i;
    for (c = 0; c < 2; c++)
        r7[c] = q7[c] = outpost[c][0] = outpost[c][1] = threat[c] = 0;
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, own = MAKE_PIECE(c, PAWN), their = MAKE_PIECE(o, PAWN);
        int fwd = c == WHITE ? 16 : -16;
        int seventh = c == WHITE ? 6 : 1, eighth = c == WHITE ? 7 : 0;
        int on7 = RANK_OF(b->king[o]) == eighth;
        if (!on7) {
            int f;
            for (f = 0; f < 8 && !on7; f++)
                on7 = sq[SQ(f, seventh)] == their;
        }
        for (i = 0; i < b->pcount[c]; i++) {
            int s = b->plist[c][i], k = KIND(sq[s]), rel;
            if (k == PAWN || k == KING)
                continue;
            /* attacked by an enemy pawn: one diagonally ahead of the piece, seen from its side */
            if (sq[s + fwd - 1] == their || sq[s + fwd + 1] == their)
                threat[o]++;
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            if ((k == ROOK || k == QUEEN) && rel == 6 && on7) {
                if (k == ROOK)
                    r7[c]++;
                else
                    q7[c]++;
            }
            if ((k == KNIGHT || k == BISHOP) && rel >= 3 && rel <= 5
                && (sq[s - fwd - 1] == own || sq[s - fwd + 1] == own)) {
                int t, safe = 1;
                for (t = s + fwd; safe && !OFFBOARD(t); t += fwd)
                    if (sq[t - 1] == their || sq[t + 1] == their)
                        safe = 0;
                if (safe)
                    outpost[c][k == BISHOP]++;
            }
        }
    }
}

/* The king-attack score of 'units' from 'n' attackers (see above). */
static int king_attack_score(int units, int n)
{
    long v;
    if (n < 2)
        return 0;
    if (units < 128 && W.katt_scale > 0 && W.katt_scale < 65536) {
        /* the common case in 16 bits (units^2 x 4 < 65,536): MULU and DIVU on the 68000, the same value */
        unsigned short u2 = (unsigned short)((unsigned short)units * (unsigned short)units);
        unsigned short q = (unsigned short)(u2 * (unsigned short)(n < 4 ? n : 4))
                           / (unsigned short)W.katt_scale;
        v = q;
    } else
        v = (long)units * units * (n < 4 ? n : 4) / W.katt_scale;
    return v > W.katt_cap ? W.katt_cap : (int)v;
}

/*
 * All terms are summed as White minus Black. Material and piece-square values come from the
 * board's running sums, the pawn terms from the pawn table; what is left to do per call is
 * the rooks, the bishop pair, the king shield and the rare mop-up.
 */
/*
 * The middle- and end-game sums, White minus Black, before the phase blend: evaluate_c() up
 * to the blend (split off on 15 Dec 2026 so that the Texel tuner's feature dump can check its
 * linear form against the evaluation itself, term for term: eval_features() below).
 */
/* Mobility and the attack on the king, added to the sums mg and eg (White minus Black): one
 * scan (mobility_scan()); for eval_sums() and for evaluate_with_mobility(). */
static void add_mobility_terms(const Board *b, int *mg, int *eg)
{
    MobScan ms;
    int k;
    mobility_scan(b, &ms);
    if (eval_mobility)
        for (k = 0; k < 4; k++) {
            /* weights and differences are small: 16-bit products (one MULS on the 68000) */
            short d = (short)(ms.mob[WHITE][k] - ms.mob[BLACK][k]);
            *mg += (short)W.mob_mg[k] * d;
            *eg += (short)W.mob_eg[k] * d;
        }
    if (eval_king_attack)
        *mg += king_attack_score(ms.katt_units[WHITE], ms.katt_n[WHITE])
             - king_attack_score(ms.katt_units[BLACK], ms.katt_n[BLACK]);
}

void eval_sums(const Board *b, int *mg_out, int *eg_out)
{
    const PawnEntry *pe = pawn_entry(b);
#if WILLI_LATE_SUMS
    int mg, eg;
#else
    int mg = b->psq_mg + pe->mg, eg = b->psq_eg + pe->eg;
#endif
    int c, i;
#if WILLI_LATE_SUMS
    hand_sums(b, &mg, &eg);
    mg += pe->mg;
    eg += pe->eg;
#endif

    /*
     * The side terms, summed per side and added or subtracted once: until 15 Dec 2026
     * each term was multiplied by the side's sign, a 32-bit multiply per term on the 68040
     * (and n x weight where n, the rooks on a file kind, is almost always 1). Same sums.
     */
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, smg = 0, seg = 0;
        /*
         * Rooks on files without own pawns: open, or half-open against enemy pawns. The
         * board keeps a 4-bit count of rooks per file (rook_files); the files that score are
         * a mask from the pawn table, widened to a nibble mask by file_nibbles[]; the rooks
         * on them are the sum of the masked nibbles. Until 15 Dec 2026 this scanned the
         * piece list for rooks: 36 % of evaluate()'s time on the emulated 68040. Same sum, cut work.
         */
        if (b->rook_files[c]) {
            int own = pe->files[c], their = pe->files[o];
            int n_open = nibble_sum(b->rook_files[c] & file_nibbles[~(own | their) & 0xff]);
            int n_half = nibble_sum(b->rook_files[c] & file_nibbles[~own & their & 0xff]);
            if (n_open) {
                smg += n_open == 1 ? W.rook_open_mg : n_open * W.rook_open_mg;
                seg += n_open == 1 ? W.rook_open_eg : n_open * W.rook_open_eg;
            }
            if (n_half) {
                smg += n_half == 1 ? W.rook_half_mg : n_half * W.rook_half_mg;
                seg += n_half == 1 ? W.rook_half_eg : n_half * W.rook_half_eg;
            }
        }
        if (eval_bishop_pair && b->count[MAKE_PIECE(c, BISHOP)] >= 2) {
            smg += W.bishop_pair_mg;
            seg += W.bishop_pair_eg;
        }
        /* King shield (middle game only): a king on its back rank, castled to either wing. */
        {
            int ks = b->king[c], kf = FILE_OF(ks), kr = RANK_OF(ks);
            int back = c == WHITE ? 0 : 7, fwd = c == WHITE ? 16 : -16;
            if (kr == back && (kf <= 2 || kf >= 5)) {
                int ff, pawn = MAKE_PIECE(c, PAWN);
                for (ff = kf - 1; ff <= kf + 1; ff++) {
                    if (ff < 0 || ff > 7)
                        continue;
                    if (SQUARES(b)[SQ(ff, back) + fwd] == pawn)
                        continue;
                    if (SQUARES(b)[SQ(ff, back) + 2 * fwd] == pawn)
                        smg -= W.shield_two;
                    else
                        smg -= W.shield_none;
                }
            }
        }
        if (c == WHITE) {
            mg += smg;
            eg += seg;
        } else {
            mg -= smg;
            eg -= seg;
        }
    }

    /*
     * Kings and passed pawns (LEO's term; +12.3 Elo [+4.4, +20.3] in LEO's self-play test). For each passed
     * pawn with its stop square S on the 5th rank or beyond (relative rank r = 4..7), the end
     * game gains 2^(r-3) cp per step of (2 x the defending king's distance to S - the own
     * king's distance to S): the escorting king near, the enemy king far. LEO adds it only
     * in its end-game phase; here it goes into the end-game half of the tapered sum, so it
     * fades in with the material leaving the board. The form is LEO's power-of-two
     * approximation of a passed-pawn term known from the literature (R. Fine, Basic Chess
     * Endings (Philadelphia, 1941), on the escorting king).
     */
    if (eval_passer_kings)
        for (c = 0; c < 2; c++) {
            int sign = c == WHITE ? 1 : -1, fwd = c == WHITE ? 16 : -16;
            int own = b->king[c], their = b->king[c ^ 1];
            for (i = 0; i < pe->npass[c]; i++) {
                int s = pe->passer[c][i] + fwd, r = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
                int dt, du, f1, r1;
                if (r < 4)
                    continue;
                f1 = FILE_OF(their) - FILE_OF(s); r1 = RANK_OF(their) - RANK_OF(s);
                if (f1 < 0) f1 = -f1;
                if (r1 < 0) r1 = -r1;
                dt = f1 > r1 ? f1 : r1;
                f1 = FILE_OF(own) - FILE_OF(s); r1 = RANK_OF(own) - RANK_OF(s);
                if (f1 < 0) f1 = -f1;
                if (r1 < 0) r1 = -r1;
                du = f1 > r1 ? f1 : r1;
                eg += sign * (1 << (r - 3)) * (2 * dt - du);
            }
        }

    /*
     * Pawn endings (LEO's term; +6.7 Elo [-1.0, +14.5] in LEO's non-regression test; it fixed
     * real losses in which the engine traded into, or misplayed, a lost king-and-pawn ending).
     * Only with no piece but kings and pawns on the board (phase 0):
     *   - each pawn of the difference is worth 64 cp more than its material value;
     *   - the rule of the square: a passer whose stop square is on the 5th rank or beyond
     *     (relative rank r = 4..7, counted from 0) needs n = 8 - r moves to queen; the
     *     defending king catches it when its distance to the queening square is at most n, or
     *     n + 1 when it is the defender's move. An uncatchable passer is worth 512 cp.
     * The rule ignores the own king and pawns in the way, as LEO's does; the KPK bitbase
     * (below, option KPK) is exact where the rule is not.
     */
    if (eval_pawn_endings && b->phase == 0) {
        eg += 64 * (b->count[MAKE_PIECE(WHITE, PAWN)] - b->count[MAKE_PIECE(BLACK, PAWN)]);
        for (c = 0; c < 2; c++) {
            int sign = c == WHITE ? 1 : -1, fwd = c == WHITE ? 16 : -16, their = b->king[c ^ 1];
            for (i = 0; i < pe->npass[c]; i++) {
                int s = pe->passer[c][i] + fwd, r = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
                int q = SQ(FILE_OF(s), c == WHITE ? 7 : 0), n = 8 - r, f1, r1, d;
                if (r < 4)
                    continue;
                f1 = FILE_OF(their) - FILE_OF(q); r1 = RANK_OF(their) - RANK_OF(q);
                if (f1 < 0) f1 = -f1;
                if (r1 < 0) r1 = -r1;
                d = f1 > r1 ? f1 : r1;
                if (d > n + (b->side != c ? 1 : 0))
                    eg += sign * 512;
            }
        }
    }

    /* Willi II: mobility and the attack on the king (one scan, see mobility_scan()). */
    if (eval_mobility || eval_king_attack)
        add_mobility_terms(b, &mg, &eg);

    /* Willi II: the piece terms (piece_term_counts()). */
    if (eval_piece_terms) {
        int r7[2], q7[2], op[2][2], th[2];
        piece_term_counts(b, r7, q7, op, th);
        mg += W.rook7_mg * (r7[WHITE] - r7[BLACK]) + W.queen7_mg * (q7[WHITE] - q7[BLACK])
            + W.outpost_mg[0] * (op[WHITE][0] - op[BLACK][0]) + W.outpost_mg[1] * (op[WHITE][1] - op[BLACK][1])
            + W.pawn_threat_mg * (th[WHITE] - th[BLACK]);
        eg += W.rook7_eg * (r7[WHITE] - r7[BLACK]) + W.queen7_eg * (q7[WHITE] - q7[BLACK])
            + W.outpost_eg[0] * (op[WHITE][0] - op[BLACK][0]) + W.outpost_eg[1] * (op[WHITE][1] - op[BLACK][1])
            + W.pawn_threat_eg * (th[WHITE] - th[BLACK]);
    }

    /* Mop-up: a pawnless side at least a rook behind in pieces is driven to the edge. */
    for (c = 0; c < 2; c++) {
        int o = c ^ 1;
        if (b->count[MAKE_PIECE(o, PAWN)] == 0) {
            int k, nonpawn_c = 0, nonpawn_o = 0;
            for (k = KNIGHT; k <= QUEEN; k++) {
                nonpawn_c += W.material[k] * b->count[MAKE_PIECE(c, k)];
                nonpawn_o += W.material[k] * b->count[MAKE_PIECE(o, k)];
            }
            if (nonpawn_c - nonpawn_o >= W.material[ROOK]) {
                int wk = b->king[o], sk = b->king[c];
                int fd = FILE_OF(wk) - FILE_OF(sk), rd = RANK_OF(wk) - RANK_OF(sk);
                if (fd < 0) fd = -fd;
                if (rd < 0) rd = -rd;
                eg += (c == WHITE ? 1 : -1) * (W.mop_centre * centre_distance(wk) + W.mop_kings * (14 - fd - rd));
            }
        }
    }

    *mg_out = mg;
    *eg_out = eg;
}

/*
 * The sums before the blend of the last evaluation without mobility and the king attack, and the
 * board it was made for (Willi III, 19 Dec 2026). The lazy evaluation (search.c) first evaluates
 * without the two terms; where it then needs them, evaluate_with_mobility() adds the scan's terms
 * to these sums and blends, where it once ran the whole evaluation again, in C. evaluate_c() and
 * the 68020-040 routine (m68k/evaluate.s) store them; a routine that does not leaves the board
 * pointer as the caller set it (0), and the whole evaluation runs. Not static: evaluate.s writes
 * them.
 */
int eval_base_mg, eval_base_eg;
const Board *eval_base_board;

/* (mg x phase + eg x (24 - phase)) / 24, the KPK verdict, the side to move's view, the tempo. */
static int eval_blend(const Board *b, int mg, int eg)
{
    int kpk = eval_kpk ? kpk_probe(b) : -1;
    int phase, score;

    phase = b->phase > 24 ? 24 : b->phase;
#if WILLI_MUL16
    /* 16-bit products where the values fit (config.h); the same score. */
    if (mg == (short)mg && eg == (short)eg)
        score = ((long)(short)mg * (short)phase + (long)(short)eg * (short)(24 - phase)) / 24;
    else
#endif
    score = (mg * phase + eg * (24 - phase)) / 24;
    if (kpk == 0)
        return 0;                   /* a drawn KPK position, by the table */
    if (kpk == 1)                   /* won: the static score plus 600 for the pawn side (Xaver's KPK weight) */
        score += b->count[MAKE_PIECE(WHITE, PAWN)] ? 600 : -600;
    if (b->side == BLACK)
        score = -score;
    return score + W.tempo;
}

/* The hand-set evaluation alone, which the 68000's routine also calls for the cases it leaves to C. */
int evaluate_hand_c(const Board *b)
{
    int mg, eg;
    eval_sums(b, &mg, &eg);
    if (!eval_mobility && !eval_king_attack) {
        eval_base_mg = mg;
        eval_base_eg = eg;
        eval_base_board = b;
    }
    return eval_blend(b, mg, eg);
}

int evaluate_c(const Board *b)
{
#if WILLI_NET
    if (eval_net) {
        int v;
        if (eval_net > 0 && net_applies(b))
            return evaluate_net(b);
        v = bare_pawns(b, evaluate_hand_c(b));
        eval_base_board = NULL;     /* no lazy second half: evaluate_with_mobility() starts anew */
        return v;
    }
#endif
    return evaluate_hand_c(b);
}

/* The evaluation with mobility and the king attack, right after one without them of the same
 * board (search.c, the lazy evaluation): the same value as evaluate(), node for node. */
int evaluate_with_mobility(const Board *b)
{
    int mg = eval_base_mg, eg = eval_base_eg, v;
    if (eval_base_board != b || !(eval_mobility || eval_king_attack))
        return evaluate(b);
    add_mobility_terms(b, &mg, &eg);
    v = eval_blend(b, mg, eg);
#ifdef ASM68K_CHECK
    if (v != evaluate_c(b)) {
        char fen[100];
        get_fen(b, fen);
        fprintf(stderr, "evaluate_with_mobility: %d, the whole evaluation %d, %s\n", v, evaluate_c(b), fen);
        abort();
    }
#endif
    return v;
}

/*
 * Dead positions (FIDE Art. 5.2.2) that the search scores as draws at once: K-K, K+minor-K,
 * and K+B-K+B with bishops on squares of one colour.
 */
int insufficient_material(const Board *b)
{
    int c, i, minors[2] = { 0, 0 }, bishop_colour[2] = { -1, -1 };
    if (b->pcount[WHITE] + b->pcount[BLACK] > 4)
        return 0;
    /* the usual answer without a walk through the lists */
    if (b->count[PAWN] | b->count[ROOK] | b->count[QUEEN] | b->count[8 + PAWN] | b->count[8 + ROOK] | b->count[8 + QUEEN])
        return 0;
    for (c = 0; c < 2; c++)
        for (i = 0; i < b->pcount[c]; i++) {
            int s = b->plist[c][i], k = KIND(SQUARES(b)[s]);
            if (k == KING)
                continue;
            if (k != KNIGHT && k != BISHOP)
                return 0;
            minors[c]++;
            if (k == BISHOP)
                bishop_colour[c] = (FILE_OF(s) + RANK_OF(s)) & 1;
        }
    if (minors[WHITE] + minors[BLACK] <= 1)
        return 1;
    /* One bishop each, on squares of the same colour. */
    return minors[WHITE] == 1 && minors[BLACK] == 1 && bishop_colour[WHITE] >= 0
        && bishop_colour[WHITE] == bishop_colour[BLACK];
}

#if defined(ASM68K_CHECK) && defined(ASM68K_EVALUATE)
#include <stdio.h>
#include <stdlib.h>
int evaluate_68k(const Board *b);

/* The 68040 evaluate and the C side by side on every call. */
int evaluate(const Board *b)
{
    int a = evaluate_68k(b), c = evaluate_c(b);
    if (a != c) {
        char fen[100];
        get_fen(b, fen);
        fprintf(stderr, "evaluate: 68k %d, C %d, %s\n", a, c, fen);
        abort();
    }
#if WILLI_LATE_SUMS && WILLI_NET && defined(ASM68K_SET68000)
    /* the sums net.s counted for the hand-set evaluation: wrong ones can hide, as evaluate.s leaves large ones to the C */
    if (eval_net && (eval_net < 0 || !net_applies(b))) {
        int mg, eg;
        net_memo[NET_MEMO_AT(b->key_lo)].key = ~b->key_hi;     /* evaluated again, not remembered */
        a = evaluate_68k(b);
        hand_sums(b, &mg, &eg);
        if (a != c || b->psq_mg != mg || b->psq_eg != eg) {
            char fen[100];
            get_fen(b, fen);
            fprintf(stderr, "evaluate: 68k sums %d %d, C %d %d, %s\n", (int)b->psq_mg, (int)b->psq_eg, mg, eg, fen);
            abort();
        }
    }
#endif
    return a;
}
#endif

/*
 * ---- The evaluation as a linear form, for Texel tuning (15 Dec 2026) ----
 *
 * Texel's method (Österlund 2014, see the head of this file) fits the weights so that a
 * logistic function of the evaluation predicts the game results of a set of quiet positions.
 * Every term above is a weight times a count that depends on the position only: the sums of
 * eval_sums() are linear in the weights. eval_features() writes those counts, White minus
 * Black, one per weight: fmg[] for the middle-game sum, feg[] for the end-game sum. The
 * dump command (main.c, texeldump) multiplies them out against the weights in use and
 * compares with eval_sums() for every position it writes, so the form cannot drift from the
 * evaluation unnoticed. The tempo bonus is outside the blend and has no slot here.
 *
 * The weights, in this order (eval_param() gives each its name):
 *   material[pawn..queen]; the mg PSTs of pawn..queen (64 each), then their eg PSTs; the
 *   king's mg and eg PSTs; doubled, isolated (mg, eg); passed mg[0..7], eg[0..7]; bishop pair,
 *   rook open, rook half-open (mg, eg); shield two ahead, none (mg); mop-up centre, kings (eg).
 * Until 17 Dec 2026 one PST entry served both phases (one parameter counted into fmg and feg);
 * the tables are split since then (see pst_mg, pst_eg above). Terms added later append their
 * weights after TX_MOP, so that the indices of a dump stay meaningful.
 *
 * A material value and the 64 entries of its piece's table are collinear (a constant added to
 * every square of a table is a change of the piece's value). The tuner (tools/texel.py) holds
 * the material values fixed and lets each phase's table carry the level: a fitted table may
 * therefore value a piece differently in the middle and the end game.
 */
#define TX_MAT 0
#define TX_PSTM (TX_MAT + 5)            /* pawn..queen mg */
#define TX_PSTE (TX_PSTM + 5 * 64)      /* pawn..queen eg */
#define TX_KMG (TX_PSTE + 5 * 64)
#define TX_KEG (TX_KMG + 64)
#define TX_DBL (TX_KEG + 64)            /* doubled mg, eg; isolated mg, eg */
#define TX_PMG (TX_DBL + 4)
#define TX_PEG (TX_PMG + 8)
#define TX_BP (TX_PEG + 8)              /* bishop pair mg, eg; rook open mg, eg; half mg, eg */
#define TX_SH (TX_BP + 6)               /* shield two, none */
#define TX_MOP (TX_SH + 2)              /* mop-up centre, kings */
#define TX_MOB (TX_MOP + 2)             /* Willi II, Mobility on: mobility mg knight..queen, eg knight..queen */
#define TX_PS (TX_MOB + 8)              /* Willi II, PawnStructure on: connected mg[8], eg[8]; backward mg, eg, open mg */
#define TX_PT (TX_PS + 19)              /* Willi II, PieceTerms on: rook7, queen7, outpost N, B, pawn threat; mg then eg */
#define TX_N (TX_PT + 10)

int eval_nparams(void)
{
    return TX_N;
}

int eval_param(int i, char *name)
{
    static const char *const kn[6] = { "", "pawn", "knight", "bishop", "rook", "queen" };
    static const char *const misc[] = { "doubled_mg", "doubled_eg", "isolated_mg", "isolated_eg" };
    static const char *const misc2[] = { "bishop_pair_mg", "bishop_pair_eg", "rook_open_mg",
        "rook_open_eg", "rook_half_mg", "rook_half_eg", "shield_two", "shield_none",
        "mop_centre", "mop_kings" };
    const int *bp = &W.bishop_pair_mg;
    if (i < TX_PSTM) {
        sprintf(name, "material_%s", kn[i + 1]);
        return W.material[i + 1];
    }
    if (i < TX_PSTE) {
        int k = (i - TX_PSTM) / 64 + 1, idx = (i - TX_PSTM) % 64;
        sprintf(name, "pst_mg_%s_%d", kn[k], idx);
        return pst_mg[k][idx];
    }
    if (i < TX_KMG) {
        int k = (i - TX_PSTE) / 64 + 1, idx = (i - TX_PSTE) % 64;
        sprintf(name, "pst_eg_%s_%d", kn[k], idx);
        return pst_eg[k][idx];
    }
    if (i < TX_KEG) {
        sprintf(name, "pst_king_mg_%d", i - TX_KMG);
        return pst_king_mg[i - TX_KMG];
    }
    if (i < TX_DBL) {
        sprintf(name, "pst_king_eg_%d", i - TX_KEG);
        return pst_king_eg[i - TX_KEG];
    }
    if (i < TX_PMG) {
        sprintf(name, "%s", misc[i - TX_DBL]);
        return (&W.doubled_mg)[i - TX_DBL];
    }
    if (i < TX_PEG) {
        sprintf(name, "passed_mg_%d", i - TX_PMG);
        return W.passed_mg[i - TX_PMG];
    }
    if (i < TX_BP) {
        sprintf(name, "passed_eg_%d", i - TX_PEG);
        return W.passed_eg[i - TX_PEG];
    }
    if (i < TX_MOB) {
        sprintf(name, "%s", misc2[i - TX_BP]);
        return bp[i - TX_BP];
    }
    if (i < TX_PS) {
        int k = (i - TX_MOB) & 3;
        sprintf(name, "mobility_%s_%s", kn[k + 2], i - TX_MOB < 4 ? "mg" : "eg");
        return i - TX_MOB < 4 ? W.mob_mg[k] : W.mob_eg[k];
    }
    if (i < TX_PS + 16) {
        int r = (i - TX_PS) & 7;
        sprintf(name, "connected_%s_%d", i - TX_PS < 8 ? "mg" : "eg", r);
        return i - TX_PS < 8 ? W.connected_mg[r] : W.connected_eg[r];
    }
    if (i >= TX_PT) {
        static const char *const pt[5] = { "rook7", "queen7", "outpost_knight", "outpost_bishop", "pawn_threat" };
        static const int *const mgw[5] = { &W.rook7_mg, &W.queen7_mg, &W.outpost_mg[0], &W.outpost_mg[1], &W.pawn_threat_mg };
        static const int *const egw[5] = { &W.rook7_eg, &W.queen7_eg, &W.outpost_eg[0], &W.outpost_eg[1], &W.pawn_threat_eg };
        int j = (i - TX_PT) % 5, eg = i - TX_PT >= 5;
        sprintf(name, "%s_%s", pt[j], eg ? "eg" : "mg");
        return eg ? *egw[j] : *mgw[j];
    }
    if (i < TX_N) {
        static const char *const pn[3] = { "backward_mg", "backward_eg", "backward_open_mg" };
        sprintf(name, "%s", pn[i - TX_PS - 16]);
        return i == TX_PS + 16 ? W.backward_mg : i == TX_PS + 17 ? W.backward_eg : W.backward_open_mg;
    }
    return 0;
}

/* The counts; 0, or -1 for a position whose evaluation is not this linear form (a term
 * under test on that the form does not cover: PasserKings, PawnEndings). */
int eval_features(const Board *b, int *fmg, int *feg)
{
    const int *sq = SQUARES(b);
    int pawns[2][10], rearmost[2][10], files[2] = { 0, 0 };
    int c, i, f, s, rel;

    if (eval_passer_kings || eval_pawn_endings || eval_king_attack)
        return -1;
    for (i = 0; i < TX_N; i++)
        fmg[i] = feg[i] = 0;
    for (c = 0; c < 2; c++)
        for (f = 0; f < 10; f++) {
            pawns[c][f] = 0;
            rearmost[c][f] = 8;
        }
    /* material and piece-square values; the pawn census */
    for (c = 0; c < 2; c++) {
        int sign = c == WHITE ? 1 : -1;
        for (i = 0; i < b->pcount[c]; i++) {
            int k, idx;
            s = b->plist[c][i];
            k = KIND(sq[s]);
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            idx = (7 - rel) * 8 + FILE_OF(s);
            if (k == KING) {
                fmg[TX_KMG + idx] += sign;
                feg[TX_KEG + idx] += sign;
                continue;
            }
            fmg[TX_MAT + k - 1] += sign;
            feg[TX_MAT + k - 1] += sign;
            fmg[TX_PSTM + (k - 1) * 64 + idx] += sign;
            feg[TX_PSTE + (k - 1) * 64 + idx] += sign;
            if (k == PAWN) {
                f = FILE_OF(s);
                pawns[c][f + 1]++;
                if (rel < rearmost[c][f + 1])
                    rearmost[c][f + 1] = rel;
                files[c] |= 1 << f;
            }
        }
    }
    /* pawn structure, as pawn_fill() */
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, sign = c == WHITE ? 1 : -1;
        for (i = 0; i < b->pcount[c]; i++) {
            int passed = 1, ff;
            s = b->plist[c][i];
            if (KIND(sq[s]) != PAWN)
                continue;
            f = FILE_OF(s) + 1;
            rel = c == WHITE ? RANK_OF(s) : 7 - RANK_OF(s);
            if (pawns[c][f] > 1 && rel != rearmost[c][f]) {
                fmg[TX_DBL] -= sign;
                feg[TX_DBL + 1] -= sign;
            }
            if (pawns[c][f - 1] == 0 && pawns[c][f + 1] == 0) {
                fmg[TX_DBL + 2] -= sign;
                feg[TX_DBL + 3] -= sign;
            }
            for (ff = f - 1; ff <= f + 1 && passed; ff++) {
                int ro = rearmost[o][ff];
                if (ro < 8 && (c == WHITE ? 7 - ro > RANK_OF(s) : ro < RANK_OF(s)))
                    passed = 0;
            }
            if (passed) {
                fmg[TX_PMG + rel] += sign;
                feg[TX_PEG + rel] += sign;
            }
        }
    }
    /* rooks on files, bishop pair, king shield, as eval_sums() */
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, sign = c == WHITE ? 1 : -1;
        for (i = 0; i < b->pcount[c]; i++) {
            s = b->plist[c][i];
            if (KIND(sq[s]) != ROOK)
                continue;
            f = FILE_OF(s);
            if (!(files[c] & (1 << f))) {
                if (!(files[o] & (1 << f))) {
                    fmg[TX_BP + 2] += sign;
                    feg[TX_BP + 3] += sign;
                } else {
                    fmg[TX_BP + 4] += sign;
                    feg[TX_BP + 5] += sign;
                }
            }
        }
        if (eval_bishop_pair && b->count[MAKE_PIECE(c, BISHOP)] >= 2) {
            fmg[TX_BP] += sign;
            feg[TX_BP + 1] += sign;
        }
        {
            int ks = b->king[c], kf = FILE_OF(ks), kr = RANK_OF(ks);
            int back = c == WHITE ? 0 : 7, fwd = c == WHITE ? 16 : -16;
            if (kr == back && (kf <= 2 || kf >= 5)) {
                int ff, pawn = MAKE_PIECE(c, PAWN);
                for (ff = kf - 1; ff <= kf + 1; ff++) {
                    if (ff < 0 || ff > 7)
                        continue;
                    if (sq[SQ(ff, back) + fwd] == pawn)
                        continue;
                    if (sq[SQ(ff, back) + 2 * fwd] == pawn)
                        fmg[TX_SH] -= sign;
                    else
                        fmg[TX_SH + 1] -= sign;
                }
            }
        }
    }
    /* mop-up, as eval_sums() (the condition read with the material weights in use) */
    for (c = 0; c < 2; c++) {
        int o = c ^ 1, sign = c == WHITE ? 1 : -1;
        if (b->count[MAKE_PIECE(o, PAWN)] == 0) {
            int k, nonpawn_c = 0, nonpawn_o = 0;
            for (k = KNIGHT; k <= QUEEN; k++) {
                nonpawn_c += W.material[k] * b->count[MAKE_PIECE(c, k)];
                nonpawn_o += W.material[k] * b->count[MAKE_PIECE(o, k)];
            }
            if (nonpawn_c - nonpawn_o >= W.material[ROOK]) {
                int wk = b->king[o], sk = b->king[c];
                int fd = FILE_OF(wk) - FILE_OF(sk), rd = RANK_OF(wk) - RANK_OF(sk);
                if (fd < 0) fd = -fd;
                if (rd < 0) rd = -rd;
                feg[TX_MOP] += sign * centre_distance(wk);
                feg[TX_MOP + 1] += sign * (14 - fd - rd);
            }
        }
    }
    /* connected and backward pawns (Willi II), as pawn_fill_all() when the option is on */
    if (eval_pawn_structure) {
        int conn[2][8], back[2], back_open[2], r;
        pawn_structure_counts(b, conn, back, back_open);
        for (r = 0; r < 8; r++) {
            fmg[TX_PS + r] = conn[WHITE][r] - conn[BLACK][r];
            feg[TX_PS + 8 + r] = conn[WHITE][r] - conn[BLACK][r];
        }
        fmg[TX_PS + 16] = -(back[WHITE] - back[BLACK]);
        feg[TX_PS + 17] = -(back[WHITE] - back[BLACK]);
        fmg[TX_PS + 18] = -(back_open[WHITE] - back_open[BLACK]);
    }
    /* piece terms (Willi II), as eval_sums() when the option is on */
    if (eval_piece_terms) {
        int r7[2], q7[2], op[2][2], th[2], j;
        piece_term_counts(b, r7, q7, op, th);
        {
            int d[5];
            d[0] = r7[WHITE] - r7[BLACK];
            d[1] = q7[WHITE] - q7[BLACK];
            d[2] = op[WHITE][0] - op[BLACK][0];
            d[3] = op[WHITE][1] - op[BLACK][1];
            d[4] = th[WHITE] - th[BLACK];
            for (j = 0; j < 5; j++) {
                fmg[TX_PT + j] = d[j];
                feg[TX_PT + 5 + j] = d[j];
            }
        }
    }
    /* mobility (Willi II), as eval_sums() when the option is on; the slots stay 0 when it is off */
    if (eval_mobility) {
        MobScan ms;
        int k;
        mobility_scan(b, &ms);
        for (k = 0; k < 4; k++) {
            fmg[TX_MOB + k] = ms.mob[WHITE][k] - ms.mob[BLACK][k];
            feg[TX_MOB + 4 + k] = ms.mob[WHITE][k] - ms.mob[BLACK][k];
        }
    }
    return 0;
}

/*
 * TunedEval: switch between the hand weights and the Texel fit of eval_tuned.c
 * (tools/texel.py writes that file, with the data and the fit it came from). Everything the
 * evaluation derives from the weights is rebuilt: piece_sq[] by eval_init(), and the pawn
 * table, whose entries hold pawn terms summed with the old weights. The caller clears the
 * search tables (a new game follows an option change in every harness of this project).
 */
#include "eval_fit2.h"
void eval_use_tuned(int on)
{
#if WILLI_LATE_SUMS                     /* the second fit always, whatever eval_second_fit says */
    const EvalWeights *fit = &eval_fit2_weights;
    const short (*fit_pst)[5][64] = eval_fit2_pst;
    const short (*fit_king)[64] = eval_fit2_king;
#else
    const EvalWeights *fit = eval_second_fit ? &eval_fit2_weights : &eval_tuned_weights;
    const short (*fit_pst)[5][64] = eval_second_fit ? eval_fit2_pst : eval_tuned_pst;
    const short (*fit_king)[64] = eval_second_fit ? eval_fit2_king : eval_tuned_king;
#endif
    static EvalWeights hand;
    static int saved = 0;
    int k;
    if (!saved) {
        hand = W;
        saved = 1;
    }
    /* The fit covers the fields up to and including tempo. The terms appended after it (the
     * Willi II evaluation terms of 17 Dec 2026) keep their hand values under TunedEval, until a
     * fit includes them (Willi II, 18 Dec 2026: before, they were read as zeros from the tuned
     * initializer, which switched those terms off whenever TunedEval was on). */
    W = hand;
    if (on)
        memcpy(&W, fit, offsetof(EvalWeights, mob_mg));
#if WILLI_LATE_SUMS
    if (!on)
        abort();                        /* such a program has no hand weights to go back to */
    for (k = PAWN; k <= QUEEN; k++) {
        pst_mg[k] = fit_pst[0][k - 1];
        pst_eg[k] = fit_pst[1][k - 1];
    }
    pst_king_mg = fit_king[0];
    pst_king_eg = fit_king[1];
#else
    for (k = PAWN; k <= QUEEN; k++) {
        const short *hand_k = k == PAWN ? hand_pawn : k == KNIGHT ? hand_knight
                            : k == BISHOP ? hand_bishop : k == ROOK ? hand_rook : hand_queen;
        pst_mg[k] = on ? fit_pst[0][k - 1] : hand_k;
        pst_eg[k] = on ? fit_pst[1][k - 1] : hand_k;
    }
    pst_king_mg = on ? fit_king[0] : hand_king_mg;
    pst_king_eg = on ? fit_king[1] : hand_king_eg;
#endif
    eval_tuned = on;
    eval_init();
    memset(pawn_table, 0, sizeof pawn_table);
}
