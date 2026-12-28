/*
 * tt.c -- Willi: the transposition table.[^zob]
 *
 * Buckets of two entries of 16 bytes (12 with WILLI_TT12: tt.h). The first slot keeps the deepest result (replaced only by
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

TTEntry *tt_table;          /* not static: m68k/qsearchtt.s reads the three */
u32 tt_mask;                /* buckets - 1 (a power of two) */
int tt_age;

int tt_init(int megabytes)
{
    return tt_init_kb((long)megabytes * 1024L);
}

int tt_init_kb(long kilobytes)
{
    u32 buckets = 1;
    if (tt_table)
        free(tt_table);
    /* the largest power of two of buckets that fits */
    while ((u32)buckets * 2u * 2u * (u32)sizeof(TTEntry) <= (u32)kilobytes * 1024u)
        buckets *= 2;
    tt_table = (TTEntry *)malloc((size_t)buckets * 2 * sizeof(TTEntry));
    if (!tt_table)
        return -1;
    tt_mask = buckets - 1;
    tt_clear();
    return 0;
}

void tt_clear(void)
{
    memset(tt_table, 0, (size_t)(tt_mask + 1) * 2 * sizeof(TTEntry));
    tt_age = 0;
}

void tt_new_search(void)
{
    tt_age = TT_NEXT_AGE(tt_age);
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
        if (e->check == b->key_hi && E_BOUND(e)) {
            hit->move = E_MOVE(e);
            hit->score = from_tt(e->score, ply);
            hit->eval = e->eval;
            hit->depth = E_DEPTH(e);
            hit->bound = E_BOUND(e);
            return 1;
        }
    return 0;
}

#ifdef ASM68K_CHECK
#include <stdio.h>
/*
 * The check of m68k/qsearchtt.s against the C (search.c qsearch()): the C's quiescence runs first
 * and every slot it stores to is noted with its old contents; then they are put back, what was
 * stored is kept, and the routine runs on the table the C had. Equal are the slots noted, and at
 * every 256th call the whole table, against a copy that has the C's stores in it.
 */
#define NOTES 16384
static struct { TTEntry *slot; TTEntry old, stored; } notes[NOTES];
static int nnotes, noting, whole;
static unsigned long check_calls;
static TTEntry *copy;
static u32 copy_mask;

static void note(TTEntry *slot)
{
    if (nnotes == NOTES) {
        fprintf(stderr, "tt.c: more than %d stores in one quiescence\n", NOTES);
        abort();
    }
    notes[nnotes].slot = slot;
    notes[nnotes++].old = *slot;
}

void tt_check_begin(void)
{
    size_t size = (size_t)(tt_mask + 1) * 2 * sizeof(TTEntry);
    nnotes = 0;
    noting = 1;
    whole = (check_calls++ & 255) == 0;
    if (whole) {
        if (!copy || copy_mask != tt_mask) {
            free(copy);
            copy = (TTEntry *)malloc(size);
            copy_mask = tt_mask;
            if (!copy)
                abort();
        }
        memcpy(copy, tt_table, size);
    }
}

void tt_check_undo(void)
{
    int i;
    noting = 0;
    for (i = 0; i < nnotes; i++) {
        notes[i].stored = *notes[i].slot;       /* its last contents, for a slot noted twice as well */
        if (whole)
            copy[notes[i].slot - tt_table] = notes[i].stored;
    }
    for (i = nnotes - 1; i >= 0; i--)
        *notes[i].slot = notes[i].old;
}

int tt_check_same(void)
{
    int i;
    for (i = 0; i < nnotes; i++)
        if (memcmp(notes[i].slot, &notes[i].stored, sizeof(TTEntry)) != 0)
            return 0;
    return !whole || memcmp(copy, tt_table, (size_t)(tt_mask + 1) * 2 * sizeof(TTEntry)) == 0;
}
#endif

static void put_entry(TTEntry *slot, const Board *b, int ply, u32 move, int score, int eval, int depth, int bound)
{
#ifdef ASM68K_CHECK
    if (noting)
        note(slot);
#endif
    if (move == 0 && slot->check == b->key_hi && E_BOUND(slot))
        move = E_MOVE(slot);          /* keep a known best move when this result has none */
    slot->check = b->key_hi;
#if WILLI_TT12
    slot->what = (u32)depth << 26 | (u32)bound << 24 | (u32)tt_age << 16 | move;
    slot->score = (short)to_tt(score, ply);
    slot->eval = (short)eval;
#else
    slot->move = move;
    slot->score = (short)to_tt(score, ply);
    slot->eval = (short)eval;
    slot->depth = (unsigned char)depth;
    slot->bound = (unsigned char)bound;
    slot->age = (unsigned char)tt_age;
#endif
}

void tt_store(const Board *b, int ply, u32 move, int score, int eval, int depth, int bound)
{
    TTEntry *e = &tt_table[(b->key_lo & tt_mask) * 2];
    if (depth < 0)
        depth = 0;
#if WILLI_TT12
    if (depth > TT_DEEPEST)
        depth = TT_DEEPEST;
#endif
    if (e[0].check == b->key_hi && E_BOUND(&e[0])) {
        /* Same position in the deep slot: replace unless a deeper result of this search
         * would give way to a shallow bound; that one goes to the always-replace slot. */
        if (depth >= E_DEPTH(&e[0]) || E_AGE(&e[0]) != tt_age || bound == TT_EXACT)
            put_entry(&e[0], b, ply, move, score, eval, depth, bound);
        else
            put_entry(&e[1], b, ply, move, score, eval, depth, bound);
    } else if (e[1].check == b->key_hi && E_BOUND(&e[1])) {
        put_entry(&e[1], b, ply, move, score, eval, depth, bound);
    } else if (E_AGE(&e[0]) != tt_age || depth >= E_DEPTH(&e[0])) {
        e[1] = e[0];                /* the displaced deep entry keeps a second chance */
        put_entry(&e[0], b, ply, move, score, eval, depth, bound);
    } else {
        put_entry(&e[1], b, ply, move, score, eval, depth, bound);
    }
}

/*
 * A result of the quiescence (depth 0; search.c, Willi II). Stored like any other result,
 * except that it never takes the place of a deeper result of the same position, and that it
 * goes to the always-replace slot unless the deep slot is empty or from an earlier search:
 * the quiescence's many shallow results must not push the main search's deep ones out.
 */
void tt_store_q(const Board *b, int ply, u32 move, int score, int eval, int bound)
{
    TTEntry *e = &tt_table[(b->key_lo & tt_mask) * 2];
    if (e[0].check == b->key_hi && E_BOUND(&e[0])) {
        if (E_DEPTH(&e[0]) == 0 || E_AGE(&e[0]) != tt_age)
            put_entry(&e[0], b, ply, move, score, eval, 0, bound);
    } else if (e[1].check == b->key_hi && E_BOUND(&e[1])) {
        if (E_DEPTH(&e[1]) == 0 || E_AGE(&e[1]) != tt_age)
            put_entry(&e[1], b, ply, move, score, eval, 0, bound);
    } else if (!E_BOUND(&e[0]) || E_AGE(&e[0]) != tt_age) {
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
        if (E_BOUND(&tt_table[i]) && E_AGE(&tt_table[i]) == tt_age)
            n++;
    return (int)(n * 1000 / (lim * 2));
}
