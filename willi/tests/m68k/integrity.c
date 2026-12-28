/*
 * integrity.c -- does a search leave the board as it found it? The A500 program's engine, assembly alone (tests/m68k/integrity.py).
 *
 * 26 December 2026: a fault of an assembly routine that showed only with certain values in its caller's registers damaged the
 * board in a game. The check build, whose C is compiled otherwise, had not seen it. So this program is linked with the very
 * objects of the release, and judges with plain C of its own: its copy of the board, its move generator and attack test,
 * its keys and network sums counted from scratch.
 *
 * It reads commands, one a line, and stops at nothing: a difference is a line, the board is put right, and it goes on.
 *   T kind FEN     a new game: the search's tables cleared, the position set
 *   C kind FEN     another position, the tables as they are
 *   s N            search it to N nodes, then compare
 *   n N            the position has N legal moves (python-chess's count, against this program's own generator)
 *   m UCI, b       play a move; the one that the last search gave
 *   a N P S        P plies: search to about N nodes, play the move given, now and then another; S begins the sequence
 * Output: "@ line in-check" before each search and "= nodes differences sums" after it, so that a program that ends early has told
 * what it did; "D ..." a difference; "K kind searches in-check nodes differences" and "E" at the end. Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stddef.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "net.h"
#define NET_KNOWS_PARTS
#define NET_KNOWS_MORE
#define NET_KNOWS_TAILS              /* of the network only the sums are counted here, and tails change none */
#include "net_weights.h"
#include "a500_options.h"

#define PLACE_WORDS (NET_H == 16 ? 16 : NET_H == 32 ? 32 : 64)
#if NET_H == 96                     /* the last 32 sums' weights lie beside their products; a place holds White's first 64, Black's, Black's last, White's */
#define FIRST 16
extern NetMore net_more[1024];
#define PLACE_OF(v, i) ((i) < 16 ? (v) * 16 + (i) : 32 + (1 - (v)) * 8 + (i) - 16)
#define WEIGHTS(r, i) ((i) < 16 ? net_in[r][i] : net_more[128 + (r)].row[(i) - 16])
#else
#define FIRST (NET_H / 4)
#define PLACE_OF(v, i) ((v) * (NET_H / 4) + (i))
#define WEIGHTS(r, i) net_in[r][i]
#endif
extern const u32 net_in[768][FIRST];
extern u32 net_ring[];
extern int net_rows[16], net_square[128];
extern short net_product[256][128];
static const u32 start_sums[NET_H / 4] = { NET_START };

static Board board, before;
static SearchResult res;
static u32 own[256];
static int own_n, own_check;
static char kind = '?';
static long line_no, searches, differences, last_limit;
static struct { long searches, checks, nodes, differences, sums; } tally[128];

/* ---- rules, by hand ---- */
static const int king_way[8] = { 1, 17, 16, 15, -1, -17, -16, -15 };
static const int knight_way[8] = { 33, 31, 18, 14, -33, -31, -18, -14 };

static int hit(const int *q, int s, int by)             /* is square s attacked by that side? */
{
    int i, t, base = by * 8;
    for (i = 0; i < 8; i++) {
        t = s + knight_way[i];
        if (!(t & 0x88) && q[t] == base + KNIGHT)
            return 1;
        t = s + king_way[i];
        if (!(t & 0x88) && q[t] == base + KING)
            return 1;
        while (!(t & 0x88)) {
            if (q[t]) {
                if (q[t] == base + QUEEN || q[t] == base + (i & 1 ? BISHOP : ROOK))
                    return 1;
                break;
            }
            t += king_way[i];
        }
    }
    for (i = -1; i <= 1; i += 2) {
        t = s + (by == WHITE ? -16 : 16) + i;
        if (!(t & 0x88) && q[t] == base + PAWN)
            return 1;
    }
    return 0;
}

static void try(const int *q, int us, int from, int to, int promo, int flags)
{
    int t[128], i, k = 0;
    for (i = 0; i < 128; i++)
        t[i] = i & 0x88 ? 0 : q[i];
    t[to] = promo ? us * 8 + promo : t[from];
    t[from] = 0;
    if (flags & F_EP)
        t[to + (us == WHITE ? -16 : 16)] = 0;
    if (flags & F_CASTLE) {
        t[to > from ? from + 1 : from - 1] = us * 8 + ROOK;
        t[to > from ? from + 3 : from - 4] = 0;
    }
    for (i = 0; i < 128; i++)
        if (t[i] == us * 8 + KING)
            k = i;
    if (!hit(t, k, us ^ 1))
        own[own_n++] = MOVE(from, to, promo, flags);
}

static void own_moves(const Board *b)
{
    const int *q = SQUARES(b);
    int us = b->side, s, i, t, k = 0, up = us == WHITE ? 16 : -16, p, r;
    own_n = 0;
    for (s = 0; s < 128; s++)
        if (!(s & 0x88) && q[s] == us * 8 + KING)
            k = s;
    own_check = hit(q, k, us ^ 1);
    for (s = 0; s < 128; s++) {
        if ((s & 0x88) || !q[s] || q[s] >> 3 != us)
            continue;
        p = q[s] & 7;
        if (p == PAWN) {
            int last = (s + up) >> 4 == (us == WHITE ? 7 : 0);
            if (!q[s + up]) {
                for (r = last ? QUEEN : 0; r == 0 || r >= KNIGHT; r--) {
                    try(q, us, s, s + up, r, 0);
                    if (!r)
                        break;
                }
                if (s >> 4 == (us == WHITE ? 1 : 6) && !q[s + 2 * up])
                    try(q, us, s, s + 2 * up, 0, F_DOUBLE);
            }
            for (i = -1; i <= 1; i += 2) {
                t = s + up + i;
                if (t & 0x88)
                    continue;
                if (q[t] && q[t] >> 3 != us) {
                    for (r = last ? QUEEN : 0; r == 0 || r >= KNIGHT; r--) {
                        try(q, us, s, t, r, F_CAPTURE);
                        if (!r)
                            break;
                    }
                } else if (t == b->ep)
                    try(q, us, s, t, 0, F_CAPTURE | F_EP);
            }
            continue;
        }
        for (i = 0; i < 8; i++) {
            int d = p == KNIGHT ? knight_way[i] : king_way[i];
            if ((p == BISHOP && !(i & 1)) || (p == ROOK && (i & 1)))
                continue;
            for (t = s + d; !(t & 0x88); t += d) {
                if (q[t] && q[t] >> 3 == us)
                    break;
                try(q, us, s, t, 0, q[t] ? F_CAPTURE : 0);
                if (q[t] || p == KNIGHT || p == KING)
                    break;
            }
        }
    }
    if (!own_check) {
        int rights = us == WHITE ? b->castle & 3 : b->castle >> 2 & 3;
        if ((rights & 1) && !q[k + 1] && !q[k + 2] && !hit(q, k + 1, us ^ 1))
            try(q, us, k, k + 2, 0, F_CASTLE);
        if ((rights & 2) && !q[k - 1] && !q[k - 2] && !q[k - 3] && !hit(q, k - 1, us ^ 1))
            try(q, us, k, k - 2, 0, F_CASTLE);
    }
}

static int is_own(u32 m)
{
    int i;
    for (i = 0; i < own_n; i++)
        if (own[i] == m)
            return 1;
    return 0;
}

/* ---- the report ---- */
static void name(u32 m, char *s)
{
    move_to_uci(m, s);
}

static void differ(const char *what, long x, long y)
{
    char fen[100], mv[8];
    differences++;
    tally[(int)kind].differences++;
    get_fen(&before, fen);
    name(res.best, mv);
    printf("D %c line %ld search %ld limit %ld ply %d best %s | %s: before %ld after %ld | %s\n", kind, line_no, searches, last_limit,
           before.ply, mv, what, x, y, fen);
}

#define SAME(field, what) if (before.field != board.field) differ(what, (long)before.field, (long)board.field)

/* The board against the copy taken before the search, part by part. */
static void compare_board(void)
{
    long d0 = differences;
    char what[60];
    int i, c;
    for (i = 0; i < SQ_MARGIN + 128 + SQ_MARGIN; i++)
        if (before.squares[i] != board.squares[i]) {
            int s = i - SQ_MARGIN;
            if (s >= 0 && !(s & 0x88))
                sprintf(what, "piece on %c%c", 'a' + (s & 7), '1' + (s >> 4));
            else
                sprintf(what, "border cell %d", s);
            differ(what, before.squares[i], board.squares[i]);
        }
    SAME(side, "side");
    SAME(fullmove, "move number");
    SAME(king[0], "white king's square");
    SAME(king[1], "black king's square");
    SAME(pcount[0], "white men");
    SAME(pcount[1], "black men");
    for (c = 0; c < 2; c++)
        for (i = 0; i < before.pcount[c]; i++)
            if (before.plist[c][i] != board.plist[c][i]) {
                sprintf(what, "list %d slot %d", c, i);
                differ(what, before.plist[c][i], board.plist[c][i]);
            }
    for (i = 0; i < 128; i++)               /* the slot of an empty square is nobody's */
        if (!(i & 0x88) && SQUARES(&before)[i] && before.pidx[i] != board.pidx[i]) {
            sprintf(what, "slot of square %d", i);
            differ(what, before.pidx[i], board.pidx[i]);
        }
    SAME(castle, "castling rights");
    SAME(ep, "en passant square");
    SAME(fifty, "fifty-move count");
    SAME(key_lo, "key, low");
    SAME(key_hi, "key, high");
#if !WILLI_LATE_SUMS_HERE                   /* else what hand_sums() counted last */
    SAME(psq_mg, "sum, middle game");
    SAME(psq_eg, "sum, end game");
#endif
    SAME(phase, "phase");
    SAME(pkey_lo, "pawn key, low");
    SAME(pkey_hi, "pawn key, high");
    SAME(rook_files[0], "white rook files");
    SAME(rook_files[1], "black rook files");
    for (i = 0; i < 16; i++)
        if (before.count[i] != board.count[i]) {
            sprintf(what, "count of piece %d", i);
            differ(what, before.count[i], board.count[i]);
        }
    SAME(ply, "ply");
    for (i = 0; i < before.ply; i++) {
        const long *x = (const long *)&before.hist[i], *y = (const long *)&board.hist[i];
        for (c = 0; c < (int)(sizeof(Undo) / 4); c++)
            if (x[c] != y[c]) {
                sprintf(what, "undo record %d word %d", i, c);
                differ(what, x[c], y[c]);
            }
    }
    if (differences != d0)                  /* put right, and on */
        for (i = 0; i < (int)((offsetof(Board, hist) + (long)before.ply * (long)sizeof(Undo)) / 4); i++)
            ((long *)&board)[i] = ((const long *)&before)[i];
}

/* Keys, lists, counts and the network's sums, counted from the squares. */
static void from_scratch(void)
{
    const int *q = SQUARES(&board);
    u32 lo = 0, hi = 0, plo = 0, phi = 0, rf[2];
    int s, i, c, p, n[16], men[2], phase = 0;
    rf[0] = rf[1] = 0;
    men[0] = men[1] = 0;
    for (i = 0; i < 16; i++)
        n[i] = 0;
    for (s = 0; s < 128; s++) {
        if ((s & 0x88) || !(p = q[s]))
            continue;
        n[p & 15]++;
        men[p >> 3 & 1]++;
        lo ^= piece_sq[p][s].lo;
        hi ^= piece_sq[p][s].hi;
        phase += phase_weight_of[p];
        if ((p & 7) == PAWN)
            plo ^= piece_sq[p][s].lo, phi ^= piece_sq[p][s].hi;
        if ((p & 7) == ROOK)
            rf[p >> 3] += (u32)1 << 4 * (s & 7);
        if ((p & 7) == KING && board.king[p >> 3] != s)
            differ("king's square, from scratch", s, board.king[p >> 3]);
        i = board.pidx[s];
        if (i < 0 || i >= board.pcount[p >> 3] || board.plist[p >> 3][i] != s)
            differ("list, from scratch", s, i);
    }
    lo ^= z_castle_lo[board.castle];
    hi ^= z_castle_hi[board.castle];
    if (board.ep != NO_SQ)
        lo ^= z_ep_lo[board.ep & 7], hi ^= z_ep_hi[board.ep & 7];
    if (board.side)
        lo ^= z_side_lo, hi ^= z_side_hi;
    if (lo != board.key_lo || hi != board.key_hi)
        differ("key, from scratch", (long)lo, (long)board.key_lo);
    if (plo != board.pkey_lo || phi != board.pkey_hi)
        differ("pawn key, from scratch", (long)plo, (long)board.pkey_lo);
    if (rf[0] != board.rook_files[0] || rf[1] != board.rook_files[1])
        differ("rook files, from scratch", (long)rf[0], (long)board.rook_files[0]);
    if (phase != board.phase)
        differ("phase, from scratch", phase, board.phase);
    for (i = 1; i < 16; i++)
        if (n[i] != board.count[i])
            differ("count, from scratch", n[i], board.count[i]);
    for (c = 0; c < 2; c++)
        if (men[c] != board.pcount[c])
            differ("men, from scratch", men[c], board.pcount[c]);
    {
        const u32 *place = net_ring + (long)(board.ply & 63) * PLACE_WORDS;
        u32 sum[NET_H / 2];
        int v;
        if (place[0] != board.key_lo || place[1] != board.key_hi)
            return;                         /* the place holds another position's */
        tally[(int)kind].sums++;
        for (i = 0; i < NET_H / 2; i++)
            sum[PLACE_OF(i / (NET_H / 4), i % (NET_H / 4))] = start_sums[i % (NET_H / 4)];
        for (s = 0; s < 128; s++)
            if (!(s & 0x88) && (p = q[s]) != 0)
                for (v = 0; v < 2; v++) {
                    int r = (p < 8 ? ((p & 7) - 1) * 64 : -(p & 7) * 64) + (s >> 4) * 8 + (s & 7);
                    r = 384 + (v ? r ^ -8 : r);
                    for (i = 0; i < NET_H / 4; i++)
                        sum[PLACE_OF(v, i)] += WEIGHTS(r, i);
                }
        for (i = 0; i < NET_H / 2; i++)
            if (sum[i] != place[2 + i]) {
                differ("network sums, from scratch", (long)sum[i], (long)place[2 + i]);
                break;
            }
    }
}

/* The tables that nothing changes after the start: a write that went astray may land there. */
static u32 words(const void *p, long bytes)
{
    const u32 *w = (const u32 *)p;
    u32 s = 0;
    for (bytes >>= 2; bytes > 0; bytes--)
        s = (s << 1 | s >> 31) + *w++;
    return s;
}

static u32 tables(void)
{
    return words(piece_sq, sizeof piece_sq)
#if NET_H == 96
        + 41 * words(net_more, sizeof net_more)
#endif
        + 3 * words(net_product, sizeof net_product) + 5 * words(net_rows, 16 * sizeof(int))
        + 7 * words(net_square, 128 * sizeof(int)) + 11 * words(phase_weight_of, 16 * sizeof(int))
        + 13 * words(z_castle_lo, 64) + 17 * words(z_castle_hi, 64) + 19 * words(z_ep_lo, 32) + 23 * words(z_ep_hi, 32)
        + 29 * z_side_lo + 31 * z_side_hi + 37 * words(dir_between, 236);
}

static u32 tables_at_start;

static void tables_same(void)
{
    u32 now = tables();
    if (now != tables_at_start) {
        differ("the constant tables", (long)tables_at_start, (long)now);
        tables_at_start = now;
    }
}

static void search_it(long limit)
{
    SearchLimits lim;
    u32 moves[MAX_MOVES];
    int i, n;
    long found_before, sums_before;
    long size = (offsetof(Board, hist) + (long)board.ply * (long)sizeof(Undo)) / 4;
    for (i = 0; i < size; i++)
        ((long *)&before)[i] = ((const long *)&board)[i];
    before.ply = board.ply;
    own_moves(&board);
    found_before = differences;
    sums_before = tally[(int)kind].sums;
    searches++;
    last_limit = limit;
    tally[(int)kind].searches++;
    tally[(int)kind].checks += own_check;
    printf("@ %ld %d\n", line_no, own_check);
    memset(&lim, 0, sizeof lim);
    memset(&res, 0, sizeof res);
    lim.max_nodes = limit;
    lim.quiet = 1;
    think(&board, &lim, &res);
    tally[(int)kind].nodes += (long)res.nodes;
    compare_board();
    from_scratch();
    if (own_n ? !is_own(res.best) : res.best != 0)
        differ("the move given is not legal", own_n, (long)res.best);
    n = gen_legal(&board, moves);
    for (i = 0; i < n; i++)
        if (!is_own(moves[i])) {
            char mv[8];
            char what[60];
            name(moves[i], mv);
            sprintf(what, "gen_legal() gives %s", mv);
            differ(what, own_n, n);
        }
    if (n != own_n)
        differ("number of legal moves, own and gen_legal()", own_n, n);
    if ((searches & 127) == 0)
        tables_same();
    printf("= %ld %ld %d\n", (long)res.nodes, differences - found_before, (int)(tally[(int)kind].sums - sums_before));
}

static void play(u32 m)
{
    if (is_own(m))
        make_move(&board, m);
    else if (own_n)
        make_move(&board, own[0]);
}

static u32 state;
static int below(int n)
{
    state = state * 1664525u + 1013904223u;
    return (int)((state >> 16) % (u32)n);
}

/* set_fen() must refuse a board whose side not to move is in check: m68k/68000-late/search.s takes it for granted that a side
 * which nobody has checked is in no check, and tests the captures of such a side with legal_not_in_check() alone. */
static void refused_positions(void)
{
    static const char *const no[] = {
        "q3n1k1/1P1P1P1P/8/3Q4/3q4/8/1p1p1p1p/Q3N1K1 w - - 0 1",    /* pawns */
        "8/8/3p4/1Pp4r/1K3R1k/8/4P1P1/8 w - c6 0 2",                /* a rook */
        "4k3/8/8/1B6/8/8/8/4K3 w - - 0 1", "4k3/8/3N4/8/8/8/8/4K3 w - - 0 1", "8/8/8/8/8/8/4k3/4K3 w - - 0 1",
        "4k3/8/8/8/1b6/8/8/4K3 b - - 0 1", "4k3/8/8/8/8/3n4/8/4K3 b - - 0 1", "4k3/8/8/8/8/8/3p4/4K3 b - - 0 1",
        "4k3/8/8/8/4q3/8/8/4K3 b - - 0 1", 0
    };
    int i;
    for (i = 0; no[i]; i++)
        if (set_fen(&board, no[i]) == 0) {
            differences++;
            printf("D x set_fen() takes a board whose side not to move is in check | %s\n", no[i]);
        }
}

int main(int argc, char **argv)
{
    static char line[256];
    char here;
    int i;
    (void)argc;
    (void)argv;
    search_stack_floor = (char *)((unsigned long)&here - 72L * 1024);       /* a500.c, SEARCH_STACK */
    search_stack_low = search_stack_floor - SEARCH_QUIET;
    if (!asm68k_layout_ok() || !eval_asm_layout_ok())
        return 20;
    init_tables();
    eval_init();
    search_init();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    tables_at_start = tables();
    refused_positions();
    while (fgets(line, sizeof line, stdin)) {
        line_no++;
        i = (int)strlen(line);
        while (i > 0 && (line[i - 1] == '\n' || line[i - 1] == '\r'))
            line[--i] = 0;
        if (line[0] == 'T' || line[0] == 'C') {
            kind = line[2];
            if (line[0] == 'T')
                search_clear();
            if (set_fen(&board, line + 4) != 0)
                printf("? line %ld: %s\n", line_no, line);
            own_moves(&board);
        } else if (line[0] == 's') {
            search_it(atol(line + 2));
        } else if (line[0] == 'n') {
            own_moves(&board);
            if (own_n != atoi(line + 2))
                printf("? line %ld: %d legal moves by this program's own count, %s by python-chess\n", line_no, own_n, line + 2);
        } else if (line[0] == 'b') {
            play(res.best);
        } else if (line[0] == 'm') {
            char mv[8];
            own_moves(&board);
            for (i = 0; i < own_n; i++) {
                name(own[i], mv);
                if (strcmp(mv, line + 2) == 0)
                    break;
            }
            if (i == own_n)
                printf("? line %ld: no legal move %s\n", line_no, line + 2);
            else
                make_move(&board, own[i]);
        } else if (line[0] == 'a') {
            long limit = atol(line + 2), plies;
            char *p = strchr(line + 2, ' ');
            plies = p ? atol(p + 1) : 0;
            p = p ? strchr(p + 1, ' ') : 0;
            state = p ? (u32)atol(p + 1) : 1;
            while (plies-- > 0 && board.fifty < 100 && board.ply < 900) {
                search_it(limit / 2 + below((int)limit));
                if (!own_n)
                    break;
                play(below(8) ? res.best : own[below(own_n)]);
            }
        }
    }
    tables_same();
    for (i = 0; i < 128; i++)
        if (tally[i].searches)
            printf("K %c %ld %ld %ld %ld %ld\n", i, tally[i].searches, tally[i].checks, tally[i].nodes, tally[i].differences, tally[i].sums);
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("E %ld %ld\n", searches, differences);
    return 0;
}
