/*
 * perft.c -- Karl, the engine core: perft, the identity checksum and the tree self-test.
 *
 * perft(d) counts the leaves of the legal move tree to depth d, the standard correctness
 * test for move generators. At depth 1 it counts the legal moves without making them
 * ("bulk counting"), which is valid because the legality filter is exact.
 *
 * The identity checksum. Equal perft totals on two machines show that both generate the
 * same set of moves; they do not show that both visit the same positions in the same order
 * with the same Zobrist keys, and a search's node counts depend on exactly that. So every
 * depth-1 node folds its key and its move count into an order-sensitive checksum
 * (sum = sum * 31 + (key_lo ^ count), modulo 2^32). Equal checksums on adam and on the
 * NeXT mean the same traversal, bit for bit; that is the identity gate of every build.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "perft.h"

#define VERIFY_PLIES 16

u32 perft_sum;

u64 perft(Board *b, int depth)
{
    u32 moves[MAX_MOVES];
    int n, i;
    u64 total = 0;

    if (depth <= 0)
        return 1;
    n = gen_legal(b, moves);
    if (depth == 1) {
        perft_sum = perft_sum * 31u + (b->key_lo ^ (u32)n);
        return (u64)n;
    }
    for (i = 0; i < n; i++) {
        make_move(b, moves[i]);
        total += perft(b, depth - 1);
        unmake_move(b);
    }
    return total;
}

/* The n moves of a list, the pawns' first, then the knights' and so on to the king's; those of one kind keep their order. */
static void by_kind(const Board *b, const u32 *moves, int n, u32 *sorted)
{
    int kind, i;
    for (kind = PAWN; kind <= KING; kind++)
        for (i = 0; i < n; i++)
            if (KIND(SQUARES(b)[M_FROM(moves[i])]) == kind)
                *sorted++ = moves[i];
}

/*
 * Walk the tree to 'depth' with a make at every node and check, at every node:
 *   - the redundant state (piece lists, king squares, the incremental key) against a
 *     recomputation from the board (check_board);
 *   - that unmake restores the piece lists in their exact order (so that move order is a
 *     function of the position, not of the path);
 *   - the fast legality filter against the make-and-test reference, for every
 *     pseudo-legal move.
 * Returns the leaf count, or 0 and a message in *err on the first disagreement.
 */
u64 verify_tree(Board *b, int depth, const char **err)
{
    CheckInfo ci;
    u32 moves[MAX_MOVES];
    int n, i, rc;
    u64 total = 0;

    if ((rc = check_board(b)) != 0) {
        static const char *msg[] = { "", "piece list", "piece count", "king square", "zobrist key",
                                     "evaluation sums", "piece counts by kind", "pawn key", "off-board margin", "rook files",
                                     "slots by kind" };
        *err = msg[rc];
        return 0;
    }
    if (depth == 0)
        return 1;
    {
        /* The tactical generator must yield exactly the legal captures and queen promotions, kind
         * after kind, in the full generator's order within a kind. */
        u32 all[MAX_MOVES], tac[MAX_MOVES], kinds[MAX_MOVES];
        int na = gen_legal(b, all), nt = gen_tactical(b, tac), k = 0;
        by_kind(b, all, na, kinds);
        for (i = 0; i < na; i++)
            if ((M_FLAGS(kinds[i]) & F_CAPTURE) ? (M_PROMO(kinds[i]) == 0 || M_PROMO(kinds[i]) == QUEEN)
                                              : M_PROMO(kinds[i]) == QUEEN) {
                if (k >= nt || tac[k] != kinds[i]) {
                    *err = "tactical generator differs from the filtered full list";
                    return 0;
                }
                k++;
            }
        if (k != nt) {
            *err = "tactical generator has extra moves";
            return 0;
        }
        /* The quiescence's own pseudo-legal capture generator against generate()'s
         * tactical mode, which goes by the piece list: the same comparison. */
        {
            u32 list[MAX_MOVES], ref[MAX_MOVES];
            int nr = gen_pseudo_tactical_reference(b, list), nc = gen_pseudo_captures(b, tac), x;
            by_kind(b, list, nr, ref);
            if (nr != nc) {
                *err = "capture generator differs from the tactical reference (count)";
                return 0;
            }
            for (x = 0; x < nr; x++)
                if (ref[x] != tac[x]) {
                    *err = "capture generator differs from the tactical reference (order)";
                    return 0;
                }
        }
        /* The check test without making the move against making it. */
        for (i = 0; i < na; i++) {
            int direct = gives_check(b, all[i]), made;
            make_move(b, all[i]);
            made = in_check(b);
            unmake_move(b);
            if (direct != made) {
                *err = "gives_check differs from make-and-test";
                return 0;
            }
        }
    }
    check_info(b, &ci);
    n = gen_pseudo(b, &ci, moves);
    if (ci.checkers == 0)
        /* The quiescence's legality test without a CheckInfo against legal(). */
        for (i = 0; i < n; i++)
            if (legal_not_in_check(b, moves[i]) != legal(b, &ci, moves[i])) {
                *err = "legal_not_in_check differs from legal";
                return 0;
            }
    {
        /* pseudo_legal() against membership: every generated move, and every move of the
         * parent's list (the typical stranger: a killer from a sibling), plus the same moves
         * with their flags or promotion changed. The lists of the first VERIFY_PLIES plies
         * are kept (deeper, the last row is reused: any list of moves is a fair set of
         * strangers). */
        static u32 parent_moves[VERIFY_PLIES][MAX_MOVES];
        static int parent_n[VERIFY_PLIES];
        int j, ply = b->ply < VERIFY_PLIES ? b->ply : VERIFY_PLIES - 1;
        for (i = 0; i < n; i++)
            if (!pseudo_legal(b, &ci, moves[i])) {
                *err = "pseudo_legal refuses a generated move";
                return 0;
            }
        if (ply > 0)
            for (j = 0; j < parent_n[ply - 1]; j++) {
                u32 base = parent_moves[ply - 1][j], v[5];
                int t, member, x;
                v[0] = base;
                v[1] = base ^ ((u32)F_CAPTURE << 17);
                v[2] = base ^ ((u32)F_DOUBLE << 17);
                v[3] = (base & ~((u32)7 << 14)) | ((u32)QUEEN << 14);
                v[4] = base & ~((u32)7 << 14);
                for (t = 0; t < 5; t++) {
                    for (member = 0, x = 0; x < n && !member; x++)
                        member = moves[x] == v[t];
                    if (pseudo_legal(b, &ci, v[t]) != member) {
                        *err = "pseudo_legal disagrees with the generator";
                        return 0;
                    }
                }
            }
        for (i = 0; i < n; i++)
            parent_moves[ply][i] = moves[i];
        parent_n[ply] = n;
        if (depth >= 2) {
            /* Away from the leaves, exhaustively: every own piece, every target square, every
             * flag set and promotion a move can carry. */
            static const int flagsets[] = { 0, F_CAPTURE, F_DOUBLE, F_CAPTURE | F_EP, F_CASTLE, F_EP, F_CAPTURE | F_DOUBLE };
            static const int promos[] = { 0, KNIGHT, QUEEN, KING };
            int c = b->side, pi, to, f, pr, x;
            for (pi = 0; pi < b->pcount[c]; pi++)
                for (to = 0; to < 128; to++) {
                    if (OFFBOARD(to))
                        continue;
                    for (f = 0; f < 7; f++)
                        for (pr = 0; pr < 4; pr++) {
                            u32 v = MOVE(b->plist[c][pi], to, promos[pr], flagsets[f]);
                            int member = 0;
                            for (x = 0; x < n && !member; x++)
                                member = moves[x] == v;
                            if (pseudo_legal(b, &ci, v) != member) {
                                *err = "pseudo_legal disagrees with the generator (exhaustive)";
                                return 0;
                            }
                        }
                }
        }
    }
    for (i = 0; i < n; i++) {
        int fast = legal(b, &ci, moves[i]);
        int slow = legal_by_make(b, moves[i]);
        if (fast != slow) {
            *err = "legality filter disagrees with make-and-test";
            return 0;
        }
        if (!fast)
            continue;
        {
            int before[2][16], c;
            memcpy(before, b->plist, sizeof before);
            make_move(b, moves[i]);
            total += verify_tree(b, depth - 1, err);
            unmake_move(b);
            if (*err)
                return 0;
            for (c = 0; c < 2; c++)
                if (memcmp(before[c], b->plist[c], sizeof(int) * (size_t)b->pcount[c]) != 0) {
                    *err = "unmake changed the piece-list order";
                    return 0;
                }
        }
    }
    return total;
}

/*
 * Decimal printing of a 64-bit count with 32-bit arithmetic only: long division by 10 in
 * 16-bit limbs, so no __udivdi3 is needed from the target's runtime.
 */
void u64_to_str(u64 v, char *out)
{
    u32 hi = U64_HI(v), lo = (u32)v;
    char buf[24];
    int n = 0, i;

    do {
        u32 r, a, q1, q0;
        r = hi % 10u;
        hi /= 10u;
        a = (r << 16) | (lo >> 16);
        q1 = a / 10u;
        r = a % 10u;
        a = (r << 16) | (lo & 0xffffu);
        q0 = a / 10u;
        r = a % 10u;
        lo = (q1 << 16) | q0;
        buf[n++] = (char)('0' + r);
    } while (hi || lo);
    for (i = 0; i < n; i++)
        out[i] = buf[n - 1 - i];
    out[n] = 0;
}

/* u64 -> double without the libgcc conversion helper, for rates only. */
double u64_to_double(u64 v)
{
    return (double)U64_HI(v) * 4294967296.0 + (double)(u32)v;
}
