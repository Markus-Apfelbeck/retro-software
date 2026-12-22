/*
 * search.c: iterative deepening, alpha-beta, quiescence.
 *
 * A fail-hard alpha-beta search with the family's selectivity:
 *   - an aspiration window of 50 centipawns at the root from depth 3;
 *   - the transposition table, whose bounds count at any window and whose exact scores at a null window only;
 *   - a check extends the search by a ply, unless the checking piece can simply be won (see.c);
 *   - reverse futility: at depth 1 to 3 a node whose static score is a margin above beta is taken as beta;
 *   - the null move (C. Donninger, "Null Move and Deep Search", ICCA Journal 16/3 (1993), 137-143), R = 2;
 *   - futility at depth 1: quiet moves are left out when the static score plus 150 does not reach alpha, but those
 *     that give check directly are searched;
 *   - late quiet moves, neither checks nor threats, are searched one to three plies less deep first;
 *   - moves come in stages, each generated only when the one before has not decided the node: the table's move, the
 *     captures and queenings, the rest;
 *   - the quiescence stands pat, leaves out captures that cannot lift alpha or that lose material, and answers a
 *     check at its first ply with every move.
 *
 * The cells below that outlive a node (split_depth, quiet_ply, killer) do so in the machine code as well. A node reads
 * some of them before it writes them, so they are part of the definition of the search.
 */
#include "engine.h"

#define NO_SQUARE 0xFF
#define ASPIRATION 50
#define ASPIRATION_FROM 3
#define FUTILITY_MARGIN 150
#define REVERSE_MARGIN 100      /* a ply */
#define REVERSE_DEPTH 3
#define DELTA_MARGIN 200
#define KILLER_2_SCORE 0x37
#define QUIET_LIMIT 0x40        /* captures score above it */
#define HISTORY_MAX 0x36
#define NOT_QUIET (F_EP | F_PROMOTION)

/* A node's flags. */
#define IN_CHECK 0x01
#define QUEENING 0x10           /* the captures hold a queening */
#define OWES_CAPTURES 0x20
#define OWES_QUIETS 0x40
#define SORTED 0x80             /* only moves of score 0 are left: no more picking */

static struct { u8 from, to; } killers[MAX_PLY + 24][2];
static int split_depth[MAX_PLY + 24];   /* the depth of the node at a ply, from its first legal move on */
static int quiet_ply[MAX_PLY + 24];     /* plies below the full-width search */
static int null_ply;                    /* the node after a null move: none may follow at once */
static u32 nodes, node_limit;
static int stopped;

void search_reset(void)
{
    int i, j;

    for (i = 0; i < 16; i++)
        for (j = 0; j < 128; j++)
            history[i][j] = 0;
    for (i = 0; i < MAX_PLY + 24; i++)
        split_depth[i] = quiet_ply[i] = 0;
    killer[0].from = killer[0].to = killer[1].from = killer[1].to = NO_SQUARE;
    table_clear();
}

/* ---- draws by repetition ---- */

/*
 * The position has occurred since the last irreversible move. LEO looks up the keys of the search's own path by the
 * ply, which counts null moves too, in records that count made moves only: behind a null move it sees no repetition.
 * Options.ply_keys keeps the keys by ply, as the CoCo 3's pages do, and sees them all.
 */
static u32 key_at[MAX_PLY + 24];

static int repeated(int ply)
{
    int back;

    for (back = 4; back <= pos.clock; back += 2) {
        if (ply >= back) {
            if ((options.ply_keys ? key_at[ply - back] : pos.undo[ply - back].key) == pos.key)
                return 1;
        } else {
            int n = pos.game_length - (back - ply);

            if (n < 0)
                return 0;
            if (pos.game_key[n] == pos.key)
                return 1;
        }
    }
    return 0;
}

/* ---- move ordering ---- */

/* Brings the best of the moves [at, end) to `at`, the first of equals. Returns its score. */
static int pick(int at, int end)
{
    int i, best = at;
    Move m;

    for (i = at + 1; i < end; i++)
        if (moves[i].score > moves[best].score)
            best = i;
    m = moves[best];
    moves[best] = moves[at];
    moves[at] = m;
    return m.score;
}

static void set_killers(int ply)
{
    killer[0].from = killers[ply][0].from;
    killer[0].to = killers[ply][0].to;
    killer[1].from = killers[ply][1].from;
    killer[1].to = killers[ply][1].to;
}

static void no_killers(void)
{
    killer[0].from = killer[1].from = NO_SQUARE;        /* the squares to are left as they were */
}

/* A quiet move has cut the node off. `last` is its record, just taken back. */
static void remember_cutoff(int ply, int depth, const Undo *last)
{
    int h;

    if (last->captured || (last->move.flag & NOT_QUIET))
        return;
    h = history[last->piece][last->move.to] + (depth < 8 ? depth * depth : 54);
    history[last->piece][last->move.to] = (u8)(h > HISTORY_MAX ? HISTORY_MAX : h);
    if (killers[ply][0].from == last->move.from && killers[ply][0].to == last->move.to)
        return;
    killers[ply][1] = killers[ply][0];
    killers[ply][0].from = last->move.from;
    killers[ply][0].to = last->move.to;
}

/* Gives the table's move the highest score, wherever it stands in the list. */
static void put_first(int at, int from, int to)
{
    if (from == NO_SQUARE)
        return;
    for (; at < move_top; at++)
        if (moves[at].from == from && moves[at].to == to) {
            moves[at].score = 0xFF;
            return;
        }
}

/* Takes the move already searched out of the list; the last entry fills its place. */
static void drop(int at, int from, int to)
{
    if (from == NO_SQUARE)
        return;
    for (; at < move_top; at++) {
        int promoted = moves[at].flag & F_PROMOTION;

        if (moves[at].from == from && moves[at].to == to && (!promoted || promoted == QUEEN)) {
            moves[at] = moves[--move_top];
            return;
        }
    }
}

/* ---- selectivity ---- */

static int has_piece(int side)
{
    return pos.count[KNIGHT | side] || pos.count[BISHOP | side] || pos.count[ROOK | side] || pos.count[QUEEN | side];
}

static int pawn_on_seventh(int side)
{
    int s, rank = side == WHITE ? 0x60 : 0x10;

    for (s = rank; s < rank + 8; s++)
        if (pos.board[s] == (PAWN | side))
            return 1;
    return 0;
}

/* The plies a late quiet move is searched less deep, by the node's depth and the legal moves tried. */
static int late_move_reduction(int depth, int legal)
{
    static const u8 two_from[5] = { 18, 10, 7, 6, 5 }, three_from[5] = { 255, 255, 255, 24, 19 };
    int r = 1;

    if (threatens())
        return 0;
    if (depth >= 3) {
        int row = (depth > 7 ? 7 : depth) - 3;

        r = legal >= three_from[row] ? 3 : legal >= two_from[row] ? 2 : 1;
    }
    return r < depth - 1 ? r : depth - 1;
}

/* What the quiescence does with a capture. */
enum { SEARCH_IT, SKIP_IT, END_NODE };

static int quiescence_verdict(const Move *m, int flags, int stand_pat, int alpha)
{
    int victim, mover;

    if ((flags & IN_CHECK) || (m->flag & F_PROMOTION))
        return SEARCH_IT;
    victim = m->flag & F_EP ? PAWN : KIND(pos.board[m->to]);
    if (!victim)
        return SEARCH_IT;
    /* The captures come by falling value of the victim: when one cannot lift alpha, none after it can, except a
     * queening that waits further down. The table's move stands first whatever it takes. */
    if (alpha >= stand_pat + value_mg(victim) + DELTA_MARGIN)
        return (flags & QUEENING) || m->score == 0xFF ? SKIP_IT : END_NODE;
    mover = KIND(pos.board[m->from]);
    if (value_mg(victim) >= value_mg(mover) || !attacked(m->to, pos.side ^ BLACK))
        return SEARCH_IT;
    return exchange(m) < 0 ? SKIP_IT : SEARCH_IT;
}

/*
 * Options.losers_last. Captures are ordered by the victim first, so a queen that takes a defended pawn would be
 * searched before the first killer. Such a capture is put off: its score is set to 0, and the stage of the quiet
 * moves appends it behind them. Only a capture by a piece of a higher code than its victim's is asked about.
 */
#define PUT_OFF_MAX 7

static int loses_material(const Move *m)
{
    int s = m->score - 0x39, victim = s >> 3, mover = 7 - (s & 7);

    if (m->flag || victim >= mover || !attacked(m->to, pos.side ^ BLACK))
        return 0;
    return exchange(m) < 0;
}

/* Copies the captures put off, the last first, to the end of the list. `at` is the end of the captures' stage. */
static void append_put_off(int at, int count)
{
    while (count) {
        at--;
        if (moves[at].score == 0) {
            moves[move_top++] = moves[at];
            count--;
        }
    }
}

/* ---- the search ---- */

static int search(int ply, int depth, int alpha, int beta);

/* 1 if passing the move still leaves the side at or above beta. */
static int null_move_cuts(int ply, int depth, int alpha, int beta)
{
    int saved_clock = pos.clock, saved_top = move_top, v;
    u8 saved_ep;

    if (depth < 2 || ply == null_ply || !has_piece(pos.side) || evaluate() < beta)
        return 0;
    make_null(&saved_ep);
    pos.clock = 0;
    null_ply = ply + 1;
    v = -search(ply + 1, depth > 3 ? depth - 3 : 0, -beta, -alpha);
    null_ply = -1;
    unmake_null(saved_ep);
    pos.clock = (u8)saved_clock;
    move_top = saved_top;
    return !stopped && v >= beta;
}

static int search(int ply, int depth, int alpha, int beta)
{
    int flags = 0, start_flags, at, end, legal = 0, futile = 0, futility_bound = 0, stand_pat = 0, v;
    int table_from = NO_SQUARE, table_to = NO_SQUARE, tried_from = NO_SQUARE, tried_to = NO_SQUARE;
    int best_from = NO_SQUARE, best_to = NO_SQUARE, put_off = 0;

    nodes++;
    if (node_limit && nodes >= node_limit)
        stopped = 1;
    if (stopped)
        return alpha;
    key_at[ply] = pos.key;
    if (pos.clock >= 4) {
        if ((pos.clock >= 100 && !in_check()) || repeated(ply))
            return 0;
    }
    if (ply >= MAX_PLY || move_top >= MOVE_LIMIT)
        return evaluate();

    at = move_top;
    if (depth == 0) {
        quiet_ply[ply] = split_depth[ply - 1] ? 0 : quiet_ply[ply - 1] + 1;
        if (quiet_ply[ply] == 0 && in_check()) {
            flags = IN_CHECK;
            no_killers();
            if (options.evasions)
                generate_evasions();
            else
                generate(GEN_ALL);
        } else {
            /* Options.quiet_table. Every entry is deep enough for a node of depth 0. */
            if (options.quiet_table && table_probe(ply, 0, alpha, beta, &v, &table_from, &table_to))
                return v;
            stand_pat = evaluate();
            if (stand_pat >= beta)
                return stand_pat;       /* above the parent's alpha either way */
            if (stand_pat > alpha)
                alpha = stand_pat;
            if (quiet_ply[ply] != 0 && in_check())
                flags = IN_CHECK;
            no_killers();
            if (options.big_victims && !flags && alpha - stand_pat - DELTA_MARGIN >= value_mg(KNIGHT)
                && generate_big_captures(alpha - stand_pat - DELTA_MARGIN))
                ;
            else if (generate(GEN_CAPTURES))
                flags |= QUEENING;
            put_first(at, table_from, table_to);
        }
    } else {
        if (in_check()) {
            flags = IN_CHECK;
            if (check_is_sound())
                depth++;
        }
        if (table_probe(ply, depth, alpha, beta, &v, &table_from, &table_to))
            return v;
        if (depth <= REVERSE_DEPTH && !flags && beta < MATE_BOUND && beta > -MATE_BOUND
            && evaluate() - REVERSE_MARGIN * depth >= beta)
            return beta;
        if (!flags && null_move_cuts(ply, depth, alpha, beta))
            return beta;
        if (stopped)
            return alpha;
        if (depth == 1 && !flags) {
            futile = 1;
            futility_bound = evaluate() + FUTILITY_MARGIN;
        }
        set_killers(ply);

        /* The table's move is looked for among its own piece's moves; it brings its flag from there. */
        if (table_from != NO_SQUARE && pos.board[table_from] && SIDE(pos.board[table_from]) == pos.side) {
            int i;

            generate_piece(pos.slot_on[table_from]);
            for (i = at; i < move_top; i++)
                if (moves[i].from == table_from && moves[i].to == table_to)
                    break;
            if (i < move_top) {
                moves[at] = moves[i];
                moves[at].score = 0xFF;
                tried_from = table_from;
                tried_to = table_to;
                move_top = at + 1;
                flags |= options.evasions && (flags & IN_CHECK) ? OWES_QUIETS : OWES_CAPTURES | OWES_QUIETS;
            } else
                move_top = at;
        }
        if (tried_from == NO_SQUARE && options.evasions && (flags & IN_CHECK))
            generate_evasions();
        else if (tried_from == NO_SQUARE) {
            flags |= OWES_QUIETS;
            if (generate(GEN_CAPTURES))
                flags |= QUEENING;
            put_first(at, table_from, table_to);
        }
    }

    end = move_top;
    for (;;) {
        const Undo *last;
        Move *m;
        int reduction = 0;

        if (at == end) {
            int stage = at;

            start_flags = flags & (IN_CHECK | OWES_QUIETS);
            if (flags & OWES_CAPTURES) {
                flags = start_flags;
                if (options.own_order)
                    set_killers(ply);
                if (generate(GEN_CAPTURES))
                    flags |= QUEENING;
            } else if (flags & OWES_QUIETS) {
                flags &= IN_CHECK;
                set_killers(ply);
                if (options.evasions && flags)
                    generate_evasions();
                else if (futile && legal && alpha >= futility_bound && !pawn_on_seventh(pos.side)) {
                    futile = 0;
                    put_off = 0;        /* they cannot lift alpha either */
                    generate(GEN_CHECKS);
                } else
                    generate(GEN_QUIETS);
            } else
                break;
            drop(at, tried_from, tried_to);
            if (!(flags & OWES_QUIETS) && put_off) {
                append_put_off(stage, put_off);
                put_off = 0;
            }
            end = move_top;
            continue;
        }
        if (!(flags & SORTED) && pick(at, end) == 0)
            flags |= SORTED;
        m = &moves[at];
        if (depth == 0) {
            int verdict = quiescence_verdict(m, flags, stand_pat, alpha);

            if (verdict == END_NODE)
                return alpha;
            if (verdict == SKIP_IT) {
                at++;
                continue;
            }
        } else if (options.losers_last && (flags & OWES_QUIETS) && !(flags & IN_CHECK) && put_off < PUT_OFF_MAX
                   && loses_material(m)) {
            m->score = 0;
            put_off++;
            at++;
            continue;
        } else if (futile && legal && !(m->flag & NOT_QUIET) && m->score < QUIET_LIMIT && alpha >= futility_bound) {
            if (m->score == 0)
                break;
            at++;
            continue;
        }

        make(m);
        if (left_in_check()) {
            unmake();
            at++;
            continue;
        }
        if (legal++ == 0)
            split_depth[ply] = depth;
        last = &pos.undo[pos.made - 1];
        if (depth >= 2 && legal >= 4 && !(flags & IN_CHECK) && !last->captured && !(m->flag & NOT_QUIET)
            && m->score < KILLER_2_SCORE && !in_check())
            reduction = late_move_reduction(depth, legal);
        if (reduction) {
            v = -search(ply + 1, depth - 1 - reduction, -beta, -alpha);
            move_top = end;
            if (!stopped && v > alpha)
                reduction = 0;
        }
        if (!reduction) {
            v = -search(ply + 1, depth ? depth - 1 : 0, -beta, -alpha);
            move_top = end;
        }
        unmake();
        if (stopped)
            return alpha;
        if (v > alpha) {
            if (v >= beta) {
                remember_cutoff(ply, depth, last);
                table_store(ply, depth, BOUND_LOWER, beta, m->from, m->to);
                return beta;
            }
            alpha = v;
            best_from = m->from;
            best_to = m->to;
        }
        at++;
    }

    if (legal == 0 && (depth || (quiet_ply[ply] == 0 && (flags & IN_CHECK))))
        return flags & IN_CHECK ? -MATE + ply : 0;
    table_store(ply, depth, best_from == NO_SQUARE ? BOUND_UPPER : BOUND_EXACT, alpha, best_from, best_to);
    return alpha;
}

/* ---- the root ---- */

/* The end game begins when neither side has a queen with more than a pawn's worth beside it. */
static int is_endgame(void)
{
    int side;

    for (side = WHITE; side <= BLACK; side += BLACK)
        if (pos.count[QUEEN | side]
            && 3 * (pos.count[KNIGHT | side] + pos.count[BISHOP | side]) + 5 * pos.count[ROOK | side] >= 4)
            return 0;
    return 1;
}

void think(const Limits *limits, Result *result)
{
    int i, j, count, depth, alpha, beta, narrow, raised, best, v;

    result->nodes = 0;
    result->depth = 0;
    result->score = 0;
    pos.made = 0;
    null_ply = -1;
    nodes = 0;
    node_limit = limits->max_nodes;
    stopped = 0;
    split_depth[0] = quiet_ply[0] = 0;
    table_new_search();
    for (i = 0; i < 16; i++)
        for (j = 0; j < 128; j++)
            history[i][j] >>= 1;
    for (i = 0; i < MAX_PLY + 24; i++)
        killers[i][0].from = killers[i][0].to = killers[i][1].from = killers[i][1].to = NO_SQUARE;
    pos.endgame = is_endgame();
    prepare_root();
    key_at[0] = pos.key;
    no_killers();
    count = generate_legal();
    for (i = 0; i < count; i++)
        if (pick(i, count) == 0)
            break;
    if (count == 0) {
        result->best.from = result->best.to = NO_SQUARE;
        result->best.flag = result->best.score = 0;
        return;
    }
    result->best = moves[0];
    if (count == 1)
        return;

    for (depth = 1; depth <= limits->max_depth; depth++) {
        alpha = -INFINITE;
        beta = INFINITE;
        narrow = depth >= ASPIRATION_FROM;
        if (narrow) {
            alpha = result->score - ASPIRATION;
            beta = result->score + ASPIRATION;
        }
        best = 0;
        for (;;) {
            raised = 0;
            for (i = 0; i < count; i++) {
                make(&moves[i]);
                move_top = count;
                v = -search(1, depth - 1, -beta, -alpha);
                unmake();
                if (stopped)
                    break;
                if (v > alpha) {
                    alpha = v;
                    best = i;
                    raised = 1;
                    if (v >= beta) {            /* the window was too low: the same move again, open above */
                        beta = INFINITE;
                        i--;
                    }
                }
            }
            if (stopped || raised || !narrow)
                break;
            narrow = 0;                         /* no move reached the window: all of them again, open */
            alpha = -INFINITE;
            beta = INFINITE;
        }
        if (stopped) {
            if (best) {                         /* the move of the unfinished iteration that raised alpha */
                result->best = moves[best];
                result->score = alpha;
            }
            break;
        }
        {
            Move m = moves[best];

            for (i = best; i > 0; i--)
                moves[i] = moves[i - 1];
            moves[0] = m;
        }
        result->best = moves[0];
        result->score = alpha;
        result->depth = depth;
        if (alpha >= MATE_BOUND || alpha <= -MATE_BOUND)
            break;
    }
    result->nodes = nodes;
}
