/*
 * board.c -- Karl, the engine core: tables, FEN, make/unmake, attack test.
 * Our own code, MIT licence. See board.h for the representation.
 */
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#define KARL_BOARD_INSIDE       /* the moves alone, without the network's step */
#include "board.h"
#include "p6/layout.h"

PieceSquare piece_sq[16][128];
u32 z_castle_lo[16], z_castle_hi[16];
u32 z_ep_lo[8], z_ep_hi[8];
u32 z_side_lo, z_side_hi;
static const int knight_steps[8] = { 33, 31, 18, 14, -14, -18, -31, -33 };
#define REACH_BIT(kind) ((1 << (kind)) | (1 << ((kind) + 8)))       /* of both colours */
signed char dir_between[239];
unsigned short reach[239];
int phase_weight_of[16];

/*
 * Castling-rights mask per square: a move from or to a square clears the rights that
 * depend on the piece standing there (king or rook home squares). One AND per move,
 * no branches.
 */
int castle_mask[128];

/*
 * Key material: SplitMix64 (Steele, Lea and Flood 2014), each 64-bit draw split into the
 * low and the high half of one key.[^sm] Until 14 Dec the halves were two consecutive
 * outputs of a 32-bit xorshift. That generator is linear over GF(2): the second output is a
 * fixed linear map of the first, so for every position key_hi was that map of key_lo, and
 * the table's 32-bit check added nothing to the index bits. A middle-game search to depth 13
 * took 139 wrong positions' entries out of 401,279 table hits. SplitMix64's
 * multiplications break the linearity.
 *
 * [^sm]: Guy L. Steele Jr., Doug Lea and Christine H. Flood, "Fast Splittable Pseudorandom
 *   Number Generators", OOPSLA 2014, 453-472.
 */
KARL_LAYOUT_CHECKS;

static u64 rng_state;
static u64 rng64(void)
{
    u64 z = (rng_state += 0x9E3779B97F4A7C15ULL);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
    return z ^ (z >> 31);
}

/* One key: both halves from one draw. */
#define DRAW(lo, hi) do { u64 r_ = rng64(); (lo) = (u32)r_; (hi) = (u32)(r_ >> 32); } while (0)

void init_tables(void)
{
    static const int queen_dirs[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };
    int p, s, i, k;

    rng_state = 2463534242u;
    for (p = 0; p < 16; p++)
        for (s = 0; s < 128; s++)
            DRAW(piece_sq[p][s].lo, piece_sq[p][s].hi);
    for (i = 0; i < 16; i++)
        DRAW(z_castle_lo[i], z_castle_hi[i]);
    z_castle_lo[0] = z_castle_hi[0] = 0;    /* no rights: no key, so the key is 0 for an empty board */
    for (i = 0; i < 8; i++)
        DRAW(z_ep_lo[i], z_ep_hi[i]);
    DRAW(z_side_lo, z_side_hi);

    /* Alignment: walk every unit ray from a central square and record the step per distance. */
    memset(dir_between, 0, sizeof dir_between);
    for (i = 0; i < 8; i++)
        for (k = 1; k < 8; k++)
            dir_between[queen_dirs[i] * k + 119] = (signed char)queen_dirs[i];
    memset(reach, 0, sizeof reach);
    for (i = 0; i < 239; i++)
        if (dir_between[i])                     /* 15 and 17 are odd, 16 is even, 1 is the rank */
            reach[i] = (dir_between[i] & 1) && dir_between[i] != 1 && dir_between[i] != -1
                       ? REACH_BIT(BISHOP) | REACH_BIT(QUEEN) : REACH_BIT(ROOK) | REACH_BIT(QUEEN);
    for (i = 0; i < 8; i++)
        reach[knight_steps[i] + 119] |= REACH_BIT(KNIGHT);
    reach[15 + 119] |= 1 << MAKE_PIECE(WHITE, PAWN);
    reach[17 + 119] |= 1 << MAKE_PIECE(WHITE, PAWN);
    reach[-15 + 119] |= 1 << MAKE_PIECE(BLACK, PAWN);
    reach[-17 + 119] |= 1 << MAKE_PIECE(BLACK, PAWN);

    for (s = 0; s < 128; s++)
        castle_mask[s] = 15;
    castle_mask[SQ(4, 0)] = 15 & ~(CASTLE_WK | CASTLE_WQ);
    castle_mask[SQ(7, 0)] = 15 & ~CASTLE_WK;
    castle_mask[SQ(0, 0)] = 15 & ~CASTLE_WQ;
    castle_mask[SQ(4, 7)] = 15 & ~(CASTLE_BK | CASTLE_BQ);
    castle_mask[SQ(7, 7)] = 15 & ~CASTLE_BK;
    castle_mask[SQ(0, 7)] = 15 & ~CASTLE_BQ;
}

/* ---- piece-list primitives (keys are updated by the callers) ---- */

/* The network's build keeps none of the evaluation's sums; net/net.c makes them when a position needs them. */
#ifdef KARL_NET
#define EVAL_PUT(b, p, s) ((void)0)
#define EVAL_TAKE(b, p, s) ((void)0)
#define PAWN_KEY(b, p, s) ((void)0)
#define ROOK_IN(b, c, s) ((void)0)
#define ROOK_OUT(b, c, s) ((void)0)
#else
/* The evaluation's running sums for piece p entering (+1) or leaving (-1) square s. */
#define EVAL_PUT(b, p, s) ((b)->psq_mg += piece_sq[p][s].mg, (b)->psq_eg += piece_sq[p][s].eg)
#define EVAL_TAKE(b, p, s) ((b)->psq_mg -= piece_sq[p][s].mg, (b)->psq_eg -= piece_sq[p][s].eg)
#define PAWN_KEY(b, p, s) \
    ((b)->pkey_lo ^= piece_sq[p][s].lo, (b)->pkey_hi ^= piece_sq[p][s].hi)
/* A rook of colour c entering (ROOK_IN) or leaving (ROOK_OUT) file FILE_OF(s). At most ten
 * rooks a side (two and eight promotions), so a 4-bit count never overflows. */
#define ROOK_IN(b, c, s) ((b)->rook_files[c] += (u32)1 << (4 * FILE_OF(s)))
#define ROOK_OUT(b, c, s) ((b)->rook_files[c] -= (u32)1 << (4 * FILE_OF(s)))
#endif

static KARL_INLINE void add_piece(Board *b, int s, int p)
{
    int c = COLOUR(p);
    EVAL_PUT(b, p, s);
    b->phase += phase_weight_of[p];
    b->count[p]++;
    if (KIND(p) == PAWN)
        PAWN_KEY(b, p, s);
    else if (KIND(p) == ROOK)
        ROOK_IN(b, c, s);
    SQUARES(b)[s] = p;
    b->slots[p] |= (u32)1 << b->pcount[c];
    b->pidx[s] = b->pcount[c];
    b->plist[c][b->pcount[c]++] = s;
}

/*
 * Piece p leaves slot i, and the piece that 'last' stands for moves from slot n, the end, to i; or all of that back
 * again, for the change is its own inverse. When i is the end itself, the second change is none.
 */
static KARL_INLINE void change_slots(Board *b, int p, int i, int last, int n)
{
    b->slots[p] ^= (u32)1 << i;
    b->slots[SQUARES(b)[last]] ^= ((u32)1 << i) ^ ((u32)1 << n);
}

static KARL_INLINE void remove_piece(Board *b, int s)
{
    int p = SQUARES(b)[s], c = COLOUR(p);
    int i = b->pidx[s];
    int last = b->plist[c][--b->pcount[c]];
    EVAL_TAKE(b, p, s);
    b->phase -= phase_weight_of[p];
    b->count[p]--;
    if (KIND(p) == PAWN)
        PAWN_KEY(b, p, s);
    else if (KIND(p) == ROOK)
        ROOK_OUT(b, c, s);
    /* Swap the last entry into the hole; the order changes, deterministically. */
    change_slots(b, p, i, last, b->pcount[c]);
    b->plist[c][i] = last;
    b->pidx[last] = i;
    SQUARES(b)[s] = EMPTY;
}

/*
 * For unmake_move(): the list half of move_piece(), and put_back(), which undoes
 * remove_piece(). The evaluation's sums come back from the Undo record whole (15 Dec
 * 2026; before, restore_piece() and move_piece() reversed them piece by piece), so only the
 * squares, the lists and the piece counts are put back here.
 *
 * put_back() undoes remove_piece exactly: it puts the piece back into its old slot and moves
 * the piece that had been swapped into that slot back to the end. The list order after unmake
 * is then the order before make, so a position always generates its moves in the same order
 * whatever the path to it. Search node counts, and the perft checksum, depend on that.
 */
static KARL_INLINE void move_back(Board *b, int from, int to)
{
    int p = SQUARES(b)[from];
    int i = b->pidx[from];
    SQUARES(b)[to] = p;
    SQUARES(b)[from] = EMPTY;
    b->pidx[to] = i;
    b->plist[COLOUR(p)][i] = to;
}

static KARL_INLINE void put_back(Board *b, int s, int p, int slot)
{
    int c = COLOUR(p);
    int n = b->pcount[c]++;
    b->count[p]++;
    change_slots(b, p, slot, b->plist[c][slot], n);
    if (slot != n) {
        int moved = b->plist[c][slot];
        b->plist[c][n] = moved;
        b->pidx[moved] = n;
    }
    b->plist[c][slot] = s;
    b->pidx[s] = slot;
    SQUARES(b)[s] = p;
}

static KARL_INLINE void move_piece(Board *b, int from, int to)
{
    int p = SQUARES(b)[from];
    int i = b->pidx[from];
#ifndef KARL_NET
    b->psq_mg += piece_sq[p][to].mg - piece_sq[p][from].mg;
    b->psq_eg += piece_sq[p][to].eg - piece_sq[p][from].eg;
#endif
    if (KIND(p) == PAWN) {
        PAWN_KEY(b, p, from);
        PAWN_KEY(b, p, to);
    } else if (KIND(p) == ROOK) {
        ROOK_OUT(b, COLOUR(p), from);
        ROOK_IN(b, COLOUR(p), to);
    }
    SQUARES(b)[to] = p;
    SQUARES(b)[from] = EMPTY;
    b->pidx[to] = i;
    b->plist[COLOUR(p)][i] = to;
}

#ifndef __GNUC__
int low_bit(u32 x)
{
    int n = 0;
    while (!(x & 1))
        x >>= 1, n++;
    return n;
}
#endif

#define XOR_PIECE(b, p, s) \
    ((b)->key_lo ^= piece_sq[p][s].lo, (b)->key_hi ^= piece_sq[p][s].hi)

/* ---- FEN ---- */

int set_fen(Board *b, const char *fen)
{
    static const char kinds[] = " pnbrqk";
    const char *f = fen;
    int file = 0, rank = 7, s;
    char c;

    memset(b, 0, sizeof *b);
    for (s = -SQ_MARGIN; s < 128 + SQ_MARGIN; s++)
        if (s < 0 || s >= 128 || OFFBOARD(s))
            SQUARES(b)[s] = OFF;
    for (s = 0; s < 128; s++)
        b->pidx[s] = -1;
    b->king[0] = b->king[1] = NO_SQ;

    while ((c = *f++) != 0 && c != ' ') {
        if (c == '/') {
            if (file != 8 || rank == 0)
                return -1;
            file = 0;
            rank--;
        } else if (c >= '1' && c <= '8') {
            file += c - '0';
            if (file > 8)
                return -1;
        } else {
            const char *k = strchr(kinds, c >= 'a' ? c : c - 'A' + 'a');
            int colour = c >= 'a' ? BLACK : WHITE;
            int p;
            if (k == NULL || *k == ' ' || file > 7 || b->pcount[colour] == 16)
                return -1;
            p = MAKE_PIECE(colour, (int)(k - kinds));
            add_piece(b, SQ(file, rank), p);
            if (KIND(p) == KING)
                b->king[colour] = SQ(file, rank);
            file++;
        }
    }
    if (rank != 0 || file != 8 || b->king[WHITE] == NO_SQ || b->king[BLACK] == NO_SQ)
        return -1;

    while (*f == ' ')
        f++;
    b->side = (*f == 'b') ? BLACK : WHITE;
    if (*f)
        f++;
    while (*f == ' ')
        f++;
    for (; *f && *f != ' '; f++)
        switch (*f) {
        case 'K': b->castle |= CASTLE_WK; break;
        case 'Q': b->castle |= CASTLE_WQ; break;
        case 'k': b->castle |= CASTLE_BK; break;
        case 'q': b->castle |= CASTLE_BQ; break;
        default: break;
        }
    while (*f == ' ')
        f++;
    b->ep = NO_SQ;
    if (f[0] >= 'a' && f[0] <= 'h' && f[1] >= '1' && f[1] <= '8') {
        b->ep = SQ(f[0] - 'a', f[1] - '1');
        f += 2;
    } else if (*f) {
        f++;
    }
    b->fifty = 0;
    b->fullmove = 1;
    (void)sscanf(f, " %d %d", &b->fifty, &b->fullmove);   /* both fields are optional */
    if (b->fullmove < 1)
        b->fullmove = 1;
    compute_key(b, &b->key_lo, &b->key_hi);
    /* The side that has just moved cannot be in check: such a position is unreachable, and
     * every check test that reasons from the last move (gives_check) would be wrong on it.
     * The equivalence gate carried one (Kh8 against Qh6 with White to move) until 14 Dec. */
    if (attacked(b, b->king[b->side ^ 1], b->side))
        return -1;
#ifdef KARL_NET
    net_refresh(b);
#endif
    return 0;
}

void get_fen(const Board *b, char *out)
{
    static const char names[] = " PNBRQK  pnbrqk";
    int rank, file, empty;
    char *o = out;

    for (rank = 7; rank >= 0; rank--) {
        empty = 0;
        for (file = 0; file < 8; file++) {
            int p = SQUARES(b)[SQ(file, rank)];
            if (p == EMPTY) {
                empty++;
                continue;
            }
            if (empty)
                *o++ = (char)('0' + empty);
            empty = 0;
            *o++ = names[p];
        }
        if (empty)
            *o++ = (char)('0' + empty);
        if (rank)
            *o++ = '/';
    }
    *o++ = ' ';
    *o++ = b->side == WHITE ? 'w' : 'b';
    *o++ = ' ';
    if (!b->castle)
        *o++ = '-';
    if (b->castle & CASTLE_WK) *o++ = 'K';
    if (b->castle & CASTLE_WQ) *o++ = 'Q';
    if (b->castle & CASTLE_BK) *o++ = 'k';
    if (b->castle & CASTLE_BQ) *o++ = 'q';
    *o++ = ' ';
    if (b->ep == NO_SQ) {
        *o++ = '-';
    } else {
        *o++ = (char)('a' + FILE_OF(b->ep));
        *o++ = (char)('1' + RANK_OF(b->ep));
    }
    sprintf(o, " %d %d", b->fifty, b->fullmove);
}

void move_to_uci(u32 m, char *out)
{
    static const char promo[] = "  nbrq";
    out[0] = (char)('a' + FILE_OF(M_FROM(m)));
    out[1] = (char)('1' + RANK_OF(M_FROM(m)));
    out[2] = (char)('a' + FILE_OF(M_TO(m)));
    out[3] = (char)('1' + RANK_OF(M_TO(m)));
    out[4] = M_PROMO(m) ? promo[M_PROMO(m)] : 0;
    out[5] = 0;
}

/* ---- keys ---- */

void compute_key(const Board *b, u32 *lo, u32 *hi)
{
    int s;
    u32 l = 0, h = 0;
    for (s = 0; s < 128; s++)
        if (!OFFBOARD(s) && SQUARES(b)[s] != EMPTY) {
            l ^= piece_sq[SQUARES(b)[s]][s].lo;
            h ^= piece_sq[SQUARES(b)[s]][s].hi;
        }
    l ^= z_castle_lo[b->castle];
    h ^= z_castle_hi[b->castle];
    if (b->ep != NO_SQ) {
        l ^= z_ep_lo[FILE_OF(b->ep)];
        h ^= z_ep_hi[FILE_OF(b->ep)];
    }
    if (b->side == BLACK) {
        l ^= z_side_lo;
        h ^= z_side_hi;
    }
    *lo = l;
    *hi = h;
}

/* ---- make / unmake ---- */

void make_move_c(Board *b, u32 m)
{
    Undo *u = &b->hist[b->ply];
    int from = M_FROM(m), to = M_TO(m), flags = M_FLAGS(m);
    int us = b->side;
    int p = SQUARES(b)[from];

    u->move = m;
    u->captured = EMPTY;
    u->castle = b->castle;
    u->ep = b->ep;
    u->fifty = b->fifty;
    u->key_lo = b->key_lo;
    u->key_hi = b->key_hi;
#ifndef KARL_NET
    u->psq_mg = b->psq_mg;
    u->psq_eg = b->psq_eg;
#endif
    u->phase = b->phase;
#ifndef KARL_NET
    u->pkey_lo = b->pkey_lo;
    u->pkey_hi = b->pkey_hi;
    u->rook_files[0] = b->rook_files[0];
    u->rook_files[1] = b->rook_files[1];
#endif

    if (b->ep != NO_SQ) {
        b->key_lo ^= z_ep_lo[FILE_OF(b->ep)];
        b->key_hi ^= z_ep_hi[FILE_OF(b->ep)];
        b->ep = NO_SQ;
    }

    b->fifty++;
    if (flags & F_EP) {
        /* The captured pawn stands behind the target square, on the mover's fifth rank. */
        int cs = to + (us == WHITE ? -16 : 16);
        u->captured = SQUARES(b)[cs];
        u->capslot = b->pidx[cs];
        XOR_PIECE(b, u->captured, cs);
        remove_piece(b, cs);
        b->fifty = 0;
    } else if (flags & F_CAPTURE) {
        u->captured = SQUARES(b)[to];
        u->capslot = b->pidx[to];
        XOR_PIECE(b, u->captured, to);
        remove_piece(b, to);
        b->fifty = 0;
    }

    XOR_PIECE(b, p, from);
    move_piece(b, from, to);
    if (M_PROMO(m)) {
        int q = MAKE_PIECE(us, M_PROMO(m));
        SQUARES(b)[to] = q;              /* same plist slot, new kind */
        XOR_PIECE(b, q, to);
        EVAL_TAKE(b, p, to);
        EVAL_PUT(b, q, to);
        b->phase += phase_weight_of[q] - phase_weight_of[p];
        b->count[p]--;
        b->count[q]++;
        b->slots[p] ^= (u32)1 << b->pidx[to];
        b->slots[q] ^= (u32)1 << b->pidx[to];
        PAWN_KEY(b, p, to);
        if (KIND(q) == ROOK)
            ROOK_IN(b, us, to);
    } else {
        XOR_PIECE(b, p, to);
    }

    if (KIND(p) == PAWN) {
        b->fifty = 0;
        if (flags & F_DOUBLE) {
            b->ep = (from + to) >> 1;
            b->key_lo ^= z_ep_lo[FILE_OF(b->ep)];
            b->key_hi ^= z_ep_hi[FILE_OF(b->ep)];
        }
    } else if (KIND(p) == KING) {
        b->king[us] = to;
        if (flags & F_CASTLE) {
            /* King side: h-rook to f; queen side: a-rook to d. */
            int rf = to > from ? from + 3 : from - 4;
            int rt = to > from ? from + 1 : from - 1;
            int r = SQUARES(b)[rf];
            XOR_PIECE(b, r, rf);
            move_piece(b, rf, rt);
            XOR_PIECE(b, r, rt);
        }
    }

    if (b->castle) {
        int c = b->castle & castle_mask[from] & castle_mask[to];
        if (c != b->castle) {
            b->key_lo ^= z_castle_lo[b->castle] ^ z_castle_lo[c];
            b->key_hi ^= z_castle_hi[b->castle] ^ z_castle_hi[c];
            b->castle = c;
        }
    }

    b->side ^= 1;
    b->key_lo ^= z_side_lo;
    b->key_hi ^= z_side_hi;
    if (us == BLACK)
        b->fullmove++;
    b->ply++;
}

void unmake_move_c(Board *b)
{
    Undo *u = &b->hist[--b->ply];
    u32 m = u->move;
    int from = M_FROM(m), to = M_TO(m), flags = M_FLAGS(m);
    int us;

    b->side ^= 1;
    us = b->side;
    if (us == BLACK)
        b->fullmove--;

    if (M_PROMO(m)) {
        int q = SQUARES(b)[to], p = MAKE_PIECE(us, PAWN);
        SQUARES(b)[to] = p;
        b->count[q]--;
        b->count[p]++;
        b->slots[q] ^= (u32)1 << b->pidx[to];
        b->slots[p] ^= (u32)1 << b->pidx[to];
    }
    move_back(b, to, from);
    if (KIND(SQUARES(b)[from]) == KING) {
        b->king[us] = from;
        if (flags & F_CASTLE) {
            int rf = to > from ? from + 3 : from - 4;
            int rt = to > from ? from + 1 : from - 1;
            move_back(b, rt, rf);
        }
    }
    if (flags & F_EP)
        put_back(b, to + (us == WHITE ? -16 : 16), u->captured, u->capslot);
    else if (u->captured != EMPTY)
        put_back(b, to, u->captured, u->capslot);

#ifndef KARL_NET
    b->psq_mg = u->psq_mg;
    b->psq_eg = u->psq_eg;
#endif
    b->phase = u->phase;
#ifndef KARL_NET
    b->pkey_lo = u->pkey_lo;
    b->pkey_hi = u->pkey_hi;
    b->rook_files[0] = u->rook_files[0];
    b->rook_files[1] = u->rook_files[1];
#endif
    b->castle = u->castle;
    b->ep = u->ep;
    b->fifty = u->fifty;
    b->key_lo = u->key_lo;
    b->key_hi = u->key_hi;
}

#if defined(KARL_ASM_MAKE) && defined(KARL_ASM_CHECK)
#include <stdlib.h>
void KARL_P6CALL make_move_p6(Board *b, u32 m);
void KARL_P6CALL unmake_move_p6(Board *b);

/* The routine beside its C: everything on the board but the older undo records, and the record in question. */
static void same_board(Board *b, const char *routine, u32 m, Undo *u, void (*c)(Board *, u32), void (*p6)(Board *, u32))
{
    static char before[offsetof(Board, hist)], after[offsetof(Board, hist)];
    Undo ubefore = *u, uafter;
    size_t i;
    memcpy(before, b, sizeof before);
    c(b, m);
    memcpy(after, b, sizeof after);
    uafter = *u;
    memcpy(b, before, sizeof before);
    *u = ubefore;
    p6(b, m);
    for (i = 0; i < sizeof after && ((char *)b)[i] == after[i]; i++)
        ;
    if (i < sizeof after || memcmp(u, &uafter, sizeof uafter) != 0) {
        char fen[100], move[6];
        memcpy(b, before, sizeof before);
        get_fen(b, fen);
        move_to_uci(m, move);
        fprintf(stderr, "%s: differs from the C at byte %lu, %s, %s\n", routine, (unsigned long)i, move, fen);
        abort();
    }
}

static void make_p6(Board *b, u32 m) { make_move_p6(b, m); }
static void unmake_p6(Board *b, u32 m) { (void)m; unmake_move_p6(b); }
static void unmake_c(Board *b, u32 m) { (void)m; unmake_move_c(b); }
void make_move(Board *b, u32 m) { same_board(b, "make_move", m, &b->hist[b->ply], make_move_c, make_p6); }
void unmake_move(Board *b) { Undo *u = &b->hist[b->ply - 1]; same_board(b, "unmake_move", u->move, u, unmake_c, unmake_p6); }
#endif

/* ---- attack test ---- */

/*
 * Is square s attacked by side 'by'? Rays go outward from s, so the cost depends on the
 * neighbourhood of s, not on the number of enemy pieces; this is the test the legality
 * filter in movegen.c calls for king moves.
 */
int attacked_c(const Board *b, int s, int by)
{
    static const int knight[8] = { 33, 31, 18, 14, -14, -18, -31, -33 };
    static const int king[8] = { 1, -1, 16, -16, 15, -15, 17, -17 };
    static const int diag[4] = { 15, 17, -15, -17 };
    static const int orth[4] = { 1, -1, 16, -16 };
    const int *sq = SQUARES(b);
    int i, t, p;
    int pawn = MAKE_PIECE(by, PAWN);
    int bishop = MAKE_PIECE(by, BISHOP), rook = MAKE_PIECE(by, ROOK);
    int queen = MAKE_PIECE(by, QUEEN);

    /* A white pawn on x attacks x+15 and x+17, so it attacks s from s-15 or s-17. */
    if (by == WHITE) {
        t = s - 15; if (sq[t] == pawn) return 1;
        t = s - 17; if (sq[t] == pawn) return 1;
    } else {
        t = s + 15; if (sq[t] == pawn) return 1;
        t = s + 17; if (sq[t] == pawn) return 1;
    }
    p = MAKE_PIECE(by, KNIGHT);
    for (i = 0; i < 8; i++) {
        t = s + knight[i];
        if (sq[t] == p)
            return 1;
    }
    p = MAKE_PIECE(by, KING);
    for (i = 0; i < 8; i++) {
        t = s + king[i];
        if (sq[t] == p)
            return 1;
    }
    for (i = 0; i < 4; i++) {
        for (t = s + diag[i]; ; t += diag[i])
            if ((p = sq[t]) != EMPTY) {
                if (p == bishop || p == queen)
                    return 1;
                break;
            }
        for (t = s + orth[i]; ; t += orth[i])
            if ((p = sq[t]) != EMPTY) {
                if (p == rook || p == queen)
                    return 1;
                break;
            }
    }
    return 0;
}

#if defined(KARL_ASM_ATTACKED) && defined(KARL_ASM_CHECK)
#include <stdlib.h>
int KARL_P6CALL attacked_p6(const Board *b, int s, int by);
int attacked(const Board *b, int s, int by)
{
    int c = attacked_c(b, s, by), p6 = attacked_p6(b, s, by);
    if (p6 != c) {
        char fen[100];
        get_fen(b, fen);
        fprintf(stderr, "attacked: %d, C %d, square %d by %d, %s\n", p6, c, s, by, fen);
        abort();
    }
    return c;
}
#endif

/* ---- consistency check (debug and self-test only) ---- */

int check_board(const Board *b)
{
    int c, i, s, n = 0;
    u32 lo, hi;

    for (c = 0; c < 2; c++)
        for (i = 0; i < b->pcount[c]; i++) {
            s = b->plist[c][i];
            if (OFFBOARD(s) || SQUARES(b)[s] == EMPTY || COLOUR(SQUARES(b)[s]) != c || b->pidx[s] != i)
                return 1;
            n++;
        }
    for (s = 0; s < 128; s++)
        if (!OFFBOARD(s) && SQUARES(b)[s] != EMPTY)
            n--;
    if (n != 0)
        return 2;
    for (s = -SQ_MARGIN; s < 128 + SQ_MARGIN; s++)
        if ((s < 0 || s >= 128 || OFFBOARD(s)) && SQUARES(b)[s] != OFF)
            return 8;
    if (SQUARES(b)[b->king[WHITE]] != MAKE_PIECE(WHITE, KING)
        || SQUARES(b)[b->king[BLACK]] != MAKE_PIECE(BLACK, KING))
        return 3;
    compute_key(b, &lo, &hi);
    if (lo != b->key_lo || hi != b->key_hi)
        return 4;
    /* The evaluation's running sums against a count from scratch. */
    {
        int mg = 0, eg = 0, phase = 0, count[16], p;
        u32 rf[2];
        rf[0] = rf[1] = 0;
        lo = hi = 0;
        for (p = 0; p < 16; p++)
            count[p] = 0;
        for (s = 0; s < 128; s++)
            if (!OFFBOARD(s) && (p = SQUARES(b)[s]) != EMPTY) {
                mg += piece_sq[p][s].mg;
                eg += piece_sq[p][s].eg;
                phase += phase_weight_of[p];
                count[p]++;
                if (KIND(p) == PAWN) {
                    lo ^= piece_sq[p][s].lo;
                    hi ^= piece_sq[p][s].hi;
                }
                if (KIND(p) == ROOK)
                    rf[COLOUR(p)] += (u32)1 << (4 * FILE_OF(s));
            }
#ifdef KARL_NET
        if (phase != b->phase)
            return 5;
#else
        if (mg != b->psq_mg || eg != b->psq_eg || phase != b->phase)
            return 5;
#endif
        for (p = 0; p < 16; p++)
            if (count[p] != b->count[p])
                return 6;
#ifndef KARL_NET
        if (lo != b->pkey_lo || hi != b->pkey_hi)
            return 7;
        if (rf[0] != b->rook_files[0] || rf[1] != b->rook_files[1])
            return 9;
#endif
    }
    /* The slots by kind against the lists. */
    {
        u32 slots[16];
        for (i = 0; i < 16; i++)
            slots[i] = 0;
        for (c = 0; c < 2; c++)
            for (i = 0; i < b->pcount[c]; i++)
                slots[SQUARES(b)[b->plist[c][i]]] |= (u32)1 << i;
        for (i = 0; i < 16; i++)
            if (slots[i] != b->slots[i])
                return 10;
    }
    return 0;
}

/* ---- null move, check, repetition ---- */

/*
 * The null move: the side to move passes. The en-passant right lapses and the half-move
 * clock is set to 0, so that a repetition is never detected across the pass (a position
 * after a pass is not one the game could have reached).
 */
void make_null(Board *b)
{
    Undo *u = &b->hist[b->ply];
    u->move = 0;
    u->captured = EMPTY;
    u->castle = b->castle;
    u->ep = b->ep;
    u->fifty = b->fifty;
    u->key_lo = b->key_lo;
    u->key_hi = b->key_hi;
    if (b->ep != NO_SQ) {
        b->key_lo ^= z_ep_lo[FILE_OF(b->ep)];
        b->key_hi ^= z_ep_hi[FILE_OF(b->ep)];
        b->ep = NO_SQ;
    }
    b->fifty = 0;
    b->side ^= 1;
    b->key_lo ^= z_side_lo;
    b->key_hi ^= z_side_hi;
    b->ply++;
#ifdef KARL_NET
    NET_STEP(b);
#endif
}

void unmake_null(Board *b)
{
    Undo *u = &b->hist[--b->ply];
    b->side ^= 1;
    b->ep = u->ep;
    b->fifty = u->fifty;
    b->key_lo = u->key_lo;
    b->key_hi = u->key_hi;
}

int in_check(const Board *b)
{
    return attacked(b, b->king[b->side], b->side ^ 1);
}

/*
 * Only positions with the same side to move can repeat, so the walk goes back two plies
 * at a time, and no further than the last capture, pawn move or null move (the half-move
 * clock). One earlier occurrence counts: inside a search a repetition is scored as a draw
 * at once, the usual convention, since the side that can repeat can also repeat again.
 */
int is_repetition(const Board *b)
{
    int i, stop = b->ply - b->fifty;
    if (stop < 0)
        stop = 0;
    for (i = b->ply - 2; i >= stop; i -= 2)
        if (b->hist[i].key_lo == b->key_lo && b->hist[i].key_hi == b->key_hi)
            return 1;
    return 0;
}


