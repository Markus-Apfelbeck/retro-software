/*
 * movegen.c -- Willi, the engine core: pseudo-legal generation plus a legality filter.
 *
 * Strategy. The generator produces pseudo-legal moves (pieces move by their rules; the own
 * king may be left in check). Legality is then decided per move by legal(), which uses the
 * node's CheckInfo so that the common case costs one table lookup instead of a make, an
 * attack test and an unmake:
 *
 *   - king moves (castling included): the destination must not be attacked, tested with
 *     the king lifted off the board so that a slider's ray "through" the king is seen;
 *   - when not in check, a non-king move is illegal only if the piece is pinned and leaves
 *     the line between its king and the pinner; the 0x88 alignment table answers that;
 *   - en passant (which can expose the king along the rank by removing two pawns) and
 *     every move while in check use the slow, obviously correct reference: make the move,
 *     test the king, unmake. Both cases are rare in real trees.
 *
 * legal_by_make() is that reference on its own. The 'verify' self-test compares the two on
 * every pseudo-legal move of a tree, so the fast filter is checked against the definition
 * of legality rather than only against published perft totals.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#ifdef NEAR_KING_CHECK
#include <stdlib.h>
#endif
#include "movegen.h"
#include "call68k.h"

static const int knight_steps[8] = { 33, 31, 18, 14, -14, -18, -31, -33 };
static const int king_steps[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };
static const int bishop_steps[4] = { 15, 17, -15, -17 };
static const int rook_steps[4] = { 1, -1, 16, -16 };
static const int *const slider_steps[7] = { 0, 0, 0, bishop_steps, rook_steps, king_steps, 0 };

void check_info_c(const Board *b, CheckInfo *ci)
{
    int us = b->side, them = us ^ 1;
    int k = b->king[us];
    int i, t, p, own;
    const int *sq = SQUARES(b);

    ci->checkers = 0;
    ci->npins = 0;

    /* Contact checks: pawn and knight. */
    if (us == WHITE) {
        t = k + 15; if (sq[t] == MAKE_PIECE(BLACK, PAWN)) ci->checkers++, ci->checker = t;
        t = k + 17; if (sq[t] == MAKE_PIECE(BLACK, PAWN)) ci->checkers++, ci->checker = t;
    } else {
        t = k - 15; if (sq[t] == MAKE_PIECE(WHITE, PAWN)) ci->checkers++, ci->checker = t;
        t = k - 17; if (sq[t] == MAKE_PIECE(WHITE, PAWN)) ci->checkers++, ci->checker = t;
    }
    p = MAKE_PIECE(them, KNIGHT);
    for (i = 0; i < 8; i++) {
        t = k + knight_steps[i];
        if (sq[t] == p)
            ci->checkers++, ci->checker = t;
    }

    /*
     * Slider checks and pins, from the enemy sliders' side: a slider on a line through the
     * king that it moves along gives check if nothing stands between, and pins the piece
     * between if that is the only one and ours. A slider behind another piece of its own or
     * behind two pieces does neither. Most sliders are on no line through the king, which
     * one table read tells, so this costs less than walking the eight rays from the king
     * (and finds the same checks and pins; their order in CheckInfo carries no meaning,
     * and 'checker' is read only when there is exactly one).
     */
    for (i = 0; i < b->pcount[them]; i++) {
        int s = b->plist[them][i], kind = KIND(sq[s]), d, between;
        if (kind < BISHOP || kind > QUEEN)
            continue;
        d = dir_between[s - k + 119];       /* unit step from the king towards s, or 0 */
        if (d == 0)
            continue;
        if (kind != QUEEN && (kind == BISHOP) != (d == 15 || d == -15 || d == 17 || d == -17))
            continue;
        own = NO_SQ;
        between = 0;
        for (t = k + d; t != s; t += d)
            if (sq[t] != EMPTY) {
                if (++between > 1 || COLOUR(sq[t]) != us)
                    break;
                own = t;
            }
        if (t != s)
            continue;
        if (between == 0) {
            ci->checkers++;
            ci->checker = s;
        } else {
            ci->pin_sq[ci->npins] = own;
            ci->pin_dir[ci->npins] = d;
            ci->npins++;
        }
    }
}

#define ADD(f, t, pr, fl) (moves[n++] = MOVE(f, t, pr, fl))

/* A pawn move to the last rank becomes four moves, the queen first (useful for ordering). */
#define ADD_PAWN(f, t, fl) do {                         \
        if (RANK_OF(t) == last_rank) {                  \
            ADD(f, t, QUEEN, fl); ADD(f, t, ROOK, fl);  \
            ADD(f, t, BISHOP, fl); ADD(f, t, KNIGHT, fl); \
        } else {                                        \
            ADD(f, t, 0, fl);                           \
        }                                               \
    } while (0)

/*
 * The generator proper. With 'tactical' set it produces only what the quiescence search
 * looks at: captures, en passant, and promotions to a queen (with or without capture); the
 * under-promotions and every quiet move are left out. One body for both, so that the two
 * sets cannot drift apart.
 */
static int castling(const Board *b, const CheckInfo *ci, u32 *moves, int n);

static int generate_c(const Board *b, const CheckInfo *ci, u32 *moves, int tactical)
{
    int us = b->side, them = us ^ 1;
    const int *sq = SQUARES(b);
    int fwd = us == WHITE ? 16 : -16;
    int start_rank = us == WHITE ? 1 : 6;
    int last_rank = us == WHITE ? 7 : 0;
    int n = 0, i, j, from, to, p, q;

    for (i = 0; i < b->pcount[us]; i++) {
        from = b->plist[us][i];
        p = sq[from];
        switch (KIND(p)) {
        case PAWN:
            to = from + fwd;
            if (sq[to] == EMPTY) {          /* 'to' is on the board: pawns never stand on the last rank */
                if (!tactical) {
                    ADD_PAWN(from, to, 0);
                    if (RANK_OF(from) == start_rank && sq[to + fwd] == EMPTY)
                        ADD(from, to + fwd, 0, F_DOUBLE);
                } else if (RANK_OF(to) == last_rank) {
                    ADD(from, to, QUEEN, 0);
                }
            }
            for (j = -1; j <= 1; j += 2) {
                to = from + fwd + j;
                if ((q = sq[to]) == EMPTY || COLOUR(q) != them)
                    continue;
                if (!tactical)
                    ADD_PAWN(from, to, F_CAPTURE);
                else
                    ADD(from, to, RANK_OF(to) == last_rank ? QUEEN : 0, F_CAPTURE);
            }
            if (b->ep != NO_SQ && (from + fwd - 1 == b->ep || from + fwd + 1 == b->ep))
                ADD(from, b->ep, 0, F_CAPTURE | F_EP);
            break;
        case KNIGHT:
        case KING:
            {
                const int *steps = KIND(p) == KNIGHT ? knight_steps : king_steps;
                for (j = 0; j < 8; j++) {
                    to = from + steps[j];
                    q = sq[to];
                    if (q == EMPTY) {
                        if (!tactical)
                            ADD(from, to, 0, 0);
                    } else if (COLOUR(q) == them) {
                        ADD(from, to, 0, F_CAPTURE);
                    }
                }
            }
            break;
        default:                            /* bishop, rook, queen */
            {
                /* The rays in the fixed order of slider_steps[kind]; a quiet step costs one
                 * table read and one test, so the walk is written for that case. */
                const int *steps = slider_steps[KIND(p)];
                int nsteps = KIND(p) == QUEEN ? 8 : 4;
                for (j = 0; j < nsteps; j++) {
                    int d = steps[j];
                    to = from + d;
                    if (!tactical) {
                        while ((q = sq[to]) == EMPTY) {
                            ADD(from, to, 0, 0);
                            to += d;
                        }
                    } else {
                        while ((q = sq[to]) == EMPTY)
                            to += d;
                    }
                    if (COLOUR(q) == them)
                        ADD(from, to, 0, F_CAPTURE);
                }
            }
            break;
        }
    }

    if (!tactical)
        n = castling(b, ci, moves, n);
    return n;
}

/*
 * Castling: the rights imply king and rook on their home squares. Here: not in check, the
 * squares between empty, and the square the king crosses not attacked. Whether the
 * destination is attacked is left to legal(), like for any king move. Appended after the
 * piece moves, by generate_c() and by the 68040 path below.
 */
static int castling(const Board *b, const CheckInfo *ci, u32 *moves, int n)
{
    int us = b->side, them = us ^ 1;
    const int *sq = SQUARES(b);
    if (ci->checkers == 0) {
        int k = b->king[us];
        int ks = us == WHITE ? CASTLE_WK : CASTLE_BK;
        int qs = us == WHITE ? CASTLE_WQ : CASTLE_BQ;
        if ((b->castle & ks) && sq[k + 1] == EMPTY && sq[k + 2] == EMPTY
            && !attacked(b, k + 1, them))
            ADD(k, k + 2, 0, F_CASTLE);
        if ((b->castle & qs) && sq[k - 1] == EMPTY && sq[k - 2] == EMPTY && sq[k - 3] == EMPTY
            && !attacked(b, k - 1, them))
            ADD(k, k - 2, 0, F_CASTLE);
    }
    return n;
}

#if defined(ASM68K_ANY) && defined(ASM68K_SET68000) && WILLI_LATE_SUMS
#define EVASIONS68K
int gen_evasions_68k(Board *b, const CheckInfo *ci, u32 *moves);    /* m68k/68000-late/evasions.s */
/* castling() alone, for m68k/68000-late/genquiet.s */
int gen_castling(const Board *b, const CheckInfo *ci, u32 *moves);
int gen_castling(const Board *b, const CheckInfo *ci, u32 *moves)
{
    return castling(b, ci, moves, 0);
}
#endif

/*
 * On the NeXT built with ASM68K, the full generator's piece loop is the 68040 routine of
 * m68k/genfull.s; the tactical mode stays in C (the capture stages use
 * gen_captures). With ASM68K_CHECK the routine's list is compared with generate_c()'s, move
 * by move, on every call.
 */
#ifdef ASM68K_GENFULL
int gen_full_68k(const Board *b, u32 *moves);
#ifdef ASM68K_CHECK
#include <stdio.h>
#include <stdlib.h>
#endif
static int generate(const Board *b, const CheckInfo *ci, u32 *moves, int tactical)
{
    int n;
    if (tactical)
        return generate_c(b, ci, moves, tactical);
    n = castling(b, ci, moves, gen_full_68k(b, moves));
#ifdef ASM68K_CHECK
    {
        u32 ref[MAX_MOVES];
        int i, k = generate_c(b, ci, ref, 0);
        for (i = 0; i < n && i < k && ref[i] == moves[i]; i++)
            ;
        if (i != n || n != k) {
            char fen[100];
            get_fen(b, fen);
            fprintf(stderr, "generate: 68k %d moves, C %d, first difference at %d, %s\n",
                    n, k, i, fen);
            abort();
        }
    }
#endif
    return n;
}
#else
#define generate generate_c
#endif

/*
 * Would the full generator produce m in this position? For moves that come from elsewhere:
 * the table move (another position may share the slot) and the killer and countermove (found
 * in sibling positions). It answers exactly as membership in gen_pseudo's list would, which
 * the tree self-test checks (perft.c); legal() still has to follow.
 */
int pseudo_legal_c(const Board *b, const CheckInfo *ci, u32 m)
{
    const int *sq = SQUARES(b);
    int us = b->side, them = us ^ 1;
    int from = M_FROM(m), to = M_TO(m), flags = M_FLAGS(m), promo = M_PROMO(m);
    int p, q, k, d, t;
    int fwd = us == WHITE ? 16 : -16;

    if (m >> 21 || OFFBOARD(from) || OFFBOARD(to) || from == to)
        return 0;                           /* bits beyond the move's fields, or no squares */
    p = sq[from];
    if (p == EMPTY || COLOUR(p) != us)
        return 0;
    k = KIND(p);
    q = sq[to];
    if (flags & F_CASTLE) {
        int ks = us == WHITE ? CASTLE_WK : CASTLE_BK, qs = us == WHITE ? CASTLE_WQ : CASTLE_BQ;
        if (flags != F_CASTLE || promo || k != KING || ci->checkers)
            return 0;
        if (to == from + 2)
            return (b->castle & ks) && sq[from + 1] == EMPTY && sq[from + 2] == EMPTY
                && !attacked(b, from + 1, them);
        if (to == from - 2)
            return (b->castle & qs) && sq[from - 1] == EMPTY && sq[from - 2] == EMPTY
                && sq[from - 3] == EMPTY && !attacked(b, from - 1, them);
        return 0;
    }
    if (flags & F_EP)
        return flags == (F_CAPTURE | F_EP) && !promo && k == PAWN && to == b->ep
            && (to == from + fwd - 1 || to == from + fwd + 1);
    if (flags & F_CAPTURE) {
        if (q == EMPTY || COLOUR(q) != them)
            return 0;
    } else if (q != EMPTY) {
        return 0;
    }
    if (k == PAWN) {
        int last = RANK_OF(to) == (us == WHITE ? 7 : 0);
        if (last ? promo < KNIGHT || promo > QUEEN : promo != 0)
            return 0;
        if (flags == F_CAPTURE)
            return to == from + fwd - 1 || to == from + fwd + 1;
        if (flags == F_DOUBLE)
            return RANK_OF(from) == (us == WHITE ? 1 : 6) && to == from + 2 * fwd
                && sq[from + fwd] == EMPTY;
        return flags == 0 && to == from + fwd;
    }
    if (promo || (flags & ~F_CAPTURE))
        return 0;
    d = to - from;
    if (k == KNIGHT || k == KING) {
        const int *steps = k == KNIGHT ? knight_steps : king_steps;
        for (t = 0; t < 8; t++)
            if (steps[t] == d)
                return 1;
        return 0;
    }
    d = dir_between[to - from + 119];       /* bishop, rook, queen: a line, empty between */
    if (d == 0)
        return 0;
    if (k != QUEEN && (k == BISHOP) != (d == 15 || d == -15 || d == 17 || d == -17))
        return 0;
    for (t = from + d; t != to; t += d)
        if (sq[t] != EMPTY)
            return 0;
    return 1;
}

int gen_pseudo(const Board *b, const CheckInfo *ci, u32 *moves)
{
    return generate(b, ci, moves, 0);
}

/*
 * The tactical moves alone (captures, en passant, queen promotions), pseudo-legal, in exactly
 * generate()'s tactical order (15 Dec 2026). The quiescence search asks for
 * them at every node that does not stand pat, the picker at every full-width node that gets
 * past its table move: two thirds of all generator calls (526,000 + 167,000 of 826,000 in the
 * d8 bench). generate()'s one body serves both modes through a run-time flag, and NeXT's cc
 * spills half of its loop variables to the stack under that body's register pressure. This
 * copy has no flag, no castling and no quiet moves, and tests "enemy piece" with one unsigned
 * compare: enemy codes are them*8 + 1..6, EMPTY 0 and the margin's OFF 0x17 fall outside.
 *
 * The design note above generate() wanted one body "so that the two sets cannot drift
 * apart". That guarantee now comes from verify_tree() (perft.c), which compares this list
 * with generate()'s at every node of its trees, besides the legal-level comparison it already
 * made. It cuts work, so its gain does not hang on the emulator's cache model.
 */
static int gen_captures_c(const Board *b, u32 *moves)
{
    const int *sq = SQUARES(b);
    int us = b->side, n = 0, i, j, from, to, q;
    int fwd = us == WHITE ? 16 : -16;
    int last_rank = us == WHITE ? 7 : 0;
    unsigned enemy_base = (unsigned)MAKE_PIECE(us ^ 1, PAWN);  /* them*8 + 1 */
    int ep = b->ep;
    const int *plist = b->plist[us];
    int count = b->pcount[us];

#define ENEMY(q) ((unsigned)(q) - enemy_base < 6u)
    for (i = 0; i < count; i++) {
        from = plist[i];
        switch (KIND(sq[from])) {
        case PAWN:
            to = from + fwd;
            if (RANK_OF(to) == last_rank) {
                if (sq[to] == EMPTY)
                    ADD(from, to, QUEEN, 0);
                q = sq[to - 1];
                if (ENEMY(q))
                    ADD(from, to - 1, QUEEN, F_CAPTURE);
                q = sq[to + 1];
                if (ENEMY(q))
                    ADD(from, to + 1, QUEEN, F_CAPTURE);
            } else {
                q = sq[to - 1];
                if (ENEMY(q))
                    ADD(from, to - 1, 0, F_CAPTURE);
                q = sq[to + 1];
                if (ENEMY(q))
                    ADD(from, to + 1, 0, F_CAPTURE);
                if (ep != NO_SQ && (to - 1 == ep || to + 1 == ep))
                    ADD(from, ep, 0, F_CAPTURE | F_EP);
            }
            break;
        case KNIGHT:
            for (j = 0; j < 8; j++) {
                to = from + knight_steps[j];
                if (ENEMY(sq[to]))
                    ADD(from, to, 0, F_CAPTURE);
            }
            break;
        case KING:
            for (j = 0; j < 8; j++) {
                to = from + king_steps[j];
                if (ENEMY(sq[to]))
                    ADD(from, to, 0, F_CAPTURE);
            }
            break;
        default:                            /* bishop, rook, queen */
            {
                const int *steps = slider_steps[KIND(sq[from])];
                int nsteps = KIND(sq[from]) == QUEEN ? 8 : 4;
                for (j = 0; j < nsteps; j++) {
                    int d = steps[j];
                    for (to = from + d; (q = sq[to]) == EMPTY; to += d)
                        ;
                    if (ENEMY(q))
                        ADD(from, to, 0, F_CAPTURE);
                }
            }
            break;
        }
    }
#undef ENEMY
    return n;
}

/*
 * On the NeXT the capture generator is the hand-written 68040 routine of engine/m68k/gencap.s
 * (generated by m68k/gen/gen_asm68k.py), with the C above as its specification:
 * verify_tree() compares it with generate()'s tactical mode at every node, as it did the C.
 * The routine assumes Board offsets (m68k/layout.h) that asm68k_layout_ok() checks.
 */
#ifdef ASM68K_GENCAP
int gen_captures_68k(const Board *b, u32 *moves);
#define gen_captures gen_captures_68k
#else
#define gen_captures gen_captures_c
#endif
#ifdef ASM68K_ANY
#include <stddef.h>
#include "m68k/layout.h"
int asm68k_layout_ok(void)
{
    return offsetof(Board, squares) + 4 * SQ_MARGIN == ASM_B_SQ && offsetof(Board, side) == ASM_B_SIDE
        && offsetof(Board, ep) == ASM_B_EP && offsetof(Board, plist) == ASM_B_PLIST
        && offsetof(Board, pcount) == ASM_B_PCOUNT && offsetof(Board, count) == ASM_B_COUNT
        && offsetof(Board, castle) == ASM_B_CASTLE && offsetof(Board, fifty) == ASM_B_FIFTY
        && offsetof(Board, fullmove) == ASM_B_FULLMOVE && offsetof(Board, king) == ASM_B_KING
        && offsetof(Board, pidx) == ASM_B_PIDX && offsetof(Board, key_lo) == ASM_B_KEY
        && offsetof(Board, key_hi) == ASM_B_KEY + 4 && offsetof(Board, psq_mg) == ASM_B_PSQ
        && offsetof(Board, psq_eg) == ASM_B_PSQ + 4 && offsetof(Board, phase) == ASM_B_PHASE
        && offsetof(Board, pkey_lo) == ASM_B_PKEY && offsetof(Board, pkey_hi) == ASM_B_PKEY + 4
        && offsetof(Board, rook_files) == ASM_B_ROOKF && offsetof(Board, ply) == ASM_B_PLY
        && offsetof(Board, hist) == ASM_B_HIST && sizeof(Undo) == ASM_UNDO_SIZE
        && offsetof(Undo, rook_files) == 52 && offsetof(Undo, key_lo) == 24
        && sizeof(PieceSquare) == 16 && sizeof(int) == 4
        && offsetof(CheckInfo, checkers) == ASM_CI_CHECKERS && offsetof(CheckInfo, checker) == ASM_CI_CHECKER
        && offsetof(CheckInfo, npins) == ASM_CI_NPINS && offsetof(CheckInfo, pin_sq) == ASM_CI_PIN_SQ
        && offsetof(CheckInfo, pin_dir) == ASM_CI_PIN_DIR && sizeof(CheckInfo) == ASM_CI_SIZE;
}
#else
int asm68k_layout_ok(void)
{
    return 1;
}
#endif

int gen_pseudo_tactical(const Board *b, const CheckInfo *ci, u32 *moves)
{
    (void)ci;                   /* read by generate() for castling only */
    return gen_captures(b, moves);
}

/* The tactical moves, pseudo-legal, without the check information (the quiescence's list). */
int gen_pseudo_captures(const Board *b, u32 *moves)
{
    return gen_captures(b, moves);
}

/* generate()'s own tactical mode, for verify_tree()'s comparison with gen_captures(). */
int gen_pseudo_tactical_reference(const Board *b, u32 *moves)
{
    return generate(b, (const CheckInfo *)0, moves, 1);
}

/*
 * The eight squares round a king, all at once (25 Dec 2026).
 *
 * In an end game most calls of attacked() come from the king's own moves: three or four targets a list, each looked at along
 * eight lines, while the enemy has only a few men. king_reach[] turns the question round: for a man of a kind it holds, by
 * the man's place relative to the king, which of the eight squares the man would attack on an empty board, bit i for the
 * square at near_steps[i]. Most entries are 0. A pawn, knight or king settles its squares with that one look; a line piece
 * is followed from each such square, which is not yet known to be attacked, back to the piece. The king is lifted, so that a
 * line reaches the square behind it.
 */
static const int near_steps[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };
unsigned char king_reach[7][239];                /* 0 Black's pawn, 1 White's, then by kind; [s - king + 119] */
#define NEAR_ROW(p) (king_reach[KIND(p) == PAWN ? COLOUR(p) == WHITE : KIND(p)])

void init_king_reach(void)
{
    int i, j, place;
    memset(king_reach, 0, sizeof king_reach);
    for (place = -119; place <= 119; place++)
        for (i = 0; i < 8; i++) {
            int d = near_steps[i] - place, bit = 1 << i, a = d < 0 ? -d : d, line;     /* from the man to the square */
            if (a == 15 || a == 17)
                king_reach[d > 0][place + 119] |= bit;
            if (a == 14 || a == 18 || a == 31 || a == 33)
                king_reach[KNIGHT][place + 119] |= bit;
            for (j = 0; j < 8; j++)
                if (d == near_steps[j])
                    king_reach[KING][place + 119] |= bit;
            line = a <= 119 ? dir_between[d + 119] : 0;
            if (line) {
                king_reach[line == 1 || line == -1 || line == 16 || line == -16 ? ROOK : BISHOP][place + 119] |= bit;
                king_reach[QUEEN][place + 119] |= bit;
            }
        }
}

/* Bit i: the enemy attacks the square at near_steps[i] from the king of the side to move. */
static int near_king_attacked(Board *b)
{
    int *sq = SQUARES(b);
    int us = b->side, king = b->king[us], i, set = 0;
    const int *list = b->plist[us ^ 1], *end = list + b->pcount[us ^ 1];
    sq[king] = EMPTY;
    for (; list < end; list++) {
        int s = *list, p = sq[s], bits = NEAR_ROW(p)[s - king + 119];
        if (KIND(p) < BISHOP || KIND(p) > QUEEN) {
            set |= bits;
            continue;
        }
        bits &= ~set;
        for (i = 0; bits; i++, bits >>= 1)
            if (bits & 1) {
                int t = king + near_steps[i], d = dir_between[s - t + 119];
                do
                    t += d;
                while (sq[t] == EMPTY);
                if (t == s)
                    set |= 1 << i;
            }
    }
    sq[king] = MAKE_PIECE(us, KING);
    return set;
}

/* The bit of a king's step d, or 0 for castling. */
static int near_bit(int d)
{
    static const unsigned char bit[35] = {
        128, 8, 32, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, 4, 64
    };
    return bit[d + 17];
}

int legal_by_make(Board *b, u32 m)
{
    int us = b->side, ok;
    make_move(b, m);
    ok = !attacked(b, b->king[us], us ^ 1);
    unmake_move(b);
    return ok;
}

int legal(Board *b, const CheckInfo *ci, u32 m)
{
    int us = b->side;
    int k = b->king[us];
    int from = M_FROM(m), to = M_TO(m);
    int i, ok;

    if (from == k) {
        SQUARES(b)[k] = EMPTY;
        ok = !attacked(b, to, us ^ 1);
        SQUARES(b)[k] = MAKE_PIECE(us, KING);
        return ok;
    }
    if (ci->checkers >= 2)
        return 0;                           /* double check: only the king may move */
    if (M_FLAGS(m) & F_EP)
        return legal_by_make(b, m);         /* two pawns leave the rank: rare, made and tested */
    if (ci->checkers) {
        /* Single check: the move must take the checker or stand between it and the king
         * (on a slider's line; a contact check can only be taken). */
        int c = ci->checker;
        if (to != c) {
            int d = dir_between[c - k + 119];
            if (d == 0 || dir_between[to - k + 119] != d || dir_between[c - to + 119] != d)
                return 0;
        }
    }
    for (i = 0; i < ci->npins; i++)
        if (ci->pin_sq[i] == from)
            return dir_between[to - k + 119] == ci->pin_dir[i];
    return 1;
}

/*
 * legal() for a side that is not in check, without a CheckInfo (15 Dec 2026).
 * The quiescence search tests a move just before it searches it, and usually searches only one
 * or two before a cut-off; check_info() looked at every enemy slider first. Here only the moving
 * piece is examined: it is pinned exactly when it stands on a line from its king with nothing
 * between them, and the first piece beyond it on that line is an enemy slider that moves along
 * the line. That is check_info()'s pin (one own piece between king and slider) seen from the
 * other end, so the answer is legal()'s. King moves and en passant are tested as legal() does.
 * perft's verify_tree() compares the two on every pseudo-legal move of its trees when the side
 * to move is not in check. It cuts work, so its gain does not hang on the cache model.
 */
int legal_not_in_check_c(Board *b, u32 m)
{
    const int *sq = SQUARES(b);
    int us = b->side, k = b->king[us], from = M_FROM(m), to = M_TO(m), d, t, p, kind;

    if (from == k) {
        int ok;
        SQUARES(b)[k] = EMPTY;
        ok = !attacked(b, to, us ^ 1);
        SQUARES(b)[k] = MAKE_PIECE(us, KING);
        return ok;
    }
    if (M_FLAGS(m) & F_EP)
        return legal_by_make(b, m);
    d = dir_between[from - k + 119];        /* unit step from the king towards 'from', or 0 */
    if (d == 0 || dir_between[to - k + 119] == d)
        return 1;                           /* not on a line from the king, or staying on it */
    for (t = k + d; t != from; t += d)
        if (sq[t] != EMPTY)
            return 1;                       /* something between: no pin through 'from' */
    for (t = from + d; (p = sq[t]) == EMPTY; t += d)
        ;
    if (COLOUR(p) != (us ^ 1))              /* own piece, or the margin (colour 2) */
        return 1;
    kind = KIND(p);
    if (kind == QUEEN)
        return 0;
    return kind != ((d == 15 || d == -15 || d == 17 || d == -17) ? BISHOP : ROOK);
}

int gen_legal(Board *b, u32 *moves)
{
    CheckInfo ci;
    check_info(b, &ci);
    return gen_legal_ci(b, &ci, moves);
}

/*
 * legal() for the king's moves m[0], m[1], ... of one list. *near is NEAR_UNKNOWN before the first. The pass over the
 * enemy's men is made where it pays: at most NEAR_MEN of them, and a second king move behind this one.
 */
#ifndef NEAR_MEN
#define NEAR_MEN 8
#endif
#define NEAR_UNKNOWN (-1)
static int king_move_legal(Board *b, const CheckInfo *ci, const u32 *m, int left, int *near)
{
    int us = b->side, king = b->king[us], bit = near_bit(M_TO(*m) - king), ok;
    if (*near == NEAR_UNKNOWN && b->pcount[us ^ 1] <= NEAR_MEN && left > 1 && M_FROM(m[1]) == king)
        *near = near_king_attacked(b);
    if (*near == NEAR_UNKNOWN || !bit)
        return legal(b, ci, *m);
    ok = !(*near & bit);
#ifdef NEAR_KING_CHECK
    if (ok != legal(b, ci, *m))
        abort();
#endif
    return ok;
}

/*
 * The legal moves among n pseudo-legal ones of a side in check (15 Dec 2026).
 * Profile A5 had legal() at 211 c/n, most of it in the single-check test of evasion lists, where
 * nearly every move fails and the call cost more than the test. In single check that test is
 * done here, as legal() does it and in its order: king moves and en passant still go to legal();
 * any other move must take the checker or step between it and the king, and a pinned piece
 * must stay on its pin line. Double check: only king moves can be legal, and legal() decides.
 */
static int legal_in_check(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves)
{
    int i, j, k = 0, near = NEAR_UNKNOWN;
    int king = b->king[b->side], c = ci->checker, npins = ci->npins;
    int d = dir_between[c - king + 119];

    if (ci->checkers >= 2) {
        for (i = 0; i < n; i++)
            if (M_FROM(pseudo[i]) == king && king_move_legal(b, ci, pseudo + i, n - i, &near))
                moves[k++] = pseudo[i];
        return k;
    }
    for (i = 0; i < n; i++) {
        u32 m = pseudo[i];
        int from = M_FROM(m), to = M_TO(m);
        if (from == king || (M_FLAGS(m) & F_EP)) {
            if (from == king ? king_move_legal(b, ci, pseudo + i, n - i, &near) : legal(b, ci, m))
                moves[k++] = m;
            continue;
        }
        if (to != c && (d == 0 || dir_between[to - king + 119] != d || dir_between[c - to + 119] != d))
            continue;
        for (j = 0; j < npins; j++)
            if (ci->pin_sq[j] == from)
                break;
        if (j < npins && dir_between[to - king + 119] != ci->pin_dir[j])
            continue;
        moves[k++] = m;
    }
    return k;
}

/*
 * The legal moves among n pseudo-legal ones, for the node's CheckInfo: the filter of
 * gen_legal_ci() and gen_tactical_ci(), one body since 17 Dec 2026 (it was written out in both).
 */
int legal_filter_c(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves)
{
    int i, k = 0, near = NEAR_UNKNOWN;

    if (ci->checkers == 0) {
        /* The common case, decided here without a call: not in check, so only king moves,
         * en passant and the moves of pinned pieces (rarely more than one) need a test. */
        int king = b->king[b->side], npins = ci->npins;
        const int *pin_sq = ci->pin_sq;     /* in registers: the stores to moves[] would make
                                             * gcc 2.7 reload them through ci */
        for (i = 0; i < n; i++) {
            u32 m = pseudo[i];
            int from = M_FROM(m), test = from == king || (M_FLAGS(m) & F_EP), j;
            for (j = 0; j < npins && !test; j++)
                test = pin_sq[j] == from;
            if (!test || (from == king ? king_move_legal(b, ci, pseudo + i, n - i, &near) : legal(b, ci, m)))
                moves[k++] = m;
        }
        return k;
    }
    return legal_in_check(b, ci, pseudo, n, moves);
}

/*
 * gen_legal() and gen_tactical() with the node's CheckInfo supplied by the caller (15 Dec
 * 2026): the search's move picker computes it once per node and used to have both generators
 * compute it again, for the same board.
 */
int gen_legal_ci(Board *b, const CheckInfo *ci, u32 *moves)
{
    u32 pseudo[MAX_MOVES];
    int n;
#ifdef EVASIONS68K
    if (ci->checkers) {             /* its list at once, but for the few positions that it leaves to the lines below */
        n = gen_evasions_68k(b, ci, moves);
#ifdef ASM68K_CHECK
        if (n >= 0) {
            u32 ref[MAX_MOVES];
            int i, k = legal_filter(b, ci, pseudo, gen_pseudo(b, ci, pseudo), ref);
            for (i = 0; i < n && i < k && ref[i] == moves[i]; i++) ;
            if (i != n || n != k) {
                char fen[100];
                get_fen(b, fen);
                fprintf(stderr, "gen_evasions: 68k %d moves, C %d, first difference at %d (%lx, C %lx), %s\n",
                        n, k, i, (unsigned long)moves[i], (unsigned long)ref[i], fen);
                abort();
            }
        }
#endif
        if (n >= 0)
            return n;
    }
#endif
    n = gen_pseudo(b, ci, pseudo);
    return legal_filter(b, ci, pseudo, n, moves);
}

int gen_tactical(Board *b, u32 *moves)
{
    CheckInfo ci;
    check_info(b, &ci);
    return gen_tactical_ci(b, &ci, moves);
}

int gen_tactical_ci(Board *b, const CheckInfo *ci, u32 *moves)
{
    u32 pseudo[MAX_MOVES];
    int n = gen_pseudo_tactical(b, ci, pseudo);
    return legal_filter(b, ci, pseudo, n, moves);
}

u32 parse_uci_move(Board *b, const char *s)
{
    u32 moves[MAX_MOVES];
    char name[6];
    int i, n = gen_legal(b, moves);
    for (i = 0; i < n; i++) {
        move_to_uci(moves[i], name);
        if (strncmp(name, s, strlen(name)) == 0 && (s[strlen(name)] == 0 || s[strlen(name)] == ' '
                                                   || s[strlen(name)] == '\n' || s[strlen(name)] == '\r'))
            return moves[i];
    }
    return 0;
}

/*
 * Does the legal move m check the opponent? Answered from the board as it stands, without
 * making the move: the moved piece (or the promoted one) attacks the king from 'to', or it
 * leaves a line from one of our sliders to the king (a discovered check). Castling and en
 * passant, which move or remove a second piece, are rare enough to be made and tested.
 * The search asks this for every move before deciding whether to prune it, so it must be
 * cheap; perft's verify mode checks it against make-and-test on every move of the tree.
 */
int gives_check_c(Board *b, u32 m)
{
    int from = M_FROM(m), to = M_TO(m), us = b->side, ksq = b->king[us ^ 1];
    int kind = M_PROMO(m) ? M_PROMO(m) : KIND(SQUARES(b)[from]);
    int d, t, p, diff;

    if (M_FLAGS(m) & (F_CASTLE | F_EP)) {
        int r;
        make_move(b, m);
        r = in_check(b);
        unmake_move(b);
        return r;
    }
    /* Direct check. */
    diff = ksq - to;
    switch (kind) {
    case PAWN:
        if (us == WHITE ? (diff == 15 || diff == 17) : (diff == -15 || diff == -17))
            return 1;
        break;
    case KNIGHT:
        if (diff == 33 || diff == 31 || diff == 18 || diff == 14
            || diff == -14 || diff == -18 || diff == -31 || diff == -33)
            return 1;
        break;
    case BISHOP: case ROOK: case QUEEN:
        d = dir_between[diff + 119];
        if (d) {
            int diagonal = (d == 15 || d == -15 || d == 17 || d == -17);
            if (kind == QUEEN || (kind == BISHOP) == diagonal) {
                for (t = to + d; t != ksq; t += d)
                    if (SQUARES(b)[t] != EMPTY && t != from)
                        break;
                if (t == ksq)
                    return 1;
            }
        }
        break;
    default:
        break;
    }
    /* Discovered check: 'from' on a line to the king, left by the move, with nothing between
     * it and the king and one of our sliders of the line's kind behind it. */
    d = dir_between[ksq - from + 119];
    if (d == 0 || dir_between[ksq - to + 119] == d)
        return 0;
    for (t = from + d; t != ksq; t += d)
        if (SQUARES(b)[t] != EMPTY)
            return 0;
    for (t = from - d; ; t -= d)
        if ((p = SQUARES(b)[t]) != EMPTY) {
            int k = KIND(p), diagonal = (d == 15 || d == -15 || d == 17 || d == -17);
            return COLOUR(p) == us && (k == QUEEN || k == (diagonal ? BISHOP : ROOK));
        }
    return 0;
}

#if defined(ASM68K_CHECK) && defined(ASM68K_GIVESCHECK)
#include <stdio.h>
#include <stdlib.h>
int gives_check_68k(Board *b, u32 m);

/* The 68040 gives_check and the C side by side on every call. */
int gives_check(Board *b, u32 m)
{
    int a = gives_check_68k(b, m), c = gives_check_c(b, m);
    if (a != c) {
        char fen[100], mv[6];
        get_fen(b, fen);
        move_to_uci(m, mv);
        fprintf(stderr, "gives_check: 68k %d, C %d, %s %s\n", a, c, mv, fen);
        abort();
    }
    return a;
}
#endif

/*
 * check_info(), legal_not_in_check() and legal_filter() from m68k/checkinfo.s, legalnic.s and
 * legalfilt.s (17 Dec 2026; 68000 instructions in both sets), each with ASM68K_CHECK run beside
 * its C on every call: the CheckInfo field for field ('checker' when there is a checker), the
 * answer, the list of legal moves.
 */
#if defined(ASM68K_CHECK) && (defined(ASM68K_CHECKINFO) || defined(ASM68K_LEGALNIC) || defined(ASM68K_LEGALFILT))
#include <stdio.h>
#include <stdlib.h>
static void asm68k_differs(const char *what, const Board *b, u32 m, int a, int c)
{
    char fen[100], mv[6];
    get_fen(b, fen);
    move_to_uci(m, mv);
    fprintf(stderr, "%s: 68k %d, C %d, %s %s\n", what, a, c, m ? mv : "-", fen);
    abort();
}
#endif
#if defined(ASM68K_CHECK) && defined(ASM68K_CHECKINFO)
void check_info(const Board *b, CheckInfo *ci)
{
    CheckInfo c;
    int i;
    check_info_c(b, &c);
    check_info_68k(b, ci);
    if (ci->checkers != c.checkers || ci->npins != c.npins)
        asm68k_differs("check_info (checkers, pins)", b, 0, ci->checkers * 16 + ci->npins,
                       c.checkers * 16 + c.npins);
    if (c.checkers && ci->checker != c.checker)
        asm68k_differs("check_info (checker)", b, 0, ci->checker, c.checker);
    for (i = 0; i < c.npins; i++)
        if (ci->pin_sq[i] != c.pin_sq[i] || ci->pin_dir[i] != c.pin_dir[i])
            asm68k_differs("check_info (pin)", b, 0, ci->pin_sq[i] * 256 + ci->pin_dir[i],
                           c.pin_sq[i] * 256 + c.pin_dir[i]);
}
#endif
#if defined(ASM68K_CHECK) && defined(ASM68K_LEGALFILT)
int legal_filter(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves)
{
    u32 c[MAX_MOVES];
    int i, king = b->king[b->side], ka, kc;
    ka = legal_filter_68k(b, ci, pseudo, n, moves);
    if (SQUARES(b)[king] != MAKE_PIECE(b->side, KING))      /* lifted, and put back: asked before the C, which does it too */
        asm68k_differs("legal_filter (the king is not back)", b, 0, SQUARES(b)[king], MAKE_PIECE(b->side, KING));
    kc = legal_filter_c(b, ci, pseudo, n, c);
    if (ka != kc)
        asm68k_differs("legal_filter (count)", b, 0, ka, kc);
    for (i = 0; i < kc; i++)
        if (moves[i] != c[i])
            asm68k_differs("legal_filter (move)", b, c[i], (int)moves[i], (int)c[i]);
    return ka;
}
#endif
#if defined(ASM68K_CHECK) && defined(ASM68K_PSEUDOLEG)
int pseudo_legal(const Board *b, const CheckInfo *ci, u32 m)
{
    int a = pseudo_legal_68k(b, ci, m), c = pseudo_legal_c(b, ci, m);
    if (a != c)
        asm68k_differs("pseudo_legal", b, m, a, c);
    return a;
}
#endif
#if defined(ASM68K_CHECK) && defined(ASM68K_LEGALNIC)
int legal_not_in_check(Board *b, u32 m)
{
    int a = legal_not_in_check_68k(b, m), c = legal_not_in_check_c(b, m);
    if (a != c)
        asm68k_differs("legal_not_in_check", b, m, a, c);
    return a;
}
#endif
