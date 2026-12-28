/*
 * tt.c -- Karl: the transposition table.[^zob]
 *
 * Buckets of two 16-byte entries. The first slot keeps the deepest result (replaced only by
 * an equal or deeper one, or by any result of a newer search); the second is always
 * replaced. This two-level scheme keeps expensive results while recent shallow ones still
 * find a place.[^repl] Index: the low half of the key; check: the high half, so a probe
 * mistakes two positions only when all 64 bits agree in the used part.
 *
 * Mate scores are stored relative to the node (distance from the node, not the root) and
 * converted back on probe, so a mate found through a transposition reports the right
 * distance.
 *
 * [^zob]: Albert L. Zobrist, "A New Hashing Method with Application for Game Playing",
 *   Technical Report 88, Computer Sciences Department, University of Wisconsin (1970).
 * [^repl]: Dennis M. Breuker, Jos W. H. M. Uiterwijk and H. Jaap van den Herik,
 *   "Replacement Schemes for Transposition Tables", ICCA Journal 17/4 (1994), 183-193.
 *
 * Our own code, MIT licence.
 */
#include <stdlib.h>
#include <string.h>
#include "tt.h"

static void *block;         /* what malloc() gave */
TTEntry *tt_table;          /* the same from the next multiple of 32: a bucket is one line of the cache, not half of two */
u32 tt_mask;                /* buckets - 1 (a power of two) */
int tt_age;                 /* the search's number, 0 to 63 */

int tt_init(int megabytes)
{
    return tt_init_kb((long)megabytes * 1024L);
}

int tt_init_kb(long kilobytes)
{
    u32 buckets = 1, wanted;
    if (block)
        free(block);
    /* the largest power of two of 32-byte buckets that fits */
    while ((u32)buckets * 2u * 32u <= (u32)kilobytes * 1024u)
        buckets *= 2;
    wanted = buckets;
    /* The old table is gone already, so there has to be a new one: half the size as often as needed. */
    while (!(block = malloc((size_t)buckets * 2 * sizeof(TTEntry) + 31)) && buckets > 1)
        buckets /= 2;
    if (!block)
        return -1;
    tt_table = (TTEntry *)((char *)block + (32 - ((size_t)block & 31)) % 32);
    tt_mask = buckets - 1;
    tt_clear();
    return buckets == wanted ? 0 : 1;
}

void tt_clear(void)
{
    memset(tt_table, 0, (size_t)(tt_mask + 1) * 2 * sizeof(TTEntry));
    tt_age = 0;
}

void tt_new_search(void)
{
    tt_age = (tt_age + 1) & 63;
}

static int to_tt(int score, int ply)
{
    if (score >= MATE_BOUND) return score + ply;
    if (score <= -MATE_BOUND) return score - ply;
    return score;
}

static int from_tt(int score, int ply)
{
    if (score >= MATE_BOUND) return score - ply;
    if (score <= -MATE_BOUND) return score + ply;
    return score;
}

int tt_probe(const Board *b, int ply, TTHit *hit)
{
    TTEntry *e = &tt_table[(b->key_lo & tt_mask) * 2];
    int i;
    for (i = 0; i < 2; i++, e++)
        if (e->check == b->key_hi && e->bound) {
            hit->move = e->move;
            hit->score = from_tt(e->score, ply);
            hit->eval = e->eval;
            hit->depth = e->depth;
            hit->bound = e->bound;
            return 1;
        }
    return 0;
}

static void put_entry(TTEntry *slot, const Board *b, int ply, u32 move, int score, int eval, int depth, int bound)
{
    if (move == 0 && slot->check == b->key_hi && slot->bound)
        move = slot->move;          /* keep a known best move when this result has none */
    slot->check = b->key_hi;
    slot->move = move;
    slot->score = (short)to_tt(score, ply);
    slot->eval = (short)eval;
    slot->depth = (unsigned char)depth;
    slot->bound = (unsigned char)bound;
    slot->age = (unsigned char)tt_age;
}

void tt_store(const Board *b, int ply, u32 move, int score, int eval, int depth, int bound)
{
    TTEntry *e = &tt_table[(b->key_lo & tt_mask) * 2];
    if (depth < 0)
        depth = 0;
    if (e[0].check == b->key_hi && e[0].bound) {
        /* Same position in the deep slot: replace unless a deeper result of this search
         * would give way to a shallow bound; that one goes to the always-replace slot. */
        if (depth >= e[0].depth || e[0].age != tt_age || bound == TT_EXACT)
            put_entry(&e[0], b, ply, move, score, eval, depth, bound);
        else
            put_entry(&e[1], b, ply, move, score, eval, depth, bound);
    } else if (e[1].check == b->key_hi && e[1].bound) {
        put_entry(&e[1], b, ply, move, score, eval, depth, bound);
    } else if (e[0].age != tt_age || depth >= e[0].depth) {
        e[1] = e[0];                /* the displaced deep entry keeps a second chance */
        put_entry(&e[0], b, ply, move, score, eval, depth, bound);
    } else {
        put_entry(&e[1], b, ply, move, score, eval, depth, bound);
    }
}

/*
 * A result of the quiescence (depth 0; search.c). Stored like any other result,
 * except that it never takes the place of a deeper result of the same position, and that it
 * goes to the always-replace slot unless the deep slot is empty or from an earlier search:
 * the quiescence's many shallow results must not push the main search's deep ones out.
 */
void tt_store_q(const Board *b, int ply, u32 move, int score, int eval, int bound)
{
    TTEntry *e = &tt_table[(b->key_lo & tt_mask) * 2];
    if (e[0].check == b->key_hi && e[0].bound) {
        if (e[0].depth == 0 || e[0].age != tt_age)
            put_entry(&e[0], b, ply, move, score, eval, 0, bound);
    } else if (e[1].check == b->key_hi && e[1].bound) {
        if (e[1].depth == 0 || e[1].age != tt_age)
            put_entry(&e[1], b, ply, move, score, eval, 0, bound);
    } else if (!e[0].bound || e[0].age != tt_age) {
        put_entry(&e[0], b, ply, move, score, eval, 0, bound);
    } else {
        put_entry(&e[1], b, ply, move, score, eval, 0, bound);
    }
}

/* Fill in per mille of the first 1,000 buckets' slots used by the current search (UCI hashfull). */
int tt_hashfull(void)
{
    u32 i, n = 0, lim = tt_mask + 1 < 500 ? tt_mask + 1 : 500;
    for (i = 0; i < lim * 2; i++)
        if (tt_table[i].bound && tt_table[i].age == tt_age)
            n++;
    return (int)(n * 1000 / (lim * 2));
}
