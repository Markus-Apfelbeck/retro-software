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
 *      listed. With such a piece, futility is off at this node, and reverse futility counts
 *      the most valuable of them as lost (Willi I: off as well): the static evaluation
 *      counts material that is about to go.
 *   2. The null-move threat. When the null move fails low, the opponent's best reply in
 *      the null search is the threat at this node (Donninger's threat detection).[^nullthreat]
 *      If that reply mates, the node is extended by one ply (a mate-threat extension).
 *   3. Answers are never reduced or pruned: moving a threatened piece away (the static
 *      list or the threat move's target), capturing the threatening piece, or interposing
 *      on a sliding threat's line. Checks, captures with SEE >= 0, promotions, killers, the
 *      countermove and pawn pushes to the 6th and 7th rank are never reduced either.
 *   4. Under threat, every other quiet move is reduced one ply less than the table says:
 *      a counter-attack or an in-between move is the kind of resource that study's losses
 *      missed, and it is quiet. (GradedThreats keeps this for the null-move threat only.)
 *   5. Willi I had no late-move (move-count) pruning at all: it discards quiet moves by their
 *      index alone, which is the blind-spot class above. Willi II prunes by move count, but
 *      only within three plies of the horizon, never at a PV node, never under a threat and
 *      never an answer or any move of rule 3 (search(), "Late-move pruning", gives the
 *      reasoning why this does not reopen the study's blind spot).
 *   6. GradedThreats (Willi II.3 light, CalcSim Chess Amiga 500's engine) narrows rules 1, 4
 *      and 5 for a static threat: a piece en prise protects the moves that answer it (rule 3),
 *      no longer the whole node. A quiet move that leaves the piece where it is does not lift
 *      the score to alpha, since the piece goes next ply, so futility prunes it as it does
 *      without a threat, late-move pruning takes it after twice the usual count, and its
 *      reduction is the table's. The null-move threat keeps its protection in full.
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
 *   table's form is the lineage's, its constants Willi II's (tools/gen_lmr.py).
 * [^nullthreat]: C. Donninger, "Null Move and Deep Search: Selective-Search Heuristics for
 *   Obtuse Chess Programs", ICCA Journal 16/3 (1993), 137-143.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <sys/time.h>
#include "search.h"
#include "movegen.h"
#include "eval.h"
#include "net.h"
#include "see.h"
#include "perft.h"
#include "lmr.h"
#include "call68k.h"

/* The build's profile (config.h) sets Willi II's options: late-move pruning, History2, the
 * stronger reductions and the deeper reverse futility in both Willi II profiles, QSearchTT,
 * the continuation history, (Willi III) LazyEval and (Willi III.2) GatedVerify in the full
 * one, and PartialRoot in both (Willi II.1 light, Willi III.1). TTEval, GradedThreats, Razoring
 * and SecondFit (eval.c) are on in the full one (Willi III.3) and off in the light one, where
 * CalcSim Chess Amiga 500 turns them on for itself (amiga/a500.c). */
#define W2_ON (WILLI_PROFILE >= WILLI_PROFILE_LIGHT)
#define W2_FULL (WILLI_PROFILE == WILLI_PROFILE_FULL)
#define W2_CONT (WILLI_PROFILE == WILLI_PROFILE_FULL && WILLI_CONTHIST)
SearchOptions search_options = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0,
                                 W2_ON, W2_ON, W2_FULL, W2_FULL, W2_CONT, W2_ON, W2_ON, W2_FULL, W2_ON, W2_FULL, W2_FULL, W2_FULL, 0, 0 };
#ifdef WILLI_FIXED_OPTIONS
/* A program that never changes its options can have them as constants: on the 68000 reading one costs
 * 20 clocks and the test of it 8 to 12, some thirty times a node, and the code that they switch off need not be
 * loaded. The options named are 1, all others 0; think() refuses to run if search_options says otherwise. The time
 * bank alone may change while the program runs ("average on"): think() reads it from search_options. */
static const SearchOptions fixed_options = {
    .tt = 1, .pvs = 1, .aspiration = 1, .nullmove = 1, .verify = 1, .rfp = 1, .futility = 1, .lmr = 1, .see_qs = 1,
    .delta = 1, .check_ext = 1, .threat_policy = 1, .iid = 1, .lmp = 1, .history2 = 1, .stronger_reductions = 1,
    .deep_rfp = 1, .partial_root = 1, WILLI_FIXED_OPTIONS
};
#define OPT fixed_options
#else
#define OPT search_options
#endif

int search_profile = WILLI_PROFILE;

/* The search constants under test, settable in a -DWILLI_TUNE build only (UCI "T_...", uci.c); any other build has them
 * as constants, so that a test build with the defaults searches the release's tree. 0 switches the rules not in the
 * release off. */
#ifdef WILLI_TUNE
#define TUNE(name, value) int name = value;
#define TUNE2(name, value, net) int name = value;       /* NetMargins sets them all: uci.c */
#else
#define TUNE(name, value) enum { name = value };
#define TUNE2(name, value, net) enum { name##_HAND = value, name##_NET = net };
#endif
#include "tune.h"
#undef TUNE
#undef TUNE2
#ifndef WILLI_TUNE
#define BY_EVAL(hand, net) (OPT.net_margins ? net : hand)
#define T_RFP BY_EVAL(T_RFP_HAND, T_RFP_NET)
#define T_FUT1 BY_EVAL(T_FUT1_HAND, T_FUT1_NET)
#define T_FUT2 BY_EVAL(T_FUT2_HAND, T_FUT2_NET)
#define T_LMP1 BY_EVAL(T_LMP1_HAND, T_LMP1_NET)
#define T_LMP2 BY_EVAL(T_LMP2_HAND, T_LMP2_NET)
#define T_LMP3 BY_EVAL(T_LMP3_HAND, T_LMP3_NET)
#define T_LMPG BY_EVAL(T_LMPG_HAND, T_LMPG_NET)
#define T_ASP BY_EVAL(T_ASP_HAND, T_ASP_NET)
#define T_RAZ BY_EVAL(T_RAZ_HAND, T_RAZ_NET)
#define T_RAZD BY_EVAL(T_RAZD_HAND, T_RAZD_NET)
#define T_LMP4 BY_EVAL(T_LMP4_HAND, T_LMP4_NET)
#define T_LMRM BY_EVAL(T_LMRM_HAND, T_LMRM_NET)
#define T_HLMR BY_EVAL(T_HLMR_HAND, T_HLMR_NET)
#define T_RFL BY_EVAL(T_RFL_HAND, T_RFL_NET)
#define T_RFPE BY_EVAL(T_RFPE_HAND, T_RFPE_NET)
#define T_PRN BY_EVAL(T_PRN_HAND, T_PRN_NET)
#define T_NULLE BY_EVAL(T_NULLE_HAND, T_NULLE_NET)
#define T_TMR BY_EVAL(T_TMR_HAND, T_TMR_NET)
#define T_NVU BY_EVAL(T_NVU_HAND, T_NVU_NET)
#define T_TBN BY_EVAL(T_TBN_HAND, T_TBN_NET)
#define T_TBL BY_EVAL(T_TBL_HAND, T_TBL_NET)
#define T_TBX BY_EVAL(T_TBX_HAND, T_TBX_NET)
#endif

/* The model of the 68000's clocks (a -DWILLI_TUNE -DWILLI_CLOCKS build, on the host): each kind of work the search does is counted and
 * weighed in clocks (work_clocks[], fitted to m68k-run's exact 68000), so that two settings can be given the same time
 * and not the same nodes: a rule that prunes moves costs clocks at the node that prunes them. With T_CLK a node limit N
 * stands for N * T_CLK clocks. No other build has any of it. */
enum { W_MAIN, W_MEVAL, W_GENCAP, W_GENQUIET, W_QUIETS, W_MOVES, W_THREATS, W_ENPRISE, W_EVASIONS,
       W_QS, W_QEVAL, W_QGEN, W_QCAPS, W_QCHECK, W_THREATENS, W_N };
#ifdef WILLI_CLOCKS
unsigned long work_counts[W_N];
long work_clocks[W_N];
static double work;
#define WORK(k, n) (work_counts[k] += (n), work += (double)work_clocks[k] * (n))
#else
#define WORK(k, n) ((void)0)
#endif

int profile_by_name(const char *name)
{
    return strcmp(name, "full") == 0 ? WILLI_PROFILE_FULL : strcmp(name, "light") == 0 ? WILLI_PROFILE_LIGHT
         : strcmp(name, "willi-I") == 0 ? WILLI_PROFILE_I : -1;
}

/* The options of a profile (config.h), the build's defaults included: the selectivity of
 * Willi I stays on in every profile; each Willi II change is on from the light profile up,
 * QSearchTT, the continuation history, LazyEval and GatedVerify only in the full one (on the
 * 68000 the first three each cost more time than they gained, and GatedVerify was measured on
 * the 68040 alone: CHANGELOG.md). Mobility and KingAttack were in the
 * full profile of Willi II; Willi III has them off everywhere (config.h). The options not yet
 * measured (PawnStructure, PieceTerms, ThreatMoves, SafeChecks) are left as they are. */
void search_set_profile(int profile)
{
    int w2 = profile >= WILLI_PROFILE_LIGHT, full = profile == WILLI_PROFILE_FULL;
    search_options.lmp = search_options.history2 = search_options.stronger_reductions = search_options.deep_rfp = w2;
    search_options.partial_root = w2;          /* Willi II.1 light and Willi III.1 (21 Dec 2026) */
    search_options.qs_tt = search_options.lazy_eval = full;
    search_options.gated_verify = full;        /* Willi III.2 (21 Dec 2026) */
    search_options.tt_eval = search_options.graded_threats = search_options.razoring = full;     /* Willi III.3 (22 Dec 2026) */
    search_options.cont_hist = full && WILLI_CONTHIST;
    eval_passer_kings = eval_pawn_endings = eval_kpk = w2;
    eval_mobility = eval_king_attack = 0;     /* Willi III: off in every profile (config.h) */
    if (eval_tuned != w2 || eval_second_fit != full) {
        eval_second_fit = full;     /* Willi III.3: the second fit of the weights */
        eval_use_tuned(w2);         /* rebuilds the tables and clears the pawn table */
    }
    search_profile = profile;
}

/* ---- state of one search ---- */

typedef struct {
    u32 killer[2];
    u32 best;                   /* best move found at this node (read by the parent's null move) */
    u32 move;                   /* move made from this node towards the child */
} PlyData;

/*
 * Below the root m68k/68000-late/search.s searches in a program for the 68000 that has its options as constants
 * (WILLI_SEARCH68K); the C is then the root's search. In every program that carries the
 * routine it reads these by name.
 */
#if defined(ASM68K) && defined(ASM68K_SET68000) && WILLI_LATE_SUMS && !WILLI_CONTHIST
#define SHARED
#define NODE_TICK
#if defined(WILLI_CALL68K)
#define WILLI_SEARCH68K
int search_68k(int alpha, int beta, int depth, int ply, int verify, int check);
#endif
#else
#define SHARED static
#endif
static Board *B;
static u64 node_limit;
SHARED u64 nodes;
SHARED int stop, seldepth, root_depth;
/* The count of the nodes. The routines of m68k/68000-late count in one byte by eights: its carry is the 32nd node, at which the
 * search looks at the clock, and only then the long words are touched; `nodes` is a multiple of 32 there. They leave the
 * selective depth out as well, which a small program does not show: it reports the iteration's depth. */
#ifdef NODE_TICK
#if WILLI_POLL != 32
#error "node_tick counts to 32"
#endif
SHARED unsigned char node_tick;
#define NODES() (nodes + (node_tick >> 3))
#define SET_NODES(n) (nodes = (n) & ~(u64)31, node_tick = (unsigned char)((unsigned)((n) & 31) << 3))
#define COUNT_NODE() do { if ((node_tick = (unsigned char)(node_tick + 8)) == 0) { nodes += 32; poll(); } } while (0)
#define DEEPEST(ply) ((void)0)
#else
#define NODES() nodes
#define SET_NODES(n) (nodes = (n))
#define COUNT_NODE() do { if ((++nodes & (WILLI_POLL - 1)) == 0) poll(); } while (0)
#define DEEPEST(ply) do { if ((ply) > seldepth) seldepth = (ply); } while (0)
#endif
static u32 root_proven;             /* T_PRN: the root move whose null-window search at the iteration's depth came back above alpha, while its
                                     * full-window search runs; 0 when that search has ended */
static u32 root_raised;             /* the root move last searched to the end above alpha at the iteration's depth */
static int root_alpha;              /* the lower bound of the root's window, which T_RFL may take down */

/* "Move now" from a GUI: the search does not read stdin while it thinks, so the app signals
 * the engine (SIGUSR1, uci.c) and the handler sets this; poll() turns it into a stop at its
 * next call. Clearing it at the start of every search makes a late signal harmless. */
volatile int search_stop_request;
static long soft_ms, hard_ms;
static struct timeval t_start;
SHARED PlyData pd[MAX_PLY + 4];
SHARED int history[16][128];
SHARED u32 countermove[16][128];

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
#if WILLI_CONTHIST
static short conthist[CONT_KEYS][CONT_KEYS];
#endif
#if WILLI_CONTHIST
static short *cont_row1[MAX_PLY + 4], *cont_row2[MAX_PLY + 4];  /* this node's context rows, or 0 */
#endif

/* (piece, square) as 0..767: the piece's colour and kind as 0..11 (times 64, from a table), the
 * 0x88 square as 0..63. */
static const short cont_piece[16] = { 0, 0, 64, 128, 192, 256, 320, 0, 0, 384, 448, 512, 576, 640, 704, 0 };
#define CONT_KEY(piece, sq) (cont_piece[(piece) & 15] + (((sq) + ((sq) & 7)) >> 1))

#if WILLI_CONTHIST
/* The context of the node at this ply: the rows of the last move and of our move before it.
 * The node at ply - 1 set its own row before it made the move that led here (its picker comes
 * first), so that row is reused; after a null move there is no context. */
static void cont_context(const Board *b, int ply)
{
    u32 prev = ply > 0 ? pd[ply - 1].move : 0;
    cont_row1[ply] = cont_row2[ply] = 0;
    if (!prev || !OPT.cont_hist)
        return;
    cont_row1[ply] = conthist[CONT_KEY(SQUARES(b)[M_TO(prev)], M_TO(prev))];
    if (ply > 1 && pd[ply - 2].move)
        cont_row2[ply] = cont_row1[ply - 1];
}
#endif

/* The order key of a quiet move under the Willi II history; also the accessor for the
 * search's reductions. */
static WILLI_INLINE int quiet_history(const Board *b, u32 m, int ply)
{
    int piece = SQUARES(b)[M_FROM(m)], to = M_TO(m), k = CONT_KEY(piece, to);
    int h = history[piece & 15][to];
#if WILLI_CONTHIST
    if (cont_row1[ply])
        h += cont_row1[ply][k];
    if (cont_row2[ply])
        h += cont_row2[ply][k];
#else
    (void)k;
    (void)ply;
#endif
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
    int piece = SQUARES(b)[M_FROM(m)], to = M_TO(m);
    int *h = &history[piece & 15][to];
#if WILLI_CONTHIST
    int k = CONT_KEY(piece, to);
    short *c;
#endif
    *h = gravity(*h, bonus);
#if WILLI_CONTHIST
    if ((c = cont_row1[ply]) != 0)
        c[k] = (short)gravity(c[k], bonus);
    if ((c = cont_row2[ply]) != 0)
        c[k] = (short)gravity(c[k], bonus);
#else
    (void)ply;
#endif
}

/* The triangular PV: row ply holds the moves from ply on, so it needs MAX_PLY + 2 - ply entries;
 * stored as a triangle (pv_row[ply] + j addresses move j of row ply), half the bytes of the
 * square array, 34 KB instead of 68 KB (18 Dec 2026, for the 68000's 512 KB machines). A build
 * may keep only the first WILLI_PV_MOVES moves of each line (config.h): the search itself uses the
 * first two of the root's, so this shortens what is printed and changes no node. */
#define PV_N (MAX_PLY + 2)
#if WILLI_PV_MOVES < PV_N
#define PV_ROW(ply) (PV_N - (ply) < WILLI_PV_MOVES ? PV_N - (ply) : WILLI_PV_MOVES)
static u32 pv_tri[PV_N * WILLI_PV_MOVES];
#else
#define PV_ROW(ply) (PV_N - (ply))
static u32 pv_tri[PV_N * (PV_N + 1) / 2];
#endif
static unsigned short pv_row[PV_N];
#define PV(ply, j) pv_tri[pv_row[ply] + (j)]
SHARED int pvlen[MAX_PLY + 2];

static long elapsed_ms(void)
{
    struct timeval t;
    gettimeofday(&t, NULL);
    return (t.tv_sec - t_start.tv_sec) * 1000L + (t.tv_usec - t_start.tv_usec) / 1000L;
}

static void poll(void)
{
#ifdef WILLI_CLOCKS
    if (T_CLK) {
        if (node_limit && work >= (double)node_limit * T_CLK)
            stop = 1;
    } else
#endif
    if (node_limit && NODES() >= node_limit)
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

/* Selection that keeps the order of equal scores: the best remaining move is brought to
 * position i and the moves before it move up by one, so ties come out in list order. */
static void pick_stable_c(u32 *moves, int *scores, int n, int i)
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

#if defined(ASM68K_SORT) && defined(ASM68K_SET68000)
void pick_stable_68k(u32 *moves, int *scores, int n, int i);
#ifdef ASM68K_CHECK
static void pick_stable(u32 *moves, int *scores, int n, int i)
{
    u32 cm[MAX_MOVES];
    int cs[MAX_MOVES];
    memcpy(cm, moves, n * sizeof *cm);
    memcpy(cs, scores, n * sizeof *cs);
    pick_stable_c(cm, cs, n, i);
    pick_stable_68k(moves, scores, n, i);
    if (memcmp(cm, moves, n * sizeof *cm) != 0 || memcmp(cs, scores, n * sizeof *cs) != 0) {
        fprintf(stderr, "pick_stable: 68k and C differ, pick %d of %d\n", i, n);
        abort();
    }
}
#else
#define pick_stable pick_stable_68k
#endif
#else
#define pick_stable pick_stable_c
#endif

/*
 * The rest of a list in pick_stable() order at once: by score, highest first, equal scores in
 * list order. That is a stable sort, and a bottom-up merge sort is one, in n log n steps where
 * picking every move costs n * n / 2 (15 Dec 2026: a profile on the 68040 had a third of
 * next_move in pick_stable, most of it in the quiet stages of nodes that try every move). The
 * order, and so the search, is the same; -DPICK_CHECK compares it with the picks on a copy.
 */
static void sort_stable_c(u32 *moves, int *scores, int n)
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
        pick_stable_c(cm, cs, n, i);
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

/*
 * sort_stable(): the C above or, with ASM68K_SORT, m68k/sortstable.s (17 Dec 2026; 68000
 * instructions in both sets). A stable sort's order is unique; with ASM68K_CHECK both sort a copy
 * of the same lists, and the moves and scores must agree.
 */
#ifdef ASM68K_SORT
void sort_stable_68k(u32 *moves, int *scores, int n);
#ifdef ASM68K_CHECK
static void sort_stable(u32 *moves, int *scores, int n)
{
    u32 cm[MAX_MOVES];
    int cs[MAX_MOVES], i;
    for (i = 0; i < n; i++)
        cm[i] = moves[i], cs[i] = scores[i];
    sort_stable_c(cm, cs, n);
    sort_stable_68k(moves, scores, n);
    for (i = 0; i < n; i++)
        if (cm[i] != moves[i] || cs[i] != scores[i]) {
            fprintf(stderr, "sort_stable: 68k and C differ at %d of %d\n", i, n);
            abort();
        }
}
#else
#define sort_stable sort_stable_68k
#endif
#else
#define sort_stable sort_stable_c
#endif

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
    int sort_at;                /* the quiet stage sorts what is left after so many picks */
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

/*
 * The capture stage's list (17 Dec 2026: out of next_move(), as one function that m68k/pickcap.s
 * can stand for): of the n legal captures and queen promotions, in generation order, the table
 * move is dropped (it was tried); the queen promotions without capture and the captures that do
 * not lose material stay, packed to the front with their scores; the others are set aside after
 * the *nbad there. Returns the count kept.
 */
static int pick_captures_c(Board *b, u32 *moves, int *scores, int n, u32 tt, u32 *aside, int *nbad)
{
    int i, k = 0;
    for (i = 0; i < n; i++) {
        u32 c = moves[i];
        int promo = M_PROMO(c);
        if (c == tt)
            continue;
        if (M_FLAGS(c) & F_CAPTURE) {
            int victim = (M_FLAGS(c) & F_EP) ? PAWN : KIND(SQUARES(b)[M_TO(c)]);
            if ((!promo && piece_value[victim] >= piece_value[KIND(SQUARES(b)[M_FROM(c)])]) || see_ge(b, c, 0)) {
                moves[k] = c;
                scores[k++] = S_GOODCAP + capture_score(b, c);
            } else {
                aside[(*nbad)++] = c;
            }
        } else {
            moves[k] = c;
            scores[k++] = S_QPROMO;
        }
    }
    return k;
}

/* pick_captures(): the C above or, with ASM68K_PICKCAP, the routine; with ASM68K_CHECK both, the
 * C on a copy, and the kept moves, their scores and the losing captures must agree. */
#ifdef ASM68K_PICKCAP
int pick_captures_68k(Board *b, u32 *moves, int *scores, int n, u32 tt, u32 *aside, int *nbad);
#ifdef ASM68K_CHECK
static int pick_captures(Board *b, u32 *moves, int *scores, int n, u32 tt, u32 *aside, int *nbad)
{
    u32 cm[MAX_MOVES], ca[MAX_MOVES];
    int cs[MAX_MOVES], cnb = *nbad, i, kc, ka;
    for (i = 0; i < n; i++)
        cm[i] = moves[i];
    for (i = 0; i < *nbad; i++)
        ca[i] = aside[i];
    kc = pick_captures_c(b, cm, cs, n, tt, ca, &cnb);
    ka = pick_captures_68k(b, moves, scores, n, tt, aside, nbad);
    if (ka != kc || *nbad != cnb) {
        fprintf(stderr, "pick_captures: 68k %d kept %d aside, C %d kept %d aside\n", ka, *nbad, kc, cnb);
        abort();
    }
    for (i = 0; i < kc; i++)
        if (moves[i] != cm[i] || scores[i] != cs[i]) {
            fprintf(stderr, "pick_captures: 68k and C differ at %d\n", i);
            abort();
        }
    for (i = 0; i < cnb; i++)
        if (aside[i] != ca[i]) {
            fprintf(stderr, "pick_captures: the losing captures differ at %d\n", i);
            abort();
        }
    return ka;
}
#else
#define pick_captures pick_captures_68k
#endif
#else
#define pick_captures pick_captures_c
#endif

static void picker_init(Picker *pk, Board *b, u32 ttmove, int ply, int incheck)
{
    u32 prev = ply > 0 ? pd[ply - 1].move : 0;
#if WILLI_CONTHIST
    if (OPT.history2)
        cont_context(b, ply);
#endif
    pk->ply = ply;
    pk->sort_at = QUIET_PICKS;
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
SHARED const CheckInfo no_check = { 0 };    /* no checker, no pins needed */

static int playable(Picker *pk, Board *b, u32 m)
{
    (void)pk;
    return m && pseudo_legal(b, &no_check, m) && legal_not_in_check(b, m);
}

static int is_quiet_move(u32 m)
{
    return !(M_FLAGS(m) & F_CAPTURE) && M_PROMO(m) == 0;
}

/*
 * The quiet stage's list (17 Dec 2026: out of next_move(), for m68k/pickquiet.s): of the n
 * legal moves, in generation order, the under-promotions but the table move are set aside
 * downwards from aside_top, after the *nunder there; the quiet moves that are none of tried[0..3]
 * (the Picker's table move, killers and countermove, in that order) stay, packed to the front
 * with their history scores (hist: history[16][128]). Returns the count kept.
 */
static int pick_quiets_c(Board *b, u32 *moves, int *scores, int n, const u32 *tried, u32 *aside_top,
                         int *nunder, const int *hist)
{
    int i, k = 0;
    for (i = 0; i < n; i++) {
        u32 q = moves[i];
        int promo = M_PROMO(q);
        if (promo && promo != QUEEN) {
            if (q != tried[0])
                *(aside_top - (*nunder)++) = q;
            continue;
        }
        if (!is_quiet_move(q) || q == tried[0] || q == tried[1] || q == tried[2] || q == tried[3])
            continue;
        moves[k] = q;
        scores[k++] = hist[(SQUARES(b)[M_FROM(q)] & 15) * 128 + M_TO(q)];
    }
    return k;
}

/* pick_quiets(): the C above or, with ASM68K_PICKQUIET, the routine; with ASM68K_CHECK both, the
 * C on a copy, and the kept moves, their scores and the under-promotions must agree. */
#ifdef ASM68K_PICKQUIET
int pick_quiets_68k(Board *b, u32 *moves, int *scores, int n, const u32 *tried, u32 *aside_top,
                    int *nunder, const int *hist);
#ifdef ASM68K_CHECK
static int pick_quiets(Board *b, u32 *moves, int *scores, int n, const u32 *tried, u32 *aside_top,
                       int *nunder, const int *hist)
{
    u32 cm[MAX_MOVES], ca[MAX_MOVES];
    int cs[MAX_MOVES], cnu = *nunder, i, kc, ka;
    for (i = 0; i < n; i++)
        cm[i] = moves[i];
    for (i = 0; i < *nunder; i++)
        ca[MAX_MOVES - 1 - i] = *(aside_top - i);
    kc = pick_quiets_c(b, cm, cs, n, tried, ca + MAX_MOVES - 1, &cnu, hist);
    ka = pick_quiets_68k(b, moves, scores, n, tried, aside_top, nunder, hist);
    if (ka != kc || *nunder != cnu) {
        fprintf(stderr, "pick_quiets: 68k %d kept %d aside, C %d kept %d aside\n", ka, *nunder, kc, cnu);
        abort();
    }
    for (i = 0; i < kc; i++)
        if (moves[i] != cm[i] || scores[i] != cs[i]) {
            fprintf(stderr, "pick_quiets: 68k and C differ at %d\n", i);
            abort();
        }
    for (i = 0; i < cnu; i++)
        if (*(aside_top - i) != ca[MAX_MOVES - 1 - i]) {
            fprintf(stderr, "pick_quiets: the under-promotions differ at %d\n", i);
            abort();
        }
    return ka;
}
#else
#define pick_quiets pick_quiets_68k
#endif
#else
#define pick_quiets pick_quiets_c
#endif

#if defined(ASM68K_CHECK) && defined(ASM68K_SET68000) && WILLI_LATE_SUMS
/* m68k/68000-late/genquiet.s makes the list of the quiet stage at once; here beside gen_legal_ci() and pick_quiets(). */
#define QUIETS_CHECK
int gen_quiets_68k(Board *b, const CheckInfo *ci, u32 *moves, const u32 *tried, const int *hist);
static void check_gen_quiets(Board *b, const Picker *pk)
{
    struct { u32 moves[MAX_MOVES]; int scores[MAX_MOVES]; } a;
    int n = gen_quiets_68k(b, &pk->ci, a.moves, &pk->tt, &history[0][0]), i;
    if (n < 0)
        return;                     /* a pawn before its promotion: left to the two */
    for (i = 0; i < n && i < pk->n && a.moves[i] == pk->moves[i] && a.scores[i] == pk->scores[i]; i++) ;
    if (i != n || n != pk->n || pk->nunder) {
        char fen[100];
        get_fen(b, fen);
        fprintf(stderr, "gen_quiets: 68k %d moves, C %d, the first difference at %d (%lx %d, C %lx %d), %s\n", n, pk->n, i,
                (unsigned long)a.moves[i], a.scores[i], (unsigned long)pk->moves[i], pk->scores[i], fen);
        abort();
    }
}
#endif

typedef struct Threats Threats;
SHARED int gen_undropped(Board *b, const CheckInfo *ci, u32 *moves, Threats *t);

/* The best of n losing captures (n > 0; a list of a few), first in list order on a tie; it comes to the front. */
SHARED u32 best_bad_capture(Board *b, u32 *aside, int n)
{
    int j, bj = 0, bs = capture_score(b, aside[0]);
    u32 m;
    for (j = 1; j < n; j++) {
        int sj = capture_score(b, aside[j]);
        if (sj > bs)
            bj = j, bs = sj;
    }
    m = aside[bj];
    for (j = bj; j > 0; j--)
        aside[j] = aside[j - 1];
    aside[0] = m;
    return m;
}

/* The next move, or 0. pk->special: the move belongs to the bands the search does not prune
 * or reduce (table move, queen promotion, good capture, killers, countermove). drop: the node's threats if futility
 * drops every quiet move from here on, or 0: then only those it may not touch are tested, scored and sorted. */
static u32 next_move(Picker *pk, Board *b, Threats *drop)
{
    u32 m;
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
            WORK(W_GENCAP, 1);
            pk->n = pick_captures(b, pk->moves, pk->scores, pk->n, pk->tt, pk->aside, &pk->nbad);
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
            pk->n = drop ? gen_undropped(b, &pk->ci, pk->moves, drop) : gen_legal_ci(b, &pk->ci, pk->moves);
            WORK(W_GENQUIET, 1);
            WORK(W_QUIETS, pk->n);
            pk->n = pick_quiets(b, pk->moves, pk->scores, pk->n, &pk->tt, pk->aside + MAX_MOVES - 1,
                                &pk->nunder, &history[0][0]);
#ifdef QUIETS_CHECK
            if (!drop)
                check_gen_quiets(b, pk);
#endif
#if WILLI_CONTHIST
            if (OPT.history2 && (cont_row1[pk->ply] || cont_row2[pk->ply])) {
                /* Willi II: the same list, scored by the bounded and continuation history
                 * instead. pick_quiets() and its 68k twin stay as they are (and equal); the
                 * scores they wrote from the main table alone are replaced here, in C. */
                int k;
                for (k = 0; k < pk->n; k++)
                    pk->scores[k] = quiet_history(b, pk->moves[k], pk->ply);
            }
#endif
            pk->i = 0;
            pk->sorted = 0;
            pk->stage = ST_QUIET;
            break;
        case ST_QUIET:
            if (pk->i < pk->n) {
                if (pk->i == pk->sort_at && !pk->sorted) {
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
                m = best_bad_capture(b, pk->aside + pk->i, pk->nbad - pk->i);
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

SHARED void update_quiet_stats(const Board *b, u32 m, int depth, int ply, const u32 *tried, int ntried)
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

/* Lazy evaluation in the quiescence (option LazyEval): the margin by which the evaluation
 * without mobility and the king attack must clear the window. 100: at equal 68040 time against
 * Willi I, 100 gave +189.2 [+174.2, +204.9] and 150 (converted to the same scan's speed) +188.9,
 * a tie that the cheaper margin takes (19 Dec 2026). With both terms off (Willi III's default)
 * the option changes nothing. */
#ifndef LAZY_MARGIN
#define LAZY_MARGIN 100
#endif
int lazy_margin = LAZY_MARGIN;              /* UCI LazyMargin */

static int evaluate_without_mobility(const Board *b)
{
    int m = eval_mobility, k = eval_king_attack, v;
    eval_mobility = eval_king_attack = 0;
    v = evaluate(b);
    eval_mobility = m;
    eval_king_attack = k;
    return v;
}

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
/*
 * The quiescence's own floor. search_stack_floor holds back the search's frames; under it the quiescence went on without a question, each ply of it
 * a frame more (1,586 bytes on the 68000), and a row of some fifteen captures and answers to checks would have left the A500's stack.
 * A node of it whose frame lies below search_stack_low (0: no limit) searches no move:
 *   - out of check it returns its stand pat, as if there were nothing to capture: a bound that holds, for no capture has to be made;
 *   - in check it returns the static evaluation, as at the ply limit and as a node of search() below its floor. That is no mate score: the
 *     evaluation stays far inside MATE_BOUND.
 * Nothing goes into the transposition table from there. Above the floor nothing changes, node for node.
 */
char *search_stack_low = 0;
#ifndef BELOW_LOW                       /* a test asks by the ply, so that C and assembly meet it at the same nodes */
#define BELOW_LOW(ply, here) (search_stack_low && (char *)(here) < search_stack_low)
#endif

static int qsearch_evasions(int alpha, int beta, int ply, QsFn qs)
{
    u32 moves[MAX_MOVES];
    int scores[MAX_MOVES];
    int n, i, best, v;
    if (BELOW_LOW(ply, moves))
        return evaluate(B);
    n = gen_legal(B, moves);
    WORK(W_QCHECK, 1);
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
int qsearch_tt_68k(int alpha, int beta, int ply, int check);
static int qsearch_evasions_tt_68k(int alpha, int beta, int ply)
{
    return qsearch_evasions(alpha, beta, ply, qsearch_tt_68k);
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
    u32 poll_mask;              /* WILLI_POLL - 1: poll() where the node count's bits under it are 0 */
    int (*evasions_tt)(int alpha, int beta, int ply);
} QsEnv;
QsEnv qs_env = {
    &B, &stop, &seldepth,
#if WILLI_HAVE_U64
    (u32 *)&nodes + 1, (u32 *)&nodes,      /* the 68k is big-endian: the low word second */
#else
    (u32 *)&nodes, (u32 *)0,
#endif
#ifdef WILLI_CALL68K                    /* call68k.h: names of calls, not of functions */
    evaluate, gives_check_68k, make_move_68k, unmake_move_68k, gen_pseudo_captures, see_ge_scan_68k,
    legal_not_in_check_68k,
#else
    evaluate, gives_check, make_move, unmake_move, gen_pseudo_captures, see_ge,
    legal_not_in_check,
#endif
    poll, qsearch_evasions_68k, insufficient_material, in_check,
    &search_options.delta, &search_options.see_qs, WILLI_POLL - 1, qsearch_evasions_tt_68k
};
#include <stddef.h>
#include "m68k/layout.h"
#if WILLI_TT12 && !(defined(ASM_TT12) && WILLI_LATE_SUMS && defined(ASM68K_SET68000))
#error "WILLI_TT12: only m68k/68000-late knows entries of 12 bytes, and only when written for 96 sums"
#endif
#if !WILLI_TT12 && defined(ASM_TT12) && WILLI_LATE_SUMS && defined(ASM68K_SET68000)
#error "m68k/68000-late is written for entries of 12 bytes: -DWILLI_TT12=1"
#endif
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
        && offsetof(QsEnv, nodes_hi) == ASM_QS_NODES_HI && offsetof(QsEnv, poll_mask) == ASM_QS_POLL_MASK
        && offsetof(QsEnv, evasions_tt) == ASM_QS_EVASIONS_TT
#if WILLI_TT12
        && offsetof(TTEntry, what) == 4 && offsetof(TTEntry, score) == 8 && offsetof(TTEntry, eval) == 10 && sizeof(TTEntry) == 12
#else
        && offsetof(TTEntry, move) == ASM_TT_MOVE && offsetof(TTEntry, score) == ASM_TT_SCORE
        && offsetof(TTEntry, eval) == ASM_TT_EVAL && offsetof(TTEntry, depth) == ASM_TT_DEPTH
        && offsetof(TTEntry, bound) == ASM_TT_BOUND && offsetof(TTEntry, age) == ASM_TT_AGE
        && sizeof(TTEntry) == ASM_TT_SIZE
#endif
        && MATE_BOUND == ASM_TT_MATE_BOUND
        && MAX_PLY == 128;
}
#ifdef ASM68K_CHECK
/* The routine and the C from the same position, each with its whole tree: the score, the node
 * count, the selective depth and the stop flag must agree. With the table (qs_tt) both start
 * from the same table, what the C stored being taken back before the routine runs (tt.c
 * tt_check_begin()), and must leave the same table behind.
 * The score is not compared when both have set the stop: the C then gives 0 at once, the routine, which looks at the stop only
 * where it can have been set, may give the value of the node. Nobody uses it as a value: every caller asks for the stop before
 * it stores or returns anything; before that search() looks only whether v > alpha asks for the same move once more, and
 * the result of that search is thrown away as well. Nodes, depth and table are compared all the same. */
static int qsearch(int alpha, int beta, int ply, int check)
{
    u64 n0 = NODES(), na;
    int sd0 = seldepth, st0 = stop, sda, sta, va, vc;
    if (OPT.qs_tt) {
        if (eval_mobility || eval_king_attack)
            return qsearch_c(alpha, beta, ply, check); /* the lazy evaluation is the C's */
        tt_check_begin();
        vc = qsearch_c(alpha, beta, ply, check);
        na = NODES(), sda = seldepth, sta = stop;
        tt_check_undo();
        SET_NODES(n0), seldepth = sd0, stop = st0;
        va = qsearch_tt_68k(alpha, beta, ply, check);
        if ((va != vc && !(sta && stop)) || na != NODES() || sda != seldepth || sta != stop || !tt_check_same()) {
            char fen[100];
            get_fen(B, fen);
            fprintf(stderr, "qsearch with the table: 68k %d, C %d (nodes %lu, %lu; the table %s) at %s\n", va, vc,
                    (unsigned long)NODES(), (unsigned long)na, tt_check_same() ? "equal" : "differs", fen);
            abort();
        }
        return va;
    }
    va = qsearch_68k(alpha, beta, ply, check);
    na = NODES(), sda = seldepth, sta = stop;
    SET_NODES(n0), seldepth = sd0, stop = st0;
    vc = qsearch_c(alpha, beta, ply, check);
    if ((va != vc && !(sta && stop)) || na != NODES() || sda != seldepth || sta != stop) {
        char fen[100];
        get_fen(B, fen);
        fprintf(stderr, "qsearch: 68k %d, C %d (nodes %lu, %lu) at %s\n", va, vc,
                (unsigned long)na, (unsigned long)NODES(), fen);
        abort();
    }
    return vc;
}
#else
/* With the table (SearchOptions.qs_tt) the routine is qsearch_tt_68k; the evaluation's mobility and
 * king attack, with their lazy evaluation, stay in the C. */
static WILLI_INLINE int qsearch(int alpha, int beta, int ply, int check)
{
#ifndef WILLI_FIXED_OPTIONS
    if (!OPT.qs_tt)
        return qsearch_68k(alpha, beta, ply, check);
    if (eval_mobility || eval_king_attack)
        return qsearch_c(alpha, beta, ply, check);
#endif
#if defined(WILLI_SEARCH68K) && ASM_T_TMR       /* search.s has its own question for T_TMR; the root asks it, too */
#define threatens(b, s) CALL68K("_threatens_68k_r", b, 4 * (s), 0)
#endif
    return qsearch_tt_68k(alpha, beta, ply, check);
}
#endif
#else
#define qsearch qsearch_c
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

    COUNT_NODE();
    WORK(W_QS, 1);
    if (stop)
        return 0;
    DEEPEST(ply);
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
    } else if (OPT.lazy_eval && (eval_mobility || eval_king_attack)) {
        /* Lazy evaluation (Willi full, 18 Dec 2026): the evaluation without mobility and the
         * king attack first, the 68k routine's case; only where that leaves the stand-pat
         * decision open by less than lazy_margin does the full evaluation, its scan of every
         * piece's moves, run. Far above beta or far below alpha, the two terms would not
         * change what the quiescence does with the value. */
        int base;
        eval_base_board = 0;
        base = evaluate_without_mobility(B);
        if (base - lazy_margin >= beta || base + lazy_margin <= alpha) {
            stand = sev = base;
        } else
            stand = sev = evaluate_with_mobility(B);
    } else {
        WORK(W_QEVAL, 1);
        stand = sev = evaluate(B);
    }
    if (stand >= beta)
        return stand;
    if (BELOW_LOW(ply, &hit))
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
        WORK(W_QGEN, 1);
        WORK(W_QCAPS, n);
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
                if (OPT.delta && stand + piece_value[victim] + T_DELTA <= alpha)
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
    }
    if (OPT.qs_tt)
        tt_store_q(B, ply, bestmove, best, sev,
                   best >= beta ? TT_LOWER : best > alpha0 ? TT_EXACT : TT_UPPER);
    return best;
}

/* ---- the threat policy's helpers ---- */

struct Threats {
    int n;
    int sq[16];                 /* own pieces en prise */
    u32 nullthreat;             /* the opponent's reply that refuted our pass, or 0 */
    int known;                  /* n and sq[] are filled in */
};

/* The static part (the en-prise list); the null-move threat is filled in by the search. */
static void static_threats(Board *b, Threats *t)
{
    WORK(W_THREATS, 1);
    t->n = pieces_en_prise(b, b->side, t->sq);
    t->known = 1;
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

/* The non-pawn material of side c in pawn units (knight and bishop 3, rook 5, queen 9): the
 * measure GatedVerify and T_NVU use for "at most a rook". */
static int nonpawn_units(const Board *b, int c)
{
    static const signed char units[7] = { 0, 0, 3, 3, 5, 9, 0 };
    int i, sum = 0;
    for (i = 0; i < b->pcount[c]; i++)
        sum += units[KIND(SQUARES(b)[b->plist[c][i]])];
    return sum;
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

/* Late-move pruning's reach and move counts (search()): at d plies from the horizon, the
 * first lmp_count[d] moves of a node are searched (3, 5 and 8 for d = 1, 2, 3), the later
 * quiet ones may be pruned. The counts are a first setting, about two thirds of the
 * 3 + d * d often described; at depth 8 on the bench positions they search 12 % fewer nodes
 * than Willi I, against 3 % for 3 + d * d (17 Dec 2026). */
#define LMP_DEPTH 3

/* A pawn push to the mover's 6th or 7th rank (rule 3 of the threat policy), asked before the move. */
static int advanced_pawn_push(const Board *b, u32 m)
{
    u32 rank = m & (0x70u << 7);    /* the target's, asked before the piece: no shifts for a 68000 */
    return (b->side == WHITE ? rank >= 0x50u << 7 : rank <= 0x20u << 7) && KIND(SQUARES(b)[M_FROM(m)]) == PAWN;
}

/* FTHR's question for a move not yet made: does the moved piece attack a more valuable or an
 * undefended enemy piece from its new square? Made and unmade for threatens() (see.c). */
static int threatens_after(Board *b, u32 m)
{
    int t;
    make_move(b, m);
    t = threatens(b, M_TO(m));
    unmake_move(b);
    return t;
}

/*
 * Once a rule that prunes every late quiet move holds, it holds to the end of the node: the moves left
 * need not be ranked and handed out one by one to be dropped. This keeps, in their order and with their scores, the
 * ones no such rule may touch: checks, answers to a threat and, for late-move pruning (keep_pushes), pawn pushes to the
 * 6th and 7th rank. The tree is the same.
 */
static int prune_quiets_c(Board *b, u32 *moves, int *scores, int n, const Threats *t, int keep_pushes)
{
    int i, k = 0, threat = t->n > 0 || t->nullthreat != 0;
    for (i = 0; i < n; i++) {
        u32 m = moves[i];
        if (gives_check(b, m) || (threat && answers_threat(t, m)) || (keep_pushes && advanced_pawn_push(b, m))) {
            moves[k] = m;
            scores[k++] = scores[i];
        }
    }
    return k;
}

/* prune_quiets(): the C above or, with ASM68K_PRUNEQUIET, the routine; with ASM68K_CHECK both, the C on a copy, and the
 * kept moves and their scores must agree. */
#ifdef ASM68K_PRUNEQUIET
int prune_quiets_68k(Board *b, u32 *moves, int *scores, int n, const Threats *t, int keep_pushes);
#ifdef ASM68K_CHECK
static int prune_quiets(Board *b, u32 *moves, int *scores, int n, const Threats *t, int keep_pushes)
{
    u32 cm[MAX_MOVES];
    int cs[MAX_MOVES], i, kc, ka;
    for (i = 0; i < n; i++) {
        cm[i] = moves[i];
        cs[i] = scores[i];
    }
    kc = prune_quiets_c(b, cm, cs, n, t, keep_pushes);
    ka = prune_quiets_68k(b, moves, scores, n, t, keep_pushes);
    for (i = 0; i < kc && ka == kc; i++)
        if (moves[i] != cm[i] || scores[i] != cs[i])
            ka = -1 - i;
    if (ka != kc) {
        fprintf(stderr, "prune_quiets: 68k %d, C %d of %d moves kept\n", ka, kc, n);
        abort();
    }
    return ka;
}
#else
#define prune_quiets prune_quiets_68k
#endif
#else
#define prune_quiets prune_quiets_c
#endif

/*
 * The same before the quiet moves are even tested for legality and scored: with futility settled for the node, all of them
 * but the checks and the answers to a threat would be dropped (26 Dec 2026). Of the n pseudo-legal moves of the whole list
 * these stay, in their order, and the promotions, of which the picker sets the lesser ones aside; the captures it has had.
 * What is kept is scored and sorted as before, so the moves come in the order in which they came among all others.
 */
static int keep_undropped_c(Board *b, u32 *moves, int n, const Threats *t)
{
    int i, k = 0, threat = t->n > 0 || t->nullthreat != 0;
    for (i = 0; i < n; i++) {
        u32 m = moves[i];
        if (M_PROMO(m) || (!(M_FLAGS(m) & F_CAPTURE) && (gives_check(b, m) || (threat && answers_threat(t, m)))))
            moves[k++] = m;
    }
    return k;
}

#ifdef ASM68K_PRUNEQUIET
int keep_undropped_68k(Board *b, u32 *moves, int n, const Threats *t);
#ifdef ASM68K_CHECK
static int keep_undropped(Board *b, u32 *moves, int n, const Threats *t)
{
    u32 cm[MAX_MOVES];
    int kc, ka;
    memcpy(cm, moves, (size_t)n * sizeof *moves);
    kc = keep_undropped_c(b, cm, n, t);
    ka = keep_undropped_68k(b, moves, n, t);
    if (ka != kc || memcmp(cm, moves, (size_t)kc * sizeof *moves) != 0) {
        fprintf(stderr, "keep_undropped: 68k %d, C %d of %d moves kept, or others\n", ka, kc, n);
        abort();
    }
    return ka;
}
#else
#define keep_undropped keep_undropped_68k
#endif
#else
#define keep_undropped keep_undropped_c
#endif

SHARED int gen_undropped(Board *b, const CheckInfo *ci, u32 *moves, Threats *t)
{
    u32 pseudo[MAX_MOVES];
    int n;
    if (!t->known)
        static_threats(b, t);
    if (t->n && !OPT.graded_threats)
        return gen_legal_ci(b, ci, moves);
    n = keep_undropped(b, pseudo, gen_pseudo(b, ci, pseudo), t);
    return legal_filter(b, ci, pseudo, n, moves);
}

/* ---- the main search ---- */

/* T_CORR: for each pawn structure (its key's low bits) and side to move, the mean difference between what searches found
 * and the static evaluation, in 32nds of a centipawn; the pruning rules below read the evaluation with it. A structure
 * lasts for many moves of a game, so what the searches of the last moves found is worth something in the next. */
#define CORR_N 1024
static short corr[2][CORR_N];
#define CORR(b) corr[(b)->side][(b)->pkey_lo & (CORR_N - 1)]

/* The root's moves (T_ROOT): from the second iteration on the best move first and the others by the nodes that their
 * trees took in the iteration before: a move that is hard to refute has a large tree, and of the moves that an unfinished
 * iteration still reaches these are the ones that may take the best move's place. */
static struct { u32 move; u32 nodes; } root_list[MAX_MOVES];
static int root_moves;

static void root_sort(u32 best)
{
    int i, j;
    for (i = 0; i < root_moves; i++)
        if (root_list[i].move == best)
            root_list[i].nodes = 0xffffffffu;
    for (i = 1; i < root_moves; i++) {
        u32 m = root_list[i].move, n = root_list[i].nodes;
        for (j = i; j > 0 && root_list[j - 1].nodes < n; j--)
            root_list[j] = root_list[j - 1];
        root_list[j].move = m, root_list[j].nodes = n;
    }
    for (i = 0; i < root_moves; i++)
        root_list[i].nodes = 0;
}

#ifdef WILLI_CLOCKS
/* The reductions from T_LMRA (the constant, in hundredths) and T_LMRB (the divisor, in hundredths), the table's own form
 * (tools/gen_lmr.py); made again when either has changed. */
#include <math.h>
static unsigned char lmr_tuned[64][64];
static int lmr_tuned_a = -1, lmr_tuned_b = -1;
static void lmr_make(void)
{
    int d, m;
    if (lmr_tuned_a == T_LMRA && lmr_tuned_b == T_LMRB)
        return;
    for (d = 1; d < 64; d++)
        for (m = 1; m < 64; m++) {
            double r = floor(T_LMRA / 100.0 + log(d) * log(m) * 100.0 / T_LMRB);
            lmr_tuned[d][m] = r > 0 ? (unsigned char)r : 0;
        }
    lmr_tuned_a = T_LMRA, lmr_tuned_b = T_LMRB;
}
#define LMR_R(d, m) (OPT.stronger_reductions ? lmr_tuned[d][m] : lmr_table1[d][m])
#else
#define LMR_R(d, m) (OPT.net_margins ? lmr_table_net[d][m] : OPT.stronger_reductions ? lmr_table[d][m] : lmr_table1[d][m])
#endif

#if defined(ASM68K_ANY) && WILLI_LATE_SUMS && !WILLI_CONTHIST && defined(ASM68K_SET68000)
const unsigned char *search_lmr = &lmr_table_net[0][0];

/* For m68k/68000-late/search.s: a draw by rule, asked before the node is searched; */
int search_drawn(const Board *b);
int search_drawn(const Board *b)
{
    return b->fifty >= 100 || is_repetition(b) || INSUFFICIENT_MATERIAL(b);
}

/* the line of a node whose move m has raised alpha: m and the line of the child; */
static void raise_line(int ply, u32 m);
void search_line(int ply, u32 m);
void search_line(int ply, u32 m)
{
    raise_line(ply, m);
}
#endif

#ifdef WILLI_SEARCH68K
/* The routine has the options and the constants of tune.h written in; search_init() asks whether they are these. */
static int search_layout_ok(void)
{
    return T_RFP == ASM_T_RFP && T_RFPD == ASM_T_RFPD && T_RFW == ASM_T_RFW && T_RFPE == ASM_T_RFPE && T_TMR == ASM_T_TMR && T_NVU == ASM_T_NVU && T_NVD == ASM_T_NVD && T_FUT1 == ASM_T_FUT1 && T_FUT2 == ASM_T_FUT2 && !T_FUT3
        && T_LMP1 == ASM_T_LMP1 && T_LMP2 == ASM_T_LMP2 && T_LMP3 == ASM_T_LMP3 && T_LMP4 == ASM_T_LMP4 && T_LMPG <= 4
        && LMP_DEPTH == 3 && QUIET_PICKS == 3 && T_RAZ == ASM_T_RAZ && T_RAZD == ASM_T_RAZD && !T_NULLM
        && T_NULLR == ASM_T_NULLR && T_NULLE == ASM_T_NULLE && T_NULLD == ASM_T_NULLD && T_LMRD == ASM_T_LMRD
        && T_LMRM == ASM_T_LMRM && T_LMRQ == 1 && T_HLMR == ASM_T_HLMR && !T_CORR && !T_ROOT && !T_IIR && !T_BADC
        && WILLI_POLL == 32 && OPT.tt && OPT.qs_tt && OPT.tt_eval && OPT.graded_threats && OPT.razoring && OPT.net_margins && OPT.pvs
        && OPT.nullmove && OPT.verify && OPT.rfp && OPT.deep_rfp && OPT.futility && OPT.lmr && OPT.lmp && OPT.check_ext
        && OPT.threat_policy && OPT.history2 && OPT.stronger_reductions && !OPT.lazy_eval && !OPT.gated_verify
        && !OPT.safe_checks && !OPT.threat_moves && !OPT.cont_hist
        && offsetof(PlyData, best) == 8 && offsetof(PlyData, move) == 12 && sizeof(PlyData) == 16
        && offsetof(Threats, nullthreat) == 68 && offsetof(Threats, known) == 72 && sizeof(CheckInfo) == ASM_CI_SIZE;
}
#endif

/*
 * The lowest address the search's frames may reach, or 0 for no limit (every host, the DS90; the
 * NeXT's comes from the process's stack limit, uci/main.c). A frame of search() takes about 4.5 KB on the 68000 (its move lists), and the depth of
 * the recursion is not bounded by the ply alone: IID searches the same node again two plies
 * shallower, and again inside that, so a PV node without a table move at depth d stacks about d/2
 * frames. In a lost endgame the iterations run to depth 119 within a few seconds, and on 20 Dec
 * 2026 such searches needed up to 528 KB of stack (the 68000 model). A machine with a small stack
 * (the A500's 96 KB) sets the floor; a node below it is scored as one at the ply limit. Above the
 * floor nothing changes, node for node.
 */
char *search_stack_floor = 0;

static int search(int alpha, int beta, int depth, int ply, int verify, int do_null, int check);

/* The line of a node whose move m has raised alpha: m and the line of the child. */
static void raise_line(int ply, u32 m)
{
    int j, end = pvlen[ply + 1];
    PV(ply, ply) = m;
    if (end > ply + PV_ROW(ply))
        end = ply + PV_ROW(ply);
    for (j = ply + 1; j < end; j++)
        PV(ply, j) = PV(ply + 1, j);
    pvlen[ply] = end > ply + 1 ? end : ply + 1;
}

/* search() of a child: at the horizon the quiescence at once, without a frame of search() */
static WILLI_INLINE int search_child(int alpha, int beta, int depth, int ply, int verify, int check)
{
#ifdef WILLI_SEARCH68K
    if (depth > 0) {
        pvlen[ply] = ply;           /* with a null window the routine keeps no line: its value is above alpha or there is none */
        return search_68k(alpha, beta, depth, ply, verify, check);
    }
#endif
    if (depth > 0)
        return search(alpha, beta, depth, ply, verify, 1, check);
    pvlen[ply] = ply;
    return qsearch(alpha, beta, ply, check);
}

static int search(int alpha, int beta, int depth, int ply, int verify, int do_null, int check)
{
    Board *const b = B;             /* the same for the whole search: no need to load it again */
    u32 tried[MAX_MOVES], mv;
    Picker pk;
    int n, v, best, legal, ntried = 0, incheck, eval, static_eval, is_pv = beta - alpha > 1;
    int alpha0, fail_high = 0, extended = 0, rest_pruned, futile;
    u32 ttmove = 0, bestmove = 0;
    TTHit hit;
    int tthit = 0;
    Threats th;

#ifdef WILLI_SEARCH68K
    if (ply != 0)                   /* the rest is the routine's: search_child() */
        __builtin_unreachable();
#endif
    pvlen[ply] = ply;               /* also for the quiescence, which keeps no PV */
    if (depth <= 0)
        return qsearch(alpha, beta, ply, check);

    COUNT_NODE();
    WORK(W_MAIN, 1);
    if (stop)
        return 0;
    if (search_stack_floor && (char *)tried < search_stack_floor)
        return evaluate(b);         /* no room for another frame: scored like a node at the ply limit */
    pd[ply].best = 0;
    DEEPEST(ply);

    if (ply > 0) {
        if (b->fifty >= 100 || is_repetition(b) || INSUFFICIENT_MATERIAL(b))
            return 0;
        /* Mate distance pruning: no line from here can beat a mate already found nearer the root. */
        if (alpha < -MATE + ply)
            alpha = -MATE + ply;
        if (beta > MATE - ply - 1)
            beta = MATE - ply - 1;
        if (alpha >= beta)
            return alpha;
        if (ply >= MAX_PLY - 4)
            return evaluate(b);
    }
    alpha0 = alpha;

    incheck = check >= 0 ? check : in_check(b);
    if (incheck && OPT.check_ext && ply < 2 * root_depth + 8 && (!OPT.safe_checks || safe_check(b))) {
        depth++;
        extended = 1;
    }

    if (OPT.tt && tt_probe(b, ply, &hit)) {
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
    if (incheck)
        eval = static_eval = -INF;
    else if (tthit)
        eval = static_eval = hit.eval;
    else if (OPT.lazy_eval && (eval_mobility || eval_king_attack)) {
        /* Lazy evaluation here too (see qsearch_c()): the rules below compare the static
         * evaluation with beta (reverse futility, the null move) or with alpha less at most
         * 350 (futility); far enough outside on either side, the two terms would not change
         * which rule applies. */
        int base;
        eval_base_board = 0;
        base = evaluate_without_mobility(b);
        if (base - lazy_margin >= beta || base + lazy_margin + 350 <= alpha)
            eval = static_eval = base;
        else
            eval = static_eval = evaluate_with_mobility(b);
    } else {
        WORK(W_MEVAL, 1);
        eval = static_eval = evaluate(b);
    }
    if (T_CORR && !incheck)
        eval += CORR(b) / 32;
    /* TTEval (Willi II.3 light; off in the profiles): a stored bound on the right side of
     * the static evaluation replaces it for the pruning rules below (reverse futility, the
     * null move's condition, futility): a searched bound is better information than the
     * static guess. The table keeps the static evaluation itself (static_eval). */
    if (OPT.tt_eval && tthit && !incheck && hit.score > -MATE_BOUND && hit.score < MATE_BOUND
        && ((hit.bound == TT_LOWER && hit.score > eval) || (hit.bound == TT_UPPER && hit.score < eval)))
        eval = hit.score;
    /* The en-prise list costs two attacker scans per piece, and most nodes never ask for it
     * (a cut-off comes first, or no rule that consults it applies): it is built on first use. */
    th.n = 0;
    th.nullthreat = 0;
    th.known = incheck || !OPT.threat_policy;
#define NEED_THREATS() do { if (!th.known) static_threats(b, &th); } while (0)

    /*
     * Reverse futility (static null move):[^futil] far above beta near the leaves. Willi I
     * took it within 3 plies of the horizon with a margin of 100 cp a ply, and not at all
     * with a piece en prise (rule 1 of the threat policy). Willi II reaches 6 plies with 80 cp
     * a ply, and under a static threat it no longer gives up: it takes the most valuable
     * piece en prise off the evaluation first, as lost, and cuts only if what remains still
     * clears the margin (returning that pessimistic value). That is rule 1's own reason --
     * the static evaluation counts material that is about to go -- applied as an
     * accounting instead of a veto: on the bench positions 62 % of the nodes that asked for
     * the threat list had a piece en prise, and each of them lost every pruning rule.
     * The option DeepRFP chooses Willi II's form; off, the rule is Willi I's.
     */
    if (OPT.rfp && !is_pv && !incheck && ply > 0 && depth <= (OPT.deep_rfp ? T_RFPD : 3)
        && beta > -MATE_BOUND && beta < MATE_BOUND && eval - (OPT.deep_rfp ? T_RFP : 100) * depth >= beta) {
        /* The rule needs only the most valuable piece en prise: without the list, the pieces are
         * asked queen first and the first one en prise answers (Willi III, 19 Dec 2026; the same
         * value as from the list, fewer en-prise tests). The list is built later if a rule below
         * asks for it. T_RFW: so far above beta that few men could make up for it, the evaluation stands as it is. */
        int i, lost = 0;
        if (T_RFW && OPT.deep_rfp && eval - T_RFP * depth - beta >= T_RFW)
            return eval;
        if (th.known) {
            for (i = 0; i < th.n; i++) {
                int value = piece_value[KIND(SQUARES(b)[th.sq[i]])];
                if (value > lost)
                    lost = value;
            }
        } else if (T_RFPE == 1 || (T_RFPE > 1 && depth >= T_RFPE)) {
            WORK(W_ENPRISE, 1);
            lost = best_en_prise(b, b->side);
        }
        if (OPT.deep_rfp) {
            if (eval - lost - T_RFP * depth >= beta)
                return eval - lost;
        } else if (lost == 0)
            return eval;
    }

    /*
     * Razoring (Willi II.4 light): one or two plies from the horizon, with the evaluation
     * T_RAZ a ply or more below alpha, no quiet move is expected to make up the distance, so
     * the quiescence search is asked first. If it does not find the position above alpha either,
     * its value stands and the node's quiet moves are not generated at all; if it does, a capture
     * was the answer and the node is searched as usual. The idea is Birmingham and Kent's, whose
     * razoring cut on the static evaluation alone;[^razor] asking the quiescence first is the
     * common later form. It is the mirror image of reverse futility above.
     *
     * [^razor]: J. A. Birmingham and P. Kent, "Tree-Searching and Tree-Pruning Techniques", in
     *   M. R. B. Clarke (ed.), Advances in Computer Chess 1 (Edinburgh, 1977), 89-107.
     */
    if (OPT.razoring && !is_pv && !incheck && ply > 0 && depth <= T_RAZD && alpha > -MATE_BOUND
        && eval + T_RAZ * depth <= alpha) {
        v = qsearch(alpha, alpha + 1, ply, 0);
        if (stop)
            return 0;
        if (v <= alpha)
            return v;
    }

    /*
     * Verified null-move pruning (David-Tabibi and Netanyahu, Fig. 3), with a reduction that
     * grows with the remaining depth and with the margin above beta. Heinz's adaptive null
     * move[^anmp] took R = 3 far from the horizon and R = 2 near it, on the argument that a
     * deep null search can afford to look less far and still see the threats that matter;
     * Willi I's fixed R = 3 (the verified null move's own setting) is the floor here, and one
     * ply is added for every four of depth and for every 200 cp by which the static
     * evaluation exceeds beta (at most two): far above beta, a shallower search suffices to
     * confirm that passing still holds. The verification search below stays as it was, so a
     * zugzwang is still found at the depth the verified null move finds it. The option
     * StrongerReductions chooses this reduction and Willi II's late-move-reduction table
     * together (they were tested together); off, R is 3 and the table Willi I's.
     *
     * GatedVerify (Willi III.2, the full profile; 21 Dec 2026) is this program's own variant of where to verify; the
     * verified null move itself verifies everywhere. Verification costs a search of the node
     * one ply shallower wherever the pass holds, and it pays only where passing misses a
     * zugzwang, which the textbook cases place in endgames with little material. GatedVerify
     * keeps it where the remaining depth is 8 or more, or where the side to move has at most
     * a rook of non-pawn material (knight and bishop 3, rook 5, queen 9 pawn units: a rook, a
     * minor piece, or a minor piece and nothing else of value 5 or less). Elsewhere a null
     * cut-off is taken as it stands. The option also skips the pass where the table holds an
     * upper bound below beta for this position, of any depth: a searched value that stays
     * below beta makes a pass that reaches it unlikely, and the null search would be spent
     * for nothing. Whether the smaller tree is worth the zugzwangs it may miss was settled by
     * games: in the full profile at equal 68040 time (95,600 nodes a move against 96,000, the
     * option's measured cost a node) it scored +13.4 Elo [+5.3, +21.6] over 4,058 games
     * (CHANGELOG.md, Willi III.2). It is off in the light profile, where it was not measured.
     *
     * [^anmp]: E. A. Heinz, "Adaptive Null-Move Pruning", ICCA Journal 22/3 (1999), 123-132.
     */
    if (OPT.nullmove && !is_pv && !incheck && do_null && ply > 0 && depth >= T_NULLD
        && eval >= beta + T_NULLM && has_nonpawn(b, b->side)
        && !(OPT.gated_verify && tthit && hit.bound == TT_UPPER && hit.score < beta)) {
        int R = OPT.stronger_reductions ? T_NULLR + depth / 4 + (eval - beta >= 2 * T_NULLE ? 2 : eval - beta >= T_NULLE) : 3;
        make_null(b);
        pd[ply].move = 0;
        pd[ply + 1].best = 0;       /* a child that drops into the quiescence leaves no move */
        v = -search(-beta, -beta + 1, depth - 1 - R, ply + 1, verify, 0, 0);   /* after a pass: no check */
        unmake_null(b);
        if (stop)
            return 0;
        if (v >= beta) {
            if (!(OPT.verify && verify)
                || (OPT.gated_verify && depth < T_GVD && nonpawn_units(b, b->side) > T_GVU)
                || (T_NVU && depth < T_NVD && nonpawn_units(b, b->side) > T_NVU))   /* a zugzwang needs few pieces: with more the cut-off stands as it is */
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

    if (T_IIR && !ttmove && !incheck && ply > 0 && depth >= T_IIR)
        depth--;

research:
    picker_init(&pk, b, ttmove, ply, incheck);
    if (incheck)
        WORK(W_EVASIONS, 1);
    if (!is_pv && depth <= LMP_DEPTH)
        pk.sort_at = 8;             /* most of these nodes prune the rest before (prune_quiets()) */
    rest_pruned = 0;
    best = -INF;
    bestmove = 0;
    futile = OPT.futility && !is_pv && !incheck && depth <= (T_FUT3 ? 3 : 2) && alpha > -MATE_BOUND
        && eval + (depth == 1 ? T_FUT1 : depth == 2 ? T_FUT2 : T_FUT3) <= alpha;
    for (n = 0, legal = 0; (mv = T_ROOT && ply == 0 && root_depth > 2 ? (n < root_moves ? root_list[n].move : 0)
                                               : next_move(&pk, b, futile && legal > 0 && OPT.threat_policy && !OPT.threat_moves
                                                                       ? &th : 0)) != 0; ) {
        u64 nodes_before = NODES();
        u32 m = mv;
        int is_cap, is_promo, checks, quiet, new_depth, r = 0, special, hist = 0;
        WORK(W_MOVES, 1);
        n++;                                        /* legal moves seen, pruned ones included */
        is_cap = (M_FLAGS(m) & F_CAPTURE) != 0;
        is_promo = M_PROMO(m) != 0;
        quiet = !is_cap && !is_promo;
        special = T_ROOT && ply == 0 && root_depth > 2 ? n == 1 : pk.special;   /* table move, good capture, killer, countermove */
        checks = gives_check(b, m);

        /* Only a quiet, non-checking move out of check can be pruned or reduced; for such a
         * move, whether it answers a threat decides (and the threats are wanted only then). */
        if (quiet && !checks && !special && !incheck) {
            /* Futility: a quiet move near the leaves cannot lift the score to alpha. Never for an
             * answer to a threat, never before one legal move is searched, and without
             * GradedThreats never under a static threat. */
            int may_prune = futile && legal > 0;
            int may_reduce = OPT.lmr && depth >= T_LMRD && legal >= T_LMRM - 1;
            /*
             * Late-move pruning (move-count pruning). Near the horizon, once the table move,
             * the good captures, the killers, the countermove and the first quiet moves by
             * history have been searched, the quiet moves left rarely change the value: in a
             * well-ordered tree a cut node cuts with one of its first moves, and an all node
             * is an all node whatever its late quiet moves are. The idea is the forward
             * pruning of the earliest selective programs (R. D. Greenblatt, D. E. Eastlake
             * and S. D. Crocker, "The Greenblatt Chess Program", AFIPS Fall Joint Computer
             * Conference 31 (1967), 801-810, searched a fixed number of plausible moves
             * per ply), here only near the horizon and only after the moves that the
             * ordering ranks first (T_LMP1 to T_LMP3): with history ordering, a late quiet move
             * is late because it failed elsewhere.
             *
             * Why this does not reopen LEO's blind spot (rule 5 of the threat policy): that
             * study's saving moves were lost at every iteration because a rule hid them at
             * every depth. This rule acts only within LMP_DEPTH plies of the horizon, so a
             * move at a given distance from the root leaves its reach as the iterations
             * deepen, and the next iteration searches it. Inside the reach it never touches a
             * PV node, a node under a static threat or a null-move threat, a move that
             * answers a threat, a check, a promotion, a capture or a pawn push to the 6th or
             * 7th rank, and it waits until one move has been searched without a mate score.
             */
            int count = depth == 1 ? T_LMP1 : depth == 2 ? T_LMP2 : depth == 3 ? T_LMP3 : T_LMP4;
            int may_lmp = OPT.lmp && !is_pv && depth <= (T_LMP4 ? LMP_DEPTH + 1 : LMP_DEPTH) && n > count
                && legal > 0 && best > -MATE_BOUND;
            if (may_prune || may_reduce || may_lmp) {
                NEED_THREATS();
                if ((may_prune || may_lmp) && !rest_pruned && pk.stage == ST_QUIET && OPT.threat_policy && !OPT.threat_moves) {
                    /* do the rules below drop every quiet move from here on? */
                    int drop_all = may_prune && (th.n == 0 || OPT.graded_threats);
                    if (drop_all || (may_lmp && !th.nullthreat
                                   && (th.n == 0 || (OPT.graded_threats && n * 4 > T_LMPG * count)))) {
                        pk.n = pk.i + prune_quiets(b, pk.moves + pk.i, pk.scores + pk.i, pk.n - pk.i, &th, !drop_all);
                        rest_pruned = 1;
                    }
                }
                if (OPT.threat_policy && answers_threat(&th, m))
                    special = 1;
                if (may_prune && !special && (th.n == 0 || OPT.graded_threats))
                    continue;
                if (may_lmp && !special && (th.n == 0 || (OPT.graded_threats && n * 4 > T_LMPG * count))
                    && !th.nullthreat && !advanced_pawn_push(b, m)
                    && !(OPT.threat_moves && threatens_after(b, m)))
                    continue;
            }
        }

        /* Losing captures last of all: near the horizon they are left out (T_BADC plies). */
        if (T_BADC && depth <= T_BADC && pk.stage == ST_BAD && !is_pv && !incheck && !checks && !is_promo && legal > 0
            && best > -MATE_BOUND)
            continue;
        if (T_HLMR && quiet && !special && depth >= T_LMRD && legal >= T_LMRM - 1)
            hist = search_history(b, m, ply);
        make_move(b, m);

        legal++;
        pd[ply].move = m;
        new_depth = depth - 1;

        if (legal == 1) {
            v = -search_child(-beta, -alpha, new_depth, ply + 1, verify, checks);
        } else {
            if (OPT.lmr && depth >= T_LMRD && legal >= T_LMRM && quiet && !incheck && !checks && !special) {
                int rel = b->side == BLACK ? RANK_OF(M_TO(m)) : 7 - RANK_OF(M_TO(m));
                int pawn_push = KIND(SQUARES(b)[M_TO(m)]) == PAWN && rel >= 5;
                /* FTHR (LEO's rule; +24.8 Elo [+12.8, +37.0] in LEO's self-play test): a quiet move whose
                 * piece now attacks a more valuable enemy piece, or an undefended one, threatens
                 * to win material next ply; reducing it hid the refutations that LEO's study
                 * found. It is the attacker's side of the threat policy above. */
                if (!pawn_push && !(OPT.threat_moves && threatens(b, M_TO(m)))) {
                    r = LMR_R(depth < 63 ? depth : 63, legal < 63 ? legal : 63);
                    if (is_pv)
                        r--;
                    if (T_HLMR) {
                        if (hist > T_HLMR)
                            r--;
                        else if (hist < -T_HLMR)
                            r++;
                    }
                    if (OPT.threat_policy && ((th.n && !OPT.graded_threats) || th.nullthreat))
                        r--;
                    if (r < 0)
                        r = 0;
                    if (new_depth - r < T_LMRQ)
                        r = new_depth - T_LMRQ > 0 ? new_depth - T_LMRQ : 0;
                    /* T_TMR: ThreatMoves without its part in the late-move count, and asked only of a move that would be reduced. */
                    if (T_TMR && r > 0) {
                        WORK(W_THREATENS, 1);
                        if (threatens(b, M_TO(m)))
                            r = 0;
                    }
                }
            }
            if (OPT.pvs) {
                v = -search_child(-alpha - 1, -alpha, new_depth - r, ply + 1, verify, checks);
                if (v > alpha && r)
                    v = -search_child(-alpha - 1, -alpha, new_depth, ply + 1, verify, checks);
                if (v > alpha && v < beta) {
                    /* T_PRN: the move is above alpha at full depth already; what follows only finds by how much. If the
                     * stop comes inside it, think() plays the move. A value from a stopped search is not trusted. */
                    if (T_PRN && ply == 0 && depth >= root_depth && !stop)
                        root_proven = m;
                    v = -search_child(-beta, -alpha, new_depth, ply + 1, verify, checks);
                    if (ply == 0 && !stop)
                        root_proven = 0;
                }
            } else {
                v = -search_child(-beta, -alpha, new_depth - r, ply + 1, verify, checks);
                if (v > alpha && r)
                    v = -search_child(-beta, -alpha, new_depth, ply + 1, verify, checks);
            }
        }
        unmake_move(b);
        if (T_ROOT && ply == 0) {
            int k;
            for (k = 0; k < root_moves && root_list[k].move != m; k++) ;
            if (k < root_moves)
                root_list[k].nodes += (u32)(NODES() - nodes_before);
        }
        if (stop)
            return 0;
        /* T_RFL: the root's first move, the choice so far, has failed low, and its value v bounds it from above. The other
         * moves are now compared with v and not with the window's lower bound: whatever is more than v is better than the
         * first move, and ends the iteration without another pass over the moves. */
        if (T_RFL && ply == 0 && legal == 1 && depth >= root_depth && v <= alpha)
            root_alpha = alpha0 = alpha = v;
        if (quiet)
            tried[ntried++] = m;

        if (v > best) {
            best = v;
            bestmove = m;
            pd[ply].best = m;
            if (v > alpha) {
                alpha = v;
                if (ply == 0 && depth >= root_depth)
                    root_raised = m;    /* not the root's IID, which searches at depth - 2 */
                raise_line(ply, m);
                if (v >= beta) {
                    if (quiet)
                        update_quiet_stats(b, m, depth, ply, tried, ntried);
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

    if (T_CORR && !incheck && best > -MATE_BOUND && best < MATE_BOUND && !(bestmove && (M_FLAGS(bestmove) & F_CAPTURE))
        && !(best >= beta && best <= static_eval) && !(best <= alpha0 && best >= static_eval)) {
        int d = best - static_eval, w = depth * T_CORRW < 64 ? depth * T_CORRW : 64, c = CORR(b);
        d = d > 300 ? 300 : d < -300 ? -300 : d;
        CORR(b) = (short)(c + (d * 32 - c) * w / 256);
    }
    if (OPT.tt)
        tt_store(b, ply, bestmove, best, static_eval == -INF ? 0 : static_eval, depth,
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
        u64_to_str(NODES(), num);
        printf(" nodes %s time %ld", num, ms);
        if (ms > 0) {
            /* In integers: the 68000 and 68010 builds have no floating point (the test library of
             * tests/m68k stops at the first double, and an Amiga 500 has no FPU to give one). The
             * remainder's term needs ms below 4,294,967 (71 minutes) where u64 has 32 bits (D-CC). */
            u64 nps = NODES() / (u64)ms * 1000u + NODES() % (u64)ms * 1000u / (u64)ms;
            u64_to_str(nps, num);
            printf(" nps %s", num);
        }
    }
    if (OPT.tt)
        printf(" hashfull %d", tt_hashfull());
    printf(" pv");
    for (i = 0; i < pvlen[0]; i++) {
        move_to_uci(PV(0, i), mv);
        printf(" %s", mv);
    }
    printf("\n");
    fflush(stdout);
}

void search_init(void)
{
    int i, start = 0;
    for (i = 0; i < PV_N; i++) {
        pv_row[i] = (unsigned short)(start - i);
        start += PV_ROW(i);
    }
#ifdef ASM68K_QSEARCH
#ifdef WILLI_SEARCH68K
    if (!search_layout_ok()) {
        fprintf(stderr, "willi: m68k/68000-late/search.s has other constants than search.c\n");
        exit(1);
    }
#endif
    if (!qs_layout_ok()) {
        fprintf(stderr, "search: the quiescence routine's offsets do not match this build\n");
        abort();
    }
#endif
#ifdef WILLI_TT_KB
    /* With less memory than the machine it is built for (a second drive's buffers on an A500), a
     * smaller table: the program plays on, a little weaker. */
    for (i = WILLI_TT_KB; i >= 32 && tt_init_kb(i) != 0; i /= 2)
        ;
    if (i < 32) {
#else
    if (tt_init(WILLI_TT_MB) != 0) {
#endif
        fprintf(stderr, "search: no table memory\n");
        abort();
    }
    search_clear();
}

/*
 * The time bank (option TimeBank). At a level of so many seconds a move the plain rule spends the same time on every
 * move, and at a few thousand nodes a move about a third of it goes into an iteration that is not finished and seldom
 * changes the move. With the bank the level is an average, as chess computers have long offered it: a move that is
 * clear ends early and what it leaves is saved; a move whose choice has just changed, or whose score has fallen, may
 * take from the savings, up to T_TBX hundredths of the level for one move. What a side has used never exceeds the level
 * times the moves it has searched: the bank starts empty and is never overdrawn, and a move from the book saves nothing.
 * The idea of giving time by the difficulty of the position is R. M. Hyatt's, "Using Time Wisely", ICCA Journal 7/1
 * (1984), 4-9. The unit is that of the limit, milliseconds or nodes.
 */
static long bank;

static long bank_spent(void)
{
#ifdef WILLI_CLOCKS
    if (node_limit && T_CLK)
        return (long)(work / T_CLK);
#endif
    return node_limit ? (long)NODES() : elapsed_ms();
}

/*
 * The clock by the state of the game (WILLI_GAME_CLOCK, T_GC). Time spent on a game that is won or lost changes no result.
 * After T_GCN searches in a row whose value is T_GCL behind or T_GCW ahead a move gets T_GCD hundredths of the level, until
 * a value lies between the two again; every other move gets T_GCU. The average then holds over a match and no more over each
 * game, whose own average may reach T_GCU hundredths. The longest single move stays what it is without this clock: T_TBX
 * hundredths of the level itself, not of the larger share. The rule is that of this project's 6502 engine LEO on the C128.
 */
#if WILLI_GAME_CLOCK || defined(WILLI_TUNE)     /* no program without it changes by a byte */
#define GAME_CLOCK (WILLI_GAME_CLOCK || T_GC)
static int decided;             /* searches in a row that found the game decided */
static long longest;            /* what one move may use at most */
#endif

/* The move may use so many hundredths of the level t, but no more than T_TBX of them, nor than the level and the bank together. */
static void bank_limit(long t, int hundredths)
{
    long l;
    if (hundredths > T_TBX)
        hundredths = T_TBX;
    l = t / 100 * hundredths + t % 100 * hundredths / 100;
    if (l > t + bank)
        l = t + bank;
#ifdef GAME_CLOCK
    if (GAME_CLOCK && l > longest)
        l = longest;
#endif
    if (l < 1)
        l = 1;
    if (node_limit)
        node_limit = (u64)l;
    else
        hard_ms = l;
}

void search_clear(void)
{
    bank = 0;
#ifdef GAME_CLOCK
    decided = 0;
#endif
    memset(history, 0, sizeof history);
#if WILLI_CONTHIST
    memset(conthist, 0, sizeof conthist);
#endif
    memset(countermove, 0, sizeof countermove);
    if (T_CORR)
        memset(corr, 0, sizeof corr);
    memset(pd, 0, sizeof pd);
    tt_clear();
}

void think(Board *b, const SearchLimits *lim, SearchResult *res)
{
    int depth, score = 0, prev = 0, maxd = lim->max_depth ? lim->max_depth : MAX_PLY - 8;
    u32 best = 0, ponder = 0;
    int i, only_move = 0, steady = 0;
    long level = 0;             /* the time bank's level: 0 when the bank does not apply */

    B = b;
#if WILLI_LATE_SUMS && defined(ASM68K_EVALUATE)
    if (!eval_net) {                /* evaluate.s would read sums that make_move() did not keep */
        fprintf(stderr, "search: needs the network\n");
        abort();
    }
#endif
#ifdef WILLI_CLOCKS
    work = 0;
    memset(work_counts, 0, sizeof work_counts);
    lmr_make();
#endif
#if WILLI_NET
    net_prepare(b);
#endif
#ifdef WILLI_FIXED_OPTIONS
    {
        SearchOptions o = search_options;
        o.time_bank = 0;            /* the one that may change (see above) */
        if (memcmp(&o, &fixed_options, sizeof o) != 0 || eval_mobility || eval_king_attack) {
            fprintf(stderr, "search: other options\n");       /* than the program was built with; short: the text is loaded on a 1 MB machine */
            abort();
        }
    }
#endif
    SET_NODES((u64)0);
    stop = 0;
    search_stop_request = 0;
    node_limit = lim->max_nodes;
    soft_ms = lim->movetime_ms ? lim->movetime_ms : lim->soft_ms;
    hard_ms = lim->movetime_ms ? lim->movetime_ms : lim->hard_ms;
    gettimeofday(&t_start, NULL);
    tt_new_search();
    if (OPT.history2) {
        int p, t, k;
        for (p = 0; p < 16; p++)
            for (t = 0; t < 128; t += 16)       /* a rank, and behind it eight places that are no squares: always 0 */
                for (k = t; k < t + 8; k++)
                    history[p][k] /= 2;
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
        only_move = n == 1;
        if (T_ROOT) {
            for (i = 0; i < n; i++)
                root_list[i].move = moves[i], root_list[i].nodes = 0;
            root_moves = n;
        }
    }
    if (search_options.time_bank && (lim->movetime_ms || lim->max_nodes)) {
        level = lim->max_nodes ? (long)lim->max_nodes : lim->movetime_ms;
#ifdef GAME_CLOCK
        if (GAME_CLOCK) {
            int share = decided >= T_GCN ? T_GCD : T_GCU;
            longest = level / 100 * T_TBX + level % 100 * T_TBX / 100;
            level = level / 100 * share + level % 100 * share / 100;
        }
#endif
        soft_ms = 0;
    }

    for (depth = 1; depth <= maxd; depth++) {
        int alpha = -INF, beta = INF, delta = T_ASP;
        root_depth = depth;
        if (T_ROOT && depth > 1)
            root_sort(best);
        root_raised = 0;
#ifdef NODE_TICK
        seldepth = depth;
#else
        seldepth = 0;
#endif
        if (OPT.aspiration && depth >= 4 && prev > -MATE_BOUND && prev < MATE_BOUND) {
            alpha = prev - delta;
            beta = prev + delta;
        }
        if (level)
            bank_limit(level, T_TBH);
        for (;;) {
            root_alpha = alpha;
            root_proven = 0;
            score = search(alpha, beta, depth, 0, 1, 1, -1);
            if (stop)
                break;
            alpha = root_alpha;
            if (T_RFH && score >= beta && depth < maxd && score < MATE_BOUND && (T_RFH == 2 || pd[0].best == best))
                break;              /* better than thought: how much better the next iteration finds */
            if (score <= alpha) {
                if (level)
                    bank_limit(level, T_TBF);   /* the best move has failed low: time to find another */
                alpha = alpha - delta * 3 > -INF ? alpha - delta * 3 : -INF;
                delta *= 4;
            } else if (score >= beta) {
                beta = beta + delta * 3 < INF ? beta + delta * 3 : INF;
                delta *= 4;
            } else {
                break;
            }
        }
        /*
         * An unfinished iteration's value is not trusted, and Willi I to III play the last
         * finished iteration's move. Its moves are another matter (PartialRoot): the root
         * searches the previous best move first, and root_raised takes a move only when that
         * move's own search at the iteration's depth returned above alpha before the stop
         * (search() returns at once after a stop, before alpha or the PV is touched; the IID
         * that the root does when the table lost its move searches two plies less and is left
         * out). Such a move has been searched to the deeper depth and found better than every
         * move searched before it there, the previous best move included, or, in a pass that
         * failed high, better than the window's upper bound; a later pass of the iteration
         * replaces it with its own. Where nothing was raised (the stop came during the first
         * move, or every pass so far failed low) the finished iteration's move stands. It is
         * the iterative-deepening programs' own argument: a deeper search's best move so far is
         * a better guess than the shallower search's (Slate and Atkin, CHESS 4.5, n. [^id]).
         * The value printed and returned stays the finished iteration's.
         */
        if (stop && depth > 1) {
            if (OPT.partial_root && root_proven && root_proven != best)
                best = root_proven, ponder = 0;     /* T_PRN: later than any move raised, and above it */
            else if (OPT.partial_root && !root_proven && root_raised && root_raised != best)
                best = root_raised, ponder = 0;     /* its reply is not known */
            break;
        }
        if (level) {
            /* go on? by how settled the choice is, the more freely the fuller the bank */
            int s = T_TBN;
            if (depth > 1 && pvlen[0] > 0 && PV(0, 0) == best)
                steady++;
            else
                steady = 0;
            if (depth > 1 && score < prev - T_TBS)
                s = T_TBD;
            else if (steady == 0)
                s = T_TBC;
            else if (steady >= T_TBE)
                s = T_TBL;
            s = s * (100 + (int)(bank / (level / 100 > 0 ? level / 100 : 1)) * T_TBK / 100) / 100;
            if (only_move || bank_spent() >= level / 100 * s)
                stop = 2;           /* this iteration is the last, and it is finished */
        }
        prev = score;
        if (pvlen[0] > 0) {
            best = PV(0, 0);
            ponder = pvlen[0] > 1 ? PV(0, 1) : 0;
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
    if (level) {
        bank += level - bank_spent();
        if (bank > level * T_TBM)
            bank = level * T_TBM;
#ifdef GAME_CLOCK
        if (GAME_CLOCK)
            decided = res->score <= -T_GCL || res->score >= T_GCW ? decided + (decided < T_GCN) : 0;
#endif
    }
    res->best = best;
    res->ponder = ponder;
    res->nodes = NODES();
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
        u64 before = NODES();
        v = qsearch(alpha, beta, ply, -1);
        *n += NODES() - before;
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
    SET_NODES((u64)0);
    stop = 0;
    node_limit = 0;
    hard_ms = soft_ms = 0;
    root_depth = depth;
    gettimeofday(&t_start, NULL);
    v = search(-INF, INF, depth, 0, 1, 1, -1);
    *n = NODES();
    *bestmove = pvlen[0] > 0 ? PV(0, 0) : 0;
    search_options = saved;
    return v;
}
