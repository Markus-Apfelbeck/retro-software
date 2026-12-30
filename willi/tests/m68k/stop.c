/*
 * stop.c -- the search broken off at many node counts, on the 68000 as the A500 program is built (tests/m68k/stop.py).
 *
 * A stop is found at a poll (every WILLI_POLL nodes) and comes back through all plies at once; m68k/68000-late/search.s does
 * that without the C. After each stopped think() the board must be the one before it, byte for byte, with the undo records
 * below it; everything derived from it must equal a count from scratch, the network's sums and value included; and the move
 * must be legal, or none where there is none. Then, without clearing anything, another position is set and searched, as the
 * program does when the opponent did not play what was expected.
 *
 * What a search legitimately changes (history, countermoves, killers, the transposition table) goes to the output as sums.
 * stop.py compares them with those of a build that searches in C with the same routines (-DSTOP_C_SEARCH).
 *
 *   stop PART PARTS     lines "S what fen-number kind nodes ...", "F ..." for a fault, "E tests faults" at the end
 *
 * The kinds of stop: n the node limit; r search_stop_request, set at a look at the clock; t the time is up; p the node limit
 * with a request already pending when think() starts (it clears it); b a request that comes while think() begins; q a request at
 * the first, second, ... look at the clock at which a root move is proven better and in its search for how much (T_PRN).
 *
 * search.c is included, not linked: its tables are static in some builds. Our own code, MIT licence.
 */
#include <sys/time.h>
#include "board.h"
#include "movegen.h"
#include "see.h"
#include "call68k.h"
#ifdef STOP_C_SEARCH                    /* search.c then keeps the whole search, with the routines by their register entries */
#ifdef WILLI_CALL68K
#undef WILLI_CALL68K
static int (gives_check)(const Board *b, u32 m) { return gives_check_68k((Board *)b, m); }
static void (make_move)(Board *b, u32 m) { make_move_68k(b, m); }
static void (unmake_move)(Board *b) { unmake_move_68k(b); }
static int (legal_not_in_check)(Board *b, u32 m) { return legal_not_in_check_68k(b, m); }
#endif
#endif
int stop_clock(struct timeval *tv, void *tz);
#define gettimeofday stop_clock
#include "search.c"
#undef gettimeofday
#include "stop_fens.h"
#include "a500_options.h"

extern u32 net_ring[];                  /* net.c: a place is two words of key, then the sums */
void net_recount(const Board *b);

/* ---- the stops ---- */
static long clock_calls, stop_call;
static int clock_kind, proven_by_time, proven_looks, stops_proven, proven_others;
static void (*clock_look)(void);
static u32 proven_then;                 /* root_proven at the last look at the clock before the stop */

/* think() reads the clock once when it begins, then once a poll, for hard_ms is set. */
int stop_clock(struct timeval *tv, void *tz)
{
    (void)tz;
    if (!stop)
        proven_then = root_proven;
    tv->tv_sec = tv->tv_usec = 0;
    if (clock_kind == 'q') {
        if (root_proven && ++proven_looks >= stop_call) {
            if (proven_by_time)
                tv->tv_sec = 5000;
            else
                search_stop_request = 1;
        }
        return 0;
    }
    if (stop_call >= 0 && clock_calls >= stop_call) {
        if (clock_kind == 't')
            tv->tv_sec = 5000;
        else
            search_stop_request = 1;
    }
    clock_calls++;
    if (clock_look)
        clock_look();
    return 0;
}

static Board board, before;
static SearchResult res;
static int tests, faults;
static u32 random_state;

static int below(int n)                 /* a fixed sequence, the same in every build */
{
    random_state = random_state * 1664525u + 1013904223u;
    return (int)((random_state >> 16) % (u32)n);
}

static void fault(const char *what, int id, int kind, int n, long x, long y)
{
    char fen[100];
    faults++;
    get_fen(&before, fen);
    printf("F %s: position %d, stop %c at %d: %ld %ld, move %ld, ply %d, %s\n", what, id, kind, n, x, y, (long)res.best, before.ply, fen);
}

/* Legal by the C alone: pseudo-legal, and the king is not attacked after it. */
static int legal_by_c(const Board *b, u32 m)
{
    static Board t;
    CheckInfo ci;
    memcpy(&t, b, offsetof(Board, hist));
    set_ply(&t, 0);
    check_info_c(&t, &ci);
    if (!m || !pseudo_legal_c(&t, &ci, m))
        return 0;
    make_move_c(&t, m);
    return !attacked_c(&t, t.king[t.side ^ 1], t.side);
}

/* gen_legal() for a caller with every bit set in the data registers that a routine has to keep: what a caller has in them is
 * nobody's to rely on. (26 Dec 2026: gen_evasions_68k took the upper half of d6 as it came.) */
static int gen_legal_dirty(Board *b, u32 *moves)
{
    register int n __asm__("d0");
    __asm__ __volatile__("movel %2,%%sp@-\n\tmovel %1,%%sp@-\n\tmoveq #-1,%%d2\n\tmoveq #-1,%%d3\n\tmoveq #-1,%%d4\n\t"
                         "moveq #-1,%%d5\n\tmoveq #-1,%%d6\n\tmoveq #-1,%%d7\n\tjbsr _gen_legal\n\taddql #8,%%sp"
                         : "=d" (n) : "a" (b), "a" (moves) : "d1", "d2", "d3", "d4", "d5", "d6", "d7", "a0", "a1", "memory", "cc");
    return n;
}

static u32 sum_words(const void *p, long bytes)
{
    const u32 *w = (const u32 *)p;
    u32 s = 0;
    for (bytes >>= 2; bytes > 0; bytes--)
        s = (s << 1 | s >> 31) + *w++;
    return s;
}

static u32 sum_killers(void)
{
    u32 s = 0;
    int i;
    for (i = 0; i < MAX_PLY + 4; i++)
        s = (s << 3 | s >> 29) + pd[i].killer[0] + 5 * pd[i].killer[1];
    return s;
}

static u32 sum_table(void)
{
    const TTEntry *e = tt_table, *end = e + 2 * ((long)tt_mask + 1);
    u32 s = 0;
    for (; e < end; e++)
#if WILLI_TT12
        if (e->what)
            s = (s << 1 | s >> 31) + (e->check ^ e->what) + ((u32)(unsigned short)e->score << 16) + (unsigned short)e->eval;
#else
        if (e->bound)                   /* the last byte of an entry is not used */
            s = (s << 1 | s >> 31) + (e->check ^ e->move) + ((u32)(unsigned short)e->score << 16) + (unsigned short)e->eval
                + ((u32)(unsigned char)e->depth << 8) + (unsigned char)e->bound + ((u32)(unsigned char)e->age << 20);
#endif
    return s;
}

/* Everything that must stand after a search as it stood before, or follow from the board. */
static void compare(int id, int kind, int n)
{
    u32 moves[MAX_MOVES], dirty[MAX_MOVES], list = 0;
    u32 *place = net_ring + (long)(board.ply & 31) * (STOP_PLACE / 4), sums[STOP_PLACE / 4];
    const unsigned char *x = (const unsigned char *)&board, *y = (const unsigned char *)&before;
    int i, k, v, w;

    /* The slot of a square is that of the piece on it. On an empty square make and unmake leave an old one, which nobody
     * reads, in a search that ends as well; check_board() below compares those of the pieces. */
    for (i = 0; i < 128; i++)
        if (SQUARES(&before)[i] == EMPTY || OFFBOARD(i))
            board.pidx[i] = before.pidx[i];
    /* With WILLI_LATE_SUMS these two hold what hand_sums() counted last (board.h). */
    board.psq_mg = before.psq_mg;
    board.psq_eg = before.psq_eg;
    if (memcmp(x, y, offsetof(Board, hist)) != 0 || board.ply != before.ply) {
        for (i = 0; i < (int)offsetof(Board, hist) && x[i] == y[i]; i++) ;
        fault("the board is not back (first byte, ply)", id, kind, n, i, board.ply);
        memcpy(&board, &before, sizeof board);
        return;
    }
    if (memcmp(board.hist, before.hist, (size_t)board.ply * sizeof(Undo)) != 0)
        fault("an undo record below the board differs", id, kind, n, 0, 0);
    if ((i = check_board(&board)) != 0)
        fault("check_board", id, kind, n, i, 0);
    if (UNDO_AT(&board) != PLY_UNDO_AT(board.ply))
        fault("the place of the next undo record", id, kind, n, UNDO_AT(&board), PLY_UNDO_AT(board.ply));

    /* the network: the place of this position, then its value, beside a count from scratch */
    if (place[0] == board.key_lo && place[1] == board.key_hi) {
        memcpy(sums, place, STOP_PLACE);
        net_recount(&board);
        if (memcmp(sums + 2, place + 2, STOP_SUMS) != 0)
            fault("the network's sums", id, kind, n, 0, 0);
    }
    v = evaluate(&board);
    memset(net_ring, 0, 32l * STOP_PLACE);
    memset(net_memo, 0, NET_MEMO * sizeof *net_memo);
    w = evaluate(&board);
    if (v != w)
        fault("the evaluation, and from scratch", id, kind, n, v, w);

    /* the moves, each by the C as well, and the one that think() gave */
    k = gen_legal(&board, moves);
    for (i = v = 0; i < k; i++) {
        list = (list << 5 | list >> 27) + moves[i];
        v |= moves[i] == res.best;
        if (!legal_by_c(&board, moves[i]))
            fault("gen_legal() gives a move that is not legal", id, kind, n, (long)moves[i], k);
    }
    if (gen_legal_dirty(&board, dirty) != k || memcmp(dirty, moves, (size_t)k * sizeof *moves) != 0)
        fault("gen_legal() goes by the caller's registers", id, kind, n, k, 0);
    if (k ? !v || !legal_by_c(&board, res.best) : res.best != 0)
        fault("the move of the stopped search is not legal", id, kind, n, (long)res.best, k);
    if (root_proven && (kind == 'r' || kind == 't') && root_proven != proven_then)      /* with these every poll looks at the clock */
        fault("a root move counts as proven by a search that was stopped", id, kind, n, (long)root_proven, (long)proven_then);
    if (stop && root_proven && root_depth > 1) {        /* the rule begins with the second iteration: the first has no finished one before it */
        stops_proven++;
        if (T_PRN && res.best != root_proven)
            fault("the proven root move is not played", id, kind, n, (long)root_proven, res.depth);
        proven_others += res.best != root_proven;
    }
    printf("S %d %c %d nodes %lu best %ld ponder %ld score %d depth %d history %08lx counter %08lx killers %08lx table %08lx moves %d %08lx proven %ld\n",
           id, kind, n, (unsigned long)res.nodes, (long)res.best, (long)res.ponder, res.score, res.depth,
           (unsigned long)sum_words(history, sizeof history), (unsigned long)sum_words(countermove, sizeof countermove),
           (unsigned long)sum_killers(), tests & 3 ? 0ul : (unsigned long)sum_table(), k, (unsigned long)list, (long)root_proven);
}

/* think() on the board, broken off after n nodes. */
static void stopped(int id, int kind, int n, int depth)
{
    SearchLimits lim;
    tests++;
    memcpy(&before, &board, offsetof(Board, hist) + ((size_t)board.ply + 1) * sizeof(Undo));
    set_ply(&before, board.ply);
    memset(&lim, 0, sizeof lim);
    memset(&res, 0, sizeof res);
    lim.quiet = 1;
    lim.max_depth = depth;
    clock_kind = kind;
    clock_calls = 0;
    stop_call = -1;
    search_stop_request = 0;
    proven_looks = 0;
    root_proven = 0;
    if (kind == 'q') {
        lim.hard_ms = 1000000;
        lim.max_nodes = 12000;
        stop_call = n;
    } else if (kind == 'n' || kind == 'p')
        lim.max_nodes = n;
    else {
        lim.hard_ms = 1000000;
        stop_call = kind == 'b' ? 0 : n / WILLI_POLL;
    }
    if (kind == 'p')
        search_stop_request = 1;
    think(&board, &lim, &res);
    compare(id, kind, n);
}

/* The position, and some moves played from it, so that the undo stack is not empty. */
static void set(const char *fen, int moves_played)
{
    u32 moves[MAX_MOVES];
    int n;
    set_fen(&board, fen);
    while (moves_played-- > 0 && (n = gen_legal(&board, moves)) > 0)
        make_move(&board, moves[below(n)]);
}

/* A random game from the first position to its half move n; one that ends before, or comes near the 50 moves, is begun again. */
static void late(int n, int seed)
{
    u32 moves[MAX_MOVES];
    int k;
    random_state = (u32)(seed * 97 + 5);
    search_clear();
    for (set("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 0); board.ply < n; )
        if ((k = gen_legal(&board, moves)) == 0 || board.fifty > 80)
            set("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 0);
        else
            make_move(&board, moves[below(k)]);
}

static const char kinds[4] = { 'n', 'r', 't', 'p' };

/* T_PRN: every poll of a search to 6,144 nodes that falls into the second search of a root move, by each kind of stop. The first
 * think() finds them: it goes on over them, for the clock only looks. */
#ifndef STOP_LATE
static u32 seen_proven[6144 / WILLI_POLL];
static void look(void)
{
    if (clock_calls > 1 && nodes / WILLI_POLL < sizeof seen_proven / sizeof *seen_proven)
        seen_proven[nodes / WILLI_POLL] = root_proven;
}
#endif

int main(int argc, char **argv)
{
    int part, parts, i, k;
#ifndef STOP_LATE
    int j, n, np = 0;
    u32 moves[MAX_MOVES];
#endif
    if (argc != 3)
        return 2;
    part = atoi(argv[1]);
    parts = atoi(argv[2]);
    init_tables();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    search_init();
#ifndef STOP_LATE
    while (stop_fens[np])
        np++;

    /* 1. The positions of a report: every poll, by each kind of stop. */
    for (i = 0; i < STOP_REPORTED; i++)
        for (n = WILLI_POLL; n <= 2048; n += WILLI_POLL)
            for (k = 0; k < 3; k++)
                if ((n / WILLI_POLL + k) % parts == part) {
                    search_clear();
                    random_state = (u32)(n + i);
                    set(stop_fens[i], 0);
                    stopped(i, kinds[k], n, 0);
                }
    /* and after a search of another reply to the move before, broken off: nothing is cleared between the two */
    set(stop_before, 0);
    n = gen_legal(&board, moves);
    for (i = 0; i < n; i++)
        for (j = 0; j < 4; j++)
            if ((i + j) % parts == part) {
                search_clear();
                set(stop_before, 0);
                make_move(&board, moves[i]);
                stopped(1000 + i, kinds[j], WILLI_POLL * (1 + (i * 7 + j * 11) % 48), 0);
                set(stop_fens[0], 0);
                stopped(2000 + i, kinds[(i + j) & 3], WILLI_POLL * (1 + (i * 5 + j * 3) % 24), 0);
            }

    /* 2. All positions: node counts spread over them, the depth 1 alone, then another position on what the stop left. */
    for (i = part; i < np; i += parts) {
        for (j = 0; j < STOP_COUNTS; j++) {
            if (!(j & 3))
                search_clear();
            random_state = (u32)(i * 64 + j);
            set(stop_fens[i], (i + j) % 4 * 2);
            stopped(i, kinds[(i + j) & 3], WILLI_POLL * (1 + (i * 13 + j * 29) % 96), 0);
            set(stop_fens[(i + 17 * j + 1) % np], j % 3);
            stopped((i + 17 * j + 1) % np, kinds[j & 3], WILLI_POLL * (1 + (i * 3 + j * 5) % 16), 0);
        }
        for (j = 1; j <= 3; j++) {
            search_clear();
            set(stop_fens[i], 0);
            stopped(i, kinds[j], WILLI_POLL * j, 1);
        }
        set(stop_fens[i], 0);
        stopped(i, 'b', 0, 0);
    }

    /* 3. In check: the positions after each checking move of those above, at most four of each. */
    for (i = part; i < np; i += parts) {
        int found = 0;
        set(stop_fens[i], 0);
        n = gen_legal(&board, moves);
        for (j = 0; j < n && found < 4; j++) {
            make_move(&board, moves[j]);
            if (in_check(&board)) {
                found++;
                for (k = 0; k < 4; k++)
                    stopped(3000 + i, kinds[k], WILLI_POLL * (1 + (i + 7 * j + 9 * k) % 32), k == 3 ? 1 : 0);
            }
            unmake_move(&board);
        }
    }
    /* 4. The stop inside the second, full search of a root move that its first search has proven better (T_PRN). */
    for (i = part; i < np; i += parts)
        for (j = 1; j <= 9; j += 4) {
            search_clear();
            set(stop_fens[i], 0);
            stopped(4000 + i, 'q', j, 0);
        }
    /* 5. The same at every look from the first to the twelfth, by each way in which a player or the time ends a search: the request ("move now", the
     * end of a search for the expected reply), the time, the node limit (counted before). Moves that mate and moves that draw. */
    for (i = part; proven_fens[i]; i += parts) {
        for (j = 1; j <= 12; j++) {
            proven_by_time = j & 1;
            search_clear();
            set(proven_fens[i], 0);
            stopped((i < PROVEN_MATES ? 5000 : 6000) + i, 'q', j, 0);
        }
        proven_by_time = 0;
        if (!proven_fens[i + 1])
            break;
    }
    /* 6. With T_PRN: stops inside the second search of a root move, on purpose. */
    for (i = part; T_PRN && i < np; i += parts) {
        SearchLimits lim;
        memset(&lim, 0, sizeof lim);
        memset(seen_proven, 0, sizeof seen_proven);
        lim.quiet = 1;
        lim.hard_ms = 1000000;
        lim.max_nodes = 6144;
        search_clear();
        set(stop_fens[i], 0);
        stop_call = -1;
        clock_calls = 0;
        clock_look = look;
        think(&board, &lim, &res);
        clock_look = 0;
        for (n = 1, j = 0; n < (int)(sizeof seen_proven / sizeof *seen_proven); n++)
            if (seen_proven[n] && (seen_proven[n - 1] != seen_proven[n] || n % 7 == 0)) {
                search_clear();
                set(stop_fens[i], 0);
                stopped(7000 + i, kinds[j++ & 3], WILLI_POLL * n, 0);
            }
    }
    /* 7. Late in a game: the network's ring has 64 places, and before every search above fewer than 64 half moves have been played. Here the search
     * goes over the ring's end, from the half moves 56 to 71 and 120 to 135 of random games. */
#endif
    for (i = part; i < 32; i += parts) {
        late(i < 16 ? 56 + i : 104 + i, i);
#ifdef STOP_LATE
        /* The first 24 looks at the clock, for the comparison with the C alone: what a stop near the horizon leaves shows here. */
        for (k = 0; k < 24; k++) {
            tests |= 3;                 /* the table's sum in every line */
            stopped(8000 + i * 100 + k, kinds[k % 3], WILLI_POLL * (1 + k), 0);
        }
#endif
        for (k = 0; k < 4; k++)
            stopped(8000 + i, kinds[k], WILLI_POLL * (k == 0 ? 96 : 8 + (i * 7 + k * 13) % 80), 0);
    }
#ifndef STOP_LATE
    if (T_PRN && stops_proven < 20)
        fault("too few stops inside the second search of a root move", 0, '-', 0, stops_proven, 20);
#endif
    printf("P %d stops with a proven root move, %d of them played another\n", stops_proven, proven_others);
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("E %d %d\n", tests, faults);
    return faults != 0;
}
