/*
 * table.c: the transposition table, in LEO's geometry: 256 buckets of two entries, or two banks of them.
 *
 * The first entry of a bucket is kept by depth, the second takes what is replaced there or was not deep enough. An
 * entry of an older search gives way at once. (Breuker, Uiterwijk and van den Herik, "Replacement Schemes for
 * Transposition Tables", ICCA Journal 17/4 (1994), 183-193: TwoBig1.)
 */
#include "engine.h"

#define BUCKETS 256
#define NONE 0xFF
#define AGE 0x80
#define BANK_BUCKETS 512        /* 8 KB of buckets of two 8-byte entries */
#define MOST_BANKS 32

typedef struct {
    u8 check[2];
    u8 from, to;
    int score;
    u8 info;                    /* age, bound (2 bits), depth (5 bits) */
} Entry;

static Entry table[MOST_BANKS * BANK_BUCKETS][2];
static u8 search_number;

void table_clear(void)
{
    int i;

    for (i = 0; i < 2 * MOST_BANKS * BANK_BUCKETS; i++) {
        Entry *e = &table[i >> 1][i & 1];

        e->check[0] = e->check[1] = e->from = e->to = e->info = 0;
        e->score = -32768;      /* the machine's word 0 */
    }
    search_number = 0;
}

void table_new_search(void)
{
    search_number++;
}

/*
 * LEO: the key's first byte is the bucket, the lowest bit of its second the bank. The CoCo 3: the first byte chooses
 * the bank, which goes into the memory map's register, the second and the high half of the third the bucket in the
 * 8 KB window (DESIGN.md, 5). Both check the third and the fourth byte.
 */
static Entry *bucket_of_key(void)
{
    if (options.banks)
        return table[(pos.key & (u32)(options.banks - 1)) * BANK_BUCKETS + (pos.key >> 8 & 0x1F) * 16
                     + (pos.key >> 20 & 0x0F)];
    return table[(pos.key & 0xFF) + (options.two_banks && (pos.key & 0x100) ? BUCKETS : 0)];
}

static Entry *find(Entry *bucket)
{
    u8 c0 = (u8)(pos.key >> 16), c1 = (u8)(pos.key >> 24);
    int i;

    for (i = 0; i < 2; i++)
        if (bucket[i].check[0] == c0 && bucket[i].check[1] == c1)
            return &bucket[i];
    return 0;
}

/* Returns 1 with the node's score if the entry decides it. The entry's move comes back in any case (NONE without). */
int table_probe(int ply, int depth, int alpha, int beta, int *score, int *from, int *to)
{
    const Entry *e = find(bucket_of_key());
    int v;

    *from = *to = NONE;
    if (!e)
        return 0;
    *from = e->from;
    *to = e->to;
    v = e->score;
    if ((e->info & 0x1F) < depth || v == 0)     /* a draw may hang on the path that led to it */
        return 0;
    if (v <= -MATE_BOUND)
        v += ply;                               /* mates are stored as seen from the entry's node */
    else if (v >= MATE_BOUND)
        v -= ply;
    switch (e->info >> 5 & 3) {
    case BOUND_LOWER:
        if (v < beta)
            return 0;
        *score = beta;
        return 1;
    case BOUND_UPPER:
        if (v > alpha)
            return 0;
        *score = alpha;
        return 1;
    case BOUND_EXACT:
        if (alpha + 1 != beta)
            return 0;
        *score = v <= alpha ? alpha : v >= beta ? beta : v;
        return 1;
    }
    return 0;
}

void table_store(int ply, int depth, int bound, int score, int from, int to)
{
    Entry *bucket = bucket_of_key(), *e;
    u8 info;

    if (depth == 0 && !options.quiet_table)
        return;
    info = (u8)((search_number & 1 ? AGE : 0) | bound << 5 | (depth > 31 ? 31 : depth));
    if (score <= -MATE_BOUND)
        score -= ply;
    else if (score >= MATE_BOUND)
        score += ply;
    e = find(bucket);
    if (e) {
        if (from == NONE) {                     /* no move this time: the old one is still a good guess */
            from = e->from;
            to = e->to;
        }
    } else if ((bucket[0].info ^ info) & AGE)
        e = &bucket[0];
    else if (depth >= (bucket[0].info & 0x1F)) {
        bucket[1] = bucket[0];
        e = &bucket[0];
    } else
        e = &bucket[1];
    e->check[0] = (u8)(pos.key >> 16);
    e->check[1] = (u8)(pos.key >> 24);
    e->from = (u8)from;
    e->to = (u8)to;
    e->score = score;
    e->info = info;
}
