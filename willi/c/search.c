/*
 * search.c -- Willi: iterative deepening, principal variation search, quiescence.
 *
 * The frame is the classic one of LEO and Xaver, the project's 6502 and Z80 engines:
 *   - iterative deepening with aspiration windows;[^id]
 *   - principal variation search (null windows for all but the first move);[^pvs]
 *   - a transposition table (tt.c);
 *   - quiescence over captures and queen promotions, with SEE and delta pruning;
 *   - ordering: table move, good captures (MVV-LVA among SEE >= 0), queen promotions,
 *     two killers,[^killer] the countermove,[^cm] history,[^hist] bad captures last;
 *   - check extension; verified null-move pruning;[^vnmp] reverse futility and futility
 *     pruning near the leaves;[^futil] late move reductions.[^lmr]
 *
 * Threat policy. A study made for LEO found positions in which the engine plays
 * the same losing move at every depth from 5 to 60 s: the saving move is pruned or reduced
 * at every iteration, so more time never finds it. Selective search hides a move when a
 * rule judges it "uninteresting" by a property that does not see the threat it answers. So
 * every rule here that reduces or prunes a move asks first whether the side to move is
 * under threat, and whether the move answers it:
 *
 *   1. Static threats. At each full-width node the side to move's pieces that are en
 *      prise (attacked by a less valuable piece, or attacked and undefended; see.c) are
 *      listed. With such a piece, reverse futility and futility are off at this node: the
 *      static evaluation counts material that is about to go.
 *   2. The null-move threat. When the null move fails low, the opponent's best reply in
 *      the null search is the threat at this node (Donninger's threat detection).[^nullthreat]
 *      If that reply mates, the node is extended by one ply (a mate-threat extension).
 *   3. Answers are never reduced or pruned: moving a threatened piece away (the static
 *      list or the threat move's target), capturing the threatening piece, or interposing
 *      on a sliding threat's line. Checks, captures with SEE >= 0, promotions, killers, the
 *      countermove and pawn pushes to the 6th and 7th rank are never reduced either.
 *   4. Under threat, every other quiet move is reduced one ply less than the table says:
 *      a counter-attack or an in-between move is the kind of resource that study's losses
 *      missed, and it is quiet.
 *   5. No late-move pruning (move-count pruning) at all in this first version: it discards
 *      quiet moves by their index alone, which is exactly the blind-spot class above.
 *
 * Every technique can be switched off on its own (SearchOptions), for the correctness gate
 * (no selectivity: the root value must equal plain alpha-beta's) and for diagnosing a
 * blind spot by elimination.
 *
 * [^id]: David J. Slate and Larry R. Atkin, "CHESS 4.5 - The Northwestern University Chess
 *   Program", in Peter W. Frey (ed.), Chess Skill in Man and Machine (New York, 1977).
 * [^pvs]: T. A. Marsland and M. Campbell, "Parallel Search of Strongly Ordered Game Trees",
 *   Computing Surveys 14/4 (1982), 533-551; A. Reinefeld, "An Improvement to the Scout
 *   Tree-Search Algorithm", ICCA Journal 6/4 (1983), 4-14.
 * [^killer]: S. G. Akl and M. M. Newborn, "The Principal Continuation and the Killer
 *   Heuristic", Proceedings of the ACM Annual Conference (1977), 466-473.
 * [^cm]: J. W. H. M. Uiterwijk, "The Countermove Heuristic", ICCA Journal 15/1 (1992), 8-15.
 * [^hist]: J. Schaeffer, "The History Heuristic and Alpha-Beta Search Enhancements in
 *   Practice", IEEE Transactions on Pattern Analysis and Machine Intelligence 11/11
 *   (1989), 1203-1212.
 * [^vnmp]: O. David-Tabibi and N. S. Netanyahu, "Verified Null-Move Pruning", ICGA Journal
 *   25/3 (2002), 153-161; the null move itself: D. F. Beal, "A Generalised Quiescence
 *   Search Algorithm", Artificial Intelligence 43/1 (1990), 85-98.
 * [^futil]: E. A. Heinz, "Extended Futility Pruning", ICCA Journal 21/2 (1998), 75-83.
 * [^lmr]: T. Romstad, "An Introduction to Late Move Reductions" (2007, web article); the
 *   table is the lineage's (tools/gen_lmr.py).
 * [^nullthreat]: C. Donninger, "Null Move and Deep Search: Selective-Search Heuristics for
 *   Obtuse Chess Programs", ICCA Journal 16/3 (1993), 137-143.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include <sys/time.h>
#ifdef PICK_CHECK
#include <stdlib.h>
#endif
#include "search.h"
#include "movegen.h"
#include "eval.h"
#include "see.h"
#include "perft.h"
#include "lmr.h"

SearchOptions search_options = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0 };
#define OPT search_options

/* ---- state of one search ---- */

typedef struct {
    u32 killer[2];
    u32 best;                   /* best move found at this node (read by the parent's null move) */
    u32 move;                   /* move made from this node towards the child */
} PlyData;

static Board *B;
static u64 nodes, node_limit;
static int stop, seldepth, root_depth;

/* "Move now" from a GUI: the search does not read stdin while it thinks, so the app signals
 * the engine (SIGUSR1, uci.c) and the handler sets this; poll() turns it into a stop at its
 * next call. Clearing it at the start of every search makes a late signal harmless. */
volatile int search_stop_request;
static long soft_ms, hard_ms;
static struct timeval t_start;
static PlyData pd[MAX_PLY + 4];
static int history[16][128];
static u32 countermove[16][128];

/*
 * Willi II's history (SearchOptions.history2; off in Willi I). Three changes to the history
 * heuristic of Schaeffer (1989), each answering a weakness of the plain sums:
 *
 *   1. A bounded update. Willi I adds depth squared on a cut-off and subtracts it from the
 *      quiet moves tried before, and halves the whole table only when one entry passes
 *      400,000: an entry that once collected a large sum keeps its rank long after the
 *      position has changed. Here each update moves the entry a fraction of the way towards
 *      the bound +-HIST_MAX,
 *          h += b - h * |b| / HIST_MAX,
 *      so that h stays inside the bound by construction (for |b| <= HIST_MAX), a move that
 *      cuts off often saturates instead of growing without limit, and one that keeps failing
 *      decays towards the negative bound at the same rate. The fraction plays the part of the
 *      scaling that the relative history heuristic gets by dividing the history score by the
 *      butterfly count of how often a move was tried (M. H. M. Winands, E. C. D. van der
 *      Werf, H. J. van den Herik and J. W. H. M. Uiterwijk, "The Relative History Heuristic",
 *      in Computers and Games 2004, LNCS 3846 (Springer, 2006), 262-272): both rank a move by
 *      its rate of success rather than by its raw count.
 *   2. Aging. At the start of every search the main table is halved, so the previous
 *      move's statistics guide the first iterations without fixing the order for the game
 *      (Schaeffer's paper already weighed clearing against keeping the table between moves).
 *   3. Continuation history: the countermove heuristic (J. W. H. M. Uiterwijk, "The
 *      Countermove Heuristic", ICCA Journal 15/1 (1992), 8-15) keeps one reply per previous
 *      move; here every quiet move gets a score in the context of the move before it, and of
 *      our own move two plies before, both indexed by (piece, destination). One table holds
 *      both relations: a pair of the same colour is the two-ply relation, a pair of opposite
 *      colours the one-ply one. Entries are shorts, 768 x 768 of them: 1,179,648 bytes,
 *      which with the 1 MB table still leaves the DIAB DS90 (4 MB) half its memory.
 *
 * A quiet move's order key is the sum of the three: history[piece][to] + cont(prev1) +
 * cont(prev2), each in +-HIST_MAX, far below the killer band.
 */
#define HIST_MAX 16384
#define CONT_KEYS 768               /* 12 pieces x 64 squares */
static short conthist[CONT_KEYS][CONT_KEYS];
static short *cont_row1[MAX_PLY + 4], *cont_row2[MAX_PLY + 4];  /* this node's context rows, or 0 */

/* (piece, square) as 0..767: the piece's colour and kind as 0..11 (times 64, from a table), the
 * 0x88 square as 0..63. */
static const short cont_piece[16] = { 0, 0, 64, 128, 192, 256, 320, 0, 0, 384, 448, 512, 576, 640, 704, 0 };
#define CONT_KEY(piece, sq) (cont_piece[(piece) & 15] + (((sq) + ((sq) & 7)) >> 1))

/* The context of the node at this ply: the rows of the last move and of our move before it.
 * The node at ply - 1 set its own row before it made the move that led here (its picker comes
 * first), so that row is reused; after a null move there is no context. */
static void cont_context(const Board *b, int ply)
{
    u32 prev = ply > 0 ? pd[ply - 1].move : 0;
    cont_row1[ply] = cont_row2[ply] = 0;
    if (!prev)
        return;
    cont_row1[ply] = conthist[CONT_KEY(SQUARES(b)[M_TO(prev)], M_TO(prev))];
    if (ply > 1 && pd[ply - 2].move)
        cont_row2[ply] = cont_row1[ply - 1];
}

/* The order key of a quiet move under the Willi II history; also the accessor for the
 * search's reductions. */
static WILLI_INLINE int quiet_history(const Board *b, u32 m, int ply)
{
    int piece = SQUARES(b)[M_FROM(m)], to = M_TO(m), k = CONT_KEY(piece, to);
    int h = history[piece & 15][to];
    if (cont_row1[ply])
        h += cont_row1[ply][k];
    if (cont_row2[ply])
        h += cont_row2[ply][k];
    return h;
}

/*
 * The history of a quiet move, for rules outside the move ordering (the reductions): Willi I's
 * sum (unbounded; halved when one entry passes 400,000) or, with History2, the sum of the three
 * bounded terms above (each within +-HIST_MAX, so within +-3 * HIST_MAX). Read it at the node
 * whose picker was set up for this ply (the continuation context is the picker's).
 */
static WILLI_INLINE int search_history(const Board *b, u32 m, int ply)
{
    return OPT.history2 ? quiet_history(b, m, ply) : history[SQUARES(b)[M_FROM(m)] & 15][M_TO(m)];
}

/* One step towards the bound. |h| <= HIST_MAX and |bonus| <= 3,872 both fit in 16 bits, so the
 * product is the 68000's single MULS. */
static WILLI_INLINE int gravity(int h, int bonus)
{
    short hs = (short)h, ab = (short)(bonus < 0 ? -bonus : bonus);
    return h + bonus - (int)hs * (int)ab / HIST_MAX;
}

static void history2_update(const Board *b, u32 m, int bonus, int ply)
{
    int piece = SQUARES(b)[M_FROM(m)], to = M_TO(m), k = CONT_KEY(piece, to);
    int *h = &history[piece & 15][to];
    short *c;
    *h = gravity(*h, bonus);
    if ((c = cont_row1[ply]) != 0)
        c[k] = (short)gravity(c[k], bonus);
    if ((c = cont_row2[ply]) != 0)
        c[k] = (short)gravity(c[k], bonus);
}

static u32 pv[MAX_PLY + 2][MAX_PLY + 2];
static int pvlen[MAX_PLY + 2];

static long elapsed_ms(void)
{
    struct timeval t;
    gettimeofday(&t, NULL);
    return (t.tv_sec - t_start.tv_sec) * 1000L + (t.tv_usec - t_start.tv_usec) / 1000L;
}

static void poll(void)
{
    if (node_limit && nodes >= node_limit)
        stop = 1;
    if (hard_ms && elapsed_ms() >= hard_ms)
        stop = 1;
    if (search_stop_request)
        stop = 1;
}

/* ---- move ordering ---- */

#define S_TT        2000000000
#define S_QPROMO    1500000000
#define S_GOODCAP   1000000000
#define S_KILLER1    900000000
#define S_KILLER2    899999999
#define S_COUNTER    899999998
#define S_BADCAP   (-1000000000)
#define S_UNDERPRO (-1100000000)

static WILLI_INLINE int mvv_lva(const Board *b, u32 m)
{
    int victim = (M_FLAGS(m) & F_EP) ? PAWN : KIND(SQUARES(b)[M_TO(m)]);
    return victim * 16 - KIND(SQUARES(b)[M_FROM(m)]);
}

static void score_moves(Board *b, const u32 *moves, int *scores, int n, u32 ttmove, int ply)
{
    int i;
    u32 prev = ply > 0 ? pd[ply - 1].move : 0;
    u32 cm = prev ? countermove[SQUARES(b)[M_TO(prev)] & 15][M_TO(prev)] : 0;
    for (i = 0; i < n; i++) {
        u32 m = moves[i];
        int promo = M_PROMO(m);
        if (m == ttmove)
            scores[i] = S_TT;
        else if (promo && promo != QUEEN)
            scores[i] = S_UNDERPRO;
        else if (M_FLAGS(m) & F_CAPTURE) {
            /* A capture of a piece worth at least the capturer cannot lose material (the
             * exchange can be stopped after it: SEE >= victim - attacker >= 0), so the swap-off
             * is run only for the others. */
            int victim = (M_FLAGS(m) & F_EP) ? PAWN : KIND(SQUARES(b)[M_TO(m)]);
            int good = (!promo && piece_value[victim] >= piece_value[KIND(SQUARES(b)[M_FROM(m)])]) || see_ge(b, m, 0);
            scores[i] = (good ? S_GOODCAP : S_BADCAP) + mvv_lva(b, m) + (promo ? 1000 : 0);
        }
        else if (promo)
            scores[i] = S_QPROMO;
        else if (m == pd[ply].killer[0])
            scores[i] = S_KILLER1;
        else if (m == pd[ply].killer[1])
            scores[i] = S_KILLER2;
        else if (m == cm)
            scores[i] = S_COUNTER;
        else if (OPT.history2)
            scores[i] = quiet_history(b, m, ply);
        else
            scores[i] = history[SQUARES(b)[M_FROM(m)] & 15][M_TO(m)];
    }
}

/* Selection: bring the best remaining move to position i. Stable for equal scores. */
static WILLI_INLINE void pick(u32 *moves, int *scores, int n, int i)
{
    int j, b = i;
    for (j = i + 1; j < n; j++)
        if (scores[j] > scores[b])
            b = j;
    if (b != i) {
        u32 tm = moves[i];
        int ts = scores[i];
        moves[i] = moves[b];
        scores[i] = scores[b];
        moves[b] = tm;
        scores[b] = ts;
    }
}

/* Selection that keeps the order of equal scores: the best remaining move is brought to
 * position i and the moves before it move up by one, so ties come out in list order. */
static void pick_stable(u32 *moves, int *scores, int n, int i)
{
    int j, b = i, bs = scores[i];
    /* the best score so far in a register (NeXT cc reloaded scores[b] every step) */
    for (j = i + 1; j < n; j++)
        if (scores[j] > bs)
            b = j, bs = scores[j];
    if (b != i) {
        u32 tm = moves[b];
        int ts = scores[b];
        for (j = b; j > i; j--) {
            moves[j] = moves[j - 1];
            scores[j] = scores[j - 1];
        }
        moves[i] = tm;
        scores[i] = ts;
    }
}

/*
 * The rest of a list in pick_stable() order at once: by score, highest first, equal scores in
 * list order. That is a stable sort, and a bottom-up merge sort is one, in n log n steps where
 * picking every move costs n * n / 2 (15 Dec 2026: a profile on the 68040 had a third of
 * next_move in pick_stable, most of it in the quiet stages of nodes that try every move). The
 * order, and so the search, is the same; -DPICK_CHECK compares it with the picks on a copy.
 */
static void sort_stable(u32 *moves, int *scores, int n)
{
    static u32 tm[MAX_MOVES];
    static int ts[MAX_MOVES];
    u32 *am = moves, *bm = tm, *xm;
    int *as = scores, *bs = ts, *xs;
    int w, lo, i;
#ifdef PICK_CHECK
    u32 cm[MAX_MOVES];
    int cs[MAX_MOVES];
    for (i = 0; i < n; i++)
        cm[i] = moves[i], cs[i] = scores[i];
    for (i = 0; i < n; i++)
        pick_stable(cm, cs, n, i);
#endif
    for (w = 1; w < n; w *= 2) {
        for (lo = 0; lo < n; lo += 2 * w) {
            int mid = lo + w < n ? lo + w : n, hi = lo + 2 * w < n ? lo + 2 * w : n;
            int p = lo, q = mid, k = lo;
            while (p < mid && q < hi) {
                /* the right run's move goes first only if strictly better: ties keep order */
                if (as[q] > as[p])
                    bm[k] = am[q], bs[k++] = as[q++];
                else
                    bm[k] = am[p], bs[k++] = as[p++];
            }
            while (p < mid)
                bm[k] = am[p], bs[k++] = as[p++];
            while (q < hi)
                bm[k] = am[q], bs[k++] = as[q++];
        }
        xm = am, am = bm, bm = xm;
        xs = as, as = bs, bs = xs;
    }
    if (am != moves)
        for (i = 0; i < n; i++)
            moves[i] = am[i], scores[i] = as[i];
#ifdef PICK_CHECK
    for (i = 0; i < n; i++)
        if (cm[i] != moves[i] || cs[i] != scores[i]) {
            fprintf(stderr, "sort_stable: differs from the picks at %d of %d\n", i, n);
            abort();
        }
#endif
}

/* Quiet moves picked one by one before the rest is sorted at once: a cut-off usually comes
 * among the first. */
#define QUIET_PICKS 3

/*
 * Staged move picking for the main search. Most nodes end after their table move, a
 * capture or a killer, so the quiet moves are generated, tested for legality and scored only
 * when the node gets that far. The order is the one score_moves() gives the whole list:
 *   table move; queen promotions; captures that do not lose material (MVV-LVA); killer 1,
 *   killer 2, countermove; the other quiet moves by history; losing captures;
 *   under-promotions.
 * with ties in generation order (the stable pick), which the single list with its swapping
 * selection did not keep. Nodes in check take the single list (evasions are few).
 */
enum { ST_TT, ST_GEN_CAP, ST_CAP, ST_KILLER1, ST_KILLER2, ST_COUNTER, ST_GEN_QUIET, ST_QUIET,
       ST_BAD, ST_UNDER, ST_EVASIONS, ST_DONE };

typedef struct {
    int stage, n, i, nbad, nunder, sorted, special, ply;
    u32 tt, killer1, killer2, counter;
    u32 moves[MAX_MOVES];
    int scores[MAX_MOVES];
    u32 aside[MAX_MOVES];       /* losing captures from the front, under-promotions from the
                                 * back (together never more than the legal moves); one array
                                 * keeps the frame small on the 68040's stack */
    CheckInfo ci;
} Picker;

/* The order key of a capture (also of a losing one, which is ranked again when its turn comes). */
static int capture_score(const Board *b, u32 c)
{
    return mvv_lva(b, c) + (M_PROMO(c) ? 1000 : 0);
}

static void picker_init(Picker *pk, Board *b, u32 ttmove, int ply, int incheck)
{
    u32 prev = ply > 0 ? pd[ply - 1].move : 0;
    if (OPT.history2)
        cont_context(b, ply);
    pk->ply = ply;
    pk->tt = ttmove;
    pk->killer1 = pd[ply].killer[0];
    pk->killer2 = pd[ply].killer[1];
    pk->counter = prev ? countermove[SQUARES(b)[M_TO(prev)] & 15][M_TO(prev)] : 0;
    pk->nbad = pk->nunder = 0;
    pk->i = pk->n = 0;
    if (incheck) {
        pk->n = gen_legal(b, pk->moves);
        score_moves(b, pk->moves, pk->scores, pk->n, ttmove, ply);
        pk->stage = ST_EVASIONS;
    } else {
        pk->stage = ST_TT;          /* the CheckInfo waits for the generators */
    }
}

/*
 * A move from outside this node's lists (table, killer, countermove), playable here? Only
 * asked when the side is not in check, so pseudo_legal() needs no CheckInfo (it reads only
 * its checker count, for castling) and legal_not_in_check() decides the pins. Since
 * 15 Dec 2026: before, picker_init() ran check_info() at every node not in check, and a node
 * cut off by its table move never used it; now the capture stage computes it.
 */
static int playable(Picker *pk, Board *b, u32 m)
{
    static const CheckInfo not_in_check;    /* all zero: no checker, no pins needed */
    (void)pk;
    return m && pseudo_legal(b, &not_in_check, m) && legal_not_in_check(b, m);
}

static int is_quiet_move(u32 m)
{
    return !(M_FLAGS(m) & F_CAPTURE) && M_PROMO(m) == 0;
}

/* The next move, or 0. pk->special: the move belongs to the bands the search does not prune
 * or reduce (table move, queen promotion, good capture, killers, countermove). */
static u32 next_move(Picker *pk, Board *b)
{
    u32 m;
    int i;
    for (;;) {
        switch (pk->stage) {
        case ST_EVASIONS:
            if (pk->i >= pk->n)
                return 0;
            pick_stable(pk->moves, pk->scores, pk->n, pk->i);
            pk->special = pk->scores[pk->i] >= S_COUNTER;
            return pk->moves[pk->i++];
        case ST_TT:
            pk->stage = ST_GEN_CAP;
            if (playable(pk, b, pk->tt)) {
                pk->special = 1;
                return pk->tt;
            }
            pk->tt = 0;
            break;
        case ST_GEN_CAP:
            /* captures and queen promotions, legal, in generation order */
            check_info(b, &pk->ci);
            pk->n = gen_tactical_ci(b, &pk->ci, pk->moves);
            for (i = 0, pk->i = 0; i < pk->n; i++) {
                u32 c = pk->moves[i];
                int promo = M_PROMO(c);
                if (c == pk->tt)
                    continue;
                if (M_FLAGS(c) & F_CAPTURE) {
                    int victim = (M_FLAGS(c) & F_EP) ? PAWN : KIND(SQUARES(b)[M_TO(c)]);
                    if ((!promo && piece_value[victim] >= piece_value[KIND(SQUARES(b)[M_FROM(c)])]) || see_ge(b, c, 0)) {
                        pk->moves[pk->i] = c;
                        pk->scores[pk->i++] = S_GOODCAP + capture_score(b, c);
                    } else {
                        pk->aside[pk->nbad++] = c;
                    }
                } else {
                    pk->moves[pk->i] = c;
                    pk->scores[pk->i++] = S_QPROMO;
                }
            }
            pk->n = pk->i;
            pk->i = 0;
            pk->stage = ST_CAP;
            break;
        case ST_CAP:
            if (pk->i < pk->n) {
                pick_stable(pk->moves, pk->scores, pk->n, pk->i);
                pk->special = 1;
                return pk->moves[pk->i++];
            }
            pk->stage = ST_KILLER1;
            break;
        case ST_KILLER1:
            pk->stage = ST_KILLER2;
            m = pk->killer1;
            if (m != pk->tt && is_quiet_move(m) && playable(pk, b, m)) {
                pk->special = 1;
                return m;
            }
            pk->killer1 = 0;
            break;
        case ST_KILLER2:
            pk->stage = ST_COUNTER;
            m = pk->killer2;
            if (m != pk->tt && m != pk->killer1 && is_quiet_move(m) && playable(pk, b, m)) {
                pk->special = 1;
                return m;
            }
            pk->killer2 = 0;
            break;
        case ST_COUNTER:
            pk->stage = ST_GEN_QUIET;
            m = pk->counter;
            if (m != pk->tt && m != pk->killer1 && m != pk->killer2 && is_quiet_move(m)
                && playable(pk, b, m)) {
                pk->special = 1;
                return m;
            }
            pk->counter = 0;
            break;
        case ST_GEN_QUIET:
            /* the rest of the full list: quiet moves (not yet tried) by history, and the
             * under-promotions kept aside in generation order */
            pk->n = gen_legal_ci(b, &pk->ci, pk->moves);
            for (i = 0, pk->i = 0; i < pk->n; i++) {
                u32 q = pk->moves[i];
                int promo = M_PROMO(q);
                if (promo && promo != QUEEN) {
                    if (q != pk->tt)
                        pk->aside[MAX_MOVES - 1 - pk->nunder++] = q;
                    continue;
                }
                if (!is_quiet_move(q) || q == pk->tt || q == pk->killer1 || q == pk->killer2
                    || q == pk->counter)
                    continue;
                pk->moves[pk->i] = q;
                pk->scores[pk->i++] = OPT.history2 ? quiet_history(b, q, pk->ply)
                                                   : history[SQUARES(b)[M_FROM(q)] & 15][M_TO(q)];
            }
            pk->n = pk->i;
            pk->i = 0;
            pk->sorted = 0;
            pk->stage = ST_QUIET;
            break;
        case ST_QUIET:
            if (pk->i < pk->n) {
                if (pk->i == QUIET_PICKS && !pk->sorted) {
                    sort_stable(pk->moves + pk->i, pk->scores + pk->i, pk->n - pk->i);
                    pk->sorted = 1;
                }
                if (!pk->sorted)
                    pick_stable(pk->moves, pk->scores, pk->n, pk->i);
                pk->special = 0;
                return pk->moves[pk->i++];
            }
            pk->i = 0;
            pk->stage = ST_BAD;
            break;
        case ST_BAD:
            if (pk->i < pk->nbad) {
                /* the best of the rest, first in list order on a tie (a list of a few) */
                int j, bj = pk->i, bs = capture_score(b, pk->aside[pk->i]);
                for (j = pk->i + 1; j < pk->nbad; j++) {
                    int sj = capture_score(b, pk->aside[j]);
                    if (sj > bs)
                        bj = j, bs = sj;
                }
                m = pk->aside[bj];
                for (j = bj; j > pk->i; j--)
                    pk->aside[j] = pk->aside[j - 1];
                pk->i++;
                pk->special = 0;
                return m;
            }
            pk->i = 0;
            pk->stage = ST_UNDER;
            break;
        case ST_UNDER:
            if (pk->i < pk->nunder) {
                pk->special = 0;
                return pk->aside[MAX_MOVES - 1 - pk->i++];
            }
            pk->stage = ST_DONE;
            break;
        default:
            return 0;
        }
    }
}

static void update_quiet_stats(const Board *b, u32 m, int depth, int ply, const u32 *tried, int ntried)
{
    int bonus = depth * depth, i, p, t;
    u32 prev = ply > 0 ? pd[ply - 1].move : 0;
    if (pd[ply].killer[0] != m) {
        pd[ply].killer[1] = pd[ply].killer[0];
        pd[ply].killer[0] = m;
    }
    if (prev)
        countermove[SQUARES(b)[M_TO(prev)] & 15][M_TO(prev)] = m;
    if (OPT.history2) {
        /* 32 d^2, at most 3,872 (depth 11): a quarter of the bound per cut-off at most */
        bonus = depth > 11 ? 3872 : 32 * depth * depth;
        history2_update(b, m, bonus, ply);
        for (i = 0; i < ntried; i++)
            if (tried[i] != m)
                history2_update(b, tried[i], -bonus, ply);
        return;
    }
    history[SQUARES(b)[M_FROM(m)] & 15][M_TO(m)] += bonus;
    for (i = 0; i < ntried; i++)
        if (tried[i] != m)
            history[SQUARES(b)[M_FROM(tried[i])] & 15][M_TO(tried[i])] -= bonus;
    if (history[SQUARES(b)[M_FROM(m)] & 15][M_TO(m)] > 400000) {
        /* Keep history below the killer band; halving keeps the order. */
        for (p = 0; p < 16; p++)
            for (t = 0; t < 128; t++)
                history[p][t] /= 2;
    }
}

/* ---- quiescence ---- */

/*
 * The quiescence is written once in C (qsearch_c) and, with ASM68K_QSEARCH, in 68000 assembly
 * (m68k/68000/qsearch.s, m68k/68020-040/qsearch.s; 17 Dec 2026). Both search their children with
 * themselves, so that with ASM68K_CHECK the two trees from each call of the search can be
 * compared whole; the evasions of a side in check stay in C for both, with the child search
 * as a parameter.
 */
typedef int (*QsFn)(int alpha, int beta, int ply, int check);
static int qsearch_c(int alpha, int beta, int ply, int check);
static int qs_root;             /* the ply at which the main search entered the quiescence */

/* Search one capture, promotion or evasion of the quiescence with qs; its score from our side. */
static int qsearch_move(u32 m, int alpha, int beta, int ply, QsFn qs)
{
    int child_check = gives_check(B, m), v;
    make_move(B, m);
    v = -qs(-beta, -alpha, ply + 1, child_check);
    unmake_move(B);
    return v;
}

/*
 * In check every evasion is searched and there is no standing pat: a mate found at the end of
 * a capture sequence must be seen as a mate.
 */
static int qsearch_evasions(int alpha, int beta, int ply, QsFn qs)
{
    u32 moves[MAX_MOVES];
    int scores[MAX_MOVES];
    int n, i, best, v;
    n = gen_legal(B, moves);
    if (n == 0)
        return -MATE + ply;
    best = -INF;
    for (i = 0; i < n; i++)
        scores[i] = (M_FLAGS(moves[i]) & F_CAPTURE) ? S_GOODCAP + mvv_lva(B, moves[i]) : 0;
    for (i = 0; i < n; i++) {
        pick_stable(moves, scores, n, i);
        v = qsearch_move(moves[i], alpha, beta, ply, qs);
        if (stop)
            return 0;
        if (v > best) {
            best = v;
            if (v > alpha) {
                alpha = v;
                if (v >= beta)
                    return best;
            }
        }
    }
    return best;
}

#ifdef ASM68K_QSEARCH
int qsearch_68k(int alpha, int beta, int ply, int check);
static int qsearch_evasions_68k(int alpha, int beta, int ply)
{
    return qsearch_evasions(alpha, beta, ply, qsearch_68k);
}

/*
 * What the routine reads and calls: the search's state by address, and the functions it
 * reaches through the C, as this build resolves them (the routines themselves, or their
 * ASM68K_CHECK forms). Offsets fixed by m68k/gen/gen_asm68k.py (QS_*), checked at start-up.
 */
typedef struct {
    Board **b;
    int *stop, *seldepth;
    u32 *nodes_lo, *nodes_hi;   /* the node count's low word, and its high word (or 0) */
    int (*evaluate)(const Board *b);
    int (*gives_check)(const Board *b, u32 m);
    void (*make)(Board *b, u32 m);
    void (*unmake)(Board *b);
    int (*gen_captures)(const Board *b, u32 *moves);
    int (*see_ge)(Board *b, u32 m, int t);
    int (*legal)(Board *b, u32 m);
    void (*poll)(void);
    int (*evasions)(int alpha, int beta, int ply);
    int (*insufficient)(const Board *b);
    int (*in_check)(const Board *b);
    int *opt_delta, *opt_see_qs;
} QsEnv;
QsEnv qs_env = {
    &B, &stop, &seldepth,
#if WILLI_HAVE_U64
    (u32 *)&nodes + 1, (u32 *)&nodes,      /* the 68k is big-endian: the low word second */
#else
    (u32 *)&nodes, (u32 *)0,
#endif
    evaluate, gives_check, make_move, unmake_move, gen_pseudo_captures, see_ge,
    legal_not_in_check, poll, qsearch_evasions_68k, insufficient_material, in_check,
    &search_options.delta, &search_options.see_qs
};
#include <stddef.h>
#include "m68k/layout.h"
static int qs_layout_ok(void)
{
    return offsetof(QsEnv, nodes_lo) == ASM_QS_NODES_LO && offsetof(QsEnv, evaluate) == ASM_QS_EVALUATE
        && offsetof(QsEnv, gives_check) == ASM_QS_GIVES_CHECK && offsetof(QsEnv, make) == ASM_QS_MAKE
        && offsetof(QsEnv, unmake) == ASM_QS_UNMAKE && offsetof(QsEnv, gen_captures) == ASM_QS_GEN_CAPTURES
        && offsetof(QsEnv, see_ge) == ASM_QS_SEE_GE && offsetof(QsEnv, legal) == ASM_QS_LEGAL
        && offsetof(QsEnv, poll) == ASM_QS_POLL && offsetof(QsEnv, evasions) == ASM_QS_EVASIONS
        && offsetof(QsEnv, insufficient) == ASM_QS_INSUFFICIENT && offsetof(QsEnv, in_check) == ASM_QS_IN_CHECK
        && offsetof(QsEnv, opt_delta) == ASM_QS_OPT_DELTA && offsetof(QsEnv, opt_see_qs) == ASM_QS_OPT_SEE_QS
        && offsetof(QsEnv, stop) == ASM_QS_STOP && offsetof(QsEnv, seldepth) == ASM_QS_SELDEPTH
        && offsetof(QsEnv, nodes_hi) == ASM_QS_NODES_HI && MAX_PLY == 128;
}
#ifdef ASM68K_CHECK
/* The routine and the C from the same position, each with its whole tree: the score, the node
 * count, the selective depth and the stop flag must agree. */
static int qsearch(int alpha, int beta, int ply, int check)
{
    u64 n0 = nodes, na;
    int sd0 = seldepth, st0 = stop, sda, sta, va, vc;
    qs_root = ply;
    if (OPT.qs_tt || OPT.qs_checks)
        return qsearch_c(alpha, beta, ply, check);     /* no twin yet: see below */
    va = qsearch_68k(alpha, beta, ply, check);
    na = nodes, sda = seldepth, sta = stop;
    nodes = n0, seldepth = sd0, stop = st0;
    vc = qsearch_c(alpha, beta, ply, check);
    if (va != vc || na != nodes || sda != seldepth || sta != stop) {
        char fen[100];
        get_fen(B, fen);
        fprintf(stderr, "qsearch: 68k %d, C %d (nodes %lu, %lu) at %s\n", va, vc,
                (unsigned long)na, (unsigned long)nodes, fen);
        abort();
    }
    return vc;
}
#else
/* Willi II's quiescence (SearchOptions.qs_tt, qs_checks) has no assembly twin yet: with
 * either option on, the C searches on every target. */
static WILLI_INLINE int qsearch(int alpha, int beta, int ply, int check)
{
    qs_root = ply;
    return OPT.qs_tt || OPT.qs_checks ? qsearch_c(alpha, beta, ply, check)
                                      : qsearch_68k(alpha, beta, ply, check);
}
#endif
#else
static WILLI_INLINE int qsearch(int alpha, int beta, int ply, int check)
{
    qs_root = ply;
    return qsearch_c(alpha, beta, ply, check);
}
#endif

/*
 * The quiescence search. 'check': whether the side to move is in check, when the caller knows
 * (the check test of the move that led here, gives_check, is cheaper than an attack scan), or
 * -1.
 *
 * Out of check: stand pat, then the captures and queen promotions victim by victim:
 * promotions first, then the captures of the queens, rooks, bishops, knights and pawns, each
 * victim's attackers least valuable first (MVV-LVA, ties in generation order). Legality is
 * tested per move just before it is searched (most moves never are: a cut-off or delta
 * pruning comes first), and once a victim is too small for delta pruning every later one is
 * too, so the rest are dropped together.
 */
/*
 * Willi II (SearchOptions.qs_tt; off in Willi I): the quiescence consults the transposition
 * table as the main search does. Willi I's quiescence neither probed nor stored, so every
 * capture sequence that a transposition reaches again was searched again, and the frontier,
 * where most nodes of a fixed-depth search lie, is also where transpositions are most frequent
 * (Breuker, Uiterwijk and van den Herik, cited in tt.c, measured the table's gain growing with
 * the share of positions reached twice). Out of check:
 *   - a stored bound decides at once when it is exact or lies outside the window (every
 *     stored depth is >= 0, the quiescence's own);
 *   - the stored static evaluation replaces evaluate();
 *   - a stored bound on the right side of the static evaluation sharpens the stand-pat value
 *     (a lower bound above it, an upper bound below it): a searched value is better
 *     information than a static one;
 *   - the stored move, when it is among this node's captures, is searched first;
 *   - the result of a node that searched its captures is stored with depth 0 and its bound;
 *     tt_store_q() never displaces a deeper result of the same position. A stand-pat cut-off
 *     is not stored: storing it as well cost more than it saved (17 Dec 2026, bench to depth
 *     10: with a 16 MB table 6,810,804 nodes with those stores and 6,793,750 without; with a
 *     1 MB table, where the quiescence's results crowd the main search's out, 9,013,412 and
 *     8,416,797; Willi I 8,924,707 and 9,512,173).
 */
static int qsearch_c(int alpha, int beta, int ply, int check)
{
    int n, i, best, stand, sev, v, incheck, alpha0, tthit = 0;
    u32 ttmove = 0, bestmove = 0;
    TTHit hit;

    nodes++;
    if ((nodes & 1023) == 0)
        poll();
    if (stop)
        return 0;
    if (ply > seldepth)
        seldepth = ply;
    if (INSUFFICIENT_MATERIAL(B))
        return 0;
    if (ply >= MAX_PLY - 2)
        return evaluate(B);

    incheck = check >= 0 ? check : in_check(B);
    if (incheck)
        return qsearch_evasions(alpha, beta, ply, qsearch_c);

    alpha0 = alpha;
    if (OPT.qs_tt && tt_probe(B, ply, &hit)) {
        if (hit.bound == TT_EXACT || (hit.bound == TT_LOWER && hit.score >= beta)
            || (hit.bound == TT_UPPER && hit.score <= alpha))
            return hit.score;
        tthit = 1;
        ttmove = hit.move;
    }
    if (tthit) {
        stand = sev = hit.eval;
        if ((hit.bound == TT_LOWER && hit.score > stand) || (hit.bound == TT_UPPER && hit.score < stand))
            stand = hit.score;
    } else {
        stand = sev = evaluate(B);
    }
    if (stand >= beta)
        return stand;
    if (stand > alpha)
        alpha = stand;
    best = stand;
    {
        /* The order key: promotions (a capture first, the bigger victim first), then the
         * victims from the queen down, each victim's attackers from the pawn up. Sorted in
         * place by insertion, stable (the lists are short: a handful of moves). */
        static const int victim_rank[8] = { 0, 5, 4, 3, 2, 1, 0, 0 };  /* by kind: Q 1st .. P 5th */
        u32 moves[MAX_MOVES];
        int keys[MAX_MOVES];
        int j;

        n = gen_pseudo_captures(B, moves);
        for (i = 0; i < n; i++) {
            u32 m = moves[i];
            int key;
            if (M_PROMO(m))
                key = (M_FLAGS(m) & F_CAPTURE) ? 8 - KIND(SQUARES(B)[M_TO(m)]) : 8;
            else
                key = 16 * victim_rank[(M_FLAGS(m) & F_EP) ? PAWN : KIND(SQUARES(B)[M_TO(m)])]
                    + KIND(SQUARES(B)[M_FROM(m)]);
            for (j = i; j > 0 && keys[j - 1] > key; j--) {
                moves[j] = moves[j - 1];
                keys[j] = keys[j - 1];
            }
            moves[j] = m;
            keys[j] = key;
        }
        if (ttmove)
            /* the table's move first (only if it is one of ours: a capture or promotion) */
            for (i = 1; i < n; i++)
                if (moves[i] == ttmove) {
                    for (j = i; j > 0; j--)
                        moves[j] = moves[j - 1];
                    moves[0] = ttmove;
                    break;
                }
        for (i = 0; i < n; i++) {
            u32 m = moves[i];
            if (!M_PROMO(m) && m != ttmove) {
                int victim = (M_FLAGS(m) & F_EP) ? PAWN : KIND(SQUARES(B)[M_TO(m)]);
                /* Delta pruning: even winning this victim cleanly cannot lift the score to
                 * alpha, and every later victim is worth no more. */
                if (OPT.delta && stand + piece_value[victim] + 200 <= alpha)
                    break;
                /* SEE: a capture by a more valuable piece that loses material is not tried. */
                if (OPT.see_qs && piece_value[KIND(SQUARES(B)[M_FROM(m)])] > piece_value[victim]
                    && !see_ge(B, m, 0))
                    continue;
            }
            if (!legal_not_in_check(B, m))
                continue;
            v = qsearch_move(m, alpha, beta, ply, qsearch_c);
            if (stop)
                return 0;
            if (v > best) {
                best = v;
                if (v > alpha) {
                    alpha = v;
                    bestmove = m;
                    if (v >= beta)
                        break;
                }
            }
        }
        /*
         * Willi II (SearchOptions.qs_checks; off in Willi I): at the first ply of the
         * quiescence, the quiet moves that give check, after the captures. A capture-only
         * quiescence stands pat in front of a mate or a forking check one move away, and
         * the main search's last ply then reports a quiet position. Checks are the one kind of
         * quiet move whose answers are few and forced (the child searches every evasion), so
         * the tree stays small; and only at the first ply, where the main search's horizon
         * lies. D. F. Beal, "A Generalised Quiescence Search Algorithm", Artificial
         * Intelligence 43/1 (1990), 85-98, treats the quiescence as a search over a class of
         * forcing moves rather than over captures alone; checks are the class added here. A
         * check that loses the checking piece (SEE < 0) is not tried.
         */
        if (OPT.qs_checks && ply == qs_root && best < beta && !stop) {
            CheckInfo ci;
            check_info(B, &ci);
            n = gen_pseudo(B, &ci, moves);
            for (i = 0; i < n; i++) {
                u32 m = moves[i];
                if ((M_FLAGS(m) & F_CAPTURE) || M_PROMO(m) || !gives_check(B, m)
                    || !see_ge(B, m, 0) || !legal(B, &ci, m))
                    continue;
                v = qsearch_move(m, alpha, beta, ply, qsearch_c);
                if (stop)
                    return 0;
                if (v > best) {
                    best = v;
                    if (v > alpha) {
                        alpha = v;
                        bestmove = m;
                        if (v >= beta)
                            break;
                    }
                }
            }
        }
    }
    if (OPT.qs_tt)
        tt_store_q(B, ply, bestmove, best, sev,
                   best >= beta ? TT_LOWER : best > alpha0 ? TT_EXACT : TT_UPPER);
    return best;
}

/* ---- the threat policy's helpers ---- */

typedef struct {
    int n;
    int sq[16];                 /* own pieces en prise */
    u32 nullthreat;             /* the opponent's reply that refuted our pass, or 0 */
} Threats;

/* The static part (the en-prise list); the null-move threat is filled in by the search. */
static void static_threats(Board *b, Threats *t)
{
    int i, us = b->side;
    t->n = 0;
    for (i = 0; i < b->pcount[us]; i++) {
        int s = b->plist[us][i], k = KIND(SQUARES(b)[s]);
        if (k == PAWN || k == KING)
            continue;
        if (en_prise(b, s))
            t->sq[t->n++] = s;
    }
}

/* Does m answer a threat: move a threatened piece, take the threatening piece, or block? */
static WILLI_INLINE int answers_threat(const Threats *t, u32 m)
{
    int from = M_FROM(m), to = M_TO(m), i;
    for (i = 0; i < t->n; i++)
        if (from == t->sq[i])
            return 1;
    if (t->nullthreat) {
        int tf = M_FROM(t->nullthreat), tt = M_TO(t->nullthreat);
        int d = dir_between[tt - tf + 119];
        if (from == tt || to == tf)
            return 1;
        /* Interposing on a slider's line: 'to' lies strictly between tf and tt. */
        if (d && dir_between[to - tf + 119] == d && dir_between[tt - to + 119] == d)
            return 1;
    }
    return 0;
}

static int has_nonpawn(const Board *b, int c)
{
    int i;
    for (i = 0; i < b->pcount[c]; i++) {
        int k = KIND(SQUARES(b)[b->plist[c][i]]);
        if (k != PAWN && k != KING)
            return 1;
    }
    return 0;
}

/*
 * LEO's check-extension rule (FCXS; +5.8 Elo [-0.6, +12.2] in LEO's self-play test, +13.2
 * [+4.8, +21.5] together with its king-side table change): does the check that led to this node keep its extension? Not when
 * the side in check wins the checking piece in a plain exchange (SEE > 0, and more than the
 * checking move itself took); yes when nothing reaches it, when the exchange does not pay,
 * or when the check is discovered (the king stays attacked with the checker lifted). Most
 * checks near the leaves only lose the checker; their extra ply buys depth elsewhere. A
 * sacrificial check is given up by design (LEO lost one mate in 3 of 30 at depth 5).
 * Pins of the side in check are not seen, as in every SEE here.
 */
static int safe_check(Board *b)
{
    const Undo *u;
    int to, us = b->side, them = us ^ 1, s, p, took, discovered;
    if (b->ply == 0)
        return 1;                   /* a position set up in check: no move to judge */
    u = &b->hist[b->ply - 1];
    to = M_TO(u->move);
    s = least_attacker(b, to, us);
    if (s == NO_SQ)
        return 1;
    took = u->captured != EMPTY ? piece_value[KIND(u->captured)] : 0;
    /* gain <= 0 or gain <= took (took >= 0): the exchange does not pay (see_ge) */
    if (!see_ge(b, MOVE(s, to, 0, F_CAPTURE), took + 1))
        return 1;
    p = SQUARES(b)[to];
    SQUARES(b)[to] = EMPTY;
    discovered = attacked(b, b->king[us], them);
    SQUARES(b)[to] = p;
    return discovered;
}

/* ---- the main search ---- */

static int search(int alpha, int beta, int depth, int ply, int verify, int do_null, int check)
{
    u32 tried[MAX_MOVES], mv;
    Picker pk;
    int n, v, best, legal, ntried = 0, incheck, eval, is_pv = beta - alpha > 1;
    int alpha0, fail_high = 0, extended = 0, threats_known;
    u32 ttmove = 0, bestmove = 0;
    TTHit hit;
    int tthit = 0;
    Threats th;

    pvlen[ply] = ply;               /* also for the quiescence, which keeps no PV */
    if (depth <= 0)
        return qsearch(alpha, beta, ply, check);

    nodes++;
    if ((nodes & 1023) == 0)
        poll();
    if (stop)
        return 0;
    pd[ply].best = 0;
    if (ply > seldepth)
        seldepth = ply;

    if (ply > 0) {
        if (B->fifty >= 100 || is_repetition(B) || INSUFFICIENT_MATERIAL(B))
            return 0;
        /* Mate distance pruning: no line from here can beat a mate already found nearer the root. */
        if (alpha < -MATE + ply)
            alpha = -MATE + ply;
        if (beta > MATE - ply - 1)
            beta = MATE - ply - 1;
        if (alpha >= beta)
            return alpha;
        if (ply >= MAX_PLY - 4)
            return evaluate(B);
    }
    alpha0 = alpha;

    incheck = check >= 0 ? check : in_check(B);
    if (incheck && OPT.check_ext && ply < 2 * root_depth + 8 && (!OPT.safe_checks || safe_check(B))) {
        depth++;
        extended = 1;
    }

    if (OPT.tt && tt_probe(B, ply, &hit)) {
        tthit = 1;
        ttmove = hit.move;
        if (!is_pv && hit.depth >= depth
            && (hit.bound == TT_EXACT || (hit.bound == TT_LOWER && hit.score >= beta)
                || (hit.bound == TT_UPPER && hit.score <= alpha))) {
            pd[ply].best = ttmove;  /* the parent's null-move threat detection reads it */
            return hit.score;
        }
    }

    /* The table keeps the static evaluation of the position (tt_store below): a hit saves
     * the evaluation. A hit from a node in check stores none (0), but the same position is
     * in check here too, so its value is never read. */
    eval = incheck ? -INF : tthit ? hit.eval : evaluate(B);
    /* The en-prise list costs two attacker scans per piece, and most nodes never ask for it
     * (a cut-off comes first, or no rule that consults it applies): it is built on first use. */
    th.n = 0;
    th.nullthreat = 0;
    threats_known = incheck || !OPT.threat_policy;
#define NEED_THREATS() do { if (!threats_known) { static_threats(B, &th); threats_known = 1; } } while (0)

    /* Reverse futility (static null move): far above beta near the leaves, and no threat. */
    if (OPT.rfp && !is_pv && !incheck && ply > 0 && depth <= 3
        && beta > -MATE_BOUND && beta < MATE_BOUND && eval - 100 * depth >= beta) {
        NEED_THREATS();
        if (th.n == 0)
            return eval;
    }

    /* Verified null-move pruning (David-Tabibi and Netanyahu, Fig. 3). */
    if (OPT.nullmove && !is_pv && !incheck && do_null && ply > 0 && depth >= 2
        && eval >= beta && has_nonpawn(B, B->side)) {
        int R = 3;
        make_null(B);
        pd[ply].move = 0;
        pd[ply + 1].best = 0;       /* a child that drops into the quiescence leaves no move */
        v = -search(-beta, -beta + 1, depth - 1 - R, ply + 1, verify, 0, 0);   /* after a pass: no check */
        unmake_null(B);
        if (stop)
            return 0;
        if (v >= beta) {
            if (!(OPT.verify && verify))
                return v >= MATE_BOUND ? beta : v;
            /* Verify instead of cutting: search this node one ply shallower with
             * verification off below it; a zugzwang shows up as a failure there. */
            depth--;
            verify = 0;
            fail_high = 1;
        } else {
            th.nullthreat = pd[ply + 1].best;
            if (OPT.threat_policy && v <= -MATE_BOUND && !extended && ply < 2 * root_depth + 8) {
                depth++;            /* the pass gets us mated: a mate threat */
                extended = 1;
            }
        }
    }

    /* Iterative deepening inside the node (IID): a PV node without a table move finds one first. */
    if (OPT.iid && is_pv && !ttmove && depth >= 5) {
        search(alpha, beta, depth - 2, ply, verify, 0, incheck);
        if (stop)
            return 0;
        ttmove = pd[ply].best;
    }

research:
    picker_init(&pk, B, ttmove, ply, incheck);
    best = -INF;
    bestmove = 0;
    for (n = 0, legal = 0; (mv = next_move(&pk, B)) != 0; ) {
        u32 m = mv;
        int is_cap, is_promo, checks, quiet, new_depth, r = 0, special;
        n++;                                        /* legal moves seen, pruned ones included */
        is_cap = (M_FLAGS(m) & F_CAPTURE) != 0;
        is_promo = M_PROMO(m) != 0;
        quiet = !is_cap && !is_promo;
        special = pk.special;                       /* table move, good capture, killer, countermove */
        checks = gives_check(B, m);

        /* Only a quiet, non-checking move out of check can be pruned or reduced; for such a
         * move, whether it answers a threat decides (and the threats are wanted only then). */
        if (quiet && !checks && !special && !incheck) {
            /* Futility: a quiet move near the leaves cannot lift the score to alpha. Never
             * under threat, never for an answer, never before one legal move is searched. */
            int may_prune = OPT.futility && !is_pv && legal > 0 && depth <= 2
                && alpha > -MATE_BOUND && eval + (depth == 1 ? 150 : 350) <= alpha;
            int may_reduce = OPT.lmr && depth >= 3 && legal >= 3;
            if (may_prune || may_reduce) {
                NEED_THREATS();
                if (OPT.threat_policy && answers_threat(&th, m))
                    special = 1;
                if (may_prune && !special && th.n == 0)
                    continue;
            }
        }

        make_move(B, m);

        legal++;
        pd[ply].move = m;
        new_depth = depth - 1;

        if (legal == 1) {
            v = -search(-beta, -alpha, new_depth, ply + 1, verify, 1, checks);
        } else {
            if (OPT.lmr && depth >= 3 && legal >= 4 && quiet && !incheck && !checks && !special) {
                int rel = B->side == BLACK ? RANK_OF(M_TO(m)) : 7 - RANK_OF(M_TO(m));
                int pawn_push = KIND(SQUARES(B)[M_TO(m)]) == PAWN && rel >= 5;
                /* FTHR (LEO's rule; +24.8 Elo [+12.8, +37.0] in LEO's self-play test): a quiet move whose
                 * piece now attacks a more valuable enemy piece, or an undefended one, threatens
                 * to win material next ply; reducing it hid the refutations that LEO's study
                 * found. It is the attacker's side of the threat policy above. */
                if (!pawn_push && !(OPT.threat_moves && threatens(B, M_TO(m)))) {
                    r = lmr_table[depth < 63 ? depth : 63][legal < 63 ? legal : 63];
                    if (is_pv)
                        r--;
                    if (OPT.threat_policy && (th.n || th.nullthreat))
                        r--;
                    if (r < 0)
                        r = 0;
                    if (new_depth - r < 1)
                        r = new_depth - 1 > 0 ? new_depth - 1 : 0;
                }
            }
            if (OPT.pvs) {
                v = -search(-alpha - 1, -alpha, new_depth - r, ply + 1, verify, 1, checks);
                if (v > alpha && r)
                    v = -search(-alpha - 1, -alpha, new_depth, ply + 1, verify, 1, checks);
                if (v > alpha && v < beta)
                    v = -search(-beta, -alpha, new_depth, ply + 1, verify, 1, checks);
            } else {
                v = -search(-beta, -alpha, new_depth - r, ply + 1, verify, 1, checks);
                if (v > alpha && r)
                    v = -search(-beta, -alpha, new_depth, ply + 1, verify, 1, checks);
            }
        }
        unmake_move(B);
        if (stop)
            return 0;
        if (quiet)
            tried[ntried++] = m;

        if (v > best) {
            best = v;
            bestmove = m;
            pd[ply].best = m;
            if (v > alpha) {
                int j;
                alpha = v;
                pv[ply][ply] = m;
                for (j = ply + 1; j < pvlen[ply + 1]; j++)
                    pv[ply][j] = pv[ply + 1][j];
                pvlen[ply] = pvlen[ply + 1] > ply + 1 ? pvlen[ply + 1] : ply + 1;
                if (v >= beta) {
                    if (quiet)
                        update_quiet_stats(B, m, depth, ply, tried, ntried);
                    break;
                }
            }
        }
    }

    if (n == 0)                     /* no legal move: mate or stalemate */
        return incheck ? -MATE + ply : 0;
    if (legal == 0)                 /* every move was pruned: only possible with futility */
        return alpha0 > eval ? alpha0 : eval;

    /* Verification failed to confirm the null cut-off: a zugzwang; search again at full depth. */
    if (fail_high && best < beta) {
        depth++;
        fail_high = 0;
        verify = 1;
        alpha = alpha0;
        goto research;
    }

    if (OPT.tt)
        tt_store(B, ply, bestmove, best, eval == -INF ? 0 : eval, depth,
                 best >= beta ? TT_LOWER : best > alpha0 ? TT_EXACT : TT_UPPER);
    return best;
}

/* ---- root ---- */

static void print_info(int depth, int score, long ms)
{
    char mv[6];
    int i;
    if (score >= MATE_BOUND)
        printf("info depth %d seldepth %d score mate %d", depth, seldepth, (MATE - score + 1) / 2);
    else if (score <= -MATE_BOUND)
        printf("info depth %d seldepth %d score mate -%d", depth, seldepth, (MATE + score) / 2);
    else
        printf("info depth %d seldepth %d score cp %d", depth, seldepth, score);
    {
        char num[24];
        u64_to_str(nodes, num);
        printf(" nodes %s time %ld", num, ms);
        if (ms > 0)
            printf(" nps %.0f", u64_to_double(nodes) * 1000.0 / (double)ms);
    }
    if (OPT.tt)
        printf(" hashfull %d", tt_hashfull());
    printf(" pv");
    for (i = 0; i < pvlen[0]; i++) {
        move_to_uci(pv[0][i], mv);
        printf(" %s", mv);
    }
    printf("\n");
    fflush(stdout);
}

void search_init(void)
{
#ifdef ASM68K_QSEARCH
    if (!qs_layout_ok()) {
        fprintf(stderr, "search: the quiescence routine's offsets do not match this build\n");
        abort();
    }
#endif
    tt_init(WILLI_TT_MB);
    search_clear();
}

void search_clear(void)
{
    memset(history, 0, sizeof history);
    memset(conthist, 0, sizeof conthist);
    memset(countermove, 0, sizeof countermove);
    memset(pd, 0, sizeof pd);
    tt_clear();
}

void think(Board *b, const SearchLimits *lim, SearchResult *res)
{
    int depth, score = 0, prev = 0, maxd = lim->max_depth ? lim->max_depth : MAX_PLY - 8;
    u32 best = 0, ponder = 0;
    int i;

    B = b;
    nodes = 0;
    stop = 0;
    search_stop_request = 0;
    node_limit = lim->max_nodes;
    soft_ms = lim->movetime_ms ? lim->movetime_ms : lim->soft_ms;
    hard_ms = lim->movetime_ms ? lim->movetime_ms : lim->hard_ms;
    gettimeofday(&t_start, NULL);
    tt_new_search();
    if (OPT.history2) {
        int p, t;
        for (p = 0; p < 16; p++)
            for (t = 0; t < 128; t++)
                history[p][t] /= 2;
    }
    for (i = 0; i < MAX_PLY + 4; i++) {
        pd[i].best = 0;
        pd[i].move = 0;
    }
    /* Our move and the reply have been played since the last search, so its killers are
     * two plies too deep: move them up by two. */
    for (i = 0; i + 2 < MAX_PLY + 4; i++)
        pd[i].killer[0] = pd[i + 2].killer[0], pd[i].killer[1] = pd[i + 2].killer[1];

    {
        u32 moves[MAX_MOVES];
        int n = gen_legal(b, moves);
        if (n == 0) {
            res->best = 0;
            res->score = in_check(b) ? -MATE : 0;
            res->depth = 0;
            res->nodes = 0;
            res->ms = 0;
            return;
        }
        best = moves[0];            /* never return without a legal move */
    }

    for (depth = 1; depth <= maxd; depth++) {
        int alpha = -INF, beta = INF, delta = 50;
        root_depth = depth;
        seldepth = 0;
        if (OPT.aspiration && depth >= 4 && prev > -MATE_BOUND && prev < MATE_BOUND) {
            alpha = prev - delta;
            beta = prev + delta;
        }
        for (;;) {
            score = search(alpha, beta, depth, 0, 1, 1, -1);
            if (stop)
                break;
            if (score <= alpha) {
                alpha = alpha - delta * 3 > -INF ? alpha - delta * 3 : -INF;
                delta *= 4;
            } else if (score >= beta) {
                beta = beta + delta * 3 < INF ? beta + delta * 3 : INF;
                delta *= 4;
            } else {
                break;
            }
        }
        if (stop && depth > 1)
            break;                  /* an unfinished iteration is not trusted */
        prev = score;
        if (pvlen[0] > 0) {
            best = pv[0][0];
            ponder = pvlen[0] > 1 ? pv[0][1] : 0;
        }
        res->depth = depth;
        res->seldepth = seldepth;
        res->score = score;
        if (!lim->quiet)
            print_info(depth, score, elapsed_ms());
        if (stop)
            break;
        if (soft_ms && elapsed_ms() >= soft_ms)
            break;
        if (score >= MATE_BOUND && MATE - score <= depth)
            break;                  /* a mate found and proven within the full width */
    }
    res->best = best;
    res->ponder = ponder;
    res->nodes = nodes;
    res->ms = elapsed_ms();
}

/* ---- the correctness gate's reference ---- */

/*
 * Plain fail-hard alpha-beta in generation order, with the same quiescence and the same
 * draw rules, and nothing else. With every selective option off, the main search's root
 * value must equal this one's at every depth: move ordering, PVS and aspiration windows
 * change the work, never the minimax value.
 */
int alphabeta_reference(Board *b, int alpha, int beta, int depth, int ply, u64 *n)
{
    u32 moves[MAX_MOVES];
    int i, cnt, v;
    B = b;
    if (depth <= 0) {
        u64 before = nodes;
        v = qsearch(alpha, beta, ply, -1);
        *n += nodes - before;
        if (v <= alpha) return alpha;
        if (v >= beta) return beta;
        return v;
    }
    (*n)++;
    if (ply > 0 && (b->fifty >= 100 || is_repetition(b) || insufficient_material(b)))
        return alpha > 0 ? alpha : (beta < 0 ? beta : 0);
    cnt = gen_legal(b, moves);
    if (cnt == 0) {
        v = in_check(b) ? -MATE + ply : 0;
        return v <= alpha ? alpha : v >= beta ? beta : v;
    }
    for (i = 0; i < cnt; i++) {
        make_move(b, moves[i]);
        v = -alphabeta_reference(b, -beta, -alpha, depth - 1, ply + 1, n);
        unmake_move(b);
        if (v >= beta)
            return beta;
        if (v > alpha)
            alpha = v;
    }
    return alpha;
}

/* The main search with every selective option off, at a fixed depth (the gate's subject). */
int search_fixed_nosel(Board *b, int depth, u64 *n, u32 *bestmove)
{
    SearchOptions saved = search_options;
    int v;
    memset(&search_options, 0, sizeof search_options);
    search_options.pvs = 1;
    search_options.see_qs = saved.see_qs;      /* the quiescence is shared with the reference */
    search_options.delta = saved.delta;   /* the gate switches it off for both (main.c) */
    B = b;
    nodes = 0;
    stop = 0;
    node_limit = 0;
    hard_ms = soft_ms = 0;
    root_depth = depth;
    gettimeofday(&t_start, NULL);
    v = search(-INF, INF, depth, 0, 1, 1, -1);
    *n = nodes;
    *bestmove = pvlen[0] > 0 ? pv[0][0] : 0;
    search_options = saved;
    return v;
}
