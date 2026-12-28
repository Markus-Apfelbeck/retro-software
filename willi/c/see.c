/*
 * see.c -- Willi: static exchange evaluation and the cheap threat tests built on it.
 *
 * SEE is the swap algorithm: both sides capture on one square with their least valuable
 * attacker, in turn, and either side may stop; the result is the material balance of the
 * best stopping point for the side that starts.[^see] The attackers are found by scanning
 * outwards from the square on the real board, from which every piece that has already
 * captured is lifted; lifting it uncovers the slider behind it (an x-ray) with no extra
 * code. Pins and checks are ignored, as usual: SEE orders and prunes, it does not prove.
 *
 * [^see]: The swap-off is described for example in D. Levy and M. Newborn, How Computers
 * Play Chess (New York, 1991), and is standard in the chess programming literature.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "see.h"

const int piece_value[8] = { 0, 100, 320, 330, 500, 900, 20000, 0 };

static const int knight_steps[8] = { 33, 31, 18, 14, -14, -18, -31, -33 };
static const int king_steps[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };

/*
 * The square of side by's least valuable piece attacking s, or NO_SQ. Order of the scan:
 * pawn, knight, then the rays in king_steps order for bishops, rooks and queens, then the
 * king. Among equal values the first ray wins; a bishop is the least a ray can hold, so the
 * first one ends the scan. Rays of a kind the side has no piece for are not walked (the
 * counts are the board's, so a piece lifted by see() is still counted: that only costs a
 * walk). The king is looked for last: it is chosen only when no slider attacks, and on a
 * ray it blocks what stands behind it, as the walk's first-piece rule already says.
 */
int least_attacker(const Board *b, int s, int by)
{
    const int *sq = SQUARES(b);
    int i, t, p, best = NO_SQ, bestv = 99;
    int pawn = MAKE_PIECE(by, PAWN);
    int queens = b->count[MAKE_PIECE(by, QUEEN)];
    int diagonals = queens + b->count[MAKE_PIECE(by, BISHOP)];
    int lines = queens + b->count[MAKE_PIECE(by, ROOK)];

    if (by == WHITE) {
        t = s - 15; if (sq[t] == pawn) return t;
        t = s - 17; if (sq[t] == pawn) return t;
    } else {
        t = s + 15; if (sq[t] == pawn) return t;
        t = s + 17; if (sq[t] == pawn) return t;
    }
    p = MAKE_PIECE(by, KNIGHT);
    if (b->count[p])
        for (i = 0; i < 8; i++) {
            t = s + knight_steps[i];
            if (sq[t] == p)
                return t;
        }
    for (i = 0; i < 8; i++) {
        int d = king_steps[i];
        int diagonal = i >= 4;              /* king_steps: four lines, then four diagonals */
        if (!(diagonal ? diagonals : lines))
            continue;
        for (t = s + d; ; t += d) {
            p = sq[t];
            if (p == EMPTY)
                continue;
            if (COLOUR(p) == by) {
                int k = KIND(p);
                if (diagonal && k == BISHOP)
                    return t;
                if ((k == QUEEN ? 5 : !diagonal && k == ROOK ? 4 : 99) < bestv) {
                    bestv = k == QUEEN ? 5 : 4;
                    best = t;
                }
            }
            break;
        }
    }
    if (best != NO_SQ)
        return best;
    p = MAKE_PIECE(by, KING);
    for (i = 0; i < 8; i++) {
        t = s + king_steps[i];
        if (sq[t] == p)
            return t;
    }
    return NO_SQ;
}

/*
 * The exchange's memory of the eight rays through its square (15 Dec 2026).
 * see() used to call least_attacker() afresh for every capture of the sequence, and each call
 * walked every ray it needed from the target square outwards again. During an exchange pieces
 * are only lifted, never put down, so the squares between the target and a ray's first piece
 * stay empty: the first piece of a ray changes only when that piece itself is lifted, and the
 * next one lies beyond it. A ray is therefore walked once, when it is first needed, and then
 * only onwards from a lifted front piece. Rays are the same for both colours.
 */
typedef struct {
    int front[8];               /* first non-empty square of ray i (piece or margin), or -1 */
    int start[8];               /* where the next walk of ray i starts (exclusive) */
} SeeRays;

#if !defined(ASM68K_SEEATT) || defined(ASM68K_CHECK)
/* least_attacker() with the rays remembered: the same square, in the same order of choice. */
static int see_attacker_c(const Board *b, int s, int by, SeeRays *r)
{
    const int *sq = SQUARES(b);
    int i, t, p, best = NO_SQ, bestv = 99;
    int pawn = MAKE_PIECE(by, PAWN);
    int queens = b->count[MAKE_PIECE(by, QUEEN)];
    int diagonals = queens + b->count[MAKE_PIECE(by, BISHOP)];
    int lines = queens + b->count[MAKE_PIECE(by, ROOK)];

    if (by == WHITE) {
        t = s - 15; if (sq[t] == pawn) return t;
        t = s - 17; if (sq[t] == pawn) return t;
    } else {
        t = s + 15; if (sq[t] == pawn) return t;
        t = s + 17; if (sq[t] == pawn) return t;
    }
    p = MAKE_PIECE(by, KNIGHT);
    if (b->count[p])
        for (i = 0; i < 8; i++) {
            t = s + knight_steps[i];
            if (sq[t] == p)
                return t;
        }
    for (i = 0; i < 8; i++) {
        int diagonal = i >= 4;              /* king_steps: four lines, then four diagonals */
        if (!(diagonal ? diagonals : lines))
            continue;
        if ((t = r->front[i]) < 0) {
            int d = king_steps[i];
            for (t = r->start[i] + d; sq[t] == EMPTY; t += d)
                ;
            r->front[i] = t;
        }
        p = sq[t];
        if (COLOUR(p) == by) {              /* the margin's OFF has colour 2: never */
            int k = KIND(p);
            if (diagonal && k == BISHOP)
                return t;
            if ((k == QUEEN ? 5 : !diagonal && k == ROOK ? 4 : 99) < bestv) {
                bestv = k == QUEEN ? 5 : 4;
                best = t;
            }
        }
    }
    if (best != NO_SQ)
        return best;
    p = MAKE_PIECE(by, KING);
    for (i = 0; i < 8; i++) {
        t = s + king_steps[i];
        if (sq[t] == p)
            return t;
    }
    return NO_SQ;
}
#endif

/*
 * On the NeXT built with ASM68K, see_attacker() is the 68040 routine of m68k/seeatt.s; with ASM68K_CHECK the routine and the C run side by side on every call, the C on
 * a copy of the rays, and the square and the rays must agree.
 */
#if defined(ASM68K_SEEATT) && defined(ASM68K_CHECK)
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int see_attacker_68k(const Board *b, int s, int by, SeeRays *r);
static int see_attacker(const Board *b, int s, int by, SeeRays *r)
{
    SeeRays copy = *r;
    int c = see_attacker_c(b, s, by, &copy), a = see_attacker_68k(b, s, by, r);
    if (a != c || memcmp(r, &copy, sizeof copy) != 0) {
        char fen[100];
        get_fen(b, fen);
        fprintf(stderr, "see_attacker: 68k %d, C %d, square %d, by %d, %s\n", a, c, s, by, fen);
        abort();
    }
    return a;
}
#elif defined(ASM68K_SEEATT)
int see_attacker_68k(const Board *b, int s, int by, SeeRays *r);
#define see_attacker see_attacker_68k
#else
#define see_attacker see_attacker_c
#endif

/* Square s is being lifted during the exchange: a ray whose front it was walks on from it. */
static WILLI_INLINE void see_lift(SeeRays *r, int s)
{
    int i;
    for (i = 0; i < 8; i++)
        if (r->front[i] == s) {
            r->start[i] = s;
            r->front[i] = -1;
        }
}

/*
 * Material balance, in centipawns for the side making m, of the exchange that m starts on
 * its target square. The board is changed during the scan (captured and capturing pieces
 * lifted) and restored before returning; the piece lists are not touched. The attackers are
 * chosen as least_attacker() chooses them (see_attacker() above), so the balance is the one
 * the rescanning version computed; every bench signature is unchanged (tools/speedgate.sh).
 * It cuts work (squares read), so its gain does not hang on the emulator's cache model.
 */
int see(Board *b, u32 m)
{
    int gain[34], lifted[34], liftedp[34];
    int from = M_FROM(m), to = M_TO(m);
    int side = b->side, d = 0, n = 0, s, i;
    int on_square;          /* value of the piece now standing on 'to' */
    SeeRays r;

    for (i = 0; i < 8; i++) {
        r.front[i] = -1;
        r.start[i] = to;
    }
    if (M_FLAGS(m) & F_EP) {
        /* The pawn taken en passant is not on 'to'; lift it so rays see past it. */
        int cs = to + (side == WHITE ? -16 : 16);
        gain[0] = piece_value[PAWN];
        lifted[n] = cs;
        liftedp[n++] = SQUARES(b)[cs];
        SQUARES(b)[cs] = EMPTY;
    } else {
        gain[0] = piece_value[KIND(SQUARES(b)[to])];
    }
    on_square = piece_value[M_PROMO(m) ? M_PROMO(m) : KIND(SQUARES(b)[from])];
    if (M_PROMO(m))
        gain[0] += piece_value[M_PROMO(m)] - piece_value[PAWN];
    lifted[n] = from;
    liftedp[n++] = SQUARES(b)[from];
    SQUARES(b)[from] = EMPTY;
    /* No ray has been walked yet, so these two lifts need no see_lift(). */

    side ^= 1;
    for (;;) {
        s = see_attacker(b, to, side, &r);
        if (s == NO_SQ || d >= 31)
            break;
        d++;
        /* Speculative balance if this capture happens and the opponent stops after it. */
        gain[d] = on_square - gain[d - 1];
        on_square = piece_value[KIND(SQUARES(b)[s])];
        /* A king may capture only if the square is not defended any more. */
        if (KIND(SQUARES(b)[s]) == KING) {
            lifted[n] = s;
            liftedp[n++] = SQUARES(b)[s];
            SQUARES(b)[s] = EMPTY;
            see_lift(&r, s);
            if (see_attacker(b, to, side ^ 1, &r) != NO_SQ) {
                d--;            /* the king cannot take: the sequence ends before it */
                break;
            }
            side ^= 1;
            continue;
        }
        lifted[n] = s;
        liftedp[n++] = SQUARES(b)[s];
        SQUARES(b)[s] = EMPTY;
        see_lift(&r, s);
        side ^= 1;
    }
    for (i = n - 1; i >= 0; i--)
        SQUARES(b)[lifted[i]] = liftedp[i];
    /* Back-propagate: each side stops when continuing would lose. */
    while (d > 0) {
        if (-gain[d] < gain[d - 1])
            gain[d - 1] = -gain[d];
        d--;
    }
    return gain[0];
}

/*
 * see_ge(b, m, t): is see(b, m) >= t? The same exchange, decided as soon as its outcome
 * against t is certain (15 Dec 2026). Every caller of see() compared its
 * result with a bound, and see() played each exchange out to the last attacker.
 *
 * The derivation, from see()'s own swap list. Let c1 be the value of the piece that m puts
 * on 'to', c2 the value of the opponent's piece that takes it, and so on; U_k is the gain of
 * the k-th recapture to the side making it, U_k = c_k - max(0, U_k+1), with max(0, U) = 0 when
 * there is no k-th recapture (no attacker; a king that would capture into a defended square;
 * the 31-capture cap). see() returns g0 - max(0, U_1), g0 the first victim. So
 *     see >= t  <=>  max(0, U_1) <= g0 - t,
 * and each bound on max(0, U_k) turns into a bound on max(0, U_k+1) of the other kind:
 *     max(0, U_k) <= B (B >= 0)  <=>  max(0, U_k+1) >= c_k - B,
 *     max(0, U_k) >= A (A > 0)   <=>  max(0, U_k+1) <= c_k - A.
 * A bound "<= B" with B < 0 is false and ">= A" with A <= 0 true, whatever follows: those end
 * the scan with no further attacker looked up. A missing recapture makes max(0, U) = 0: "<= B"
 * holds, ">= A" fails. The attackers are chosen, lifted and checked for the king's rule as
 * in see(), so the answer is see()'s; with SEE_GE_CHECK, see_ge() runs see() beside itself
 * on every call and aborts on a difference.
 */
static int see_ge_scan_c(Board *b, u32 m, int t)
{
    int lifted[34], liftedp[34];
    int from = M_FROM(m), to = M_TO(m);
    int side = b->side, k = 0, n = 0, s, i, gain0, bound, upper, answer;
    int on_square;          /* value of the piece now standing on 'to' */
    SeeRays r;

    if (M_FLAGS(m) & F_EP)
        gain0 = piece_value[PAWN];
    else
        gain0 = piece_value[KIND(SQUARES(b)[to])];
    on_square = piece_value[M_PROMO(m) ? M_PROMO(m) : KIND(SQUARES(b)[from])];
    if (M_PROMO(m))
        gain0 += piece_value[M_PROMO(m)] - piece_value[PAWN];
    bound = gain0 - t;      /* the condition: max(0, U_1) <= bound */
    if (bound < 0)
        return 0;
    if (on_square - bound <= 0)
        return 1;           /* even losing the piece on 'to' keeps the balance at t */

    for (i = 0; i < 8; i++) {
        r.front[i] = -1;
        r.start[i] = to;
    }
    if (M_FLAGS(m) & F_EP) {
        int cs = to + (side == WHITE ? -16 : 16);
        lifted[n] = cs;
        liftedp[n++] = SQUARES(b)[cs];
        SQUARES(b)[cs] = EMPTY;
    }
    lifted[n] = from;
    liftedp[n++] = SQUARES(b)[from];
    SQUARES(b)[from] = EMPTY;

    upper = 1;              /* the condition on max(0, U_k+1): "<= bound" (1) or ">= bound" (0) */
    side ^= 1;
    for (;;) {
        /* Recapture k+1 exists? If not, max(0, U_k+1) = 0. */
        s = k < 31 ? see_attacker(b, to, side, &r) : NO_SQ;
        if (s != NO_SQ && KIND(SQUARES(b)[s]) == KING) {
            lifted[n] = s;
            liftedp[n++] = SQUARES(b)[s];
            SQUARES(b)[s] = EMPTY;
            see_lift(&r, s);
            if (see_attacker(b, to, side ^ 1, &r) != NO_SQ)
                s = NO_SQ;  /* the king cannot take: the sequence ends before it */
        }
        if (s == NO_SQ) {
            answer = upper; /* 0 <= bound holds (bound >= 0 here); 0 >= bound fails (bound > 0) */
            break;
        }
        k++;
        /* U_k = on_square - max(0, U_k+1): the bound passes to the next recapture. */
        bound = on_square - bound;
        upper = !upper;
        on_square = piece_value[KIND(SQUARES(b)[s])];
        if (upper ? bound < 0 : bound <= 0) {
            answer = !upper;
            break;
        }
        if (KIND(SQUARES(b)[s]) != KING) {
            lifted[n] = s;
            liftedp[n++] = SQUARES(b)[s];
            SQUARES(b)[s] = EMPTY;
            see_lift(&r, s);
        }
        side ^= 1;
    }
    for (i = n - 1; i >= 0; i--)
        SQUARES(b)[lifted[i]] = liftedp[i];
    return answer;
}

/*
 * see_ge_scan(): the C above or, with ASM68K_SEEGE, m68k/seege.s (15 Dec
 * 2026; it calls see_attacker_68k, so it needs ASM68K_SEEATT too). With ASM68K_CHECK both run
 * on every call, from the same board, and the answers and the boards after must agree.
 */
#if defined(ASM68K_SEEGE) && !(defined(ASM68K_SEEATT) && defined(ASM68K_ATTACKED))
#error "ASM68K_SEEGE needs ASM68K_SEEATT and ASM68K_ATTACKED: m68k/seege.s calls their routines"
#endif
#if defined(ASM68K_SEEGE)
int see_ge_scan_68k(Board *b, u32 m, int t);
#endif
#if defined(ASM68K_SEEGE) && defined(ASM68K_CHECK)
static int see_ge_scan(Board *b, u32 m, int t)
{
    int sq[128], i;
    int a, c;
    for (i = 0; i < 128; i++)
        sq[i] = SQUARES(b)[i];
    a = see_ge_scan_68k(b, m, t);
    for (i = 0; i < 128; i++)
        if (SQUARES(b)[i] != sq[i]) {
            fprintf(stderr, "see_ge_scan_68k: square %d not restored\n", i);
            abort();
        }
    c = see_ge_scan_c(b, m, t);
    if (a != c) {
        char fen[100], mv[6];
        get_fen(b, fen);
        move_to_uci(m, mv);
        fprintf(stderr, "see_ge_scan: 68k %d, C %d, t %d, %s %s\n", a, c, t, mv, fen);
        abort();
    }
    return a;
}
#elif defined(ASM68K_SEEGE)
#define see_ge_scan see_ge_scan_68k
#else
#define see_ge_scan see_ge_scan_c
#endif

#if defined(SEE_GE_CHECK) && !defined(ASM68K_CHECK)
#include <stdio.h>
#include <stdlib.h>
#endif

#ifndef see_ge                      /* see.h: the routine itself where nothing is checked beside it */
int see_ge(Board *b, u32 m, int t)
{
#ifdef SEE_GE_CHECK
    int fast = see_ge_scan(b, m, t), full = see(b, m) >= t;
    if (fast != full) {
        char fen[100], mv[6];
        get_fen(b, fen);
        move_to_uci(m, mv);
        fprintf(stderr, "see_ge: %d, see %d, t %d, %s %s\n", fast, see(b, m), t, mv, fen);
        abort();
    }
    return fast;
#else
    return see_ge_scan(b, m, t);
#endif
}
#endif

static const int diag_steps[4] = { 15, 17, -15, -17 };
static const int line_steps[4] = { 1, -1, 16, -16 };

/*
 * Is the piece on s (of side c) in danger, cheaply: attacked by a less valuable enemy piece,
 * or attacked and not defended at all. This is the "hanging piece" test of the threat-aware
 * pruning policy (search.c); it is a screen, not an exchange evaluation. "Less valuable" is by
 * piece_value (a knight is worth less than a bishop), and only pawns, knights, bishops and
 * rooks are looked for as such (never a queen: the test asks about kings' and queens' attackers
 * of lower value only; static_threats() does not ask for kings).
 *
 * One scan from s finds the enemy's attackers and our defenders together (15
 * Dec 2026). Until then the test made up to three: the cheap attackers first (pawns, knights,
 * the bishops' and the rooks' rays), then attacked() for the enemy and attacked() for us, each
 * of those walking all eight rays again. The answer is the same boolean: a less valuable
 * attacker answers 1 wherever the scan meets it, and otherwise the two flags are exactly the
 * two attacked() results (a piece that blocks a ray blocks it for both colours, as there).
 * The node counts of every bench signature are unchanged (tools/speedgate.sh). It cuts work
 * (fewer squares read), so the gain does not hang on the emulator's cache model.
 */
int en_prise_c(Board *b, int s)
{
    const int *sq = SQUARES(b);
    int p = sq[s], c = COLOUR(p), them = c ^ 1, v = piece_value[KIND(p)], i, t, q;
    int e_pawn = MAKE_PIECE(them, PAWN), o_pawn = MAKE_PIECE(c, PAWN);
    int e_knight = MAKE_PIECE(them, KNIGHT), o_knight = MAKE_PIECE(c, KNIGHT);
    int e_bishop = MAKE_PIECE(them, BISHOP), o_bishop = MAKE_PIECE(c, BISHOP);
    int e_rook = MAKE_PIECE(them, ROOK), o_rook = MAKE_PIECE(c, ROOK);
    int e_queen = MAKE_PIECE(them, QUEEN), o_queen = MAKE_PIECE(c, QUEEN);
    int e_king = MAKE_PIECE(them, KING), o_king = MAKE_PIECE(c, KING);
    int enemy = 0, own = 0;
    /* A white pawn on x attacks x+15 and x+17: White's pawns attack s from s-15 and s-17,
     * Black's from s+15 and s+17. */
    int wp1 = s - 15, wp2 = s - 17, bp1 = s + 15, bp2 = s + 17;
    int ep1 = them == WHITE ? wp1 : bp1, ep2 = them == WHITE ? wp2 : bp2;
    int op1 = them == WHITE ? bp1 : wp1, op2 = them == WHITE ? bp2 : wp2;

    /*
     * The classes of attacker that can be "less valuable" are scanned first: pawns, then
     * knights, then the bishops' diagonals, then the rooks' lines. Once no class that could
     * still be less valuable is left, a defender found so far settles it: not en prise (since
     * 15 Dec 2026; a defended knight or bishop, the common case, needs no ray walked).
     */
    if (sq[ep1] == e_pawn || sq[ep2] == e_pawn) {
        if (piece_value[PAWN] < v)
            return 1;
        enemy = 1;
    }
    if (sq[op1] == o_pawn || sq[op2] == o_pawn)
        own = 1;
    for (i = 0; i < 8; i++) {
        q = sq[s + knight_steps[i]];
        if (q == e_knight) {
            if (piece_value[KNIGHT] < v)
                return 1;
            enemy = 1;
        } else if (q == o_knight) {
            own = 1;
        }
        q = sq[s + king_steps[i]];
        if (q == e_king)
            enemy = 1;
        else if (q == o_king)
            own = 1;
    }
    if (own && v <= piece_value[BISHOP])
        return 0;                           /* no bishop or rook is worth less */
    for (i = 0; i < 4; i++) {
        int d = diag_steps[i];
        for (t = s + d; (q = sq[t]) == EMPTY; t += d)
            ;
        if (q == e_bishop) {
            if (piece_value[BISHOP] < v)
                return 1;
            enemy = 1;
        } else if (q == e_queen) {
            enemy = 1;
        } else if (q == o_bishop || q == o_queen) {
            own = 1;
        }
    }
    if (own && v <= piece_value[ROOK])
        return 0;                           /* no rook is worth less */
    for (i = 0; i < 4; i++) {
        int d = line_steps[i];
        for (t = s + d; (q = sq[t]) == EMPTY; t += d)
            ;
        if (q == e_rook) {
            if (piece_value[ROOK] < v)
                return 1;
            enemy = 1;
        } else if (q == e_queen) {
            enemy = 1;
        } else if (q == o_rook || q == o_queen) {
            own = 1;
        }
    }
    return enemy && !own;
}

/*
 * All knights, bishops, rooks and queens of side us that are en prise, in one pass outward from the enemy's men.
 *
 * en_prise() looks outward from one piece of ours along eight lines. The search asks about all our pieces, some five in
 * a middle game, and in nine cases of ten no enemy attacks the piece at all. From the enemy's side the same is found with
 * fewer steps: a queen has eight lines, a rook and a bishop four, and each is walked once, whatever number of our
 * pieces there are. As in en_prise(), the first man on a line ends it, whoever it belongs to: neither an attacker
 * behind another one nor a pin is seen.
 *
 * wanted has a bit for each piece code that is asked for; EMPTY and OFF have none. Where an enemy of kind k attacks such a
 * piece, on square t, the statement HIT runs, which may take bits away. The three users differ in it alone.
 */
#define OUTWARD(HIT) \
    for (; list < end; list++) { \
        int s = *list, k = KIND(sq[s]), t, d; \
        switch (k) { \
        case PAWN: \
            d = us == BLACK ? 16 : -16;         /* the way the enemy's pawns go */ \
            t = s + d - 1; if (WANTED(t)) { HIT } \
            t = s + d + 1; if (WANTED(t)) { HIT } \
            break; \
        case KNIGHT: \
            for (d = 0; d < 8; d++) { t = s + knight_steps[d]; if (WANTED(t)) { HIT } } \
            break; \
        case KING: \
            for (d = 0; d < 8; d++) { t = s + king_steps[d]; if (WANTED(t)) { HIT } } \
            break; \
        default:                                /* king_steps: the lines at 0-3, the diagonals at 4-7 */ \
            for (d = k == BISHOP ? 4 : 0; d < (k == ROOK ? 4 : 8); d++) { \
                for (t = s + king_steps[d]; sq[t] == EMPTY; t += king_steps[d]) \
                    ; \
                if (WANTED(t)) { HIT } \
            } \
            break; \
        } \
    }
#define WANTED(t) (wanted >> (sq[t] & 31) & 1)
#define WANTED_PIECES(us) ((u32)(1 << KNIGHT | 1 << BISHOP | 1 << ROOK | 1 << QUEEN) << 8 * (us))

/* The squares, in the order of the piece list; the count returned. */
int pieces_en_prise_c(Board *b, int us, int *squares)
{
    const int *sq = SQUARES(b), *list = b->plist[us ^ 1], *end = list + b->pcount[us ^ 1];
    u32 wanted = WANTED_PIECES(us);
    int found = 0, defended = 0, i, n = 0;      /* a bit for each slot of the list */
    OUTWARD(
        int bit = 1 << b->pidx[t];
        if (!(found & bit)) {
            if (k < KIND(sq[t]))
                found |= bit;
            else if (!(defended & bit)) {
                if (attacked(b, t, us))
                    defended |= bit;
                else
                    found |= bit;
            }
        }
    )
    for (i = 0; found; i++, found >>= 1)
        if (found & 1)
            squares[n++] = b->plist[us][i];
    return n;
}

/* The value of the most valuable one, or 0. A piece found takes itself and everything worth less out of the question. */
int best_en_prise_c(Board *b, int us)
{
    const int *sq = SQUARES(b), *list = b->plist[us ^ 1], *end = list + b->pcount[us ^ 1];
    u32 wanted = WANTED_PIECES(us);
    int best = 0;
    OUTWARD(
        if (k < KIND(sq[t]) || !attacked(b, t, us)) {
            best = KIND(sq[t]);
            wanted &= ~(u32)1 << sq[t];
            if (!wanted)
                goto out;
        }
    )
out:
    return best ? piece_value[best] : 0;
}
#undef OUTWARD
#undef WANTED

#if defined(EN_PRISE_CHECK) || (defined(ASM68K_CHECK) && defined(ASM68K_ENPRISE))
/* Each answer beside en_prise() asked piece by piece, and the 68k routine's beside the C's: a difference ends the program. */
static void differ(const Board *b, const char *what)
{
    char fen[100];
    get_fen(b, fen);
    fprintf(stderr, "%s: a difference, %s\n", what, fen);
    abort();
}

int pieces_en_prise(Board *b, int us, int *squares)
{
    int n = pieces_en_prise_c(b, us, squares), i, s, k = 0;
    for (i = 0; i < b->pcount[us]; i++) {
        s = b->plist[us][i];
        if (KIND(SQUARES(b)[s]) != PAWN && KIND(SQUARES(b)[s]) != KING && en_prise_c(b, s) && (k >= n || squares[k++] != s))
            differ(b, "pieces_en_prise, C");
    }
    if (k != n)
        differ(b, "pieces_en_prise, C");
#if defined(ASM68K_CHECK) && defined(ASM68K_ENPRISE)
    {
        int mine[16];
        if (pieces_en_prise_68k(b, us, mine) != n || memcmp(mine, squares, (size_t)n * sizeof(int)) != 0)
            differ(b, "pieces_en_prise, 68k");
    }
#endif
    return n;
}

int best_en_prise(Board *b, int us)
{
    int v = best_en_prise_c(b, us), i, s, k = 0;
    for (i = 0; i < b->pcount[us]; i++) {
        s = b->plist[us][i];
        if (KIND(SQUARES(b)[s]) != PAWN && KIND(SQUARES(b)[s]) != KING && en_prise_c(b, s) && piece_value[KIND(SQUARES(b)[s])] > k)
            k = piece_value[KIND(SQUARES(b)[s])];
    }
    if (k != v)
        differ(b, "best_en_prise, C");
#if defined(ASM68K_CHECK) && defined(ASM68K_ENPRISE)
    if (best_en_prise_68k(b, us) != v)
        differ(b, "best_en_prise, 68k");
#endif
    return v;
}
#endif

/*
 * Does the piece on s (just moved there; the side to move is the other side) attack a piece of
 * the side to move that is worth more than itself, or a non-pawn piece with no defender? This
 * is LEO's threat test (THRT, the FTHR rule) in C: the victim is never the king and
 * never a pawn, values are compared by SEE's classes P1 N3 B3 R5 Q9 (so a knight does not
 * "threaten" a bishop), and the defence test is attacked(), which counts pinned defenders and
 * misses x-ray ones, as LEO's ATTKD does. In both cases the capture next ply wins material
 * by construction (SEE >= 1) unless the defender moves.
 */
int threatens(const Board *b, int s)
{
    static const int cls[8] = { 0, 1, 3, 3, 5, 9, 99, 0 };
    static const int pawn_caps[2][2] = { { 15, 17 }, { -15, -17 } };
    const int *sq = SQUARES(b);
    int p = sq[s], me = COLOUR(p), them = me ^ 1, k = KIND(p), mine = cls[k];
    int i, t, v, steps_n = 0;
    const int *steps = 0;

#define VICTIM(t) ((v = sq[t]) != EMPTY && v != OFF && COLOUR(v) == them \
                   && KIND(v) != KING && KIND(v) != PAWN \
                   && (cls[KIND(v)] > mine || !attacked(b, t, them)))
    switch (k) {
    case PAWN:
        for (i = 0; i < 2; i++) {
            t = s + pawn_caps[me][i];
            if (VICTIM(t))
                return 1;
        }
        return 0;
    case KNIGHT: steps = knight_steps; steps_n = 8; break;
    case KING:   steps = king_steps; steps_n = 8; break;
    default: break;
    }
    if (steps) {
        for (i = 0; i < steps_n; i++) {
            t = s + steps[i];
            if (VICTIM(t))
                return 1;
        }
        return 0;
    }
    for (i = 0; i < 8; i++) {           /* king_steps: lines at 0-3, diagonals at 4-7 */
        if (k == BISHOP && i < 4)
            continue;
        if (k == ROOK && i >= 4)
            break;
        for (t = s + king_steps[i]; sq[t] == EMPTY; t += king_steps[i])
            ;
        if (VICTIM(t))
            return 1;
    }
    return 0;
#undef VICTIM
}
