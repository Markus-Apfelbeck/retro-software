/*
 * movegen.c -- Karl, the engine core: pseudo-legal generation plus a legality filter.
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
#include "movegen.h"

static const int knight_steps[8] = { 33, 31, 18, 14, -14, -18, -31, -33 };
static const int king_steps[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };
static const int bishop_steps[4] = { 15, 17, -15, -17 };
static const int rook_steps[4] = { 1, -1, 16, -16 };
static const int *const slider_steps[7] = { 0, 0, 0, bishop_steps, rook_steps, king_steps, 0 };

void check_info_c(const Board *b, CheckInfo *ci)
{
    int us = b->side, them = us ^ 1;
    int k = b->king[us];
    int i, t, own;
    const int *sq = SQUARES(b);

    ci->checkers = 0;
    ci->npins = 0;

    /*
     * Checks and pins, from the enemy pieces' side: one that would attack the king on an empty board gives check if
     * nothing stands between, and pins the piece between if that is the only one and ours. A slider behind another
     * piece of its own or behind two pieces does neither. Most pieces do not reach the king's square, which one table
     * read tells. The order of checks and pins in CheckInfo carries no meaning, and 'checker' is read only when there
     * is exactly one.
     */
    for (i = 0; i < b->pcount[them]; i++) {
        int s = b->plist[them][i], d, between;
        if (!((reach[k - s + 119] >> sq[s]) & 1))
            continue;
        d = dir_between[s - k + 119];       /* unit step from the king towards s, or 0 */
        if (d == 0) {                       /* a knight */
            ci->checkers++;
            ci->checker = s;
            continue;
        }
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
 * piece moves.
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

#ifdef KARL_ASM_MOVES
int KARL_P6CALL generate_p6(const Board *b, u32 *moves);    /* generate_c(), not tactical, before castling */
#endif

/*
 * Would the full generator produce m in this position? For moves that come from elsewhere:
 * the table move (another position may share the slot) and the killer and countermove (found
 * in sibling positions). It answers exactly as membership in gen_pseudo's list would, which
 * the tree self-test checks (perft.c); legal() still has to follow.
 */
int pseudo_legal(const Board *b, const CheckInfo *ci, u32 m)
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

#if defined(KARL_ASM_CHECK) && (defined(KARL_ASM_MOVES))
#include <stdio.h>
#include <stdlib.h>
#include <stddef.h>

/* The check builds (asm.h): the same moves in the same order, or stop. */
static void same_moves(const Board *b, const char *routine, const u32 *p6, int n6, const u32 *c, int nc)
{
    char fen[100];
    int i;
    for (i = 0; i < n6 && i < nc && p6[i] == c[i]; i++)
        ;
    if (i == n6 && i == nc)
        return;
    get_fen(b, fen);
    fprintf(stderr, "%s: %d moves, C %d, first difference at %d, %s\n", routine, n6, nc, i, fen);
    abort();
}
#endif

int gen_pseudo(const Board *b, const CheckInfo *ci, u32 *moves)
{
#ifdef KARL_ASM_MOVES
    int n = generate_p6(b, moves);
#ifdef KARL_ASM_CHECK
    static CheckInfo no_castling = { 1, 0, 0, { 0 }, { 0 } };   /* a side in check does not castle */
    u32 c[MAX_MOVES];
    same_moves(b, "generate", moves, n, c, generate_c(b, &no_castling, c, 0));
#endif
    return castling(b, ci, moves, n);
#else
    return generate_c(b, ci, moves, 0);
#endif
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
#if !defined(KARL_ASM_MOVES) || defined(KARL_ASM_CHECK)
static int gen_captures_c(const Board *b, u32 *moves)
{
    const int *sq = SQUARES(b);
    int us = b->side, n = 0, j, kind, from, to, q;
    int fwd = us == WHITE ? 16 : -16;
    int last_rank = us == WHITE ? 7 : 0;
    unsigned enemy_base = (unsigned)MAKE_PIECE(us ^ 1, PAWN);  /* them*8 + 1 */
    int ep = b->ep;
    u32 set;

#define ENEMY(q) ((unsigned)(q) - enemy_base < 6u)
    FOR_EACH_PIECE(b, us, MAKE_PIECE(us, PAWN), set, from) {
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
    }
    FOR_EACH_PIECE(b, us, MAKE_PIECE(us, KNIGHT), set, from)
        for (j = 0; j < 8; j++) {
            to = from + knight_steps[j];
            if (ENEMY(sq[to]))
                ADD(from, to, 0, F_CAPTURE);
        }
    for (kind = BISHOP; kind <= QUEEN; kind++)
        FOR_EACH_PIECE(b, us, MAKE_PIECE(us, kind), set, from) {
            const int *steps = slider_steps[kind];
            int nsteps = kind == QUEEN ? 8 : 4;
            for (j = 0; j < nsteps; j++) {
                int d = steps[j];
                for (to = from + d; (q = sq[to]) == EMPTY; to += d)
                    ;
                if (ENEMY(q))
                    ADD(from, to, 0, F_CAPTURE);
            }
        }
    from = b->king[us];
    for (j = 0; j < 8; j++) {
        to = from + king_steps[j];
        if (ENEMY(sq[to]))
            ADD(from, to, 0, F_CAPTURE);
    }
#undef ENEMY
    return n;
}

#endif

#if defined(KARL_ASM_MOVES)
int KARL_P6CALL gen_captures_p6(const Board *b, u32 *moves);
#endif
#if defined(KARL_ASM_MOVES) && defined(KARL_ASM_CHECK)
static int gen_captures(const Board *b, u32 *moves)
{
    u32 c[MAX_MOVES];
    int n = gen_captures_p6(b, moves);
    same_moves(b, "gen_captures", moves, n, c, gen_captures_c(b, c));
    return n;
}
#elif defined(KARL_ASM_MOVES)
#define gen_captures gen_captures_p6
#else
#define gen_captures gen_captures_c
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
    return generate_c(b, (const CheckInfo *)0, moves, 1);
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

#if defined(KARL_ASM_LEGAL) && defined(KARL_ASM_CHECK)
/* Everything but pidx[]: making a move, as both do for en passant, leaves a slot's number on a square now empty. */
int legal_not_in_check(Board *b, u32 m)
{
    static Board before;
    int c, p6;
    memcpy(&before, b, offsetof(Board, hist));
    p6 = legal_not_in_check_p6(b, m);
    if (memcmp(&before, b, offsetof(Board, pidx)) != 0
        || memcmp(&before.castle, &b->castle, offsetof(Board, hist) - offsetof(Board, castle)) != 0) {
        fprintf(stderr, "legal_not_in_check: move %lx changed the board\n", (unsigned long)m);
        abort();
    }
    c = legal_not_in_check_c(b, m);
    if (c != p6) {
        fprintf(stderr, "legal_not_in_check: move %lx: %d, the C %d\n", (unsigned long)m, p6, c);
        abort();
    }
    return p6;
}
#endif

int gen_legal(Board *b, u32 *moves)
{
    CheckInfo ci;
    check_info(b, &ci);
    return gen_legal_ci(b, &ci, moves);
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
    int i, j, k = 0;
    int king = b->king[b->side], c = ci->checker, npins = ci->npins;
    int d = dir_between[c - king + 119];

    if (ci->checkers >= 2) {
        for (i = 0; i < n; i++)
            if (M_FROM(pseudo[i]) == king && legal(b, ci, pseudo[i]))
                moves[k++] = pseudo[i];
        return k;
    }
    for (i = 0; i < n; i++) {
        u32 m = pseudo[i];
        int from = M_FROM(m), to = M_TO(m);
        if (from == king || (M_FLAGS(m) & F_EP)) {
            if (legal(b, ci, m))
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
    int i, k = 0;

    if (ci->checkers == 0) {
        /* The common case, decided here without a call: not in check, so only king moves,
         * en passant and the moves of pinned pieces (rarely more than one) need a test. */
        int king = b->king[b->side], npins = ci->npins;
        const int *pin_sq = ci->pin_sq;     /* in a register: the stores to moves[] could change ci */
        for (i = 0; i < n; i++) {
            u32 m = pseudo[i];
            int from = M_FROM(m), test = from == king || (M_FLAGS(m) & F_EP), j;
            for (j = 0; j < npins && !test; j++)
                test = pin_sq[j] == from;
            if (!test || legal(b, ci, m))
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
    int n = gen_pseudo(b, ci, pseudo);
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
    const int *sq = SQUARES(b);
    int from = M_FROM(m), to = M_TO(m), us = b->side, ksq = b->king[us ^ 1];
    int piece = M_PROMO(m) ? MAKE_PIECE(us, M_PROMO(m)) : sq[from];
    int d, t, p;

    if (M_FLAGS(m) & (F_CASTLE | F_EP)) {
        int r;
        make_move(b, m);
        r = in_check(b);
        unmake_move(b);
        return r;
    }
    /* Direct check: the piece reaches the king from 'to', and nothing but the piece itself stood between. */
    if ((reach[ksq - to + 119] >> piece) & 1) {
        d = dir_between[ksq - to + 119];
        if (d == 0)
            return 1;                       /* a knight */
        for (t = to + d; t != ksq && (sq[t] == EMPTY || t == from); t += d)
            ;
        if (t == ksq)
            return 1;
    }
    /* Discovered check: 'from' on a line to the king, left by the move, with nothing between
     * it and the king and one of our sliders of the line's kind behind it. */
    d = dir_between[ksq - from + 119];
    if (d == 0 || dir_between[ksq - to + 119] == d)
        return 0;
    for (t = from + d; t != ksq; t += d)
        if (sq[t] != EMPTY)
            return 0;
    for (t = from - d; (p = sq[t]) == EMPTY; t -= d)
        ;
    /* two steps along the line: only a slider of that kind reaches so far (and the margin is no piece) */
    return (int)((reach[2 * d + 119] >> p) & 1) && COLOUR(p) == us;
}

#if defined(KARL_ASM_CHECKS)
#include <stddef.h>
#include "p6/layout.h"
KARL_LAYOUT(CheckInfo, checkers, CI_CHECKERS);
KARL_LAYOUT(CheckInfo, checker, CI_CHECKER);
KARL_LAYOUT(CheckInfo, npins, CI_NPINS);
KARL_LAYOUT(CheckInfo, pin_sq, CI_PIN_SQ);
KARL_LAYOUT(CheckInfo, pin_dir, CI_PIN_DIR);
#endif

#if defined(KARL_ASM_CHECKS) && defined(KARL_ASM_CHECK)
/* The routines of p6/checks.S beside their C. */
static void stop_different(const Board *b, const char *routine, u32 m, int p6, int c)
{
    char fen[100], move[6];
    get_fen(b, fen);
    move_to_uci(m, move);
    fprintf(stderr, "%s: %d, C %d, move %s, %s\n", routine, p6, c, m ? move : "none", fen);
    abort();
}

void check_info(const Board *b, CheckInfo *ci)
{
    CheckInfo c;
    int i, same;
    check_info_c(b, &c);
    check_info_p6(b, ci);
    same = c.checkers == ci->checkers && c.npins == ci->npins && (c.checkers == 0 || c.checker == ci->checker);
    for (i = 0; same && i < c.npins; i++)
        same = c.pin_sq[i] == ci->pin_sq[i] && c.pin_dir[i] == ci->pin_dir[i];
    if (!same)
        stop_different(b, "check_info", 0, ci->checkers * 100 + ci->npins, c.checkers * 100 + c.npins);
}

int gives_check(Board *b, u32 m)
{
    int c = gives_check_c(b, m), p6 = gives_check_p6(b, m);
    if (!p6 != !c)
        stop_different(b, "gives_check", m, p6, c);
    return p6;
}

int legal_filter(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves)
{
    u32 cm[MAX_MOVES], pm[MAX_MOVES];
    int c = legal_filter_c(b, ci, pseudo, n, cm), p6 = legal_filter_p6(b, ci, pseudo, n, pm), i;
    for (i = 0; i < c && p6 == c; i++)
        if (cm[i] != pm[i])
            stop_different(b, "legal_filter", pm[i], i, i);
    if (p6 != c)
        stop_different(b, "legal_filter", 0, p6, c);
    memcpy(moves, pm, (size_t)p6 * sizeof pm[0]);
    return p6;
}
#endif
